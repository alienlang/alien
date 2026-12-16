// [Alien pure view (go) | 26 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Compact Wave 2 parallel work-stealing pool routines (part 1).
// local
func xaAirRtW2pPoolG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_in_jit_call_p",
			nil,
			alSym("i64"),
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
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("node"), 0},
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
						[]any{alSym("ret"), 1},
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
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_run_fresh_arena",
			[]any{[]any{alSym("th"), alSym("val")}, []any{alSym("direct"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{alSym("d"), []any{alSym("tc-load"), alSym("arena-depth")}},
				[]any{
					alSym("$x13"),
					alSym("d"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("$x12"),
							alSym("direct"),
							[]any{alSym("call"), "rt_w2p_call_clo_barrier", alSym("th"), 0, 0},
							[]any{alSym("call-rt"), "rt_b_xa_try", alSym("th")},
						},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("tc"),
						[]any{alSym("tc-load"), alSym("base")},
						alSym("cd"),
						[]any{alSym("if"), []any{alSym("u>"), alSym("d"), 64}, 64, alSym("d")},
						alSym("nb"),
						[]any{alSym("shl"), alSym("cd"), 5},
						alSym("sbuf"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 2560}},
						alSym("abase"),
						[]any{alSym("tc-load"), alSym("arena-base")},
						alSym("aep"),
						[]any{alSym("tc-load"), alSym("arena-epoch")},
						alSym("ep0"),
						[]any{
							alSym("+"),
							[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
							[]any{alSym("tc-load"), alSym("gc-major-cnt")},
						},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("sbuf")},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
						alSym("nb"),
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("cd"), 1},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), 2048}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 72192}},
							[]any{alSym("shl"), alSym("cd"), 3},
						},
					},
					[]any{alSym("tc-store"), alSym("arena-depth"), 0},
					[]any{alSym("tc-store"), alSym("arena-base"), 0},
					[]any{alSym("tc-store"), alSym("arena-epoch"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("res"),
								alSym("val"),
								[]any{
									alSym("$x12"),
									alSym("direct"),
									[]any{alSym("call"), "rt_w2p_call_clo_barrier", alSym("th"), 0, 0},
									[]any{alSym("call-rt"), "rt_b_xa_try", alSym("th")},
								},
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
							[]any{alSym("i64->ptr"), alSym("sbuf")},
							alSym("nb"),
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("cd"), 1},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 72192}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), 2048}},
								[]any{alSym("shl"), alSym("cd"), 3},
							},
						},
						[]any{alSym("tc-store"), alSym("arena-depth"), alSym("cd")},
						[]any{alSym("tc-store"), alSym("arena-epoch"), alSym("aep")},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("+"),
									[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
									[]any{alSym("tc-load"), alSym("gc-major-cnt")},
								},
								alSym("ep0"),
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("ns"), []any{alSym("tc-load"), alSym("nursery-start")}, alSym("i"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("cd")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("+"), alSym("tc"), 63424}, []any{alSym("shl"), alSym("i"), 5}},
										},
										0,
										alSym("ns"),
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{alSym("tc-store"), alSym("arena-base"), alSym("ns")},
							},
							[]any{alSym("tc-store"), alSym("arena-base"), alSym("abase")},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("top"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), alSym("tc"), 63424},
									[]any{alSym("shl"), []any{alSym("-"), alSym("cd"), 1}, 5},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("top")},
								16,
								[]any{alSym("or"), []any{alSym("$x6"), alSym("top"), 16}, 1},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_try_fresh_arena",
			[]any{[]any{alSym("th"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_w2p_run_fresh_arena", alSym("th"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_task_fresh_arena",
			[]any{[]any{alSym("th"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
				"rt_w2p_run_fresh_arena",
				alSym("th"),
				1,
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("res"),
						alSym("val"),
						[]any{alSym("call"), "rt_w2p_run_fresh_arena", alSym("th"), 0},
					},
					[]any{
						alSym("rp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("res")}, 5}},
					},
					[]any{alSym("tag"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 16}},
					[]any{alSym("payload"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 24}},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("!="), []any{alSym("call"), "rt_w2p_is_ok_sym", alSym("tag")}, 0},
					alSym("payload"),
				},
				[]any{alSym("call-void"), "rt_fatal_str", alSym("payload")},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_task_vec_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
					},
					[]any{alSym("fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 40}},
					[]any{alSym("av"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 48}},
				},
				[]any{alSym("ret"), []any{alSym("call-rt"), "rt_call_clo_vec", alSym("fn"), alSym("av")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_task_fresh_p",
			nil,
			alSym("i64"),
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("sb"), 0}, []any{alSym("=="), alSym("sb"), 3}},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_call_clo_task",
			[]any{[]any{alSym("clo"), alSym("val")}, []any{alSym("$x7"), alSym("argc"), alSym("argv_i")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x16"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), alSym("argc"), 0},
					[]any{alSym("!="), []any{alSym("call"), "rt_w2p_task_fresh_p"}, 0},
				},
				"rt_w2p_task_fresh_arena",
				alSym("clo"),
			},
			[]any{
				alSym("tailcall"),
				"rt_w2p_call_clo_barrier",
				alSym("clo"),
				alSym("argc"),
				alSym("argv_i"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_call_clo_barrier",
			[]any{[]any{alSym("clo"), alSym("val")}, []any{alSym("$x7"), alSym("argc"), alSym("argv_i")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("saved_ct"), alSym("i64"), []any{alSym("tc-load"), alSym("catch-top")}}},
				[]any{
					alSym("$x13"),
					alSym("saved_ct"),
					[]any{
						alSym("ret"),
						[]any{alSym("call-rt"), "rt_call_clo", alSym("clo"), alSym("argc"), alSym("argv_i")},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("tc"),
						[]any{alSym("tc-load"), alSym("base")},
						alSym("rec"),
						[]any{alSym("+"), alSym("saved_ct"), 32},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("rec"), []any{alSym("+"), alSym("tc"), 63392}},
						[]any{alSym("set!"), alSym("rec"), []any{alSym("+"), alSym("tc"), 66624}},
						[]any{
							alSym("$x11"),
							[]any{alSym("u>="), alSym("rec"), []any{alSym("+"), alSym("tc"), 69632}},
							[]any{alSym("call-void"), "rt_err_catch_depth"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("rec")}}},
						[]any{
							alSym("$x3"),
							alSym("rp"),
							0,
							alSym("saved_ct"),
							8,
							[]any{alSym("fp-get")},
							16,
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
							24,
							[]any{alSym("sym-addr"), "rt_bad_ret"},
						},
						[]any{alSym("tc-store"), alSym("catch-top"), alSym("rec")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("res"),
									alSym("val"),
									[]any{alSym("call-rt"), "rt_call_clo", alSym("clo"), alSym("argc"), alSym("argv_i")},
								},
							},
							[]any{alSym("tc-store"), alSym("catch-top"), alSym("saved_ct")},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_call_clo_task_vec",
			[]any{[]any{alSym("clo"), alSym("val")}, []any{alSym("args_vec"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("call"), "rt_w2p_task_fresh_p"}, 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("th"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_alloc_clo",
								[]any{alSym("sym-addr"), "rt_w2p_task_vec_entry"},
								0,
								2,
								[]any{nil},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("th")}, 4}},
						40,
						alSym("clo"),
					},
					[]any{
						alSym("store"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("th")}, 4}},
						48,
						alSym("args_vec"),
					},
					[]any{alSym("tailcall"), "rt_w2p_task_fresh_arena", alSym("th")},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("saved_ct"), alSym("i64"), []any{alSym("tc-load"), alSym("catch-top")}}},
				[]any{
					alSym("$x13"),
					alSym("saved_ct"),
					[]any{alSym("ret"), []any{alSym("call-rt"), "rt_call_clo_vec", alSym("clo"), alSym("args_vec")}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("tc"),
						[]any{alSym("tc-load"), alSym("base")},
						alSym("rec"),
						[]any{alSym("+"), alSym("saved_ct"), 32},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("rec"), []any{alSym("+"), alSym("tc"), 63392}},
						[]any{alSym("set!"), alSym("rec"), []any{alSym("+"), alSym("tc"), 66624}},
						[]any{
							alSym("$x11"),
							[]any{alSym("u>="), alSym("rec"), []any{alSym("+"), alSym("tc"), 69632}},
							[]any{alSym("call-void"), "rt_err_catch_depth"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("rec")}}},
						[]any{
							alSym("$x3"),
							alSym("rp"),
							0,
							alSym("saved_ct"),
							8,
							[]any{alSym("fp-get")},
							16,
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
							24,
							[]any{alSym("sym-addr"), "rt_bad_ret"},
						},
						[]any{alSym("tc-store"), alSym("catch-top"), alSym("rec")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("res"),
									alSym("val"),
									[]any{alSym("call-rt"), "rt_call_clo_vec", alSym("clo"), alSym("args_vec")},
								},
							},
							[]any{alSym("tc-store"), alSym("catch-top"), alSym("saved_ct")},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_apply1_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
					},
					[]any{alSym("fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 40}},
					[]any{alSym("arg"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 48}},
				},
				[]any{alSym("ret"), []any{alSym("call-clo"), alSym("fn"), alSym("arg")}},
			},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 2).
// local
func xaAirRtW2pPoolG2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_actor_reclaim_heap",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_w2p_pool_reset_scratch"},
			[]any{alSym("tc-store"), alSym("is-major"), 0},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69632}, 0}, 0},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("os"),
						[]any{alSym("tc-load"), alSym("old-start")},
						alSym("oe"),
						[]any{alSym("tc-load"), alSym("old-end")},
						alSym("alt_s"),
						[]any{alSym("tc-load"), alSym("old-alt-start")},
						alSym("alt_e"),
						[]any{alSym("tc-load"), alSym("old-alt-end")},
						alSym("rb"),
						[]any{alSym("tc-load"), alSym("remset-buf")},
						alSym("rc"),
						[]any{alSym("tc-load"), alSym("remset-cap")},
						alSym("ns"),
						[]any{alSym("tc-load"), alSym("nursery-start")},
						alSym("ne"),
						[]any{alSym("tc-load"), alSym("nursery-end")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("os"), 0},
							[]any{alSym("u>"), alSym("oe"), alSym("os")},
						},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("os"),
							[]any{alSym("-"), alSym("oe"), alSym("os")},
						},
					},
					[]any{alSym("tc-store"), alSym("old-start"), 0},
					[]any{alSym("tc-store"), alSym("old-end"), 0},
					[]any{alSym("tc-store"), alSym("old-bump"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("alt_s"), 0},
							[]any{alSym("!="), alSym("alt_s"), alSym("os")},
							[]any{alSym("!="), alSym("alt_s"), alSym("ns")},
							[]any{alSym("u>"), alSym("alt_e"), alSym("alt_s")},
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
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("rb"), 0}, []any{alSym(">"), alSym("rc"), 0}},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("rb"), []any{alSym("shl"), alSym("rc"), 3}},
					},
					[]any{alSym("tc-store"), alSym("remset-buf"), 0},
					[]any{alSym("tc-store"), alSym("remset-count"), 0},
					[]any{alSym("tc-store"), alSym("remset-cap"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("ns"), 0},
							[]any{alSym("u>"), alSym("ne"), alSym("ns")},
							[]any{alSym("u>"), []any{alSym("-"), alSym("ne"), alSym("ns")}, 65536},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("nend"), []any{alSym("+"), alSym("ns"), 65536}},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								alSym("nend"),
								[]any{alSym("-"), alSym("ne"), alSym("nend")},
							},
							[]any{alSym("tc-store"), alSym("nursery-end"), alSym("nend")},
							[]any{alSym("tc-store"), alSym("nursery-size"), 65536},
							[]any{alSym("hl-set"), alSym("nend")},
						},
					},
					[]any{alSym("tc-store"), alSym("semi-size"), 65536},
				},
			},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 3).
// local
func xaAirRtW2pPoolG3() any {
	return []any{[]any{alSym("routine"), "rt_w2p_actor_catch", []any{[]any{alSym("msg"), alSym("val")}}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard"), alSym("noreturn")}, []any{
		alSym("let*"),
		[]any{
			[]any{
				alSym("$x2"),
				alSym("tc"),
				[]any{alSym("tc-load"), alSym("base")},
				alSym("act"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 264}},
					0,
				},
				alSym("sv"),
				[]any{alSym("$x12"), alSym("act"), []any{alSym("$x6"), alSym("act"), 96}, 0},
			},
			[]any{alSym("cur_msg"), alSym("val"), alSym("msg")},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63392}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 504}},
			0,
			0,
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("=="), alSym("sv"), 0},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_err_pfx"}},
			[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("cur_msg")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
			[]any{alSym("sys-void"), alSym("exit_group"), 1},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 344}},
			0,
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 0},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 352}},
			0,
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 8},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 360}},
			0,
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 16},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 376}},
			0,
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 24},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 384}},
			0,
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 32},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 392}},
			0,
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 40},
		},
		[]any{
			alSym("while"),
			[]any{alSym("!="), []any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69632}, 0}, 0},
			[]any{alSym("call-void"), "rt_sb_unlock_locks", alSym("cur_msg")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("sb_ptr"),
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69632}, 0},
					alSym("is_n"),
					[]any{alSym("$x6"), alSym("sb_ptr"), 2376},
					alSym("in_sblim"),
					[]any{alSym("tc-load"), alSym("sb-stack-limit")},
					alSym("out_sblim"),
					[]any{alSym("$x6"), alSym("sb_ptr"), 216},
					alSym("mw"),
					[]any{alSym("val->i64"), alSym("cur_msg")},
					alSym("mobj"),
					[]any{alSym("and"), alSym("mw"), -8},
					alSym("ns0"),
					[]any{alSym("tc-load"), alSym("nursery-start")},
					alSym("ne0"),
					[]any{alSym("tc-load"), alSym("nursery-end")},
					alSym("os0"),
					[]any{alSym("tc-load"), alSym("old-start")},
					alSym("oe0"),
					[]any{alSym("tc-load"), alSym("old-end")},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("in_sblim"), 0},
						[]any{alSym("!="), alSym("in_sblim"), alSym("out_sblim")},
					},
					[]any{alSym("tc-store"), alSym("sb-stack-limit"), 0},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						[]any{alSym("-"), alSym("in_sblim"), 131072},
						16777216,
					},
				},
				[]any{
					alSym("$x15"),
					[]any{
						alSym("or"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("ns0"), 0},
							[]any{alSym("u>="), alSym("mobj"), alSym("ns0")},
							[]any{alSym("u<"), alSym("mobj"), alSym("ne0")},
						},
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("os0"), 0},
							[]any{alSym("u>="), alSym("mobj"), alSym("os0")},
							[]any{alSym("u<"), alSym("mobj"), alSym("oe0")},
						},
					},
					alSym("cur_msg"),
					[]any{alSym("data"), "rt_d_msg_user"},
				},
				[]any{
					alSym("$x13"),
					alSym("is_n"),
					[]any{
						alSym("$x9"),
						[]any{
							alSym("j0"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_job"}},
								0,
							},
						},
						[]any{
							alSym("$x12"),
							alSym("j0"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("$x2"),
										alSym("jn"),
										[]any{alSym("$x6"), alSym("j0"), 8},
										alSym("nw"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
											0,
										},
									},
									[]any{
										alSym("done_p"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_done"}},
									},
								},
								[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j0")}, 16, alSym("jn")},
								[]any{
									alSym("while"),
									[]any{alSym("=="), 1, 1},
									[]any{
										alSym("$x9"),
										[]any{alSym("d"), []any{alSym("load-acq"), alSym("i64"), alSym("done_p"), 0}},
										[]any{alSym("if"), []any{alSym("u>="), alSym("d"), alSym("nw")}, []any{alSym("break")}},
										[]any{
											alSym("sys-void"),
											alSym("futex"),
											[]any{alSym("sym-addr"), "rt_pool_l0_done"},
											128,
											alSym("d"),
											0,
											0,
											0,
										},
									},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_job"}},
									0,
									0,
								},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("out_a"),
										[]any{alSym("$x6"), alSym("j0"), 40},
										alSym("mbytes"),
										[]any{alSym("$x6"), alSym("j0"), 48},
										alSym("k"),
										0,
									},
									[]any{
										alSym("$x12"),
										alSym("out_a"),
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("jn")},
											[]any{
												alSym("$x9"),
												[]any{
													alSym("e"),
													[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out_a")}, alSym("k"), 8, 0},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 1},
														[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 3},
													},
													[]any{alSym("call-void"), "rt_w2p_msg_free", []any{alSym("and"), alSym("e"), -8}},
												},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
									},
									[]any{
										alSym("$x12"),
										alSym("mbytes"),
										[]any{alSym("sys-void"), alSym("munmap"), alSym("j0"), alSym("mbytes")},
									},
								},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("j1"),
							[]any{
								alSym("xchg"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
								0,
								0,
							},
						},
						[]any{
							alSym("$x12"),
							alSym("j1"),
							[]any{
								alSym("xchg"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("j1")},
								16,
								[]any{alSym("$x6"), alSym("j1"), 8},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("h"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_helpers"}},
										0,
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("h"), 0}, []any{alSym("break")}},
								[]any{
									alSym("sys-void"),
									alSym("futex"),
									[]any{alSym("sym-addr"), "rt_pool_l1_helpers"},
									128,
									alSym("h"),
									0,
									0,
									0,
								},
							},
						},
						[]any{
							alSym("$x12"),
							alSym("j1"),
							[]any{
								alSym("$x9"),
								[]any{
									alSym("jn1"),
									[]any{alSym("$x6"), alSym("j1"), 8},
									alSym("out_a"),
									[]any{alSym("$x6"), alSym("j1"), 40},
									alSym("k"),
									0,
								},
								[]any{
									alSym("$x12"),
									alSym("out_a"),
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("k"), alSym("jn1")},
										[]any{
											alSym("$x9"),
											[]any{
												alSym("e"),
												[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out_a")}, alSym("k"), 8, 0},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 1},
													[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 3},
												},
												[]any{alSym("call-void"), "rt_w2p_msg_free", []any{alSym("and"), alSym("e"), -8}},
											},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
									},
								},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_pool_exit_steal", alSym("sb_ptr")},
			},
		},
		[]any{alSym("call-void"), "rt_sb_unlock_locks", alSym("cur_msg")},
		[]any{
			alSym("while"),
			[]any{alSym("=="), 1, 1},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("node"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("node"), 0}, []any{alSym("break")}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
					0,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554424}},
						0,
					},
				},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("node"), 33554432},
			},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
			0,
			0,
		},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("sblim"), alSym("i64"), []any{alSym("tc-load"), alSym("sb-stack-limit")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("sblim"), 0},
				[]any{
					alSym("progn"),
					[]any{alSym("tc-store"), alSym("sb-stack-limit"), 0},
					[]any{alSym("sys-void"), alSym("munmap"), []any{alSym("-"), alSym("sblim"), 131072}, 16777216},
				},
			},
		},
		[]any{alSym("call-void"), "rt_w2p_actor_reclaim_heap", alSym("tc")},
		[]any{alSym("call-void"), "rt_sb_longjmp", []any{nil}},
		[]any{alSym("ret")},
	}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 4).
// local
func xaAirRtW2pPoolG4() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_apply_list_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("tc0"),
						[]any{alSym("tc-load"), alSym("base")},
						alSym("act"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 264}},
							0,
						},
					},
					[]any{alSym("sv"), alSym("ptr"), []any{alSym("alloca"), 48}},
				},
				[]any{
					alSym("$x3"),
					alSym("sv"),
					0,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc0"), 344}, 0},
					8,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc0"), 352}, 0},
					16,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc0"), 360}, 0},
					24,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc0"), 376}, 0},
					32,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc0"), 384}, 0},
					40,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc0"), 392}, 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("act")},
					96,
					[]any{alSym("ptr->i64"), alSym("sv")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 63392}},
					0,
					[]any{alSym("sym-addr"), "rt_w2p_actor_catch"},
				},
				[]any{alSym("tc-store"), alSym("sandbox"), 0},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("fn"),
							alSym("val"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("act")}, 80},
						},
						[]any{
							alSym("amsg"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 88},
						},
					},
					[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("act")}, 80, []any{nil}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("args"), alSym("val"), []any{nil}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("amsg"), 0},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("dec"), alSym("val")}, []any{alSym("ok"), alSym("i64")}},
								[]any{alSym("call"), "rt_wire_decode", alSym("amsg")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 88, 0},
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("ok"), 0},
									[]any{alSym("set!"), alSym("args"), alSym("dec")},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("_ign"),
									alSym("val"),
									[]any{alSym("call-rt"), "rt_apply_list", alSym("fn"), alSym("args")},
								},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("tc1"),
									[]any{alSym("tc-load"), alSym("base")},
									alSym("act1"),
									[]any{alSym("$x6"), []any{alSym("+"), alSym("tc1"), 264}, 0},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 63392}},
									0,
									0,
								},
								[]any{
									alSym("$x12"),
									alSym("act1"),
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act1")}, 96, 0},
								},
								[]any{alSym("call-void"), "rt_w2p_actor_reclaim_heap", alSym("tc1")},
							},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pmap_chunk_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
					},
					[]any{alSym("fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 40}},
					[]any{alSym("v"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 48}},
					[]any{
						alSym("$x2"),
						alSym("lo"),
						[]any{
							alSym("sar"),
							[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("sp"), 56}},
							3,
						},
						alSym("hi"),
						[]any{
							alSym("sar"),
							[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("sp"), 64}},
							3,
						},
						alSym("cnt"),
						[]any{alSym("-"), alSym("hi"), alSym("lo")},
					},
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("cnt")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("cnt")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{
									alSym("loadx"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
									[]any{alSym("+"), alSym("lo"), alSym("i")},
									8,
									16,
								},
							},
							[]any{alSym("res"), alSym("val"), []any{alSym("call-clo"), alSym("fn"), alSym("el")}},
							[]any{
								alSym("$x2"),
								alSym("oobj"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
								alSym("ns"),
								[]any{alSym("tc-load"), alSym("nursery-start")},
								alSym("ne"),
								[]any{alSym("tc-load"), alSym("nursery-end")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>="), alSym("oobj"), alSym("ns")},
								[]any{alSym("u<"), alSym("oobj"), alSym("ne")},
							},
							[]any{
								alSym("storex"),
								alSym("val"),
								[]any{alSym("i64->ptr"), alSym("oobj")},
								alSym("i"),
								8,
								16,
								alSym("res"),
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), alSym("oobj"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("i"), 3}}},
								[]any{alSym("val->i64"), alSym("res")},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_coll_elem",
			[]any{[]any{alSym("coll"), alSym("val")}, []any{alSym("idx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("w"),
						[]any{alSym("val->i64"), alSym("coll")},
						alSym("sub"),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
					},
					[]any{alSym("iv"), alSym("val"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx"), 3}}},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("=="), alSym("sub"), 104},
					[]any{
						alSym("loadx"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
						alSym("idx"),
						8,
						16,
					},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("=="), alSym("sub"), 136},
					[]any{alSym("call"), "rt_b_i64_vec_ref", alSym("coll"), alSym("iv")},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("=="), alSym("sub"), 56},
					[]any{alSym("call"), "rt_b_f64_vec_ref", alSym("coll"), alSym("iv")},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("=="), alSym("sub"), 88},
					[]any{alSym("call"), "rt_b_f32_vec_ref", alSym("coll"), alSym("iv")},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("=="), alSym("sub"), 184},
					[]any{alSym("call"), "rt_b_i32_vec_ref", alSym("coll"), alSym("iv")},
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_b_u8_vec_ref", alSym("coll"), alSym("iv")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pfold_chunk_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
					},
					[]any{alSym("map_fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 40}},
					[]any{alSym("comb"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 48}},
					[]any{alSym("acc"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 56}},
					[]any{alSym("xs"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 64}},
					[]any{
						alSym("$x2"),
						alSym("lo"),
						[]any{
							alSym("sar"),
							[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("sp"), 72}},
							3,
						},
						alSym("hi"),
						[]any{
							alSym("sar"),
							[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("sp"), 80}},
							3,
						},
						alSym("sub"),
						[]any{alSym("$x42"), []any{alSym("val->i64"), alSym("xs")}},
						alSym("i"),
						alSym("lo"),
					},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("sub"), 104},
						[]any{
							alSym("=="),
							[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("comb")}, 4}, 8},
							[]any{alSym("sym-addr"), "rt_b_add"},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("hi")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
								[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
								[]any{
									alSym("$x2"),
									alSym("aw"),
									[]any{alSym("val->i64"), alSym("acc")},
									alSym("mw"),
									[]any{alSym("val->i64"), alSym("mv")},
								},
							},
							[]any{
								alSym("$x13"),
								[]any{alSym("and"), []any{alSym("or"), alSym("aw"), alSym("mw")}, 7},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("sw"), alSym("i64")}, []any{alSym("ov"), alSym("b1")}},
									[]any{alSym("add-ovf"), alSym("aw"), alSym("mw")},
									[]any{
										alSym("if"),
										alSym("ov"),
										[]any{
											alSym("$x10"),
											alSym("acc"),
											[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
											alSym("acc"),
											[]any{alSym("i64->val"), alSym("sw")},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 104},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("hi")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
								[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 136},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("hi")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("raw"),
										alSym("i64"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}},
											alSym("i"),
											8,
											16,
										},
									},
									[]any{
										alSym("el"),
										alSym("val"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("raw"), 3}, 3}, alSym("raw")},
											[]any{alSym("fix-word"), []any{alSym("shl"), alSym("raw"), 3}},
											[]any{alSym("call"), "rt_i64_to_val", alSym("raw")},
										},
									},
									[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 248},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("hi")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("el"),
											alSym("val"),
											[]any{
												alSym("fix-word"),
												[]any{
													alSym("shl"),
													[]any{
														alSym("$x5"),
														[]any{
															alSym("i64->ptr"),
															[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}, 16},
														},
														alSym("i"),
													},
													3,
												},
											},
										},
										[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 184},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("hi")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{
													alSym("fix-word"),
													[]any{
														alSym("shl"),
														[]any{
															alSym("sext"),
															alSym("i64"),
															[]any{
																alSym("loadx"),
																alSym("i32"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}},
																alSym("i"),
																4,
																16,
															},
														},
														3,
													},
												},
											},
											[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
										},
										[]any{
											alSym("set!"),
											alSym("acc"),
											[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("hi")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{alSym("call"), "rt_w2p_coll_elem", alSym("xs"), alSym("i")},
											},
											[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
										},
										[]any{
											alSym("set!"),
											alSym("acc"),
											[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_alloc_vec_nil",
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym(">"), alSym("n"), 33554432}},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{alSym("storex"), alSym("val"), alSym("pp"), alSym("i"), 8, 16, []any{nil}},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 5).
// local
func xaAirRtW2pPoolG5() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_count_allowed_cpus",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("fd"),
					[]any{
						alSym("sys"),
						alSym("openat"),
						-100,
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_thread_status"}},
						0,
						0,
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 4096}},
						[]any{
							alSym("$x2"),
							alSym("nr"),
							[]any{alSym("sys"), alSym("read"), alSym("fd"), []any{alSym("ptr->i64"), alSym("buf")}, 4096},
							alSym("i"),
							0,
						},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 13}, alSym("nr")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("ptr+"), alSym("buf"), alSym("i")}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("p"), 0}, 7812726516167831619},
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 8}},
										1684371311,
									},
									[]any{alSym("=="), []any{alSym("$x5"), alSym("p"), 12}, 58},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("cnt"), alSym("i64"), 0}},
									[]any{alSym("$x23"), alSym("i"), 13},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("nr")},
										[]any{
											alSym("$x8"),
											[]any{
												alSym("c"),
												[]any{alSym("$x5"), alSym("buf"), alSym("i")},
												alSym("lc"),
												[]any{alSym("or"), alSym("c"), 32},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("c"), 10}, []any{alSym("ret"), alSym("cnt")}},
											[]any{
												alSym("if"),
												[]any{alSym("and"), []any{alSym(">="), alSym("c"), 48}, []any{alSym("<="), alSym("c"), 57}},
												[]any{alSym("$x23"), alSym("cnt"), []any{alSym("popcnt"), []any{alSym("-"), alSym("c"), 48}}},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym(">="), alSym("lc"), 97}, []any{alSym("<="), alSym("lc"), 102}},
													[]any{alSym("$x23"), alSym("cnt"), []any{alSym("popcnt"), []any{alSym("-"), alSym("lc"), 87}}},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), alSym("c"), 44},
															[]any{alSym("!="), alSym("c"), 9},
															[]any{alSym("!="), alSym("c"), 32},
														},
														[]any{alSym("ret"), 0},
													},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
									},
									[]any{alSym("ret"), 0},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("i"), alSym("nr")},
								[]any{alSym("!="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 10},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_count_online_cpus",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("fd"),
					[]any{
						alSym("sys"),
						alSym("openat"),
						-100,
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_cpu_online"}},
						0,
						0,
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), 4}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 128}},
						[]any{
							alSym("nr"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("read"), alSym("fd"), []any{alSym("ptr->i64"), alSym("buf")}, 127},
						},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{alSym("if"), []any{alSym("<="), alSym("nr"), 0}, []any{alSym("ret"), 4}},
					[]any{
						alSym("$x9"),
						[]any{alSym("cnt"), 0, alSym("i"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("nr")},
							[]any{
								alSym("$x9"),
								[]any{alSym("c"), []any{alSym("$x5"), alSym("buf"), alSym("i")}},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("c"), 48}, []any{alSym("<="), alSym("c"), 57}},
									[]any{
										alSym("$x9"),
										[]any{alSym("a"), 0},
										[]any{
											alSym("while"),
											[]any{
												alSym("and"),
												[]any{alSym("<"), alSym("i"), alSym("nr")},
												[]any{alSym(">="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 48},
												[]any{alSym("<="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 57},
											},
											[]any{
												alSym("set!"),
												alSym("a"),
												[]any{
													alSym("$x22"),
													alSym("a"),
													10,
													[]any{alSym("-"), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 48},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("<"), alSym("i"), alSym("nr")},
												[]any{alSym("=="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 45},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("b"), alSym("i64"), 0}},
												[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
												[]any{
													alSym("while"),
													[]any{
														alSym("and"),
														[]any{alSym("<"), alSym("i"), alSym("nr")},
														[]any{alSym(">="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 48},
														[]any{alSym("<="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 57},
													},
													[]any{
														alSym("set!"),
														alSym("b"),
														[]any{
															alSym("$x22"),
															alSym("b"),
															10,
															[]any{alSym("-"), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 48},
														},
													},
													[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
												},
												[]any{
													alSym("$x15"),
													[]any{alSym(">="), alSym("b"), alSym("a")},
													alSym("cnt"),
													[]any{alSym("+"), alSym("cnt"), []any{alSym("+"), []any{alSym("-"), alSym("b"), alSym("a")}, 1}},
												},
											},
											[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("if"), []any{alSym(">"), alSym("cnt"), 0}, alSym("cnt"), 4}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_env_max_workers",
			nil,
			alSym("i64"),
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("vp"), alSym("i64")}, []any{alSym("vl"), alSym("i64")}},
				[]any{
					alSym("call"),
					"rt_w2p_env_get",
					[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_env_max_workers"}},
					23,
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("vp"), 0}, []any{alSym("=="), alSym("vl"), 0}},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("acc"), 0, alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("vl")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("ch"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("vp")}, alSym("i")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("ch"), 48}, []any{alSym(">"), alSym("ch"), 57}},
								[]any{alSym("ret"), 1},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("d"), []any{alSym("-"), alSym("ch"), 48}},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("acc"), 922337203685477580},
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("acc"), 922337203685477580},
											[]any{alSym(">"), alSym("d"), 7},
										},
									},
									[]any{alSym("ret"), 1},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("+"), []any{alSym("*"), alSym("acc"), 10}, alSym("d")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("acc"), 0}, []any{alSym("ret"), 1}},
					[]any{
						alSym("ret"),
						[]any{alSym("if"), []any{alSym(">"), alSym("acc"), 1024}, 1024, alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_worker_count",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ncpu0"),
					[]any{alSym("call"), "rt_w2p_count_allowed_cpus"},
					alSym("ncpu"),
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("ncpu0"), 0},
						[]any{alSym("call"), "rt_w2p_count_online_cpus"},
						alSym("ncpu0"),
					},
					alSym("base"),
					[]any{alSym("call"), "rt_w2p_pool_cap_of", alSym("ncpu")},
					alSym("env_tot"),
					[]any{alSym("call"), "rt_w2p_env_max_workers"},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("env_tot"), 1},
					[]any{
						alSym("$x9"),
						[]any{alSym("ecap"), []any{alSym("-"), alSym("env_tot"), 1}},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("ecap"), alSym("base")},
								alSym("ecap"),
								alSym("base"),
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("base")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_nursery_sz",
			nil,
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("semi"),
					[]any{alSym("call"), "rt_w2p_semi_sz"},
					alSym("wsz"),
					[]any{alSym("if"), []any{alSym("u>"), alSym("semi"), 16777216}, 16777216, alSym("semi")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("semi"), 16777216},
					[]any{alSym("ret"), alSym("wsz"), 34},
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
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_opt_sbworker"}},
								0,
							},
							0,
						},
						[]any{alSym("!="), []any{alSym("call"), "rt_w1s_rlim_ge2", -1}, 0},
					},
					[]any{alSym("ret"), alSym("wsz"), 16418},
				},
				[]any{alSym("ret"), alSym("wsz"), 34},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_alloc_scratch",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("sc"), []any{alSym("call"), "rt_perm_alloc", 2688}},
				[]any{alSym("if"), []any{alSym("=="), alSym("sc"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("ssz0"), alSym("i64")}, []any{alSym("mfl0"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_pool_nursery_sz"},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ssz"),
							alSym("ssz0"),
							alSym("mfl"),
							alSym("mfl0"),
							alSym("ns"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("ssz"), 3, alSym("mfl"), -1, 0},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
								[]any{alSym("!="), alSym("mfl"), 34},
							},
							[]any{
								alSym("$x10"),
								alSym("ssz"),
								16777216,
								alSym("mfl"),
								34,
								alSym("ns"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("ssz"), 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("mfl"), 16418},
							[]any{alSym("call-void"), "rt_w1s_thp_hint", alSym("ns"), alSym("ssz"), 0},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("os"), 0, alSym("oe"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("mfl"), 16418},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("osz"),
										[]any{alSym("shl"), alSym("ssz"), 1},
										alSym("om"),
										[]any{alSym("sys"), alSym("mmap"), 0, alSym("osz"), 3, 16418, -1, 0},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("and"), []any{alSym(">"), alSym("om"), 0}, []any{alSym("u<="), alSym("om"), -4096}},
										[]any{
											alSym("$x10"),
											alSym("os"),
											alSym("om"),
											alSym("oe"),
											[]any{alSym("+"), alSym("om"), alSym("osz")},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sc")}}},
								[]any{
									alSym("$x3"),
									alSym("sp"),
									0,
									alSym("ns"),
									8,
									[]any{alSym("+"), alSym("ns"), alSym("ssz")},
									16,
									alSym("ssz"),
									24,
									alSym("os"),
									32,
									alSym("oe"),
									40,
									alSym("os"),
									48,
									0,
									56,
									0,
									64,
									alSym("ssz"),
									72,
									[]any{alSym("+"), alSym("sc"), 80},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2128}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2136}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2144}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2152}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2672}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2680}},
									0,
									0,
								},
								[]any{alSym("ret"), alSym("sc")},
							},
						},
					},
				},
			},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 6).
// local
func xaAirRtW2pPoolG6() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_pool_reset_scratch",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("sc"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("load"), alSym("i64"), alSym("sc"), 0},
					[]any{alSym("call-void"), "rt_w2p_sbin_release_all", 0},
					[]any{
						alSym("progn"),
						[]any{alSym("$x3"), alSym("sc"), 56, 0, 64, 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69992}},
							0,
							0,
						},
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("load"), alSym("i64"), alSym("sc"), 72},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
						[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
					},
				},
				[]any{alSym("$x3"), alSym("sc"), 104, 0, 112, 0, 120, 0, 128, 0, 136, 0, 144, 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73768}},
					0,
					0,
				},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ns"),
					[]any{alSym("tc-load"), alSym("nursery-start")},
					alSym("ne"),
					[]any{alSym("tc-load"), alSym("nursery-end")},
					alSym("os"),
					[]any{alSym("tc-load"), alSym("old-start")},
				},
				[]any{alSym("hp-set"), alSym("ns")},
				[]any{alSym("hl-set"), alSym("ne")},
				[]any{alSym("tc-store"), alSym("old-bump"), alSym("os")},
				[]any{alSym("tc-store"), alSym("gc-bytes-live"), 0},
				[]any{alSym("tc-store"), alSym("remset-count"), 0},
				[]any{alSym("tc-store"), alSym("arena-depth"), 0},
				[]any{alSym("tc-store"), alSym("arena-base"), 0},
				[]any{alSym("tc-store"), alSym("mv-count"), 0},
				[]any{alSym("tc-store"), alSym("mv-marker"), 0},
				[]any{alSym("tc-store"), alSym("catch-top"), 0},
				[]any{alSym("tc-store"), alSym("mv-roots"), 0, []any{nil}},
				[]any{alSym("tc-store"), alSym("mv-roots"), 1, []any{nil}},
				[]any{alSym("tc-store"), alSym("mv-roots"), 2, []any{nil}},
				[]any{alSym("tc-store"), alSym("mv-roots"), 3, []any{nil}},
				[]any{alSym("tc-store"), alSym("root-stash"), []any{nil}},
			},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (sub-part 7.1).
// local
func xaAirRtW2pPoolG7S1() any {
	return []any{
		alSym("let"),
		[]any{[]any{alSym("sb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("save_buf")}}},
		[]any{
			alSym("$x3"),
			alSym("sb"),
			0,
			[]any{alSym("hp-get")},
			8,
			[]any{alSym("hl-get")},
			16,
			[]any{alSym("tc-load"), alSym("nursery-start")},
			24,
			[]any{alSym("tc-load"), alSym("nursery-end")},
			32,
			[]any{alSym("tc-load"), alSym("nursery-size")},
			40,
			[]any{alSym("tc-load"), alSym("old-start")},
			48,
			[]any{alSym("tc-load"), alSym("old-end")},
			56,
			[]any{alSym("tc-load"), alSym("old-bump")},
			64,
			[]any{alSym("tc-load"), alSym("old-alt-start")},
			72,
			[]any{alSym("tc-load"), alSym("old-alt-end")},
			80,
			[]any{alSym("tc-load"), alSym("semi-size")},
			88,
			[]any{alSym("tc-load"), alSym("remset-buf")},
			96,
			[]any{alSym("tc-load"), alSym("remset-count")},
			104,
			[]any{alSym("tc-load"), alSym("remset-cap")},
			112,
			[]any{alSym("tc-load"), alSym("arena-base")},
			120,
			[]any{alSym("tc-load"), alSym("arena-depth")},
			128,
			[]any{alSym("tc-load"), alSym("non-main")},
		},
		[]any{
			alSym("store"),
			alSym("val"),
			alSym("sb"),
			136,
			[]any{alSym("tc-load"), alSym("mv-roots"), 0},
		},
		[]any{
			alSym("store"),
			alSym("val"),
			alSym("sb"),
			144,
			[]any{alSym("tc-load"), alSym("mv-roots"), 1},
		},
		[]any{
			alSym("store"),
			alSym("val"),
			alSym("sb"),
			152,
			[]any{alSym("tc-load"), alSym("mv-roots"), 2},
		},
		[]any{
			alSym("store"),
			alSym("val"),
			alSym("sb"),
			160,
			[]any{alSym("tc-load"), alSym("mv-roots"), 3},
		},
		[]any{
			alSym("store"),
			alSym("val"),
			alSym("sb"),
			168,
			[]any{alSym("tc-load"), alSym("root-stash")},
		},
		[]any{
			alSym("$x3"),
			alSym("sb"),
			176,
			[]any{alSym("tc-load"), alSym("catch-top")},
			184,
			[]any{alSym("tc-load"), alSym("mv-count")},
			192,
			[]any{alSym("tc-load"), alSym("mv-marker")},
			200,
			alSym("sc"),
			208,
			[]any{alSym("tc-load"), alSym("sandbox")},
			216,
			[]any{alSym("tc-load"), alSym("sb-stack-limit")},
			224,
			[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69632}, 0},
			232,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 432}},
				0,
			},
			240,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
				0,
			},
			248,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
				0,
			},
			2304,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
				0,
			},
			2312,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
				0,
			},
			2320,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
				0,
			},
			2328,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69752}},
				0,
			},
			2336,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69760}},
				0,
			},
			2344,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69768}},
				0,
			},
			2352,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69776}},
				0,
			},
			2360,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69784}},
				0,
			},
			2368,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69792}},
				0,
			},
			2376,
			alSym("is_nest"),
			2384,
			[]any{alSym("tc-load"), alSym("arena-epoch")},
			2904,
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73768}},
				0,
			},
		},
		[]any{
			alSym("progn"),
			[]any{
				alSym("$x3"),
				alSym("sb"),
				2936,
				[]any{alSym("tc-load"), alSym("gc-bytes-live")},
				2944,
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69992}, 0},
			},
		},
		[]any{
			alSym("impl"),
			[]any{
				alSym("apple"),
				[]any{
					alSym("$x3"),
					alSym("sb"),
					2912,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73776}},
						0,
					},
					2920,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73784}},
						0,
					},
					2928,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73792}},
						0,
					},
				},
			},
		},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("ad"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}}},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("ad"), 0},
				[]any{
					alSym("$x9"),
					[]any{alSym("cad"), []any{alSym("if"), []any{alSym(">"), alSym("ad"), 64}, 64, alSym("ad")}},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("save_buf"), 256}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
						[]any{alSym("shl"), alSym("cad"), 5},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("cad"), 1},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("save_buf"), 2392}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 72192}},
							[]any{alSym("shl"), alSym("cad"), 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("scp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sc")}}},
			[]any{alSym("hp-set"), []any{alSym("load"), alSym("i64"), alSym("scp"), 0}},
			[]any{alSym("hl-set"), []any{alSym("load"), alSym("i64"), alSym("scp"), 8}},
			[]any{
				alSym("tc-store"),
				alSym("nursery-start"),
				[]any{alSym("load"), alSym("i64"), alSym("scp"), 0},
			},
			[]any{
				alSym("tc-store"),
				alSym("nursery-end"),
				[]any{alSym("load"), alSym("i64"), alSym("scp"), 8},
			},
			[]any{
				alSym("tc-store"),
				alSym("nursery-size"),
				[]any{alSym("load"), alSym("i64"), alSym("scp"), 16},
			},
			[]any{
				alSym("tc-store"),
				alSym("old-start"),
				[]any{alSym("load"), alSym("i64"), alSym("scp"), 24},
			},
			[]any{alSym("tc-store"), alSym("old-end"), []any{alSym("load"), alSym("i64"), alSym("scp"), 32}},
			[]any{
				alSym("tc-store"),
				alSym("old-bump"),
				[]any{alSym("load"), alSym("i64"), alSym("scp"), 40},
			},
			[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
			[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
			[]any{
				alSym("tc-store"),
				alSym("remset-buf"),
				[]any{alSym("load"), alSym("i64"), alSym("scp"), 48},
			},
			[]any{alSym("tc-store"), alSym("remset-count"), 0},
			[]any{
				alSym("tc-store"),
				alSym("remset-cap"),
				[]any{alSym("load"), alSym("i64"), alSym("scp"), 56},
			},
			[]any{
				alSym("tc-store"),
				alSym("semi-size"),
				[]any{alSym("load"), alSym("i64"), alSym("scp"), 64},
			},
			[]any{alSym("tc-store"), alSym("arena-base"), 0},
			[]any{alSym("tc-store"), alSym("arena-depth"), 0},
			[]any{alSym("tc-store"), alSym("arena-epoch"), 0},
			[]any{alSym("tc-store"), alSym("non-main"), 2},
			[]any{alSym("tc-store"), alSym("sandbox"), 0},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69632}},
				0,
				alSym("save_buf"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 432}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
				0,
				0,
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
			[]any{
				alSym("progn"),
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69992}},
					0,
					0,
				},
				[]any{alSym("tc-store"), alSym("gc-bytes-live"), 0},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69752}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69760}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69768}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69776}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69784}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69792}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73768}},
				0,
				0,
			},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73776}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73784}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73792}},
						0,
						0,
					},
				},
			},
			[]any{alSym("tc-store"), alSym("catch-top"), 0},
			[]any{alSym("tc-store"), alSym("mv-count"), 0},
			[]any{alSym("tc-store"), alSym("mv-marker"), 0},
			[]any{alSym("tc-store"), alSym("mv-roots"), 0, []any{nil}},
			[]any{alSym("tc-store"), alSym("mv-roots"), 1, []any{nil}},
			[]any{alSym("tc-store"), alSym("mv-roots"), 2, []any{nil}},
			[]any{alSym("tc-store"), alSym("mv-roots"), 3, []any{nil}},
			[]any{alSym("tc-store"), alSym("root-stash"), []any{nil}},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 7).
// local
func xaAirRtW2pPoolG7() any {
	return []any{
		append(
			[]any{
				alSym("routine"),
				"rt_w2p_pool_enter_steal",
				[]any{[]any{alSym("$x7"), alSym("save_buf"), alSym("is_nest")}},
				alSym("->"),
				nil,
			},
			[]any{
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("$x9"),
					[]any{alSym("sc"), 0, alSym("tc"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("$x13"),
						alSym("is_nest"),
						[]any{
							alSym("$x9"),
							[]any{
								alSym("sc0"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
									0,
								},
							},
							[]any{alSym("set!"), alSym("sc"), alSym("sc0")},
							[]any{
								alSym("$x11"),
								[]any{alSym("=="), alSym("sc"), 0},
								[]any{alSym("set!"), alSym("sc"), []any{alSym("call"), "rt_w2p_pool_alloc_scratch"}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sc"), 0},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
									0,
									alSym("sc"),
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("sc"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69640}},
									0,
								},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("=="), alSym("sc"), 0},
								[]any{alSym("set!"), alSym("sc"), []any{alSym("call"), "rt_w2p_pool_alloc_scratch"}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sc"), 0},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69640}},
									0,
									alSym("sc"),
								},
							},
						},
					},
					xaAirRtW2pPoolG7S1(),
				},
			},
		),
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 8).
// local
func xaAirRtW2pPoolG8() any {
	return []any{[]any{alSym("routine"), "rt_w2p_pool_exit_steal", []any{[]any{alSym("save_buf"), alSym("i64")}}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("sb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("save_buf")}},
			[]any{alSym("sc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sb"), 200}},
			[]any{alSym("scp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sc")}},
			[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
		},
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
			[]any{alSym("call-void"), "rt_w2p_sbin_release_all", 1},
			[]any{
				alSym("progn"),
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
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69992}},
					0,
					0,
				},
			},
		},
		[]any{
			alSym("$x11"),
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
			[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
			[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
			[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("tc")},
		},
		[]any{
			alSym("$x3"),
			alSym("scp"),
			0,
			[]any{alSym("tc-load"), alSym("nursery-start")},
			8,
			[]any{alSym("tc-load"), alSym("nursery-end")},
			16,
			[]any{alSym("tc-load"), alSym("nursery-size")},
			24,
			[]any{alSym("tc-load"), alSym("old-start")},
			32,
			[]any{alSym("tc-load"), alSym("old-end")},
			40,
			[]any{alSym("tc-load"), alSym("old-start")},
			48,
			[]any{alSym("tc-load"), alSym("remset-buf")},
			56,
			[]any{alSym("tc-load"), alSym("remset-cap")},
			64,
			[]any{alSym("tc-load"), alSym("semi-size")},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("sa"),
				[]any{alSym("tc-load"), alSym("old-alt-start")},
				alSym("se"),
				[]any{alSym("tc-load"), alSym("old-alt-end")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("sa"), 0},
					[]any{alSym("u>"), alSym("se"), alSym("sa")},
					[]any{alSym("!="), alSym("sa"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("!="), alSym("sa"), []any{alSym("tc-load"), alSym("old-start")}},
				},
				[]any{
					alSym("sys-void"),
					alSym("munmap"),
					alSym("sa"),
					[]any{alSym("-"), alSym("se"), alSym("sa")},
				},
			},
		},
		[]any{alSym("hp-set"), []any{alSym("load"), alSym("i64"), alSym("sb"), 0}},
		[]any{alSym("hl-set"), []any{alSym("load"), alSym("i64"), alSym("sb"), 8}},
		[]any{
			alSym("tc-store"),
			alSym("nursery-start"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 16},
		},
		[]any{
			alSym("tc-store"),
			alSym("nursery-end"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 24},
		},
		[]any{
			alSym("tc-store"),
			alSym("nursery-size"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 32},
		},
		[]any{
			alSym("tc-store"),
			alSym("old-start"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 40},
		},
		[]any{alSym("tc-store"), alSym("old-end"), []any{alSym("load"), alSym("i64"), alSym("sb"), 48}},
		[]any{alSym("tc-store"), alSym("old-bump"), []any{alSym("load"), alSym("i64"), alSym("sb"), 56}},
		[]any{
			alSym("tc-store"),
			alSym("old-alt-start"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 64},
		},
		[]any{
			alSym("tc-store"),
			alSym("old-alt-end"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 72},
		},
		[]any{
			alSym("tc-store"),
			alSym("semi-size"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 80},
		},
		[]any{
			alSym("tc-store"),
			alSym("remset-buf"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 88},
		},
		[]any{
			alSym("tc-store"),
			alSym("remset-count"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 96},
		},
		[]any{
			alSym("tc-store"),
			alSym("remset-cap"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 104},
		},
		[]any{
			alSym("tc-store"),
			alSym("arena-base"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 112},
		},
		[]any{
			alSym("tc-store"),
			alSym("arena-epoch"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2384},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("ad"), []any{alSym("load"), alSym("i64"), alSym("sb"), 120}},
			[]any{alSym("tc-store"), alSym("arena-depth"), alSym("ad")},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("ad"), 0},
				[]any{
					alSym("$x9"),
					[]any{alSym("cad"), []any{alSym("if"), []any{alSym(">"), alSym("ad"), 64}, 64, alSym("ad")}},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("save_buf"), 256}},
						[]any{alSym("shl"), alSym("cad"), 5},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("cad"), 1},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 72192}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("save_buf"), 2392}},
							[]any{alSym("shl"), alSym("cad"), 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("tc-store"),
			alSym("non-main"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 128},
		},
		[]any{
			alSym("tc-store"),
			alSym("mv-roots"),
			0,
			[]any{alSym("load"), alSym("val"), alSym("sb"), 136},
		},
		[]any{
			alSym("tc-store"),
			alSym("mv-roots"),
			1,
			[]any{alSym("load"), alSym("val"), alSym("sb"), 144},
		},
		[]any{
			alSym("tc-store"),
			alSym("mv-roots"),
			2,
			[]any{alSym("load"), alSym("val"), alSym("sb"), 152},
		},
		[]any{
			alSym("tc-store"),
			alSym("mv-roots"),
			3,
			[]any{alSym("load"), alSym("val"), alSym("sb"), 160},
		},
		[]any{
			alSym("tc-store"),
			alSym("root-stash"),
			[]any{alSym("load"), alSym("val"), alSym("sb"), 168},
		},
		[]any{
			alSym("tc-store"),
			alSym("catch-top"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 176},
		},
		[]any{
			alSym("tc-store"),
			alSym("mv-count"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 184},
		},
		[]any{
			alSym("tc-store"),
			alSym("mv-marker"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 192},
		},
		[]any{alSym("tc-store"), alSym("sandbox"), []any{alSym("load"), alSym("i64"), alSym("sb"), 208}},
		[]any{
			alSym("tc-store"),
			alSym("sb-stack-limit"),
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 216},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69632}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 224},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 432}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 232},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 240},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 248},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2304},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2312},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2320},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69752}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2328},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69760}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2336},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69768}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2344},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69776}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2352},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69784}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2360},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69792}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2368},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73768}},
			0,
			[]any{alSym("load"), alSym("i64"), alSym("sb"), 2904},
		},
		[]any{
			alSym("progn"),
			[]any{
				alSym("tc-store"),
				alSym("gc-bytes-live"),
				[]any{alSym("load"), alSym("i64"), alSym("sb"), 2936},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69992}},
				0,
				[]any{alSym("load"), alSym("i64"), alSym("sb"), 2944},
			},
		},
		[]any{
			alSym("impl"),
			[]any{
				alSym("apple"),
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73776}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2912},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73784}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2920},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73792}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2928},
				},
			},
		},
	}}, []any{
		alSym("routine"),
		"rt_w2p_pool_enc_out",
		[]any{[]any{alSym("v"), alSym("val")}},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{alSym("=="), alSym("w"), 7},
				},
				[]any{alSym("ret"), alSym("w")},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("m"), alSym("i64")}, []any{alSym("st"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_xfer_pack", alSym("v")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("m"), 0},
					[]any{alSym("call-void"), "rt_w2p_xfer_raise", alSym("st")},
				},
				[]any{alSym("ret"), []any{alSym("or"), alSym("m"), 1}},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_pool_dec_out",
		[]any{[]any{alSym("$x7"), alSym("enc"), alSym("keep")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("$x14"),
			[]any{
				alSym("or"),
				[]any{alSym("=="), []any{alSym("and"), alSym("enc"), 7}, 0},
				[]any{alSym("=="), alSym("enc"), 7},
			},
			[]any{alSym("i64->val"), alSym("enc")},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("msg"), alSym("i64"), []any{alSym("and"), alSym("enc"), -8}},
				[]any{alSym("v"), alSym("val"), []any{alSym("call"), "rt_w2p_xfer_unpack", alSym("msg")}},
			},
			[]any{alSym("$x13"), alSym("keep"), []any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")}},
			[]any{alSym("ret"), alSym("v")},
		},
	}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 9).
// local
func xaAirRtW2pPoolG9() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_pool_check_traps",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("out_arr"),
					alSym("n"),
					alSym("free_job"),
					alSym("job"),
					alSym("lock_addr"),
				},
			},
			alSym("->"),
			nil,
			[]any{
				alSym("$x9"),
				[]any{alSym("i"), 0, alSym("found"), -1},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("e"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), alSym("out_arr"), []any{alSym("shl"), alSym("i"), 3}},
								},
								0,
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 3},
							[]any{alSym("set!"), alSym("found"), alSym("i")},
							[]any{alSym("break")},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("found"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("err_enc"),
						[]any{
							alSym("loadx"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("out_arr")},
							alSym("found"),
							8,
							0,
						},
						alSym("j"),
						0,
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("j"), alSym("found")},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("e"),
									[]any{
										alSym("loadx"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("out_arr")},
										alSym("j"),
										8,
										0,
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 1},
										[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 3},
									},
									[]any{alSym("call-void"), "rt_w2p_msg_free", []any{alSym("and"), alSym("e"), -8}},
								},
							},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
					[]any{
						alSym("$x12"),
						alSym("free_job"),
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("job"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48},
						},
					},
					[]any{
						alSym("$x12"),
						alSym("lock_addr"),
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 12},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lock_addr")},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("one"),
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
							alSym("tcr"),
							[]any{alSym("tc-load"), alSym("base")},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("one")}, 0, alSym("err_enc")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69656}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69664}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69672}},
							0,
							alSym("one"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69680}},
							0,
							1,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69688}},
							0,
							0,
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("err_msg"),
								alSym("val"),
								[]any{alSym("call"), "rt_w2p_pool_dec_out", alSym("err_enc"), 0},
							},
							[]any{alSym("_clr"), alSym("i64"), []any{alSym("call"), "rt_w2p_pool_rec_clear"}},
							[]any{
								alSym("emsg"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("err_msg")}, 7}, 2},
									alSym("err_msg"),
									[]any{alSym("call"), "rt_b_format_sexp", alSym("err_msg")},
								},
							},
							[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}},
						},
						[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("emsg")},
						[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pfold_take_err",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("res_arr"),
					alSym("errj"),
					alSym("nchunks"),
					alSym("mbytes"),
					alSym("job"),
				},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("err_enc"),
					[]any{
						alSym("loadx"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("res_arr")},
						alSym("errj"),
						8,
						0,
					},
					alSym("j"),
					[]any{alSym("+"), alSym("errj"), 1},
				},
				[]any{
					alSym("storex"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("res_arr")},
					alSym("errj"),
					8,
					0,
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), alSym("nchunks")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("e"),
							[]any{
								alSym("loadx"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("res_arr")},
								alSym("j"),
								8,
								0,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 1},
								[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 3},
							},
							[]any{alSym("call-void"), "rt_w2p_msg_free", []any{alSym("and"), alSym("e"), -8}},
						},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("res_arr")},
							alSym("j"),
							8,
							0,
							0,
						},
					},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
				},
				[]any{
					alSym("$x12"),
					alSym("mbytes"),
					[]any{alSym("sys-void"), alSym("munmap"), alSym("job"), alSym("mbytes")},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("one"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						alSym("tcr"),
						[]any{alSym("tc-load"), alSym("base")},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("one")}, 0, alSym("err_enc")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69656}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69664}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69672}},
						0,
						alSym("one"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69680}},
						0,
						1,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69688}},
						0,
						0,
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("err_msg"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2p_pool_dec_out", alSym("err_enc"), 0},
						},
						[]any{alSym("_clr"), alSym("i64"), []any{alSym("call"), "rt_w2p_pool_rec_clear"}},
					},
					[]any{alSym("ret"), alSym("err_msg")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_rec_clear",
			nil,
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69656}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69664}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69672}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69680}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69688}},
					0,
					0,
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_prep_job",
			[]any{[]any{alSym("$x7"), alSym("kind"), alSym("n"), alSym("lock_to_unlk")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("j"), 0, alSym("in_a"), 0, alSym("out_a"), 0, alSym("mbytes"), 0},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("n"), 126},
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x10"),
							alSym("j"),
							[]any{alSym("sym-addr"), "rt_pool_l0_inline_job"},
							alSym("in_a"),
							[]any{alSym("+"), alSym("j"), 64},
							alSym("out_a"),
							[]any{alSym("+"), alSym("j"), 1088},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x11"),
							[]any{alSym("u>"), alSym("n"), 1048576},
							[]any{
								alSym("$x12"),
								alSym("lock_to_unlk"),
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lock_to_unlk")},
								},
							},
							[]any{alSym("call-void"), "rt_prim_oob"},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("$x10"),
							alSym("mbytes"),
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("shl"), alSym("n"), 4}, 4159}, -4096},
							alSym("j"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("mbytes"), 3, 34, -1, 0},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("or"), []any{alSym("<="), alSym("j"), 0}, []any{alSym("u>"), alSym("j"), -4096}},
							[]any{
								alSym("$x12"),
								alSym("lock_to_unlk"),
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lock_to_unlk")},
								},
							},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("$x10"),
							alSym("in_a"),
							[]any{alSym("+"), alSym("j"), 64},
							alSym("out_a"),
							[]any{alSym("+"), alSym("in_a"), []any{alSym("shl"), alSym("n"), 3}},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("jp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("j")}}},
					[]any{
						alSym("$x3"),
						alSym("jp"),
						0,
						alSym("kind"),
						8,
						alSym("n"),
						16,
						0,
						24,
						0,
						32,
						alSym("in_a"),
						40,
						alSym("out_a"),
						48,
						alSym("mbytes"),
					},
					[]any{alSym("store"), alSym("val"), alSym("jp"), 56, []any{nil}},
					[]any{
						alSym("memset"),
						[]any{alSym("i64->ptr"), alSym("out_a")},
						[]any{alSym("trunc"), alSym("i8"), 0},
						[]any{alSym("shl"), alSym("n"), 3},
					},
					[]any{alSym("ret"), alSym("j")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_enc_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
					},
					[]any{alSym("payload"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 40}},
					[]any{
						alSym("is_err"),
						alSym("i64"),
						[]any{
							alSym("sar"),
							[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("sp"), 48}},
							3,
						},
					},
					[]any{alSym("enc_box"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 56}},
					[]any{alSym("enc"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("is_err"), 0},
					[]any{
						alSym("set!"),
						alSym("enc"),
						[]any{alSym("call"), "rt_w2p_pool_enc_out", alSym("payload")},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("e"), alSym("i64")}, []any{alSym("eok"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_pool_try_enc", alSym("payload"), 1},
						[]any{alSym("set!"), alSym("enc"), alSym("e")},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("enc_box")}, 5}},
					16,
					alSym("enc"),
				},
				[]any{alSym("ret"), []any{alSym("true")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_is_ok_sym",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 3},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("sn"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 3}},
								8,
							},
						},
						[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("sn")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 2},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 2}}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}, 2},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("select"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("sp"), 16}},
									27503,
								},
								1,
								0,
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_try_enc_opt",
			[]any{
				[]any{alSym("payload"), alSym("val")},
				[]any{alSym("$x7"), alSym("is_err"), alSym("allow_small")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{
				alSym("$x13"),
				alSym("is_err"),
				[]any{
					alSym("$x9"),
					[]any{alSym("pw"), []any{alSym("val->i64"), alSym("payload")}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("and"), alSym("pw"), 7}, 0},
							[]any{alSym("=="), alSym("pw"), 7},
						},
						[]any{alSym("ret"), alSym("pw"), 1},
					},
				},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("msg"), alSym("i64")}, []any{alSym("st"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_xfer_pack_opt", alSym("payload"), alSym("allow_small")},
				[]any{
					alSym("$x12"),
					alSym("msg"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("or"),
							alSym("msg"),
							[]any{alSym("if"), []any{alSym("=="), alSym("is_err"), 0}, 1, 3},
						},
						1,
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("st"), 2}, []any{alSym("ret"), 3, 0}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("why"), alSym("val"), []any{alSym("call"), "rt_w2p_xfer_fail_msg", alSym("st")}}},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("fmsg"), alSym("i64")}, []any{alSym("fst"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_xfer_pack_opt", alSym("why"), alSym("allow_small")},
						[]any{alSym("ret"), []any{alSym("or"), alSym("fmsg"), 3}, 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_try_enc",
			[]any{[]any{alSym("payload"), alSym("val")}, []any{alSym("is_err"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("tailcall"), "rt_w2p_pool_try_enc_opt", alSym("payload"), alSym("is_err"), 0},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 10).
// local
func xaAirRtW2pPoolG10() any {
	return []any{[]any{alSym("routine"), "rt_pool_exec_task", []any{[]any{alSym("$x7"), alSym("job"), alSym("idx")}}, alSym("->"), nil, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("jp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("job")}},
			[]any{
				alSym("$x2"),
				alSym("kind"),
				[]any{alSym("load"), alSym("i64"), alSym("jp"), 0},
				alSym("in_a"),
				[]any{alSym("load"), alSym("i64"), alSym("jp"), 32},
			},
			[]any{alSym("wclo"), alSym("val"), []any{nil}},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("kind"), 5},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("msg"),
					[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("in_a")}, alSym("idx"), 8, 0},
				},
				[]any{
					alSym("$x12"),
					alSym("msg"),
					[]any{
						alSym("$x9"),
						[]any{
							alSym("dst"),
							[]any{
								alSym("loadx"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("jp"), 40}},
								alSym("idx"),
								8,
								0,
							},
							alSym("n"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 32},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("dst")},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg"), 48}},
							alSym("n"),
						},
						[]any{alSym("call"), "rt_w2p_xf_reloc_range", alSym("dst"), alSym("n")},
					},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("$x13"),
			alSym("kind"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("jp"), 56}},
					[]any{
						alSym("el"),
						alSym("val"),
						[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("in_a")}, alSym("idx"), 8, 0},
					},
				},
				[]any{
					alSym("set!"),
					alSym("wclo"),
					[]any{
						alSym("call"),
						"rt_alloc_clo",
						[]any{alSym("sym-addr"), "rt_w2p_apply1_entry"},
						0,
						2,
						[]any{nil},
					},
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
					40,
					alSym("fn"),
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
					48,
					alSym("el"),
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("kind"), 1},
				[]any{
					alSym("set!"),
					alSym("wclo"),
					[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("in_a")}, alSym("idx"), 8, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("kind"), 3},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("bounds"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("in_a")}, alSym("idx"), 8, 0},
								alSym("lo"),
								[]any{alSym("shr"), alSym("bounds"), 32},
								alSym("hi"),
								[]any{alSym("and"), alSym("bounds"), 4294967295},
							},
							[]any{alSym("fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("jp"), 56}},
							[]any{alSym("vv"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("jp"), 24}},
						},
						[]any{
							alSym("set!"),
							alSym("wclo"),
							[]any{
								alSym("call"),
								"rt_alloc_clo",
								[]any{alSym("sym-addr"), "rt_w2p_pmap_chunk_entry"},
								0,
								4,
								[]any{nil},
							},
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							40,
							alSym("fn"),
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							48,
							alSym("vv"),
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							56,
							[]any{alSym("fix-word"), []any{alSym("shl"), alSym("lo"), 3}},
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							64,
							[]any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("bounds"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("in_a")}, alSym("idx"), 8, 0},
								alSym("lo"),
								[]any{alSym("shr"), alSym("bounds"), 32},
								alSym("hi"),
								[]any{alSym("and"), alSym("bounds"), 4294967295},
							},
							[]any{alSym("mfn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("jp"), 56}},
							[]any{
								alSym("ctxp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("jp"), 24}},
							},
							[]any{alSym("xs"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ctxp"), 0}},
							[]any{alSym("comb"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ctxp"), 8}},
							[]any{alSym("init_v"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ctxp"), 16}},
						},
						[]any{
							alSym("set!"),
							alSym("wclo"),
							[]any{
								alSym("call"),
								"rt_alloc_clo",
								[]any{alSym("sym-addr"), "rt_w2p_pfold_chunk_entry"},
								0,
								6,
								[]any{nil},
							},
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							40,
							alSym("mfn"),
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							48,
							alSym("comb"),
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							56,
							alSym("init_v"),
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							64,
							alSym("xs"),
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							72,
							[]any{alSym("fix-word"), []any{alSym("shl"), alSym("lo"), 3}},
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							80,
							[]any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}},
						},
					},
				},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("res"), alSym("val"), []any{alSym("call-rt"), "rt_b_xa_try", alSym("wclo")}},
				[]any{
					alSym("rp"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("res")}, 5}},
				},
				[]any{alSym("tag"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 16}},
				[]any{alSym("payload"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 24}},
				[]any{
					alSym("$x2"),
					alSym("is_err"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("call"), "rt_w2p_is_ok_sym", alSym("tag")}, 0},
						0,
						1,
					},
					alSym("pw"),
					[]any{alSym("val->i64"), alSym("payload")},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), alSym("is_err"), 0},
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("and"), alSym("pw"), 7}, 0},
						[]any{alSym("=="), alSym("pw"), 7},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("out_a"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), alSym("out_a"), []any{alSym("shl"), alSym("idx"), 3}},
						},
						0,
						alSym("pw"),
					},
					[]any{alSym("call-void"), "rt_w2p_pool_reset_scratch"},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("enc"), alSym("i64")}, []any{alSym("eok"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_pool_try_enc_opt", alSym("payload"), alSym("is_err"), 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("out_a"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("out_a"), []any{alSym("shl"), alSym("idx"), 3}},
							},
							0,
							alSym("enc"),
						},
					},
					[]any{alSym("call-void"), "rt_w2p_pool_reset_scratch"},
				},
			},
		},
	}}, []any{
		alSym("routine"),
		"rt_w2p_fut_release_blk",
		[]any{[]any{alSym("blk"), alSym("i64")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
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
						},
						[]any{alSym("call-void"), "rt_w2p_msg_free", []any{alSym("and"), alSym("enc"), -8}},
					},
					[]any{
						alSym("$x3"),
						[]any{alSym("i64->ptr"), alSym("blk")},
						8,
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
						16,
						0,
					},
					[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("blk")},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_fut_build_clo",
		[]any{[]any{alSym("$x7"), alSym("blk"), alSym("clear_env_first")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}},
				[]any{
					alSym("env_msg"),
					alSym("i64"),
					[]any{
						alSym("$x12"),
						alSym("clear_env_first"),
						[]any{alSym("xchg"), alSym("i64"), alSym("bp"), 32, 0},
						[]any{alSym("load"), alSym("i64"), alSym("bp"), 32},
					},
				},
				[]any{alSym("env_lst"), alSym("val"), []any{nil}},
			},
			[]any{
				alSym("$x12"),
				alSym("env_msg"),
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ev"), alSym("val"), []any{alSym("call"), "rt_w2p_xfer_unpack", alSym("env_msg")}}},
					[]any{
						alSym("$x13"),
						alSym("clear_env_first"),
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 32, 0},
					},
					[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("env_msg")},
					[]any{alSym("set!"), alSym("env_lst"), alSym("ev")},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("bp2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}},
					[]any{
						alSym("$x2"),
						alSym("fn_p"),
						[]any{alSym("load"), alSym("i64"), alSym("bp2"), 8},
						alSym("ar"),
						[]any{alSym("load"), alSym("i64"), alSym("bp2"), 16},
						alSym("nenv"),
						[]any{alSym("load"), alSym("i64"), alSym("bp2"), 24},
					},
					[]any{
						alSym("sv"),
						alSym("val"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("env_lst")}, 7}, 1},
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("env_lst")}, 1}},
								8,
							},
							[]any{nil},
						},
					},
					[]any{
						alSym("clo"),
						alSym("val"),
						[]any{alSym("call"), "rt_alloc_clo", alSym("fn_p"), alSym("ar"), alSym("nenv"), alSym("sv")},
					},
					[]any{
						alSym("cur"),
						alSym("val"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("env_lst")}, 7}, 1},
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("env_lst")}, 1}},
								16,
							},
							[]any{nil},
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("nenv")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ev"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
										8,
									},
								},
								[]any{
									alSym("nx"),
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
								alSym("call-void"),
								"rt_rem_slot",
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("clo")}, 4},
									[]any{alSym("+"), 40, []any{alSym("*"), alSym("i"), 8}},
								},
								[]any{alSym("val->i64"), alSym("ev")},
							},
							[]any{alSym("set!"), alSym("cur"), alSym("nx")},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("clo")},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_fut_run_entry",
		nil,
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
				[]any{
					alSym("blk"),
					alSym("i64"),
					[]any{
						alSym("val->i64"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
							40,
						},
					},
				},
				[]any{alSym("clo"), alSym("val"), []any{alSym("call"), "rt_w2p_fut_build_clo", alSym("blk"), 0}},
			},
			[]any{alSym("ret"), []any{alSym("call-rt"), "rt_call_clo", alSym("clo"), 0, 0}},
		},
	}, []any{
		alSym("routine"),
		"rt_pool_exec_future",
		[]any{[]any{alSym("blk"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("wclo"),
					alSym("val"),
					[]any{
						alSym("call"),
						"rt_alloc_clo",
						[]any{alSym("sym-addr"), "rt_w2p_fut_run_entry"},
						0,
						1,
						[]any{nil},
					},
				},
			},
			[]any{
				alSym("store"),
				alSym("val"),
				[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
				40,
				[]any{alSym("i64->val"), alSym("blk")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("res"), alSym("val"), []any{alSym("call"), "rt_w2p_try_fresh_arena", alSym("wclo")}},
					[]any{
						alSym("left"),
						alSym("i64"),
						[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 32, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("left"), 0},
					[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("left")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("rp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("res")}, 5}},
						},
						[]any{alSym("tag"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 16}},
						[]any{alSym("payload"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 24}},
						[]any{
							alSym("is_err"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("call"), "rt_w2p_is_ok_sym", alSym("tag")}, 0},
								0,
								1,
							},
						},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("enc"), alSym("i64")}, []any{alSym("eok"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_pool_try_enc", alSym("payload"), alSym("is_err")},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("=="), alSym("is_err"), 0}, []any{alSym("!="), alSym("eok"), 0}},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("blk")},
									40,
									alSym("enc"),
								},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 2},
								[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 129, 2147483647, 0, 0, 0},
								[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
								[]any{alSym("ret"), alSym("payload")},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("blk")},
									40,
									alSym("enc"),
								},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 3},
								[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 129, 2147483647, 0, 0, 0},
								[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
								[]any{alSym("ret"), alSym("payload")},
							},
						},
					},
				},
			},
		},
	}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 11).
// local
func xaAirRtW2pPoolG11() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w2p_exec_future_inline_try",
		[]any{[]any{alSym("$x7"), alSym("blk"), alSym("prev_blk")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("clo"), alSym("val"), []any{alSym("call"), "rt_w2p_fut_build_clo", alSym("blk"), 0}},
				[]any{
					alSym("payload"),
					alSym("val"),
					[]any{alSym("call"), "rt_call_clo_task", alSym("clo"), 0, 0},
				},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("enc"), alSym("i64")}, []any{alSym("eok"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_pool_try_enc", alSym("payload"), 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69696}},
					0,
					alSym("prev_blk"),
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 72, 0},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("eok"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("blk")},
							40,
							alSym("enc"),
						},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 2},
						[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 129, 2147483647, 0, 0, 0},
						[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
						[]any{alSym("ret"), alSym("payload")},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("blk")},
							40,
							alSym("enc"),
						},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 3},
						[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 129, 2147483647, 0, 0, 0},
						[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
						[]any{alSym("ret"), alSym("payload")},
					},
				},
			},
		},
	}, []any{alSym("routine"), "rt_pool_worker_entry", []any{[]any{alSym("arg"), alSym("i64")}}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{alSym("$x9"), []any{
		alSym("l0_gen_seen"),
		0,
		alSym("trim_gen"),
		[]any{alSym("if"), []any{alSym("!="), []any{alSym("tc-load"), alSym("old-start")}, 0}, 0, -1},
	}, []any{alSym("while"), []any{alSym("=="), 1, 1}, []any{
		alSym("impl"),
		[]any{alSym("static"), []any{alSym("progn")}},
		[]any{
			alSym("linux"),
			[]any{
				alSym("$x12"),
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
					0,
				},
				[]any{alSym("break")},
			},
		},
		[]any{
			alSym("android"),
			[]any{
				alSym("$x12"),
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
					0,
				},
				[]any{alSym("break")},
			},
		},
		[]any{
			alSym("apple"),
			[]any{
				alSym("$x12"),
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
					0,
				},
				[]any{alSym("break")},
			},
		},
	}, []any{
		alSym("$x9"),
		[]any{
			alSym("l0_gen"),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_gen"}},
				0,
			},
			alSym("did_work"),
			0,
		},
		[]any{
			alSym("if"),
			[]any{alSym("!="), alSym("l0_gen"), alSym("l0_gen_seen")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("j0"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_job"}},
						0,
					},
				},
				[]any{alSym("set!"), alSym("l0_gen_seen"), alSym("l0_gen")},
				[]any{
					alSym("$x12"),
					alSym("j0"),
					[]any{
						alSym("$x9"),
						[]any{alSym("jn"), []any{alSym("$x6"), alSym("j0"), 8}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("idx"),
									[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j0")}, 16, 1},
								},
								[]any{alSym("if"), []any{alSym("u>="), alSym("idx"), alSym("jn")}, []any{alSym("break")}},
								[]any{alSym("call-void"), "rt_pool_exec_task", alSym("j0"), alSym("idx")},
								[]any{alSym("set!"), alSym("did_work"), 1},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("done_p"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_done"}},
								},
								[]any{alSym("prev"), alSym("i64"), []any{alSym("xadd"), alSym("i64"), alSym("done_p"), 0, 1}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("u>="),
									[]any{alSym("+"), alSym("prev"), 1},
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
										0,
									},
								},
								[]any{
									alSym("sys-void"),
									alSym("futex"),
									[]any{alSym("sym-addr"), "rt_pool_l0_done"},
									129,
									2147483647,
									0,
									0,
									0,
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("j1"),
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
					0,
				},
			},
			[]any{
				alSym("$x12"),
				alSym("j1"),
				[]any{
					alSym("progn"),
					[]any{
						alSym("xadd"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_helpers"}},
						0,
						1,
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("j1b"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
								0,
							},
						},
						[]any{
							alSym("$x12"),
							alSym("j1b"),
							[]any{
								alSym("$x9"),
								[]any{alSym("jn1"), []any{alSym("$x6"), alSym("j1b"), 8}},
								[]any{
									alSym("while"),
									[]any{alSym("=="), 1, 1},
									[]any{
										alSym("$x9"),
										[]any{
											alSym("idx"),
											[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j1b")}, 16, 1},
										},
										[]any{alSym("if"), []any{alSym("u>="), alSym("idx"), alSym("jn1")}, []any{alSym("break")}},
										[]any{alSym("call-void"), "rt_pool_exec_task", alSym("j1b"), alSym("idx")},
										[]any{alSym("set!"), alSym("did_work"), 1},
										[]any{
											alSym("$x9"),
											[]any{
												alSym("p1"),
												[]any{
													alSym("xadd"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_done"}},
													0,
													1,
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u>="), []any{alSym("+"), alSym("p1"), 1}, alSym("jn1")},
												[]any{
													alSym("sys-void"),
													alSym("futex"),
													[]any{alSym("sym-addr"), "rt_pool_l1_done"},
													129,
													2147483647,
													0,
													0,
													0,
												},
											},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("hp"),
							[]any{
								alSym("xadd"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_helpers"}},
								0,
								-1,
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("hp"), 1},
							[]any{
								alSym("sys-void"),
								alSym("futex"),
								[]any{alSym("sym-addr"), "rt_pool_l1_helpers"},
								129,
								2147483647,
								0,
								0,
								0,
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("ring"),
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
					0,
				},
			},
			[]any{
				alSym("$x12"),
				alSym("ring"),
				[]any{
					alSym("$x9"),
					[]any{
						alSym("hd"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_head"}},
							0,
						},
						alSym("tl"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}},
							0,
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("hd"), alSym("tl")},
						[]any{
							alSym("$x9"),
							[]any{alSym("flk"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}, alSym("blk"), 0},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
							[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("hd2"),
									[]any{alSym("$x6"), []any{alSym("sym-addr"), "rt_pool_fut_head"}, 0},
									alSym("tl2"),
									[]any{alSym("$x6"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}, 0},
								},
								[]any{
									alSym("$x11"),
									[]any{alSym("!="), alSym("hd2"), alSym("tl2")},
									[]any{
										alSym("set!"),
										alSym("blk"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("ring")},
											[]any{alSym("and"), alSym("hd2"), 255},
											8,
											0,
										},
									},
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_head"}},
										0,
										[]any{alSym("+"), alSym("hd2"), 1},
									},
								},
							},
							[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("blk"), 0},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 0, 1},
									[]any{
										alSym("if"),
										alSym("ok"),
										[]any{
											alSym("progn"),
											[]any{alSym("call"), "rt_pool_exec_future", alSym("blk")},
											[]any{alSym("call-void"), "rt_w2p_pool_reset_scratch"},
											[]any{alSym("set!"), alSym("did_work"), 1},
										},
										[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
									},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("$x13"),
			alSym("did_work"),
			[]any{
				alSym("$x9"),
				[]any{alSym("sp"), 0, alSym("got_w"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("sp"), 256},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_gen"}},
								0,
							},
							alSym("l0_gen_seen"),
						},
						[]any{alSym("set!"), alSym("got_w"), 1},
						[]any{alSym("break")},
					},
					[]any{
						alSym("$x12"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
							0,
						},
						[]any{alSym("progn"), []any{alSym("set!"), alSym("got_w"), 1}, []any{alSym("break")}},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("r2"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
								0,
							},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("r2"), 0},
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_head"}},
										0,
									},
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}},
										0,
									},
								},
							},
							[]any{alSym("set!"), alSym("got_w"), 1},
							[]any{alSym("break")},
						},
					},
					[]any{alSym("spin-hint")},
					[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 1}},
				},
				[]any{
					alSym("$x13"),
					alSym("got_w"),
					[]any{
						alSym("$x9"),
						[]any{
							alSym("ws2"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
								0,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("=="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_gen"}},
										0,
									},
									alSym("l0_gen_seen"),
								},
								[]any{
									alSym("=="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
										0,
									},
									0,
								},
							},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("r3"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
										0,
									},
								},
								[]any{
									alSym("$x15"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("r3"), 0},
										[]any{
											alSym("=="),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_head"}},
												0,
											},
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}},
												0,
											},
										},
									},
									alSym("trim_gen"),
									[]any{alSym("call"), "rt_w2p_pool_park", alSym("ws2"), alSym("trim_gen"), alSym("l0_gen_seen")},
								},
							},
						},
					},
				},
			},
		},
	}}, []any{
		alSym("call-void"),
		"rt_w2p_poa_drop",
		[]any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69952},
	}}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 12).
// local
func xaAirRtW2pPoolG12() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_pool_park",
			[]any{[]any{alSym("$x7"), alSym("ws2"), alSym("trim_gen"), alSym("gen")}},
			alSym("i64"),
			[]any{
				alSym("$x11"),
				[]any{
					alSym("and"),
					[]any{alSym(">="), alSym("trim_gen"), 0},
					[]any{alSym("!="), alSym("trim_gen"), alSym("gen")},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("call"), "rt_w2p_pool_park_grace", alSym("ws2")},
					[]any{
						alSym("ret"),
						[]any{alSym("call"), "rt_w2p_pool_park_trim", alSym("trim_gen"), alSym("gen")},
					},
				},
				[]any{alSym("ret"), alSym("trim_gen")},
			},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("sys-void"),
						alSym("futex"),
						[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
						128,
						alSym("ws2"),
						0,
						0,
						0,
					},
				},
				[]any{
					alSym("linux"),
					[]any{
						alSym("$x13"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
							0,
						},
						[]any{
							alSym("sys-void"),
							alSym("futex"),
							[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
							128,
							alSym("ws2"),
							0,
							0,
							0,
						},
					},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("$x13"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
							0,
						},
						[]any{
							alSym("sys-void"),
							alSym("futex"),
							[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
							128,
							alSym("ws2"),
							0,
							0,
							0,
						},
					},
				},
				[]any{
					alSym("apple"),
					[]any{
						alSym("$x13"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
							0,
						},
						[]any{
							alSym("sys-void"),
							alSym("futex"),
							[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
							128,
							alSym("ws2"),
							0,
							0,
							0,
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("sys-void"),
						alSym("futex"),
						[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
						128,
						alSym("ws2"),
						0,
						0,
						0,
					},
				},
			},
			[]any{alSym("ret"), alSym("trim_gen")},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_park_grace",
			[]any{[]any{alSym("ws"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}}},
						[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, 50000000},
						[]any{
							alSym("ret"),
							[]any{
								alSym("select"),
								[]any{
									alSym("=="),
									[]any{
										alSym("sys"),
										alSym("futex"),
										[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
										128,
										alSym("ws"),
										[]any{alSym("ptr->i64"), alSym("ts")},
										0,
										0,
									},
									-110,
								},
								1,
								0,
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 1}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_init_abort",
			[]any{[]any{alSym("$x7"), alSym("spawned"), alSym("plk")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("store-rel"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
				0,
				alSym("spawned"),
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("spawned"), 0},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
					0,
					[]any{alSym("$x20"), 1, alSym("spawned"), 8},
				},
			},
			[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 13).
// local
func xaAirRtW2pPoolG13() any {
	return []any{[]any{alSym("routine"), "rt_pool_ensure_init", nil, alSym("->"), nil, []any{
		alSym("if"),
		[]any{
			alSym("!="),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
				0,
			},
			0,
		},
		[]any{alSym("ret")},
	}, []any{alSym("$x9"), []any{alSym("plk"), []any{alSym("sym-addr"), "rt_pool_lock"}}, []any{alSym("call-void"), "rt_spin_lock", alSym("plk")}, []any{
		alSym("$x11"),
		[]any{
			alSym("!="),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
				0,
			},
			0,
		},
		[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
		[]any{alSym("ret")},
	}, []any{alSym("let-mv"), []any{[]any{alSym("wsz0"), alSym("i64")}, []any{alSym("mfl0"), alSym("i64")}}, []any{alSym("call"), "rt_w2p_pool_nursery_sz"}, []any{alSym("$x8"), []any{
		alSym("cap"),
		[]any{alSym("call"), "rt_w2p_pool_worker_count"},
		alSym("nw"),
		[]any{alSym("if"), []any{alSym(">"), alSym("cap"), 7}, 7, alSym("cap")},
		alSym("nid"),
		[]any{
			alSym("load-acq"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
			0,
		},
		alSym("descs"),
		[]any{alSym("ptr->i64"), []any{alSym("alloca"), 280}},
		alSym("i"),
		0,
	}, []any{
		alSym("$x11"),
		[]any{alSym("<="), alSym("cap"), 0},
		[]any{
			alSym("store-rel"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
			0,
			0,
		},
		[]any{
			alSym("store-rel"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
			0,
			1,
		},
		[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
		[]any{alSym("ret")},
	}, []any{
		alSym("store-rel"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
		0,
		alSym("nw"),
	}, []any{
		alSym("while"),
		[]any{alSym("<"), alSym("i"), alSym("nw")},
		[]any{
			alSym("$x9"),
			[]any{alSym("blk"), []any{alSym("sys"), alSym("mmap"), 0, 2228224, 3, 34, -1, 0}},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<="), alSym("blk"), 0}, []any{alSym("u>"), alSym("blk"), -4096}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("k"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("i")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("dp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
								},
								[]any{
									alSym("$x2"),
									alSym("kb"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
									alSym("kn"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 8},
									alSym("kw"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 16},
									alSym("ko"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 24},
									alSym("ke"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 32},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ko"), 0},
									[]any{alSym("u>"), alSym("ke"), alSym("ko")},
								},
								[]any{
									alSym("sys-void"),
									alSym("munmap"),
									alSym("ko"),
									[]any{alSym("-"), alSym("ke"), alSym("ko")},
								},
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{alSym("call-void"), "rt_w2p_pool_init_abort", 0, alSym("plk")},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("blk"), 4096, 0}, 0},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("k"), alSym("i64"), 0}},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("i")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("dp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
								},
								[]any{
									alSym("$x2"),
									alSym("kb"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
									alSym("kn"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 8},
									alSym("kw"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 16},
									alSym("ko"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 24},
									alSym("ke"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 32},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ko"), 0},
									[]any{alSym("u>"), alSym("ke"), alSym("ko")},
								},
								[]any{
									alSym("sys-void"),
									alSym("munmap"),
									alSym("ko"),
									[]any{alSym("-"), alSym("ke"), alSym("ko")},
								},
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{alSym("call-void"), "rt_w2p_pool_init_abort", 0, alSym("plk")},
				},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("wsz"),
					alSym("wsz0"),
					alSym("mfl"),
					alSym("mfl0"),
					alSym("ns"),
					[]any{alSym("sys"), alSym("mmap"), 0, alSym("wsz"), 3, alSym("mfl"), -1, 0},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("and"),
						[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
						[]any{alSym("!="), alSym("mfl"), 34},
					},
					[]any{
						alSym("$x10"),
						alSym("wsz"),
						16777216,
						alSym("mfl"),
						34,
						alSym("ns"),
						[]any{alSym("sys"), alSym("mmap"), 0, alSym("wsz"), 3, 34, -1, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("k"), alSym("i64"), 0}},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("i")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("dp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
									},
									[]any{
										alSym("$x2"),
										alSym("kb"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
										alSym("kn"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 8},
										alSym("kw"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 16},
										alSym("ko"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 24},
										alSym("ke"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 32},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ko"), 0},
										[]any{alSym("u>"), alSym("ke"), alSym("ko")},
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("ko"),
										[]any{alSym("-"), alSym("ke"), alSym("ko")},
									},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("call-void"), "rt_w2p_pool_init_abort", 0, alSym("plk")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("mfl"), 16418},
					[]any{alSym("call-void"), "rt_w1s_thp_hint", alSym("ns"), alSym("wsz"), 0},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("os"), 0, alSym("oe"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("mfl"), 16418},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("osz"),
								[]any{alSym("shl"), alSym("wsz"), 1},
								alSym("om"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("osz"), 3, 16418, -1, 0},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("and"), []any{alSym(">"), alSym("om"), 0}, []any{alSym("u<="), alSym("om"), -4096}},
								[]any{
									alSym("$x10"),
									alSym("os"),
									alSym("om"),
									alSym("oe"),
									[]any{alSym("+"), alSym("om"), alSym("osz")},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("lid"),
								[]any{alSym("call"), "rt_w2p_alloc_local_id"},
								alSym("tc"),
								[]any{alSym("+"), alSym("blk"), 2097152},
							},
							[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}},
							[]any{
								alSym("dp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
							},
						},
						[]any{
							alSym("$x3"),
							alSym("tp"),
							0,
							alSym("tc"),
							8,
							[]any{
								alSym("or"),
								[]any{alSym("shl"), alSym("nid"), 32},
								[]any{alSym("and"), alSym("lid"), 4294967295},
							},
							16,
							alSym("ns"),
							24,
							[]any{alSym("+"), alSym("ns"), alSym("wsz")},
							32,
							alSym("wsz"),
							40,
							alSym("os"),
							48,
							alSym("oe"),
							56,
							alSym("os"),
							64,
							0,
							72,
							0,
							80,
							alSym("wsz"),
							120,
							0,
							136,
							0,
						},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 232, []any{nil}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 240, []any{nil}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 248, []any{nil}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 256, []any{nil}},
						[]any{alSym("$x3"), alSym("tp"), 272, 2, 504, []any{alSym("+"), alSym("blk"), 131072}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 65480, []any{nil}},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 69648, 0},
						[]any{
							alSym("$x3"),
							alSym("dp"),
							0,
							alSym("blk"),
							8,
							alSym("ns"),
							16,
							alSym("wsz"),
							24,
							alSym("os"),
							32,
							alSym("oe"),
						},
					},
				},
			},
		},
		[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
	}, []any{alSym("set!"), alSym("i"), 0}, []any{alSym("while"), []any{alSym("<"), alSym("i"), alSym("nw")}, []any{
		alSym("impl"),
		[]any{
			alSym("apple"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("dp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
					},
					[]any{
						alSym("$x2"),
						alSym("blk"),
						[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
						alSym("tc"),
						[]any{alSym("+"), alSym("blk"), 2097152},
						alSym("hout"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						alSym("tid"),
						[]any{
							alSym("call"),
							"rt_pal_thread_spawn_tc_lib",
							[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
							0,
							alSym("tc"),
							alSym("hout"),
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("tid"), 0},
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
								0,
							},
							0,
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ep"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "rt_lib_pool_thr"},
										[]any{alSym("shl"), alSym("i"), 4},
									},
								},
							},
						},
						[]any{
							alSym("$x3"),
							alSym("ep"),
							0,
							[]any{alSym("$x20"), []any{alSym("$x6"), alSym("hout"), 0}, 1, 63},
							8,
							alSym("tc"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("tid"), 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("k"), alSym("i")},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("nw")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("dp2"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
									},
									[]any{
										alSym("$x2"),
										alSym("kb"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 0},
										alSym("kn"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 8},
										alSym("kw"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 16},
										alSym("ko"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 24},
										alSym("ke"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 32},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ko"), 0},
										[]any{alSym("u>"), alSym("ke"), alSym("ko")},
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("ko"),
										[]any{alSym("-"), alSym("ke"), alSym("ko")},
									},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("call-void"), "rt_w2p_pool_init_abort", alSym("i"), alSym("plk")},
					},
				},
			},
		},
		[]any{
			alSym("android"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("dp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
					},
					[]any{
						alSym("$x2"),
						alSym("blk"),
						[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
						alSym("tc"),
						[]any{alSym("+"), alSym("blk"), 2097152},
						alSym("hout"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						alSym("tid"),
						[]any{
							alSym("call"),
							"rt_pal_thread_spawn_tc",
							[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
							0,
							alSym("tc"),
							alSym("hout"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("tid"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ep"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "rt_lib_pool_thr"},
										[]any{alSym("shl"), alSym("i"), 4},
									},
								},
							},
						},
						[]any{alSym("$x3"), alSym("ep"), 0, []any{alSym("$x6"), alSym("hout"), 0}, 8, alSym("tc")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("tid"), 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("k"), alSym("i")},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("nw")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("dp2"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
									},
									[]any{
										alSym("$x2"),
										alSym("kb"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 0},
										alSym("kn"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 8},
										alSym("kw"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 16},
										alSym("ko"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 24},
										alSym("ke"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 32},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ko"), 0},
										[]any{alSym("u>"), alSym("ke"), alSym("ko")},
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("ko"),
										[]any{alSym("-"), alSym("ke"), alSym("ko")},
									},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
							0,
							alSym("i"),
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
							0,
							[]any{alSym("$x20"), 1, alSym("i"), 8},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("portable"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("dp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
					},
					[]any{
						alSym("$x2"),
						alSym("blk"),
						[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
						alSym("tc"),
						[]any{alSym("+"), alSym("blk"), 2097152},
						alSym("tid"),
						[]any{
							alSym("call"),
							"rt_pal_spawn_thread",
							[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
							0,
							alSym("blk"),
							2097152,
							alSym("tc"),
							0,
						},
					},
				},
				[]any{
					alSym("impl"),
					[]any{alSym("static"), []any{alSym("progn")}},
					[]any{
						alSym("linux"),
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("tid"), -4096},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ep"),
										alSym("ptr"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("sym-addr"), "rt_lib_pool_thr"}, []any{alSym("shl"), alSym("i"), 4}},
										},
									},
								},
								[]any{alSym("$x3"), alSym("ep"), 0, alSym("tid"), 8, alSym("tc")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("tid"), -4096},
					[]any{
						alSym("$x9"),
						[]any{alSym("k"), alSym("i")},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("nw")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("dp2"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
									},
									[]any{
										alSym("$x2"),
										alSym("kb"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 0},
										alSym("kn"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 8},
										alSym("kw"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 16},
										alSym("ko"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 24},
										alSym("ke"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 32},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ko"), 0},
										[]any{alSym("u>"), alSym("ke"), alSym("ko")},
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("ko"),
										[]any{alSym("-"), alSym("ke"), alSym("ko")},
									},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("call-void"), "rt_w2p_pool_init_abort", alSym("i"), alSym("plk")},
					},
				},
			},
		},
	}, []any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}}}, []any{
		alSym("store-rel"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
		0,
		[]any{
			alSym("$x20"),
			1,
			[]any{alSym("if"), []any{alSym("=="), alSym("mfl0"), 16418}, alSym("cap"), alSym("nw")},
			8,
		},
	}, []any{alSym("call-void"), "rt_spin_unlock", alSym("plk")}}}}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 14).
// local
func xaAirRtW2pPoolG14() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w2p_pool_run_l0",
		[]any{[]any{alSym("job"), alSym("i64")}},
		alSym("->"),
		nil,
		[]any{
			alSym("$x8"),
			[]any{
				alSym("save_buf"),
				[]any{alSym("ptr->i64"), []any{alSym("alloca"), 3088}},
				alSym("jn"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 8},
				alSym("slim"),
				[]any{alSym("tc-load"), alSym("stack-limit")},
				alSym("can_steal"),
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("slim"), 0},
						[]any{
							alSym("and"),
							[]any{alSym("u<="), alSym("slim"), -8193},
							[]any{alSym("u>"), []any{alSym("fp-get")}, []any{alSym("+"), alSym("slim"), 8192}},
						},
					},
					1,
					0,
				},
			},
			[]any{
				alSym("$x12"),
				alSym("can_steal"),
				[]any{alSym("call-void"), "rt_w2p_pool_enter_steal", alSym("save_buf"), 0},
			},
			[]any{
				alSym("store-rel"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_done"}},
				0,
				0,
			},
			[]any{
				alSym("store-rel"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_job"}},
				0,
				alSym("job"),
			},
			[]any{
				alSym("xadd"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_gen"}},
				0,
				1,
			},
			[]any{
				alSym("xadd"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
				0,
				1,
			},
			[]any{
				alSym("sys-void"),
				alSym("futex"),
				[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
				129,
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
					0,
				},
				0,
				0,
				0,
			},
			[]any{
				alSym("$x12"),
				alSym("can_steal"),
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_w2p_pool_grow", []any{alSym("-"), alSym("jn"), 1}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("idx"),
								[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 1},
							},
							[]any{alSym("if"), []any{alSym("u>="), alSym("idx"), alSym("jn")}, []any{alSym("break")}},
							[]any{alSym("call-void"), "rt_pool_exec_task", alSym("job"), alSym("idx")},
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("nw"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
							0,
						},
					},
					[]any{
						alSym("done_p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_done"}},
					},
					[]any{alSym("sp"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("sp"), 1024},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), []any{alSym("load-acq"), alSym("i64"), alSym("done_p"), 0}, alSym("nw")},
						[]any{alSym("break")},
					},
					[]any{alSym("spin-hint")},
					[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{alSym("d"), []any{alSym("load-acq"), alSym("i64"), alSym("done_p"), 0}},
						[]any{alSym("if"), []any{alSym("u>="), alSym("d"), alSym("nw")}, []any{alSym("break")}},
						[]any{
							alSym("sys-void"),
							alSym("futex"),
							[]any{alSym("sym-addr"), "rt_pool_l0_done"},
							128,
							alSym("d"),
							0,
							0,
							0,
						},
					},
				},
			},
			[]any{
				alSym("store-rel"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_job"}},
				0,
				0,
			},
			[]any{
				alSym("$x12"),
				alSym("can_steal"),
				[]any{alSym("call-void"), "rt_w2p_pool_exit_steal", alSym("save_buf")},
			},
		},
	}, []any{alSym("routine"), "rt_b_pmap", []any{[]any{alSym("fn"), alSym("val")}, []any{alSym("xs"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{
		alSym("if"),
		[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_sb_cap_err"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fn")}, 7}, 4},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_err_notfn"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{
		alSym("impl"),
		[]any{alSym("wasm32"), []any{alSym("progn")}},
		[]any{
			alSym("portable"),
			[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", []any{alSym("val->i64"), alSym("fn")}},
			[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", []any{alSym("val->i64"), alSym("xs")}},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), []any{alSym("val->i64"), alSym("xs")}, 7},
		[]any{alSym("ret"), []any{nil}},
	}, []any{alSym("let"), []any{[]any{alSym("cur"), alSym("val"), alSym("xs")}, []any{alSym("cnt"), alSym("i64"), 0}}, []any{
		alSym("while"),
		[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
			[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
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
	}, []any{alSym("impl"), []any{
		alSym("wasm32"),
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("racc"), alSym("val"), []any{nil}},
				[]any{alSym("c3"), alSym("val"), alSym("xs")},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("c3")}, 7}, 1},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("hd"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c3")}, 1}},
								8,
							},
						},
						[]any{
							alSym("tl"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c3")}, 1}},
								16,
							},
						},
					},
					[]any{alSym("set!"), alSym("c3"), alSym("tl")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rv"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{alSym("call-clo"), alSym("fn"), alSym("hd")},
									[]any{alSym("call"), "rt_w2p_wasm_call1", alSym("fn"), alSym("hd")},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("racc"),
							[]any{alSym("call"), "rt_b_cons", alSym("rv"), alSym("racc")},
						},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("call"), "rt_b_reverse", alSym("racc")}},
		},
	}, []any{alSym("portable"), []any{
		alSym("if"),
		[]any{alSym("=="), alSym("cnt"), 1},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("el"),
					alSym("val"),
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 1}},
						8,
					},
				},
				[]any{alSym("av"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
			},
			[]any{
				alSym("call-void"),
				"rt_rem_slot",
				[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av")}, 5}, 16},
				[]any{alSym("val->i64"), alSym("el")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("r"),
						alSym("val"),
						[]any{alSym("call"), "rt_call_clo_task_vec", alSym("fn"), alSym("av")},
					},
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("r"), []any{nil}}},
			},
		},
	}, []any{
		alSym("$x9"),
		[]any{alSym("use_pool"), 0, alSym("l0lk"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
		[]any{
			alSym("$x11"),
			[]any{
				alSym("and"),
				[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
				[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
			},
			[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
			[]any{alSym("call-void"), "rt_pool_ensure_init"},
			[]any{
				alSym("if"),
				[]any{
					alSym(">"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
						0,
					},
					0,
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
					[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
					[]any{
						alSym("$x11"),
						alSym("ok"),
						[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
						[]any{alSym("set!"), alSym("use_pool"), 1},
					},
				},
			},
		},
		[]any{
			alSym("$x12"),
			alSym("use_pool"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("job"),
						[]any{alSym("call"), "rt_w2p_pool_prep_job", 0, alSym("cnt"), alSym("l0lk")},
						alSym("in_a"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
					},
					[]any{alSym("c2"), alSym("val"), alSym("xs")},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("job")}, 56, alSym("fn")},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("cnt")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
									8,
								},
							},
							[]any{
								alSym("tl"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
									16,
								},
							},
						},
						[]any{
							alSym("storex"),
							alSym("val"),
							[]any{alSym("i64->ptr"), alSym("in_a")},
							alSym("i"),
							8,
							0,
							alSym("hd"),
						},
						[]any{alSym("set!"), alSym("c2"), alSym("tl")},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("out_a"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
						alSym("mbytes"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48},
						alSym("local_out"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}},
						alSym("res_arr"),
						alSym("out_a"),
					},
					[]any{
						alSym("$x13"),
						alSym("mbytes"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), alSym("local_out")},
								[]any{alSym("i64->ptr"), alSym("out_a")},
								[]any{alSym("shl"), alSym("cnt"), 3},
							},
							[]any{alSym("set!"), alSym("res_arr"), alSym("local_out")},
						},
					},
					[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
					[]any{
						alSym("call-void"),
						"rt_w2p_pool_check_traps",
						alSym("res_arr"),
						alSym("cnt"),
						[]any{alSym("$x12"), alSym("mbytes"), 1, 0},
						alSym("job"),
						0,
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69656}},
							0,
							[]any{alSym("$x12"), alSym("mbytes"), alSym("job"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69664}},
							0,
							alSym("mbytes"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69672}},
							0,
							alSym("res_arr"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69680}},
							0,
							alSym("cnt"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69688}},
							0,
							0,
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("acc"), alSym("val"), []any{nil}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("-"), alSym("cnt"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">="), alSym("k"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("enc"),
										alSym("i64"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("res_arr")},
											alSym("k"),
											8,
											0,
										},
									},
									[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", alSym("enc"), 0}},
								},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("res_arr")},
									alSym("k"),
									8,
									0,
									0,
								},
								[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("dv"), alSym("acc")}},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{
							alSym("$x12"),
							alSym("mbytes"),
							[]any{alSym("sys-void"), alSym("munmap"), alSym("job"), alSym("mbytes")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69656}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69664}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69672}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69680}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69688}},
								0,
								0,
							},
						},
						[]any{alSym("ret"), alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("racc"), alSym("val"), []any{nil}},
				[]any{alSym("c3"), alSym("val"), alSym("xs")},
				[]any{alSym("av"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("c3")}, 7}, 1},
				[]any{alSym("call-void"), "rt_w1s_sb_tick"},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("hd"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c3")}, 1}},
								8,
							},
						},
						[]any{
							alSym("tl"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c3")}, 1}},
								16,
							},
						},
					},
					[]any{alSym("set!"), alSym("c3"), alSym("tl")},
					[]any{
						alSym("call-void"),
						"rt_rem_slot",
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av")}, 5}, 16},
						[]any{alSym("val->i64"), alSym("hd")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rv"),
								alSym("val"),
								[]any{alSym("call"), "rt_call_clo_task_vec", alSym("fn"), alSym("av")},
							},
						},
						[]any{
							alSym("set!"),
							alSym("racc"),
							[]any{alSym("call"), "rt_b_cons", alSym("rv"), alSym("racc")},
						},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("call"), "rt_b_reverse", alSym("racc")}},
		},
	}}}}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 15).
// local
func xaAirRtW2pPoolG15() any {
	return []any{[]any{alSym("routine"), "rt_b_pmap_vec", []any{[]any{alSym("fn"), alSym("val")}, []any{alSym("v"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fn")}, 7}, 4},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_err_notfn"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{alSym("let"), []any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
						0,
					},
					248,
				},
				104,
			},
		},
		[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
	}, []any{
		alSym("impl"),
		[]any{alSym("wasm32"), []any{alSym("progn")}},
		[]any{
			alSym("portable"),
			[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", []any{alSym("val->i64"), alSym("fn")}},
			[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", alSym("wv")},
		},
	}, []any{alSym("let"), []any{
		[]any{
			alSym("n"),
			alSym("i64"),
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
				8,
			},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("n"), 0},
		[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 0}},
	}, []any{
		alSym("impl"),
		[]any{
			alSym("wasm32"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{
									alSym("loadx"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
									alSym("i"),
									8,
									16,
								},
							},
							[]any{
								alSym("rv"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{alSym("call-clo"), alSym("fn"), alSym("el")},
									[]any{alSym("call"), "rt_w2p_wasm_call1", alSym("fn"), alSym("el")},
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
								[]any{alSym("+"), 16, []any{alSym("shl"), alSym("i"), 3}},
							},
							[]any{alSym("val->i64"), alSym("rv")},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("portable"),
			[]any{
				alSym("$x9"),
				[]any{alSym("use_pool"), 0, alSym("l0lk"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
						[]any{alSym(">="), alSym("n"), 4},
						[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
					},
					[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
					[]any{alSym("call-void"), "rt_pool_ensure_init"},
					[]any{
						alSym("if"),
						[]any{
							alSym(">"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
								0,
							},
							0,
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
							[]any{
								alSym("$x11"),
								alSym("ok"),
								[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
								[]any{alSym("set!"), alSym("use_pool"), 1},
							},
						},
					},
				},
				[]any{
					alSym("$x12"),
					alSym("use_pool"),
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("n"), 126},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("job"),
								[]any{alSym("call"), "rt_w2p_pool_prep_job", 0, alSym("n"), alSym("l0lk")},
								alSym("in_a"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
								alSym("i"),
								0,
							},
							[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("job")}, 56, alSym("fn")},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("n")},
								[]any{
									alSym("storex"),
									alSym("val"),
									[]any{alSym("i64->ptr"), alSym("in_a")},
									alSym("i"),
									8,
									0,
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("out_a"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
									alSym("local_out"),
									[]any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("local_out")},
									[]any{alSym("i64->ptr"), alSym("out_a")},
									[]any{alSym("shl"), alSym("n"), 3},
								},
								[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
								[]any{alSym("call-void"), "rt_w2p_pool_check_traps", alSym("local_out"), alSym("n"), 0, 0, 0},
								[]any{
									alSym("ret"),
									[]any{alSym("call"), "rt_w2p_pmap_vec_dec_direct", alSym("local_out"), alSym("n")},
								},
							},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("nw"),
								[]any{alSym("call"), "rt_w2p_pool_chunk_workers"},
								alSym("nchunks"),
								[]any{alSym("shl"), []any{alSym("+"), alSym("nw"), 1}, 1},
								alSym("job"),
								[]any{alSym("call"), "rt_w2p_pool_prep_job", 3, alSym("nchunks"), alSym("l0lk")},
								alSym("in_a"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
								alSym("c"),
								0,
								alSym("prev"),
								0,
							},
							[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("job")}, 56, alSym("fn")},
							[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("v")},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("c"), alSym("nchunks")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hi"),
											alSym("i64"),
											[]any{
												alSym("udiv"),
												[]any{alSym("*"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
												alSym("nchunks"),
											},
										},
									},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("in_a")},
										alSym("c"),
										8,
										0,
										[]any{alSym("$x28"), alSym("prev"), 32, alSym("hi")},
									},
									[]any{alSym("set!"), alSym("prev"), alSym("hi")},
								},
								[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
							},
							[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("out_a"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
									alSym("local_out"),
									[]any{alSym("ptr->i64"), []any{alSym("alloca"), 256}},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("local_out")},
									[]any{alSym("i64->ptr"), alSym("out_a")},
									[]any{alSym("shl"), alSym("nchunks"), 3},
								},
								[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
								[]any{
									alSym("call-void"),
									"rt_w2p_pool_check_traps",
									alSym("local_out"),
									alSym("nchunks"),
									0,
									0,
									0,
								},
								[]any{
									alSym("ret"),
									[]any{
										alSym("call"),
										"rt_w2p_pmap_vec_dec_chunks",
										alSym("local_out"),
										alSym("nchunks"),
										alSym("n"),
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
						[]any{alSym("i"), alSym("i64"), 0},
						[]any{alSym("av"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{alSym("call-void"), "rt_w1s_sb_tick"},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av")}, 5}, 16},
								[]any{alSym("val->i64"), alSym("el")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rv"),
										alSym("val"),
										[]any{alSym("call"), "rt_call_clo_task_vec", alSym("fn"), alSym("av")},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
										[]any{alSym("+"), 16, []any{alSym("*"), alSym("i"), 8}},
									},
									[]any{alSym("val->i64"), alSym("rv")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}}}}, []any{
		alSym("routine"),
		"rt_w2p_pool_rec_set",
		[]any{[]any{alSym("$x7"), alSym("arr"), alSym("m")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69656}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69664}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69672}},
				0,
				alSym("arr"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69680}},
				0,
				alSym("m"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69688}},
				0,
				0,
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_pool_dec_par_p",
		[]any{[]any{alSym("e"), alSym("i64")}},
		alSym("i64"),
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), alSym("e"), 7}, 1},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("msg"), []any{alSym("and"), alSym("e"), -8}},
			[]any{alSym("$x12"), []any{alSym("$x6"), alSym("msg"), 40}, []any{alSym("ret"), 0}},
			[]any{
				alSym("ret"),
				[]any{
					alSym("select"),
					[]any{
						alSym("!="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 32},
						0,
					},
					1,
					0,
				},
			},
		},
	}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 16).
// local
func xaAirRtW2pPoolG16() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_pool_decode_par",
			[]any{[]any{alSym("$x7"), alSym("arr"), alSym("m")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("if"),
				[]any{
					alSym("<"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
						0,
					},
					2,
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("total"),
					0,
					alSym("k"),
					0,
					alSym("l0lk"),
					[]any{alSym("sym-addr"), "rt_pool_l0_lock"},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("m")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("e"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("k"), 8, 0},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("call"), "rt_w2p_pool_dec_par_p", alSym("e")},
							[]any{
								alSym("$x23"),
								alSym("total"),
								[]any{alSym("$x6"), []any{alSym("and"), alSym("e"), -8}, 32},
							},
						},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("total"), 65536},
						[]any{alSym("u>"), alSym("total"), 536870912},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
					[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
					[]any{alSym("if"), []any{alSym("not"), alSym("ok")}, []any{alSym("ret"), 0}},
				},
				[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("base"),
						[]any{alSym("call"), "rt_alloc", alSym("total")},
						alSym("job"),
						[]any{alSym("call"), "rt_w2p_pool_prep_job", 5, alSym("m"), alSym("l0lk")},
						alSym("in_a"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
						alSym("out_a"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
						alSym("off"),
						alSym("base"),
					},
					[]any{alSym("set!"), alSym("k"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("m")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("e"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("k"), 8, 0},
							},
							[]any{
								alSym("$x12"),
								[]any{alSym("call"), "rt_w2p_pool_dec_par_p", alSym("e")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("in_a")},
										alSym("k"),
										8,
										0,
										[]any{alSym("and"), alSym("e"), -8},
									},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("out_a")},
										alSym("k"),
										8,
										0,
										alSym("off"),
									},
									[]any{alSym("$x23"), alSym("off"), []any{alSym("$x6"), []any{alSym("and"), alSym("e"), -8}, 32}},
								},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("in_a")},
									alSym("k"),
									8,
									0,
									0,
								},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
					[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
					[]any{alSym("ret"), alSym("base")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_dec_at",
			[]any{[]any{alSym("$x7"), alSym("e"), alSym("dst")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("msg"),
					[]any{alSym("and"), alSym("e"), -8},
					alSym("root"),
					[]any{alSym("$x6"), alSym("msg"), 24},
				},
				[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("root"), 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("root"), 7}, 0},
					},
					[]any{
						alSym("i64->val"),
						[]any{alSym("+"), alSym("root"), []any{alSym("xor"), alSym("dst"), -9223372036854775808}},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), alSym("root")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pmap_vec_dec_direct",
			[]any{[]any{alSym("$x7"), alSym("arr"), alSym("n")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w2p_pool_rec_set", alSym("arr"), alSym("n")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
					[]any{
						alSym("$x2"),
						alSym("off"),
						[]any{alSym("call"), "rt_w2p_pool_decode_par", alSym("arr"), alSym("n")},
						alSym("k"),
						0,
					},
				},
				[]any{
					alSym("$x12"),
					alSym("off"),
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("n")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("e"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("k"), 8, 0},
							},
							[]any{
								alSym("$x12"),
								[]any{alSym("call"), "rt_w2p_pool_dec_par_p", alSym("e")},
								[]any{
									alSym("$x9"),
									[]any{alSym("sz"), []any{alSym("$x6"), []any{alSym("and"), alSym("e"), -8}, 32}},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("arr")},
										alSym("k"),
										8,
										0,
										5,
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("dv"),
												alSym("val"),
												[]any{alSym("call"), "rt_w2p_pool_dec_at", alSym("e"), alSym("off")},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_rem_slot",
											[]any{
												alSym("+"),
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
												[]any{alSym("+"), 16, []any{alSym("shl"), alSym("k"), 3}},
											},
											[]any{alSym("val->i64"), alSym("dv")},
										},
									},
									[]any{alSym("$x23"), alSym("off"), alSym("sz")},
								},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
				},
				[]any{alSym("set!"), alSym("k"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("n")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("e"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("k"), 8, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("e"), 5},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", alSym("e"), 0}}},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("arr")},
									alSym("k"),
									8,
									0,
									5,
								},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
										[]any{alSym("+"), 16, []any{alSym("shl"), alSym("k"), 3}},
									},
									[]any{alSym("val->i64"), alSym("dv")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{alSym("call"), "rt_w2p_pool_rec_clear"},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pmap_vec_put_chunk",
			[]any{
				[]any{alSym("out"), alSym("val")},
				[]any{alSym("subv"), alSym("val")},
				[]any{alSym("lo"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{
				alSym("$x9"),
				[]any{
					alSym("sn"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("subv")}, 5}},
						8,
					},
					alSym("si"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("si"), alSym("sn")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{
									alSym("loadx"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("subv")}, 5}},
									alSym("si"),
									8,
									16,
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
								[]any{alSym("+"), 16, []any{alSym("shl"), []any{alSym("+"), alSym("lo"), alSym("si")}, 3}},
							},
							[]any{alSym("val->i64"), alSym("el")},
						},
					},
					[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pmap_vec_dec_chunks",
			[]any{[]any{alSym("$x7"), alSym("arr"), alSym("nchunks"), alSym("n")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w2p_pool_rec_set", alSym("arr"), alSym("nchunks")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
					[]any{
						alSym("$x2"),
						alSym("off"),
						[]any{alSym("call"), "rt_w2p_pool_decode_par", alSym("arr"), alSym("nchunks")},
						alSym("ci"),
						0,
					},
				},
				[]any{
					alSym("$x12"),
					alSym("off"),
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("ci"), alSym("nchunks")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("e"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("ci"), 8, 0},
							},
							[]any{
								alSym("$x12"),
								[]any{alSym("call"), "rt_w2p_pool_dec_par_p", alSym("e")},
								[]any{
									alSym("$x9"),
									[]any{alSym("sz"), []any{alSym("$x6"), []any{alSym("and"), alSym("e"), -8}, 32}},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("arr")},
										alSym("ci"),
										8,
										0,
										5,
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("subv"),
												alSym("val"),
												[]any{alSym("call"), "rt_w2p_pool_dec_at", alSym("e"), alSym("off")},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_w2p_pmap_vec_put_chunk",
											alSym("out"),
											alSym("subv"),
											[]any{alSym("udiv"), []any{alSym("*"), alSym("ci"), alSym("n")}, alSym("nchunks")},
										},
									},
									[]any{alSym("$x23"), alSym("off"), alSym("sz")},
								},
							},
						},
						[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
					},
				},
				[]any{alSym("set!"), alSym("ci"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("ci"), alSym("nchunks")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("e"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("ci"), 8, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("e"), 5},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("subv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", alSym("e"), 0}}},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("arr")},
									alSym("ci"),
									8,
									0,
									5,
								},
								[]any{
									alSym("call-void"),
									"rt_w2p_pmap_vec_put_chunk",
									alSym("out"),
									alSym("subv"),
									[]any{alSym("udiv"), []any{alSym("*"), alSym("ci"), alSym("n")}, alSym("nchunks")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
				},
				[]any{alSym("call"), "rt_w2p_pool_rec_clear"},
				[]any{alSym("ret"), alSym("out")},
			},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (sub-part 17.1).
// local
func xaAirRtW2pPoolG17S1() any {
	return []any{alSym("$x9"), []any{alSym("is_list"), 0, alSym("n"), 0, alSym("wx"), []any{alSym("val->i64"), alSym("xs")}}, []any{
		alSym("if"),
		[]any{alSym("=="), []any{alSym("and"), alSym("wx"), 7}, 1},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("cur"), alSym("val"), alSym("xs")}},
			[]any{alSym("set!"), alSym("is_list"), 1},
			[]any{
				alSym("while"),
				[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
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
			[]any{alSym("=="), []any{alSym("and"), alSym("wx"), 7}, 5},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("sub"),
					[]any{
						alSym("and"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wx"), 5}},
							0,
						},
						248,
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("sub"), 104},
						[]any{alSym("=="), alSym("sub"), 136},
						[]any{alSym("=="), alSym("sub"), 56},
						[]any{alSym("=="), alSym("sub"), 88},
						[]any{alSym("=="), alSym("sub"), 184},
						[]any{alSym("=="), alSym("sub"), 248},
					},
					[]any{
						alSym("set!"),
						alSym("n"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wx"), 5}},
							8,
						},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
				},
			},
			[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
		},
	}, []any{alSym("if"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("ret"), alSym("init")}}, []any{alSym("impl"), []any{
		alSym("wasm32"),
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x2"),
					alSym("k0"),
					[]any{alSym("shr"), alSym("n"), 5},
					alSym("nchunks"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("k0"), 1},
						1,
						[]any{alSym("if"), []any{alSym(">"), alSym("k0"), 4096}, 4096, alSym("k0")},
					},
					alSym("c"),
					0,
					alSym("idx"),
					0,
				},
				[]any{alSym("cur"), alSym("val"), alSym("xs")},
				[]any{alSym("total"), alSym("val"), alSym("init")},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("c"), alSym("nchunks")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("hi"),
							alSym("i64"),
							[]any{
								alSym("udiv"),
								[]any{alSym("*"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
								alSym("nchunks"),
							},
						},
						[]any{alSym("cacc"), alSym("val"), alSym("init")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("idx"), alSym("hi")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("el"), alSym("val"), []any{nil}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("is_list"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("el"),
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
								},
								[]any{
									alSym("set!"),
									alSym("el"),
									[]any{alSym("call"), "rt_w2p_coll_elem", alSym("xs"), alSym("idx")},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("mv"),
										alSym("val"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
											[]any{alSym("call-clo"), alSym("map_fn"), alSym("el")},
											[]any{alSym("call"), "rt_w2p_wasm_call1", alSym("map_fn"), alSym("el")},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("cacc"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
										[]any{alSym("call-clo"), alSym("combine"), alSym("cacc"), alSym("mv")},
										[]any{alSym("call"), "rt_w2p_wasm_call2", alSym("combine"), alSym("cacc"), alSym("mv")},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("c"), 0},
						[]any{
							alSym("$x10"),
							alSym("total"),
							alSym("cacc"),
							alSym("total"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("call-clo"), alSym("combine"), alSym("total"), alSym("cacc")},
								[]any{alSym("call"), "rt_w2p_wasm_call2", alSym("combine"), alSym("total"), alSym("cacc")},
							},
						},
					},
				},
				[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
			},
			[]any{alSym("ret"), alSym("total")},
		},
	}, []any{alSym("portable"), []any{alSym("$x8"), []any{
		alSym("k0"),
		[]any{alSym("shr"), alSym("n"), 5},
		alSym("nchunks"),
		[]any{
			alSym("if"),
			[]any{alSym("<"), alSym("k0"), 1},
			1,
			[]any{alSym("if"), []any{alSym(">"), alSym("k0"), 4096}, 4096, alSym("k0")},
		},
		alSym("use_pool"),
		0,
		alSym("l0lk"),
		[]any{alSym("sym-addr"), "rt_pool_l0_lock"},
	}, []any{
		alSym("$x11"),
		[]any{
			alSym("and"),
			[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
			[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
			[]any{alSym(">="), alSym("nchunks"), 2},
			[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
		},
		[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
		[]any{alSym("call-void"), "rt_pool_ensure_init"},
		[]any{
			alSym("if"),
			[]any{
				alSym(">"),
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
					0,
				},
				0,
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
				[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
				[]any{
					alSym("$x11"),
					alSym("ok"),
					[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
					[]any{alSym("set!"), alSym("use_pool"), 1},
				},
			},
		},
	}, []any{alSym("$x12"), alSym("use_pool"), []any{
		alSym("let"),
		[]any{[]any{alSym("coll"), alSym("val"), alSym("xs")}},
		[]any{
			alSym("if"),
			[]any{alSym("!="), alSym("is_list"), 0},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("v"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
					[]any{alSym("c2"), alSym("val"), alSym("xs")},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
									8,
								},
							},
							[]any{
								alSym("tl"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
									16,
								},
							},
						},
						[]any{
							alSym("storex"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							alSym("i"),
							8,
							16,
							alSym("hd"),
						},
						[]any{alSym("set!"), alSym("c2"), alSym("tl")},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("set!"), alSym("coll"), alSym("v")},
			},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("ctx"),
				[]any{alSym("ptr->i64"), []any{alSym("alloca"), 24}},
				alSym("job"),
				[]any{alSym("call"), "rt_w2p_pool_prep_job", 4, alSym("nchunks"), alSym("l0lk")},
				alSym("in_a"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
				alSym("c"),
				0,
				alSym("prev"),
				0,
			},
			[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("ctx")}, 0, alSym("coll")},
			[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("ctx")}, 8, alSym("combine")},
			[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("ctx")}, 16, alSym("init")},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("ctx")},
			[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("job")}, 56, alSym("map_fn")},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("c"), alSym("nchunks")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("hi"),
							alSym("i64"),
							[]any{
								alSym("udiv"),
								[]any{alSym("*"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
								alSym("nchunks"),
							},
						},
					},
					[]any{
						alSym("storex"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("in_a")},
						alSym("c"),
						8,
						0,
						[]any{alSym("$x28"), alSym("prev"), 32, alSym("hi")},
					},
					[]any{alSym("set!"), alSym("prev"), alSym("hi")},
				},
				[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
			},
			[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("out_a"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
					alSym("mbytes"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48},
					alSym("local_out"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}},
					alSym("res_arr"),
					alSym("out_a"),
				},
				[]any{
					alSym("$x13"),
					alSym("mbytes"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("local_out")},
							[]any{alSym("i64->ptr"), alSym("out_a")},
							[]any{alSym("shl"), alSym("nchunks"), 3},
						},
						[]any{alSym("set!"), alSym("res_arr"), alSym("local_out")},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69656}},
						0,
						[]any{alSym("$x12"), alSym("mbytes"), alSym("job"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69664}},
						0,
						alSym("mbytes"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69672}},
						0,
						alSym("res_arr"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69680}},
						0,
						alSym("nchunks"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69688}},
						0,
						0,
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cvec"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("nchunks")},
						},
						[]any{alSym("$x2"), alSym("ci"), 0, alSym("errj"), -1},
						[]any{alSym("err_msg"), alSym("val"), []any{nil}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("ci"), alSym("nchunks")},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("=="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("res_arr"), []any{alSym("shl"), alSym("ci"), 3}},
										},
										0,
									},
									7,
								},
								3,
							},
							[]any{alSym("set!"), alSym("errj"), alSym("ci")},
							[]any{alSym("break")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("dv"),
									alSym("val"),
									[]any{
										alSym("call"),
										"rt_w2p_pool_dec_out",
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("res_arr")},
											alSym("ci"),
											8,
											0,
										},
										0,
									},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("res_arr")},
								alSym("ci"),
								8,
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69688}},
								0,
								[]any{alSym("+"), alSym("ci"), 1},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("cvec")}, 5},
									[]any{alSym("+"), 16, []any{alSym("*"), alSym("ci"), 8}},
								},
								[]any{alSym("val->i64"), alSym("dv")},
							},
						},
						[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("errj"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("$x12"),
								alSym("mbytes"),
								[]any{alSym("sys-void"), alSym("munmap"), alSym("job"), alSym("mbytes")},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("_clr"), alSym("i64"), []any{alSym("call"), "rt_w2p_pool_rec_clear"}}},
								[]any{alSym("set!"), alSym("_clr"), 0},
							},
						},
						[]any{
							alSym("set!"),
							alSym("err_msg"),
							[]any{
								alSym("call"),
								"rt_w2p_pfold_take_err",
								alSym("res_arr"),
								alSym("errj"),
								alSym("nchunks"),
								alSym("mbytes"),
								alSym("job"),
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("acc"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cvec")}, 5}},
									16,
								},
							},
							[]any{alSym("av2"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 2}},
							[]any{
								alSym("$x2"),
								alSym("k"),
								1,
								alSym("kend"),
								[]any{alSym("if"), []any{alSym("<"), alSym("errj"), 0}, alSym("nchunks"), alSym("errj")},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("kend")},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 16},
								[]any{alSym("val->i64"), alSym("acc")},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 24},
								[]any{
									alSym("val->i64"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cvec")}, 5}},
										alSym("k"),
										8,
										16,
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{alSym("call"), "rt_call_clo_task_vec", alSym("combine"), alSym("av2")},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("errj"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("emsg"),
										alSym("val"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("err_msg")}, 7}, 2},
											alSym("err_msg"),
											[]any{alSym("call"), "rt_b_format_sexp", alSym("err_msg")},
										},
									},
									[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}},
								},
								[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("emsg")},
								[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
							},
						},
						[]any{alSym("ret"), alSym("acc")},
					},
				},
			},
		},
	}}, []any{
		alSym("let"),
		[]any{
			[]any{alSym("$x2"), alSym("c"), 0, alSym("idx"), 0},
			[]any{alSym("cur"), alSym("val"), alSym("xs")},
			[]any{alSym("total"), alSym("val"), alSym("init")},
			[]any{alSym("av1"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
			[]any{alSym("av2"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 2}},
		},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("c"), alSym("nchunks")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("hi"),
						alSym("i64"),
						[]any{
							alSym("udiv"),
							[]any{alSym("*"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
							alSym("nchunks"),
						},
					},
					[]any{alSym("cacc"), alSym("val"), alSym("init")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("idx"), alSym("hi")},
					[]any{alSym("call-void"), "rt_w1s_sb_tick"},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("el"), alSym("val"), []any{nil}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("is_list"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("el"),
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
							},
							[]any{
								alSym("set!"),
								alSym("el"),
								[]any{alSym("call"), "rt_w2p_coll_elem", alSym("xs"), alSym("idx")},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av1")}, 5}, 16},
							[]any{alSym("val->i64"), alSym("el")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("mv"),
									alSym("val"),
									[]any{alSym("call"), "rt_call_clo_task_vec", alSym("map_fn"), alSym("av1")},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 16},
								[]any{alSym("val->i64"), alSym("cacc")},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 24},
								[]any{alSym("val->i64"), alSym("mv")},
							},
							[]any{
								alSym("set!"),
								alSym("cacc"),
								[]any{alSym("call"), "rt_call_clo_task_vec", alSym("combine"), alSym("av2")},
							},
						},
					},
					[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("c"), 0},
					[]any{alSym("set!"), alSym("total"), alSym("cacc")},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 16},
							[]any{alSym("val->i64"), alSym("total")},
						},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 24},
							[]any{alSym("val->i64"), alSym("cacc")},
						},
						[]any{
							alSym("set!"),
							alSym("total"),
							[]any{alSym("call"), "rt_call_clo_task_vec", alSym("combine"), alSym("av2")},
						},
					},
				},
			},
			[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
		},
		[]any{alSym("ret"), alSym("total")},
	}}}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 17).
// local
func xaAirRtW2pPoolG17() any {
	return []any{
		append(
			[]any{
				alSym("routine"),
				"rt_b_pfold",
				[]any{
					[]any{alSym("map_fn"), alSym("val")},
					[]any{alSym("combine"), alSym("val")},
					[]any{alSym("init"), alSym("val")},
					[]any{alSym("xs"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
			},
			[]any{
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("map_fn")}, 7}, 4},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("combine")}, 7}, 4},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_notfn"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("impl"),
					[]any{alSym("wasm32"), []any{alSym("progn")}},
					[]any{
						alSym("portable"),
						[]any{
							alSym("call-void"),
							"rt_ext_bytes_prescan_no_host",
							[]any{alSym("val->i64"), alSym("map_fn")},
						},
						[]any{
							alSym("call-void"),
							"rt_ext_bytes_prescan_no_host",
							[]any{alSym("val->i64"), alSym("combine")},
						},
						[]any{
							alSym("call-void"),
							"rt_ext_bytes_prescan_no_host",
							[]any{alSym("val->i64"), alSym("init")},
						},
						[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", []any{alSym("val->i64"), alSym("xs")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("val->i64"), alSym("xs")}, 7},
					[]any{alSym("ret"), alSym("init")},
				},
				xaAirRtW2pPoolG17S1(),
			},
		),
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 18).
// local
func xaAirRtW2pPoolG18() any {
	return []any{[]any{alSym("routine"), "rt_b_par_run", []any{[]any{alSym("thunks"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{alSym("let"), []any{[]any{alSym("wt"), alSym("i64"), []any{alSym("val->i64"), alSym("thunks")}}}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wt"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wt"), 5}},
						0,
					},
					248,
				},
				104,
			},
		},
		[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
	}, []any{
		alSym("impl"),
		[]any{alSym("wasm32"), []any{alSym("progn")}},
		[]any{alSym("portable"), []any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", alSym("wt")}},
	}, []any{alSym("$x9"), []any{
		alSym("n"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wt"), 5}},
			8,
		},
		alSym("i"),
		0,
	}, []any{
		alSym("while"),
		[]any{alSym("<"), alSym("i"), alSym("n")},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("th"),
					alSym("val"),
					[]any{
						alSym("loadx"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
						alSym("i"),
						8,
						16,
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("th")}, 7}, 4},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_notfn"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("n"), 0},
		[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 0}},
	}, []any{alSym("impl"), []any{
		alSym("wasm32"),
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
				[]any{alSym("k"), alSym("i64"), 0},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("k"), alSym("n")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("th"),
							alSym("val"),
							[]any{
								alSym("loadx"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
								alSym("k"),
								8,
								16,
							},
						},
						[]any{
							alSym("rv"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("call-clo"), alSym("th")},
								[]any{alSym("call"), "rt_w2p_wasm_call0", alSym("th")},
							},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_rem_slot",
						[]any{
							alSym("+"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
							[]any{alSym("+"), 16, []any{alSym("shl"), alSym("k"), 3}},
						},
						[]any{alSym("val->i64"), alSym("rv")},
					},
				},
				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
			},
			[]any{alSym("ret"), alSym("out")},
		},
	}, []any{alSym("portable"), []any{alSym("if"), []any{
		alSym("and"),
		[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		[]any{alSym(">"), alSym("n"), 1},
		[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
	}, []any{alSym("if"), []any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2}, []any{
		alSym("$x9"),
		[]any{alSym("l0lk"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
		[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
		[]any{alSym("call-void"), "rt_pool_ensure_init"},
		[]any{
			alSym("if"),
			[]any{
				alSym(">"),
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
					0,
				},
				0,
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
				[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
				[]any{
					alSym("$x11"),
					alSym("ok"),
					[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("job"),
							[]any{alSym("call"), "rt_w2p_pool_prep_job", 1, alSym("n"), alSym("l0lk")},
							alSym("in_a"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
							alSym("k"),
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("n")},
							[]any{
								alSym("storex"),
								alSym("val"),
								[]any{alSym("i64->ptr"), alSym("in_a")},
								alSym("k"),
								8,
								0,
								[]any{
									alSym("loadx"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
									alSym("k"),
									8,
									16,
								},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("out_a"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
								alSym("mbytes"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48},
								alSym("local_out"),
								[]any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}},
								alSym("res_arr"),
								alSym("out_a"),
							},
							[]any{
								alSym("$x13"),
								alSym("mbytes"),
								[]any{
									alSym("progn"),
									[]any{alSym("memcpy"), []any{alSym("i64->ptr"), alSym("local_out")}, []any{alSym("i64->ptr"), alSym("out_a")}, []any{alSym("shl"), alSym("n"), 3}},
									[]any{alSym("set!"), alSym("res_arr"), alSym("local_out")},
								},
							},
							[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
							[]any{
								alSym("call-void"),
								"rt_w2p_pool_check_traps",
								alSym("res_arr"),
								alSym("n"),
								[]any{alSym("$x12"), alSym("mbytes"), 1, 0},
								alSym("job"),
								0,
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69656}},
									0,
									[]any{alSym("$x12"), alSym("mbytes"), alSym("job"), 0},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69664}},
									0,
									alSym("mbytes"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69672}},
									0,
									alSym("res_arr"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69680}},
									0,
									alSym("n"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69688}},
									0,
									0,
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
									[]any{alSym("m"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("m"), alSym("n")},
									[]any{alSym("let"), []any{[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", []any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("res_arr")}, alSym("m"), 8, 0}, 0}}}, []any{alSym("storex"), alSym("i64"), []any{alSym("i64->ptr"), alSym("res_arr")}, alSym("m"), 8, 0, 0}, []any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69688}}, 0, []any{alSym("+"), alSym("m"), 1}}, []any{alSym("call-void"), "rt_rem_slot", []any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5}, []any{alSym("+"), 16, []any{alSym("*"), alSym("m"), 8}}}, []any{alSym("val->i64"), alSym("dv")}}},
									[]any{alSym("set!"), alSym("m"), []any{alSym("+"), alSym("m"), 1}},
								},
								[]any{
									alSym("$x12"),
									alSym("mbytes"),
									[]any{alSym("sys-void"), alSym("munmap"), alSym("job"), alSym("mbytes")},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69656}}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69664}}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69672}}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69680}}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69688}}, 0, 0},
								},
								[]any{alSym("ret"), alSym("out")},
							},
						},
					},
				},
			},
		},
	}, []any{
		alSym("if"),
		[]any{
			alSym("and"),
			[]any{
				alSym("=="),
				[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69632}, 0},
				0,
			},
			[]any{alSym("<="), alSym("n"), 16},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("l1lk"), []any{alSym("sym-addr"), "rt_pool_l1_lock"}},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
				[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l1lk")}, 0, 0, 1},
				[]any{
					alSym("$x11"),
					alSym("ok"),
					[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 8},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("j1"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_l1_inline_job"}},
							[]any{alSym("j1p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("j1")}},
							[]any{
								alSym("$x2"),
								alSym("in_a"),
								[]any{alSym("+"), alSym("j1"), 64},
								alSym("out_a"),
								[]any{alSym("+"), alSym("j1"), 192},
								alSym("save_buf"),
								[]any{alSym("ptr->i64"), []any{alSym("alloca"), 3088}},
								alSym("local_out"),
								[]any{alSym("ptr->i64"), []any{alSym("alloca"), 128}},
								alSym("k"),
								0,
							},
						},
						[]any{
							alSym("$x3"),
							alSym("j1p"),
							0,
							1,
							8,
							alSym("n"),
							16,
							0,
							24,
							0,
							32,
							alSym("in_a"),
							40,
							alSym("out_a"),
							48,
							0,
						},
						[]any{alSym("store"), alSym("val"), alSym("j1p"), 56, []any{nil}},
						[]any{
							alSym("memset"),
							[]any{alSym("i64->ptr"), alSym("out_a")},
							[]any{alSym("trunc"), alSym("i8"), 0},
							[]any{alSym("shl"), alSym("n"), 3},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("n")},
							[]any{
								alSym("storex"),
								alSym("val"),
								[]any{alSym("i64->ptr"), alSym("in_a")},
								alSym("k"),
								8,
								0,
								[]any{
									alSym("loadx"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
									alSym("k"),
									8,
									16,
								},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("call-void"), "rt_w2p_pool_enter_steal", alSym("save_buf"), 1},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_done"}},
							0,
							0,
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
							0,
							alSym("j1"),
						},
						[]any{
							alSym("xadd"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
							0,
							1,
						},
						[]any{
							alSym("sys-void"),
							alSym("futex"),
							[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
							129,
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
								0,
							},
							0,
							0,
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("idx"),
									[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j1")}, 16, 1},
								},
								[]any{alSym("if"), []any{alSym("u>="), alSym("idx"), alSym("n")}, []any{alSym("break")}},
								[]any{alSym("call-void"), "rt_pool_exec_task", alSym("j1"), alSym("idx")},
								[]any{
									alSym("$x9"),
									[]any{alSym("p1"), []any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_done"}}, 0, 1}},
									[]any{alSym("if"), []any{alSym("u>="), []any{alSym("+"), alSym("p1"), 1}, alSym("n")}, []any{alSym("sys-void"), alSym("futex"), []any{alSym("sym-addr"), "rt_pool_l1_done"}, 129, 2147483647, 0, 0, 0}},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("d"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_done"}}, 0},
								},
								[]any{alSym("if"), []any{alSym("u>="), alSym("d"), alSym("n")}, []any{alSym("break")}},
								[]any{
									alSym("sys-void"),
									alSym("futex"),
									[]any{alSym("sym-addr"), "rt_pool_l1_done"},
									128,
									alSym("d"),
									0,
									0,
									0,
								},
							},
						},
						[]any{
							alSym("xchg"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
							0,
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("h"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_helpers"}}, 0},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("h"), 0}, []any{alSym("break")}},
								[]any{
									alSym("sys-void"),
									alSym("futex"),
									[]any{alSym("sym-addr"), "rt_pool_l1_helpers"},
									128,
									alSym("h"),
									0,
									0,
									0,
								},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_pool_exit_steal", alSym("save_buf")},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("local_out")},
							[]any{alSym("i64->ptr"), alSym("out_a")},
							[]any{alSym("shl"), alSym("n"), 3},
						},
						[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 8},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("l1lk")},
						[]any{alSym("call-void"), "rt_w2p_pool_check_traps", alSym("local_out"), alSym("n"), 0, 0, 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69656}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69664}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69672}},
								0,
								alSym("local_out"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69680}},
								0,
								alSym("n"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69688}},
								0,
								0,
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
								[]any{alSym("m"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("m"), alSym("n")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", []any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("local_out")}, alSym("m"), 8, 0}, 0}}},
									[]any{alSym("storex"), alSym("i64"), []any{alSym("i64->ptr"), alSym("local_out")}, alSym("m"), 8, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69688}}, 0, []any{alSym("+"), alSym("m"), 1}},
									[]any{alSym("call-void"), "rt_rem_slot", []any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5}, []any{alSym("+"), 16, []any{alSym("*"), alSym("m"), 8}}}, []any{alSym("val->i64"), alSym("dv")}},
								},
								[]any{alSym("set!"), alSym("m"), []any{alSym("+"), alSym("m"), 1}},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69672}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69680}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69688}},
									0,
									0,
								},
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
	}}}, []any{
		alSym("let"),
		[]any{
			[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
			[]any{alSym("k"), alSym("i64"), 0},
		},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("k"), alSym("n")},
			[]any{alSym("call-void"), "rt_w1s_sb_tick"},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("th"),
						alSym("val"),
						[]any{
							alSym("loadx"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
							alSym("k"),
							8,
							16,
						},
					},
					[]any{alSym("rv"), alSym("val"), []any{alSym("call"), "rt_call_clo_task", alSym("th"), 0, 0}},
				},
				[]any{
					alSym("call-void"),
					"rt_rem_slot",
					[]any{
						alSym("+"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
						[]any{alSym("+"), 16, []any{alSym("*"), alSym("k"), 8}},
					},
					[]any{alSym("val->i64"), alSym("rv")},
				},
			},
			[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
		},
		[]any{alSym("ret"), alSym("out")},
	}}}}}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 19).
// local
func xaAirRtW2pPoolG19() any {
	return []any{[]any{alSym("routine"), "rt_b_future", []any{[]any{alSym("thunk"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("thunk")}, 7}, 4},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_err_notfn"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{alSym("impl"), []any{
		alSym("wasm32"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}}},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, 6320},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 16, 1},
			[]any{
				alSym("call-void"),
				"rt_rem_slot",
				[]any{alSym("+"), alSym("fp"), 8},
				[]any{alSym("val->i64"), alSym("thunk")},
			},
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("fp"), 5}}},
		},
	}, []any{
		alSym("portable"),
		[]any{
			alSym("call-void"),
			"rt_ext_bytes_prescan_no_host",
			[]any{alSym("val->i64"), alSym("thunk")},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("!="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}}},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, 6320},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 16, 1},
				[]any{
					alSym("call-void"),
					"rt_rem_slot",
					[]any{alSym("+"), alSym("fp"), 8},
					[]any{alSym("val->i64"), alSym("thunk")},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("fp"), 5}}},
			},
		},
		[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
		[]any{alSym("call-void"), "rt_pool_ensure_init"},
		[]any{
			alSym("$x13"),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
				0,
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}}},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, 6320},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 16, 1},
				[]any{
					alSym("call-void"),
					"rt_rem_slot",
					[]any{alSym("+"), alSym("fp"), 8},
					[]any{alSym("val->i64"), alSym("thunk")},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("fp"), 5}}},
			},
		},
		[]any{alSym("call-void"), "rt_w2p_fut_gc_pressure"},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("fp0"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}},
				[]any{
					alSym("fval"),
					alSym("val"),
					[]any{alSym("i64->val"), []any{alSym("or"), alSym("fp0"), 5}},
				},
			},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp0")}, 0, 6320},
			[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("fp0")}, 8, []any{nil}},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp0")}, 16, 1},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("cp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunk")}, 4}},
					},
					[]any{
						alSym("$x2"),
						alSym("fn_p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
						alSym("ar"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 16},
						alSym("nenv"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 24},
					},
					[]any{alSym("sv"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 32}},
					[]any{alSym("env_msg"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym(">"), alSym("nenv"), 0},
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("sv")}, 7},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("acc"), alSym("val"), []any{nil}},
							[]any{alSym("i"), alSym("i64"), []any{alSym("-"), alSym("nenv"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">="), alSym("i"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ev"),
										alSym("val"),
										[]any{
											alSym("loadx"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunk")}, 4}},
											alSym("i"),
											8,
											40,
										},
									},
								},
								[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("ev"), alSym("acc")}},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
						},
						[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("sv"), alSym("acc")}},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("em"), alSym("i64")}, []any{alSym("es"), alSym("i64")}},
							[]any{alSym("call"), "rt_w2p_xfer_pack", alSym("acc")},
							[]any{alSym("$x13"), alSym("em"), []any{alSym("call-void"), "rt_w2p_xfer_raise", alSym("es")}},
							[]any{alSym("set!"), alSym("env_msg"), alSym("em")},
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("blk"), []any{alSym("call"), "rt_w2p_msg_alloc", 0}},
					[]any{
						alSym("$x13"),
						alSym("blk"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("$x12"),
								alSym("env_msg"),
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("env_msg")},
							},
							[]any{alSym("call-void"), "rt_gc_oom"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}}},
						[]any{
							alSym("$x3"),
							alSym("bp"),
							0,
							0,
							8,
							alSym("fn_p"),
							16,
							alSym("ar"),
							24,
							alSym("nenv"),
							32,
							alSym("env_msg"),
							40,
							0,
							48,
							[]any{alSym("tc-load"), alSym("base")},
							56,
							2,
							64,
							0,
							72,
							0,
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("wreg"),
							[]any{
								alSym("call"),
								"rt_w1s_fut_weak_reg",
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("fval")}, 5},
								alSym("blk"),
								0,
							},
							alSym("flk"),
							[]any{alSym("sym-addr"), "rt_pool_fut_lock"},
							alSym("pushed"),
							0,
						},
						[]any{
							alSym("$x12"),
							alSym("wreg"),
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
								[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("ring"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
											0,
										},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("=="), alSym("ring"), 0},
										[]any{alSym("set!"), alSym("ring"), []any{alSym("call"), "rt_perm_alloc_try", 2048}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("ring"), 0},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
												0,
												alSym("ring"),
											},
										},
									},
									[]any{
										alSym("$x12"),
										alSym("ring"),
										[]any{
											alSym("$x8"),
											[]any{
												alSym("hd"),
												[]any{alSym("$x6"), []any{alSym("sym-addr"), "rt_pool_fut_head"}, 0},
												alSym("tl"),
												[]any{alSym("$x6"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}, 0},
											},
											[]any{
												alSym("$x11"),
												[]any{alSym("<"), []any{alSym("-"), alSym("tl"), alSym("hd")}, 256},
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("ring")},
													[]any{alSym("and"), alSym("tl"), 255},
													8,
													0,
													alSym("blk"),
												},
												[]any{
													alSym("store-rel"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}},
													0,
													[]any{alSym("+"), alSym("tl"), 1},
												},
												[]any{alSym("set!"), alSym("pushed"), 1},
											},
										},
									},
								},
								[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
							},
						},
						[]any{
							alSym("$x12"),
							alSym("pushed"),
							[]any{
								alSym("progn"),
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fval")}, 5}},
									16,
									alSym("blk"),
								},
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
									0,
									1,
								},
								[]any{
									alSym("sys-void"),
									alSym("futex"),
									[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
									129,
									1,
									0,
									0,
									0,
								},
								[]any{alSym("ret"), alSym("fval")},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("wreg"), 0},
									[]any{alSym("call-void"), "rt_w1s_fut_weak_unreg", alSym("blk")},
								},
								[]any{
									alSym("$x3"),
									[]any{alSym("i64->ptr"), alSym("blk")},
									8,
									[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
									16,
									0,
								},
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("blk")},
								[]any{
									alSym("$x12"),
									alSym("env_msg"),
									[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("env_msg")},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fval")}, 5}}},
									[]any{
										alSym("call-void"),
										"rt_rem_slot",
										[]any{alSym("+"), alSym("fp"), 8},
										[]any{alSym("val->i64"), alSym("thunk")},
									},
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 16, 1},
									[]any{alSym("ret"), alSym("fval")},
								},
							},
						},
					},
				},
			},
		},
	}}}, []any{
		alSym("routine"),
		"rt_b_futurep",
		[]any{[]any{alSym("x"), alSym("val")}},
		alSym("val"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("and"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							0,
						},
						248,
					},
					176,
				},
				[]any{alSym("ret"), []any{alSym("true")}},
			},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_fut_gc_pressure",
		nil,
		alSym("->"),
		nil,
		[]any{
			alSym("$x9"),
			[]any{
				alSym("tab"),
				[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69720}, 0},
				alSym("sb"),
				[]any{alSym("tc-load"), alSym("sandbox")},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("tab"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("flen"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
					alSym("fhd"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 24},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("sb"), 1},
						[]any{alSym("!="), alSym("sb"), 2},
						[]any{alSym(">="), alSym("flen"), 64},
						[]any{alSym(">="), alSym("flen"), []any{alSym("shl"), []any{alSym("shr"), alSym("fhd"), 32}, 1}},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("tc-store"), alSym("is-major"), 1},
						[]any{alSym("call-void"), "rt_gc_entry"},
					},
				},
			},
		},
		[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", []any{alSym("tc-load"), alSym("base")}},
	}, []any{
		alSym("routine"),
		"rt_w2p_hold_gc_pressure",
		nil,
		alSym("->"),
		nil,
		[]any{
			alSym("let"),
			[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 1}, []any{alSym("!="), alSym("sb"), 2}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("stats"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69704}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>="), []any{alSym("load"), alSym("i64"), alSym("stats"), 0}, 134217728},
							[]any{alSym("u>="), []any{alSym("load"), alSym("i64"), alSym("stats"), 8}, 256},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("tc-store"), alSym("is-major"), 1},
							[]any{alSym("call-void"), "rt_gc_entry"},
						},
					},
				},
			},
		},
		[]any{alSym("tailcall"), "rt_w2p_fut_gc_pressure"},
	}, []any{
		alSym("routine"),
		"rt_w2p_fut_can_cache",
		[]any{[]any{alSym("$x7"), alSym("fobj"), alSym("blk")}},
		alSym("i64"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x12"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69632}, 0},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("blk"), 0},
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 48},
							alSym("tc"),
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 64}},
								0,
							},
							0,
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
					[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("ns"), 0},
							[]any{alSym("u>="), alSym("fobj"), alSym("ns")},
							[]any{alSym("u<"), alSym("fobj"), alSym("ne")},
						},
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("os"), 0},
							[]any{alSym("u>="), alSym("fobj"), alSym("os")},
							[]any{alSym("u<"), alSym("fobj"), alSym("oe")},
						},
					},
					[]any{alSym("ret"), 1},
				},
			},
			[]any{alSym("ret"), 0},
		},
	}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 20).
// local
func xaAirRtW2pPoolG20() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w2p_fut_cache_and_free",
		[]any{
			[]any{alSym("fut"), alSym("val")},
			[]any{alSym("res"), alSym("val")},
			[]any{alSym("$x7"), alSym("blk"), alSym("is_err")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("fobj0"),
					alSym("i64"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5},
				},
			},
			[]any{
				alSym("$x13"),
				[]any{alSym("call"), "rt_w2p_fut_can_cache", alSym("fobj0"), alSym("blk")},
				[]any{alSym("ret"), alSym("res")},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("flk"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}, alSym("freed"), 0},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
				[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("fobj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fobj")}, 16},
								alSym("blk"),
							},
							[]any{
								alSym("=="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 64}},
									0,
								},
								0,
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), alSym("fobj"), 8},
								[]any{alSym("val->i64"), alSym("res")},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("fobj")},
								16,
								[]any{alSym("if"), []any{alSym("=="), alSym("is_err"), 0}, 0, 2},
							},
							[]any{alSym("set!"), alSym("freed"), 1},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("freed"), 0},
					[]any{alSym("call-void"), "rt_w1s_fut_weak_unreg", alSym("blk")},
					[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
				},
				[]any{alSym("ret"), alSym("res")},
			},
		},
	}, []any{alSym("routine"), "rt_b_force", []any{[]any{alSym("fut"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{alSym("impl"), []any{
		alSym("wasm32"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("fut")}}},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						176,
					},
				},
				[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_not_fut"}},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("st"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
						16,
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("st"), 0},
					[]any{
						alSym("ret"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							8,
						},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), alSym("st"), 2},
					[]any{
						alSym("call-void"),
						"rt_fatal_str",
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							8,
						},
					},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("th"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("rv"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("call-clo"), alSym("th")},
								[]any{alSym("call"), "rt_w2p_wasm_call0", alSym("th")},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("fobj"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5},
							alSym("ns"),
							[]any{alSym("tc-load"), alSym("nursery-start")},
							alSym("ne"),
							[]any{alSym("tc-load"), alSym("nursery-end")},
							alSym("os"),
							[]any{alSym("tc-load"), alSym("old-start")},
							alSym("oe"),
							[]any{alSym("tc-load"), alSym("old-end")},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("or"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ns"), 0},
									[]any{alSym("u>="), alSym("fobj"), alSym("ns")},
									[]any{alSym("u<"), alSym("fobj"), alSym("ne")},
								},
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("os"), 0},
									[]any{alSym("u>="), alSym("fobj"), alSym("os")},
									[]any{alSym("u<"), alSym("fobj"), alSym("oe")},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), alSym("fobj"), 8},
								[]any{alSym("val->i64"), alSym("rv")},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fobj")}, 16, 0},
						},
					},
					[]any{alSym("ret"), alSym("rv")},
				},
			},
		},
	}, []any{alSym("portable"), []any{alSym("call-void"), "rt_w2p_fut_drain_dead", []any{alSym("tc-load"), alSym("base")}}, []any{alSym("let"), []any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("fut")}}}, []any{
		alSym("$x11"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
						0,
					},
					248,
				},
				176,
			},
		},
		[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_not_fut"}},
		[]any{alSym("ret"), []any{nil}},
	}, []any{
		alSym("let"),
		[]any{
			[]any{
				alSym("st"),
				alSym("i64"),
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
					16,
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("st"), 0},
			[]any{
				alSym("ret"),
				[]any{
					alSym("load"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
					8,
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("st"), 2},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
				[]any{
					alSym("store"),
					alSym("val"),
					alSym("av"),
					0,
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
						8,
					},
				},
				[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("st"), 1},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("th"),
						alSym("val"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							8,
						},
					},
					[]any{alSym("rv"), alSym("val"), []any{alSym("call"), "rt_call_clo_task", alSym("th"), 0, 0}},
					[]any{
						alSym("fobj0"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5},
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("call"), "rt_w2p_fut_can_cache", alSym("fobj0"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("flk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}}},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
						[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fobj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fobj")}, 16},
									1,
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("call-void"),
										"rt_rem_slot",
										[]any{alSym("+"), alSym("fobj"), 8},
										[]any{alSym("val->i64"), alSym("rv")},
									},
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fobj")}, 16, 0},
								},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
					},
				},
				[]any{alSym("ret"), alSym("rv")},
			},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("blk"),
				alSym("st"),
				alSym("bst"),
				[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0},
			},
			[]any{
				alSym("$x13"),
				alSym("bst"),
				[]any{
					alSym("progn"),
					[]any{
						alSym("$x11"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_sb_fut"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
						[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 0, 1},
						[]any{
							alSym("if"),
							alSym("ok"),
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("saved_sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
									[]any{alSym("rv"), alSym("val"), []any{nil}},
								},
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 56}},
									0,
									1,
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("saved_sb"), 3},
									[]any{
										alSym("$x8"),
										[]any{
											alSym("tc"),
											[]any{alSym("tc-load"), alSym("base")},
											alSym("prev_blk"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
												0,
											},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("blk")},
											72,
											alSym("prev_blk"),
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
											0,
											alSym("blk"),
										},
										[]any{
											alSym("set!"),
											alSym("rv"),
											[]any{alSym("call"), "rt_w2p_exec_future_inline_try", alSym("blk"), alSym("prev_blk")},
										},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("tc-store"), alSym("sandbox"), 0},
										[]any{alSym("set!"), alSym("rv"), []any{alSym("call"), "rt_pool_exec_future", alSym("blk")}},
										[]any{alSym("tc-store"), alSym("sandbox"), alSym("saved_sb")},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0},
										3,
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("err_v"),
												alSym("val"),
												[]any{alSym("call"), "rt_w2p_pool_dec_out", []any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40}, 1},
											},
											[]any{
												alSym("emsg"),
												alSym("val"),
												[]any{alSym("if"), []any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("err_v")}, 7}, 2}, alSym("err_v"), []any{alSym("call"), "rt_b_format_sexp", alSym("err_v")}},
											},
										},
										[]any{alSym("call"), "rt_w2p_fut_cache_and_free", alSym("fut"), alSym("emsg"), alSym("blk"), 1},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
											[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("emsg")},
											[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("dv"),
											alSym("val"),
											[]any{
												alSym("call"),
												"rt_w2p_pool_dec_out",
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40},
												1,
											},
										},
									},
									[]any{
										alSym("tailcall"),
										"rt_w2p_fut_cache_and_free",
										alSym("fut"),
										alSym("dv"),
										alSym("blk"),
										0,
									},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), 1, 1},
				[]any{
					alSym("set!"),
					alSym("bst"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("bst"), 2}, []any{alSym("=="), alSym("bst"), 3}},
					[]any{alSym("break")},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_sb_fut"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 128, alSym("bst"), 0, 0, 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("enc"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("bst"), 2},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", alSym("enc"), 1}}},
						[]any{
							alSym("tailcall"),
							"rt_w2p_fut_cache_and_free",
							alSym("fut"),
							alSym("dv"),
							alSym("blk"),
							0,
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("err_msg"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2p_pool_dec_out", alSym("enc"), 1},
						},
						[]any{
							alSym("emsg"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("err_msg")}, 7}, 2},
								alSym("err_msg"),
								[]any{alSym("call"), "rt_b_format_sexp", alSym("err_msg")},
							},
						},
					},
					[]any{alSym("call"), "rt_w2p_fut_cache_and_free", alSym("fut"), alSym("emsg"), alSym("blk"), 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
						[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("emsg")},
						[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
			},
		},
	}}}}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 21).
// local
func xaAirRtW2pPoolG21() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_wasm_arena_save",
			[]any{[]any{alSym("sbuf"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("$x11"),
						[]any{alSym("=="), alSym("sbuf"), 0},
						[]any{alSym("call-void"), "rt_w2p_wasm_arena_unwind", 0},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("tc"),
							[]any{alSym("tc-load"), alSym("base")},
							alSym("d"),
							[]any{alSym("tc-load"), alSym("arena-depth")},
							alSym("cd"),
							[]any{alSym("if"), []any{alSym("u>"), alSym("d"), 64}, 64, alSym("d")},
						},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("sbuf")},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 70088}, 0},
							8,
							alSym("cd"),
							16,
							[]any{alSym("tc-load"), alSym("arena-base")},
							24,
							[]any{
								alSym("+"),
								[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
								[]any{alSym("tc-load"), alSym("gc-major-cnt")},
							},
							32,
							[]any{alSym("tc-load"), alSym("arena-epoch")},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), 40}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
							[]any{alSym("shl"), alSym("cd"), 5},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("cd"), 1},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), 2088}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 72192}},
								[]any{alSym("shl"), alSym("cd"), 3},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70088}},
							0,
							alSym("sbuf"),
						},
						[]any{alSym("tc-store"), alSym("arena-depth"), 0},
						[]any{alSym("tc-store"), alSym("arena-base"), 0},
						[]any{alSym("tc-store"), alSym("arena-epoch"), 0},
						[]any{alSym("ret")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_wasm_arena_restore",
			[]any{[]any{alSym("sbuf"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("$x8"),
						[]any{
							alSym("tc"),
							[]any{alSym("tc-load"), alSym("base")},
							alSym("prev"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sbuf")}, 0},
							alSym("cd"),
							[]any{alSym("$x6"), alSym("sbuf"), 8},
							alSym("abase"),
							[]any{alSym("$x6"), alSym("sbuf"), 16},
							alSym("ep0"),
							[]any{alSym("$x6"), alSym("sbuf"), 24},
							alSym("aep"),
							[]any{alSym("$x6"), alSym("sbuf"), 32},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70088}},
							0,
							alSym("prev"),
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), 40}},
							[]any{alSym("shl"), alSym("cd"), 5},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("cd"), 1},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 72192}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), 2088}},
								[]any{alSym("shl"), alSym("cd"), 3},
							},
						},
						[]any{alSym("tc-store"), alSym("arena-depth"), alSym("cd")},
						[]any{alSym("tc-store"), alSym("arena-epoch"), alSym("aep")},
						[]any{
							alSym("$x13"),
							alSym("cd"),
							[]any{alSym("progn"), []any{alSym("tc-store"), alSym("arena-base"), 0}, []any{alSym("ret")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("+"),
									[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
									[]any{alSym("tc-load"), alSym("gc-major-cnt")},
								},
								alSym("ep0"),
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("ns"), []any{alSym("tc-load"), alSym("nursery-start")}, alSym("i"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("cd")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("+"), alSym("tc"), 63424}, []any{alSym("shl"), alSym("i"), 5}},
										},
										0,
										alSym("ns"),
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{alSym("tc-store"), alSym("arena-base"), alSym("ns")},
							},
							[]any{alSym("tc-store"), alSym("arena-base"), alSym("abase")},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("top"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), alSym("tc"), 63424},
									[]any{alSym("shl"), []any{alSym("-"), alSym("cd"), 1}, 5},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("top")},
								16,
								[]any{alSym("or"), []any{alSym("$x6"), alSym("top"), 16}, 1},
							},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_wasm_arena_unwind",
			[]any{[]any{alSym("limit_ssp"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("$x8"),
						[]any{
							alSym("tc"),
							[]any{alSym("tc-load"), alSym("base")},
							alSym("node"),
							[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 70088}, 0},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("node"), 0},
								[]any{alSym("u<"), alSym("node"), alSym("limit_ssp")},
							},
							[]any{alSym("call-void"), "rt_w2p_wasm_arena_restore", alSym("node")},
							[]any{
								alSym("set!"),
								alSym("node"),
								[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 70088}, 0},
							},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_wasm_call0",
			[]any{[]any{alSym("th"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("$x9"),
						[]any{alSym("sbuf"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 2600}}},
						[]any{alSym("call-void"), "rt_w2p_wasm_arena_save", alSym("sbuf")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("res"), alSym("val"), []any{alSym("call-clo"), alSym("th")}}},
							[]any{alSym("call-void"), "rt_w2p_wasm_arena_restore", alSym("sbuf")},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), []any{nil}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_wasm_call1",
			[]any{[]any{alSym("fn"), alSym("val")}, []any{alSym("a"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("$x9"),
						[]any{alSym("sbuf"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 2600}}},
						[]any{alSym("call-void"), "rt_w2p_wasm_arena_save", alSym("sbuf")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("res"), alSym("val"), []any{alSym("call-clo"), alSym("fn"), alSym("a")}}},
							[]any{alSym("call-void"), "rt_w2p_wasm_arena_restore", alSym("sbuf")},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), []any{nil}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_wasm_call2",
			[]any{
				[]any{alSym("fn"), alSym("val")},
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("$x9"),
						[]any{alSym("sbuf"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 2600}}},
						[]any{alSym("call-void"), "rt_w2p_wasm_arena_save", alSym("sbuf")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("res"), alSym("val"), []any{alSym("call-clo"), alSym("fn"), alSym("a"), alSym("b")}}},
							[]any{alSym("call-void"), "rt_w2p_wasm_arena_restore", alSym("sbuf")},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), []any{nil}}},
			},
		},
	}
}

// Raw compact work-stealing pool routine group for w2_par_pool.
// local
func xaAirRtW2pPoolRaw() any {
	return append(
		xaAirRtW2pPoolG1(),
		append(
			xaAirRtW2pPoolG2(),
			append(
				xaAirRtW2pPoolG3(),
				append(
					xaAirRtW2pPoolG4(),
					append(
						xaAirRtW2pPoolG5(),
						append(
							xaAirRtW2pPoolG6(),
							append(
								xaAirRtW2pPoolG7(),
								append(
									xaAirRtW2pPoolG8(),
									append(
										xaAirRtW2pPoolG9(),
										append(
											xaAirRtW2pPoolG10(),
											append(
												xaAirRtW2pPoolG11(),
												append(
													xaAirRtW2pPoolG12(),
													append(
														xaAirRtW2pPoolG13(),
														append(
															xaAirRtW2pPoolG14(),
															append(
																xaAirRtW2pPoolG15(),
																append(
																	xaAirRtW2pPoolG16(),
																	append(
																		xaAirRtW2pPoolG17(),
																		append(
																			xaAirRtW2pPoolG18(),
																			append(xaAirRtW2pPoolG19(), append(xaAirRtW2pPoolG20(), xaAirRtW2pPoolG21())),
																		),
																	),
																),
															),
														),
													),
												),
											),
										),
									),
								),
							),
						),
					),
				),
			),
		),
	)
}

// Public export returning Wave 2 parallel work-stealing pool Alien-S v2 routines (eagerly expanded).
func xaAirRtW2pPoolRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2pPoolRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy work-stealing pool routines expanded on demand only when reachable.
func xaAirRtW2pPoolRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW2pPoolRaw(), alSym("w2p"), nil, nil)
}

