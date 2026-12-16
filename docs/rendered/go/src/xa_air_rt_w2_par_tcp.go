// [Alien pure view (go) | 28 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Compact Wave 2 parallel transfer routines (part 1).
// local
func xaAirRtW2pXferG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_zero_qwords",
			[]any{[]any{alSym("$x7"), alSym("base"), alSym("nbytes")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{alSym("p"), alSym("base"), alSym("e"), []any{alSym("+"), alSym("base"), alSym("nbytes")}},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("z"),
									[]any{alSym("vec"), alSym("i64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 2}},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("p"), alSym("e")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 0, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 16, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 32, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 48, alSym("z")},
								},
								[]any{alSym("$x23"), alSym("p"), 64},
							},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("z"),
									[]any{alSym("vec"), alSym("i64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 2}},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("p"), alSym("e")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 0, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 16, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 32, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 48, alSym("z")},
								},
								[]any{alSym("$x23"), alSym("p"), 64},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("p"), alSym("e")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
								[]any{alSym("$x3"), alSym("pp"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0, 56, 0},
							},
							[]any{alSym("$x23"), alSym("p"), 64},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_fields",
			[]any{[]any{alSym("obj"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("hdr"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
					alSym("sub"),
					[]any{alSym("and"), alSym("hdr"), 248},
					alSym("totb"),
					[]any{alSym("shr"), alSym("hdr"), 8},
					alSym("fs"),
					0,
					alSym("fe"),
					0,
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 8},
					[]any{alSym("progn"), []any{alSym("$x10"), alSym("fs"), 8, alSym("fe"), 24}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("sub"), 24},
							[]any{alSym("=="), alSym("sub"), 40},
							[]any{alSym("=="), alSym("sub"), 64},
							[]any{alSym("=="), alSym("sub"), 120},
							[]any{alSym("=="), alSym("sub"), 152},
							[]any{alSym("=="), alSym("sub"), 176},
							[]any{alSym("=="), alSym("sub"), 200},
						},
						[]any{alSym("progn"), []any{alSym("$x10"), alSym("fs"), 8, alSym("fe"), 16}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 32},
							[]any{alSym("progn"), []any{alSym("$x10"), alSym("fs"), 32, alSym("fe"), alSym("totb")}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{
									alSym("progn"),
									[]any{
										alSym("$x10"),
										alSym("fs"),
										16,
										alSym("fe"),
										[]any{
											alSym("+"),
											16,
											[]any{
												alSym("shl"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
												3,
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 168},
									[]any{alSym("progn"), []any{alSym("$x10"), alSym("fs"), 16, alSym("fe"), 24}},
									[]any{
										alSym("$x11"),
										[]any{alSym("=="), alSym("sub"), 232},
										[]any{alSym("$x10"), alSym("fs"), 16, alSym("fe"), alSym("totb")},
									},
								},
							},
						},
					},
				},
				[]any{alSym("$x15"), []any{alSym("u>"), alSym("fe"), alSym("totb")}, alSym("fe"), alSym("totb")},
				[]any{alSym("ret"), alSym("fs"), alSym("fe")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_blk_cls",
			[]any{[]any{alSym("bytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("if"), []any{alSym("=="), alSym("bytes"), 65536}, []any{alSym("ret"), 0}},
			[]any{alSym("if"), []any{alSym("=="), alSym("bytes"), 262144}, []any{alSym("ret"), 1}},
			[]any{alSym("if"), []any{alSym("=="), alSym("bytes"), 1048576}, []any{alSym("ret"), 2}},
			[]any{alSym("if"), []any{alSym("=="), alSym("bytes"), 4194304}, []any{alSym("ret"), 3}},
			[]any{alSym("if"), []any{alSym("=="), alSym("bytes"), 16777216}, []any{alSym("ret"), 4}},
			[]any{alSym("ret"), -1},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_blk_get",
			[]any{[]any{alSym("bytes"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("cls"), []any{alSym("call"), "rt_w2p_xf_blk_cls", alSym("bytes")}},
				[]any{alSym("if"), []any{alSym("<"), alSym("cls"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_xf_blk_lock"}},
						[]any{alSym("lkp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lk")}},
						[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), alSym("cls"), 3}},
						[]any{
							alSym("hd_a"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("sym-addr"), "rt_xf_blk_head"}, alSym("off")},
							},
						},
						[]any{
							alSym("cnt_a"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("sym-addr"), "rt_xf_blk_cnt"}, alSym("off")},
							},
						},
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("xchg"), alSym("i64"), alSym("lkp"), 0, 1},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("b"), []any{alSym("load"), alSym("i64"), alSym("hd_a"), 0}},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), alSym("b"), 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("hd_a"),
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 0},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("cnt_a"),
								0,
								[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("cnt_a"), 0}, 1},
							},
						},
						[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
						[]any{alSym("ret"), alSym("b")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_blk_cap4m",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), 24}},
				[]any{alSym("portable"), []any{alSym("ret"), 8}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_blk_release",
			[]any{[]any{alSym("$x7"), alSym("m"), alSym("bytes")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("$x9"),
				[]any{alSym("cls"), []any{alSym("call"), "rt_w2p_xf_blk_cls", alSym("bytes")}},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("cls"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("cap"),
								[]any{
									alSym("$x13"),
									alSym("cls"),
									32,
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("cls"), 3},
										[]any{alSym("call"), "rt_w2p_xf_blk_cap4m"},
										[]any{alSym("if"), []any{alSym("=="), alSym("cls"), 4}, 4, 16},
									},
								},
								alSym("lk"),
								[]any{alSym("sym-addr"), "rt_xf_blk_lock"},
							},
							[]any{alSym("lkp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lk")}},
							[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), alSym("cls"), 3}},
							[]any{
								alSym("hd_a"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("sym-addr"), "rt_xf_blk_head"}, alSym("off")},
								},
							},
							[]any{
								alSym("cnt_a"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("sym-addr"), "rt_xf_blk_cnt"}, alSym("off")},
								},
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("xchg"), alSym("i64"), alSym("lkp"), 0, 1},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("cnt"), []any{alSym("load"), alSym("i64"), alSym("cnt_a"), 0}},
							[]any{
								alSym("$x11"),
								[]any{alSym("<"), alSym("cnt"), alSym("cap")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("m")},
									0,
									[]any{alSym("load"), alSym("i64"), alSym("hd_a"), 0},
								},
								[]any{alSym("store"), alSym("i64"), alSym("hd_a"), 0, alSym("m")},
								[]any{alSym("store"), alSym("i64"), alSym("cnt_a"), 0, []any{alSym("+"), alSym("cnt"), 1}},
								[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
								[]any{alSym("ret")},
							},
						},
						[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
					},
				},
			},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("m"), alSym("bytes")},
				},
				[]any{alSym("portable"), []any{alSym("sys-void"), alSym("munmap"), alSym("m"), alSym("bytes")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_reserve",
			[]any{[]any{alSym("$x7"), alSym("st"), alSym("need")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("used"),
					[]any{alSym("$x6"), alSym("st"), 16},
					alSym("total"),
					[]any{alSym("+"), alSym("used"), alSym("need")},
					alSym("cap"),
					[]any{alSym("$x6"), alSym("st"), 8},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("total"), alSym("used")},
						[]any{
							alSym("u>"),
							[]any{alSym("+"), alSym("total"), []any{alSym("$x6"), alSym("st"), 112}},
							536870912,
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 3},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), []any{alSym("+"), alSym("total"), 48}, alSym("cap")},
					[]any{alSym("ret"), 1},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("ncap0"),
						[]any{alSym("and"), []any{alSym("+"), alSym("total"), 4143}, -4096},
						alSym("grown"),
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("cap"), 16777216},
							[]any{alSym("shl"), alSym("cap"), 2},
							[]any{alSym("shl"), alSym("cap"), 1},
						},
						alSym("ncap1"),
						[]any{alSym("if"), []any{alSym("u>"), alSym("grown"), 65536}, alSym("grown"), 65536},
						alSym("ncap2"),
						[]any{alSym("if"), []any{alSym("u>"), alSym("ncap1"), 536875008}, 536875008, alSym("ncap1")},
						alSym("ncap"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("ncap2"), alSym("ncap0")},
							alSym("ncap2"),
							alSym("ncap0"),
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<="), alSym("ncap"), 16777216},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("ncap"), 65536},
							[]any{alSym("set!"), alSym("ncap"), 65536},
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("ncap"), 262144},
								[]any{alSym("set!"), alSym("ncap"), 262144},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("ncap"), 1048576},
									[]any{alSym("set!"), alSym("ncap"), 1048576},
									[]any{
										alSym("if"),
										[]any{alSym("u<="), alSym("ncap"), 4194304},
										[]any{alSym("$x10"), alSym("ncap"), 4194304, alSym("ncap"), 16777216},
									},
								},
							},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("nb0"),
							[]any{alSym("call"), "rt_w2p_xf_blk_get", alSym("ncap")},
							alSym("nb"),
							[]any{
								alSym("$x12"),
								alSym("nb0"),
								alSym("nb0"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("ncap"), 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("or"), []any{alSym("<="), alSym("nb"), 0}, []any{alSym("u>"), alSym("nb"), -4096}},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 2},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("nb")},
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
							},
							[]any{alSym("+"), alSym("used"), 48},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("$x6"), alSym("st"), 56},
							[]any{
								alSym("call-void"),
								"rt_w2p_xf_blk_release",
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
								alSym("cap"),
							},
						},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("st")},
							0,
							alSym("nb"),
							8,
							alSym("ncap"),
							56,
							1,
						},
						[]any{alSym("ret"), 1},
					},
				},
			},
		},
	}
}

// Compact Wave 2 parallel transfer routines (part 2).
// local
func xaAirRtW2pXferG2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_xf_htgrow",
			[]any{[]any{alSym("st"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
					[]any{
						alSym("$x2"),
						alSym("ht"),
						[]any{alSym("load"), alSym("i64"), alSym("stp"), 24},
						alSym("cap"),
						[]any{alSym("load"), alSym("i64"), alSym("stp"), 32},
					},
					[]any{
						alSym("old_vals"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ht"), []any{alSym("shl"), alSym("cap"), 3}}},
					},
					[]any{alSym("old_keys"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ht")}},
					[]any{alSym("$x2"), alSym("ncap"), 0, alSym("nt"), 0, alSym("nt_mmap"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("cap"), 32},
						[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("stp"), 104}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x10"),
							alSym("ncap"),
							512,
							alSym("nt"),
							[]any{alSym("load"), alSym("i64"), alSym("stp"), 104},
						},
						[]any{alSym("call-void"), "rt_w2p_zero_qwords", alSym("nt"), 4096},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ncap0"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("shl"), alSym("cap"), 2}, 4096},
								[]any{alSym("shl"), alSym("cap"), 2},
								4096,
							},
							alSym("nbytes"),
							[]any{alSym("shl"), alSym("ncap0"), 4},
							alSym("kbytes"),
							[]any{alSym("shl"), alSym("ncap0"), 3},
							alSym("nt0"),
							[]any{alSym("call"), "rt_w2p_xf_blk_get", alSym("nbytes")},
							alSym("nt1"),
							[]any{
								alSym("$x12"),
								alSym("nt0"),
								alSym("nt0"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("nbytes"), 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("or"), []any{alSym("<="), alSym("nt1"), 0}, []any{alSym("u>"), alSym("nt1"), -4096}},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 2},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("$x12"),
							alSym("nt0"),
							[]any{alSym("call-void"), "rt_w2p_zero_qwords", alSym("nt1"), alSym("kbytes")},
							[]any{
								alSym("$x9"),
								[]any{alSym("poff"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("poff"), alSym("kbytes")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("nt1"), alSym("poff")}},
										0,
										0,
									},
									[]any{alSym("$x23"), alSym("poff"), 4096},
								},
							},
						},
						[]any{
							alSym("$x10"),
							alSym("ncap"),
							alSym("ncap0"),
							alSym("nt"),
							alSym("nt1"),
							alSym("nt_mmap"),
							1,
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), alSym("ncap"), 1}},
						[]any{alSym("new_keys"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("nt")}},
						[]any{
							alSym("new_vals"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("nt"), []any{alSym("shl"), alSym("ncap"), 3}}},
						},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cap")},
						[]any{
							alSym("$x9"),
							[]any{alSym("k"), []any{alSym("loadx"), alSym("i64"), alSym("old_keys"), alSym("i"), 8, 0}},
							[]any{
								alSym("$x12"),
								alSym("k"),
								[]any{
									alSym("$x9"),
									[]any{
										alSym("j"),
										[]any{
											alSym("$x21"),
											[]any{alSym("*"), []any{alSym("shr"), alSym("k"), 3}, -7046029254386353131},
											32,
											alSym("mask"),
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("!="), []any{alSym("loadx"), alSym("i64"), alSym("new_keys"), alSym("j"), 8, 0}, 0},
										[]any{
											alSym("set!"),
											alSym("j"),
											[]any{alSym("and"), []any{alSym("+"), alSym("j"), 1}, alSym("mask")},
										},
									},
									[]any{alSym("storex"), alSym("i64"), alSym("new_keys"), alSym("j"), 8, 0, alSym("k")},
									[]any{
										alSym("storex"),
										alSym("i64"),
										alSym("new_vals"),
										alSym("j"),
										8,
										0,
										[]any{alSym("loadx"), alSym("i64"), alSym("old_vals"), alSym("i"), 8, 0},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("$x6"), alSym("st"), 64},
					[]any{
						alSym("call-void"),
						"rt_w2p_xf_blk_release",
						alSym("ht"),
						[]any{alSym("shl"), alSym("cap"), 4},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("stp2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}}},
					[]any{alSym("$x3"), alSym("stp2"), 24, alSym("nt"), 32, alSym("ncap"), 64, alSym("nt_mmap")},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_addref",
			[]any{[]any{alSym("$x7"), alSym("st"), alSym("r")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("n"),
					[]any{alSym("$x6"), alSym("st"), 88},
					alSym("cap"),
					[]any{alSym("$x6"), alSym("st"), 80},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("n"), alSym("cap")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ncap"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("shl"), alSym("cap"), 1}, 512},
								[]any{alSym("shl"), alSym("cap"), 1},
								512,
							},
							alSym("nr"),
							[]any{alSym("sys"), alSym("mmap"), 0, []any{alSym("shl"), alSym("ncap"), 3}, 3, 34, -1, 0},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("or"), []any{alSym("<="), alSym("nr"), 0}, []any{alSym("u>"), alSym("nr"), -4096}},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 2},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("nr")},
							[]any{alSym("i64->ptr"), []any{alSym("$x6"), alSym("st"), 72}},
							[]any{alSym("shl"), alSym("n"), 3},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("$x6"), alSym("st"), 96},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								[]any{alSym("$x6"), alSym("st"), 72},
								[]any{alSym("shl"), alSym("cap"), 3},
							},
						},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("st")},
							72,
							alSym("nr"),
							80,
							alSym("ncap"),
							96,
							1,
						},
					},
				},
				[]any{
					alSym("storex"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("$x6"), alSym("st"), 72}},
					alSym("n"),
					8,
					0,
					alSym("r"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("st")},
					88,
					[]any{alSym("+"), alSym("n"), 1},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_release_refs",
			[]any{[]any{alSym("$x7"), alSym("refs"), alSym("n")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("e"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("refs")}, alSym("i"), 8, 0},
							alSym("k"),
							[]any{alSym("and"), alSym("e"), 7},
							alSym("p"),
							[]any{alSym("-"), alSym("e"), alSym("k")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("k"), 1}, []any{alSym("=="), alSym("k"), 3}},
							[]any{alSym("call-void"), "rt_w2p_sbin_drop", alSym("p")},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("k"), 2},
								[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("p")},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_map_bytes",
			[]any{[]any{alSym("need"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("bytes"), 65536},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("u<"), alSym("bytes"), alSym("need")},
						[]any{alSym("u<"), alSym("bytes"), 16777216},
					},
					[]any{alSym("set!"), alSym("bytes"), []any{alSym("shl"), alSym("bytes"), 2}},
				},
				[]any{alSym("$x14"), []any{alSym("u>="), alSym("bytes"), alSym("need")}, alSym("bytes")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("mask"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16383, 4095},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("and"),
							[]any{alSym("+"), alSym("need"), alSym("mask")},
							[]any{alSym("xor"), alSym("mask"), -1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_leaf_snapshot",
			[]any{[]any{alSym("$x7"), alSym("st"), alSym("obj"), alSym("hdr")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("totb"),
					[]any{alSym("shr"), alSym("hdr"), 8},
					alSym("sub"),
					[]any{alSym("and"), alSym("hdr"), 248},
					alSym("sb"),
					[]any{alSym("tc-load"), alSym("sandbox")},
					alSym("out"),
					0,
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u>="), alSym("totb"), 1048576},
						[]any{alSym("u<="), alSym("totb"), 536870912},
						[]any{alSym("u>="), []any{alSym("-"), alSym("sb"), 1}, 2},
						[]any{alSym("=="), []any{alSym("call"), "rt_w1s_max_heap_cap"}, 0},
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("sub"), 16},
							[]any{alSym("=="), alSym("sub"), 56},
							[]any{alSym("=="), alSym("sub"), 88},
							[]any{alSym("=="), alSym("sub"), 136},
							[]any{alSym("=="), alSym("sub"), 184},
							[]any{alSym("=="), alSym("sub"), 248},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
							[]any{
								alSym("total"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("sp"), 112}, alSym("totb")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("u<="),
								[]any{alSym("+"), alSym("total"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								536870912,
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("bytes"),
									[]any{alSym("call"), "rt_w1s_slab_leaf_bytes", []any{alSym("+"), alSym("totb"), 24}},
									alSym("m"),
									[]any{alSym("call"), "rt_w1s_slab_pool_op", 0, alSym("bytes"), 1},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("m")}}},
										[]any{
											alSym("$x3"),
											alSym("mp"),
											0,
											alSym("bytes"),
											8,
											1,
											16,
											[]any{alSym("or"), alSym("hdr"), 4},
										},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 24}},
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 8}},
											[]any{alSym("-"), alSym("totb"), 8},
										},
										[]any{alSym("store"), alSym("i64"), alSym("mp"), []any{alSym("+"), alSym("totb"), 16}, 0},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 112, alSym("total")},
										[]any{alSym("set!"), alSym("out"), alSym("m")},
									},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_leaf_valid",
			[]any{[]any{alSym("$x7"), alSym("obj"), alSym("hdr")}},
			alSym("b1"),
			[]any{
				alSym("$x14"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("obj"), 4095}, 16},
					[]any{
						alSym("u<"),
						[]any{alSym("-"), alSym("obj"), []any{alSym("tc-load"), alSym("nursery-start")}},
						[]any{alSym("-"), []any{alSym("hp-get")}, []any{alSym("tc-load"), alSym("nursery-start")}},
					},
					[]any{
						alSym("u<"),
						[]any{alSym("-"), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
						[]any{
							alSym("-"),
							[]any{alSym("tc-load"), alSym("old-bump")},
							[]any{alSym("tc-load"), alSym("old-start")},
						},
					},
				},
				[]any{alSym("=="), 0, 1},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("got"),
					[]any{alSym("$x6"), alSym("obj"), -16},
					alSym("need"),
					[]any{alSym("+"), []any{alSym("shr"), alSym("hdr"), 8}, 24},
					alSym("mask"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16383, 4095},
					alSym("pg_bytes"),
					[]any{
						alSym("and"),
						[]any{alSym("+"), alSym("need"), alSym("mask")},
						[]any{alSym("xor"), alSym("mask"), -1},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("got"), alSym("pg_bytes")},
						[]any{alSym("=="), alSym("got"), []any{alSym("call"), "rt_w1s_slab_leaf_bytes", alSym("need")}},
					},
				},
			},
		},
	}
}

// Compact Wave 2 parallel transfer routines (part 3).
// local
func xaAirRtW2pXferG3() any {
	return []any{[]any{alSym("routine"), "rt_w2p_xf_val_slow", []any{[]any{alSym("$x7"), alSym("st"), alSym("w")}}, alSym("i64"), []any{alSym("let"), []any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("=="), alSym("tg"), 0},
			[]any{alSym("=="), alSym("tg"), 7},
			[]any{alSym("=="), alSym("tg"), 3},
		},
		[]any{alSym("ret"), alSym("w")},
	}, []any{
		alSym("let*"),
		[]any{
			[]any{
				alSym("$x2"),
				alSym("obj"),
				[]any{alSym("-"), alSym("w"), alSym("tg")},
				alSym("hdr"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
				alSym("sub"),
				[]any{alSym("and"), alSym("hdr"), 248},
			},
			[]any{
				alSym("is_leaf"),
				alSym("b1"),
				[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 4}, 0},
			},
			[]any{
				alSym("is_sbin"),
				alSym("b1"),
				[]any{
					alSym("or"),
					alSym("is_leaf"),
					[]any{alSym("and"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("=="), alSym("sub"), 144}},
				},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{
				alSym("and"),
				alSym("is_leaf"),
				[]any{alSym("not"), []any{alSym("call"), "rt_w2p_xf_leaf_valid", alSym("obj"), alSym("hdr")}},
			},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 4},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("=="), alSym("sub"), 40},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 1},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("$x11"),
			[]any{
				alSym("and"),
				[]any{alSym("=="), alSym("sub"), 64},
				[]any{
					alSym("=="),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					7,
				},
			},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 1},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("$x11"),
			[]any{
				alSym("and"),
				[]any{alSym("not"), alSym("is_sbin")},
				[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1799}, 0},
			},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 4},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("while"),
			[]any{alSym("=="), 1, 1},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
					[]any{
						alSym("$x2"),
						alSym("ht"),
						[]any{alSym("load"), alSym("i64"), alSym("stp"), 24},
						alSym("cap"),
						[]any{alSym("load"), alSym("i64"), alSym("stp"), 32},
					},
					[]any{alSym("keys"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ht")}},
					[]any{
						alSym("vals"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ht"), []any{alSym("shl"), alSym("cap"), 3}}},
					},
					[]any{
						alSym("$x2"),
						alSym("mask"),
						[]any{alSym("-"), alSym("cap"), 1},
						alSym("j"),
						[]any{
							alSym("and"),
							[]any{
								alSym("shr"),
								[]any{alSym("*"), []any{alSym("shr"), alSym("obj"), 3}, -7046029254386353131},
								32,
							},
							alSym("mask"),
						},
						alSym("k"),
						[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
					},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("k"), 0},
						[]any{alSym("!="), alSym("k"), alSym("obj")},
					},
					[]any{
						alSym("$x10"),
						alSym("j"),
						[]any{alSym("and"), []any{alSym("+"), alSym("j"), 1}, alSym("mask")},
						alSym("k"),
						[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
					},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("=="), alSym("k"), alSym("obj")},
					[]any{alSym("loadx"), alSym("i64"), alSym("vals"), alSym("j"), 8, 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("u<="),
						[]any{
							alSym("shl"),
							[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("stp"), 40}, 1},
							1,
						},
						alSym("cap"),
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("totb"),
							[]any{alSym("shr"), alSym("hdr"), 8},
							alSym("snap"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("not"), alSym("is_sbin")},
									[]any{alSym("u>="), alSym("totb"), 1048576},
								},
								[]any{alSym("call"), "rt_w2p_xf_leaf_snapshot", alSym("st"), alSym("obj"), alSym("hdr")},
								0,
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), alSym("is_sbin"), []any{alSym("!="), alSym("snap"), 0}},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("m"),
									[]any{alSym("if"), alSym("is_sbin"), []any{alSym("-"), alSym("obj"), 16}, alSym("snap")},
									alSym("xw"),
									[]any{alSym("or"), []any{alSym("+"), alSym("m"), 16}, alSym("tg")},
									alSym("rk"),
									[]any{
										alSym("if"),
										[]any{alSym("and"), alSym("is_sbin"), []any{alSym("not"), alSym("is_leaf")}},
										1,
										3,
									},
								},
								[]any{
									alSym("if"),
									alSym("is_leaf"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("st")},
										112,
										[]any{alSym("+"), []any{alSym("$x6"), alSym("st"), 112}, alSym("totb")},
									},
								},
								[]any{
									alSym("$x13"),
									[]any{
										alSym("call"),
										"rt_w2p_xf_addref",
										alSym("st"),
										[]any{alSym("or"), alSym("m"), alSym("rk")},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("$x12"),
											alSym("snap"),
											[]any{alSym("call-void"), "rt_w2p_sbin_drop", alSym("snap")},
										},
										[]any{alSym("ret"), 0},
									},
								},
								[]any{
									alSym("if"),
									alSym("is_sbin"),
									[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, 1},
								},
								[]any{alSym("storex"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0, alSym("obj")},
								[]any{alSym("storex"), alSym("i64"), alSym("vals"), alSym("j"), 8, 0, alSym("xw")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("st")},
									40,
									[]any{alSym("+"), []any{alSym("$x6"), alSym("st"), 40}, 1},
								},
								[]any{alSym("ret"), alSym("xw")},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("u<"), alSym("totb"), 16},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 4},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("$x13"),
							[]any{alSym("call"), "rt_w2p_xf_reserve", alSym("st"), alSym("totb")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("stp2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
								[]any{
									alSym("$x2"),
									alSym("off"),
									[]any{alSym("load"), alSym("i64"), alSym("stp2"), 16},
									alSym("ref"),
									[]any{alSym("or"), []any{alSym("or"), alSym("off"), alSym("tg")}, -9223372036854775808},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("$x40"), []any{alSym("load"), alSym("i64"), alSym("stp2"), 0}, 48, alSym("off")},
								},
								[]any{alSym("i64->ptr"), alSym("obj")},
								alSym("totb"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("stp2"),
								16,
								[]any{alSym("+"), alSym("off"), alSym("totb")},
							},
							[]any{alSym("storex"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0, alSym("obj")},
							[]any{alSym("storex"), alSym("i64"), alSym("vals"), alSym("j"), 8, 0, alSym("ref")},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("stp2"),
								40,
								[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("stp2"), 40}, 1},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 176},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("pend"),
											alSym("i64"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
										},
									},
									[]any{
										alSym("$x11"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("pend"), 0},
											[]any{alSym("!="), alSym("pend"), 1},
											[]any{alSym("!="), alSym("pend"), 2},
										},
										[]any{
											alSym("$x13"),
											[]any{alSym("call"), "rt_w2p_xf_addref", alSym("st"), []any{alSym("or"), alSym("pend"), 2}},
											[]any{alSym("ret"), 0},
										},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 64}},
											0,
											1,
										},
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 56}},
											0,
											1,
										},
									},
								},
							},
							[]any{alSym("ret"), alSym("ref")},
						},
					},
				},
				[]any{
					alSym("$x13"),
					[]any{alSym("call"), "rt_w2p_xf_htgrow", alSym("st")},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{alSym("ret"), 0},
	}}}, []any{
		alSym("routine"),
		"rt_w2p_xf_val",
		[]any{[]any{alSym("$x7"), alSym("st"), alSym("w")}},
		alSym("i64"),
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
				[]any{alSym("=="), []any{alSym("and"), alSym("w"), 3}, 3},
			},
			[]any{alSym("ret"), alSym("w")},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("obj"),
				[]any{alSym("and"), alSym("w"), -8},
				alSym("hdr"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
				alSym("sub"),
				[]any{alSym("and"), alSym("hdr"), 248},
			},
			[]any{
				alSym("$x16"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("sub"), 40},
					[]any{alSym("=="), alSym("sub"), 64},
					[]any{alSym("=="), alSym("sub"), 144},
					[]any{alSym("=="), alSym("sub"), 176},
					[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1799}, 0},
				},
				"rt_w2p_xf_val_slow",
				alSym("st"),
				alSym("w"),
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
					[]any{
						alSym("keys"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("stp"), 24}},
					},
					[]any{
						alSym("$x2"),
						alSym("cap"),
						[]any{alSym("load"), alSym("i64"), alSym("stp"), 32},
						alSym("mask"),
						[]any{alSym("-"), alSym("cap"), 1},
						alSym("j"),
						[]any{
							alSym("and"),
							[]any{
								alSym("shr"),
								[]any{alSym("*"), []any{alSym("shr"), alSym("obj"), 3}, -7046029254386353131},
								32,
							},
							alSym("mask"),
						},
						alSym("k"),
						[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
					},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("k"), 0},
						[]any{alSym("!="), alSym("k"), alSym("obj")},
					},
					[]any{
						alSym("$x10"),
						alSym("j"),
						[]any{alSym("and"), []any{alSym("+"), alSym("j"), 1}, alSym("mask")},
						alSym("k"),
						[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
					},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("=="), alSym("k"), alSym("obj")},
					[]any{
						alSym("loadx"),
						alSym("i64"),
						alSym("keys"),
						[]any{alSym("+"), alSym("j"), alSym("cap")},
						8,
						0,
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("cnt"),
						[]any{alSym("load"), alSym("i64"), alSym("stp"), 40},
						alSym("totb"),
						[]any{alSym("shr"), alSym("hdr"), 8},
						alSym("used"),
						[]any{alSym("load"), alSym("i64"), alSym("stp"), 16},
						alSym("bcap"),
						[]any{alSym("load"), alSym("i64"), alSym("stp"), 8},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("u>="), alSym("cnt"), []any{alSym("shr"), alSym("cap"), 1}},
							[]any{alSym("u<"), alSym("totb"), 16},
							[]any{alSym("u>"), alSym("totb"), 64},
							[]any{alSym("u>"), []any{alSym("$x40"), alSym("used"), alSym("totb"), 48}, alSym("bcap")},
						},
						"rt_w2p_xf_val_slow",
						alSym("st"),
						alSym("w"),
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("dst"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("$x40"), []any{alSym("load"), alSym("i64"), alSym("stp"), 0}, 48, alSym("used")},
								},
							},
							[]any{alSym("src"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("obj")}},
							[]any{
								alSym("ref"),
								alSym("i64"),
								[]any{
									alSym("or"),
									[]any{alSym("or"), alSym("used"), []any{alSym("and"), alSym("w"), 7}},
									-9223372036854775808,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("totb"), 24},
							[]any{
								alSym("progn"),
								[]any{
									alSym("$x3"),
									alSym("dst"),
									0,
									[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
									8,
									[]any{alSym("load"), alSym("i64"), alSym("src"), 8},
									16,
									[]any{alSym("load"), alSym("i64"), alSym("src"), 16},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("off"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("off"), alSym("totb")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dst"),
										alSym("off"),
										[]any{alSym("load"), alSym("i64"), alSym("src"), alSym("off")},
									},
									[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("stp"),
							16,
							[]any{alSym("+"), alSym("used"), alSym("totb")},
						},
						[]any{alSym("storex"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0, alSym("obj")},
						[]any{
							alSym("storex"),
							alSym("i64"),
							alSym("keys"),
							[]any{alSym("+"), alSym("j"), alSym("cap")},
							8,
							0,
							alSym("ref"),
						},
						[]any{alSym("store"), alSym("i64"), alSym("stp"), 40, []any{alSym("+"), alSym("cnt"), 1}},
						[]any{alSym("ret"), alSym("ref")},
					},
				},
			},
		},
	}}
}

// Compact Wave 2 parallel transfer routines (part 4).
// local
func xaAirRtW2pXferG4() any {
	return []any{[]any{alSym("routine"), "rt_w2p_xf_pack_loop", []any{[]any{alSym("$x7"), alSym("st"), alSym("scan_in")}}, alSym("->"), []any{alSym("i64"), alSym("i64")}, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
			[]any{
				alSym("$x2"),
				alSym("buf_base"),
				[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("stp"), 0}, 48},
				alSym("used"),
				[]any{alSym("load"), alSym("i64"), alSym("stp"), 16},
			},
			[]any{
				alSym("keys"),
				alSym("ptr"),
				[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("stp"), 24}},
			},
			[]any{
				alSym("$x2"),
				alSym("cap"),
				[]any{alSym("load"), alSym("i64"), alSym("stp"), 32},
				alSym("cnt"),
				[]any{alSym("load"), alSym("i64"), alSym("stp"), 40},
				alSym("mask"),
				[]any{alSym("-"), alSym("cap"), 1},
				alSym("scan"),
				alSym("scan_in"),
			},
		},
		[]any{
			alSym("while"),
			[]any{alSym("u<"), alSym("scan"), alSym("used")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("obj_p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf_base"), alSym("scan")}},
					},
					[]any{
						alSym("$x2"),
						alSym("hdr"),
						[]any{alSym("load"), alSym("i64"), alSym("obj_p"), 0},
						alSym("sub"),
						[]any{alSym("and"), alSym("hdr"), 248},
						alSym("totb"),
						[]any{alSym("shr"), alSym("hdr"), 8},
						alSym("fs"),
						0,
						alSym("fe"),
						0,
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 8},
					[]any{alSym("progn"), []any{alSym("$x10"), alSym("fs"), 8, alSym("fe"), 24}},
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
								alSym("progn"),
								[]any{
									alSym("$x10"),
									alSym("fs"),
									16,
									alSym("fe"),
									[]any{
										alSym("+"),
										16,
										[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("obj_p"), 8}, 3},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 232},
								[]any{alSym("progn"), []any{alSym("$x10"), alSym("fs"), 16, alSym("fe"), alSym("totb")}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 168},
									[]any{alSym("progn"), []any{alSym("$x10"), alSym("fs"), 16, alSym("fe"), 24}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 32},
										[]any{alSym("progn"), []any{alSym("$x10"), alSym("fs"), 32, alSym("fe"), alSym("totb")}},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("=="), alSym("sub"), 24},
												[]any{alSym("=="), alSym("sub"), 40},
												[]any{alSym("=="), alSym("sub"), 64},
												[]any{alSym("=="), alSym("sub"), 120},
												[]any{alSym("=="), alSym("sub"), 152},
												[]any{alSym("=="), alSym("sub"), 176},
												[]any{alSym("=="), alSym("sub"), 200},
											},
											[]any{alSym("progn"), []any{alSym("$x10"), alSym("fs"), 8, alSym("fe"), 16}},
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
				[]any{alSym("$x15"), []any{alSym("u>"), alSym("fe"), alSym("totb")}, alSym("fe"), alSym("totb")},
				[]any{
					alSym("$x9"),
					[]any{alSym("f"), alSym("fs")},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("f"), alSym("fe")},
						[]any{
							alSym("$x9"),
							[]any{alSym("fw"), []any{alSym("load"), alSym("i64"), alSym("obj_p"), alSym("f")}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">"), alSym("fw"), 0},
									[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
									[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 3}, 3},
								},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("cobj"),
										[]any{alSym("and"), alSym("fw"), -8},
										alSym("chdr"),
										[]any{alSym("$x6"), alSym("cobj"), 0},
										alSym("csub"),
										[]any{alSym("and"), alSym("chdr"), 248},
									},
									[]any{
										alSym("$x11"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("csub"), 40},
											[]any{alSym("=="), alSym("csub"), 64},
											[]any{alSym("=="), alSym("csub"), 144},
											[]any{alSym("=="), alSym("csub"), 176},
											[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1799}, 0},
										},
										[]any{alSym("$x3"), alSym("stp"), 16, alSym("used"), 40, alSym("cnt")},
										[]any{alSym("ret"), alSym("scan"), alSym("f")},
									},
									[]any{
										alSym("$x9"),
										[]any{
											alSym("j"),
											[]any{
												alSym("$x21"),
												[]any{alSym("*"), []any{alSym("shr"), alSym("cobj"), 3}, -7046029254386353131},
												32,
												alSym("mask"),
											},
											alSym("k"),
											0,
										},
										[]any{
											alSym("set!"),
											alSym("k"),
											[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
										},
										[]any{
											alSym("while"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("k"), 0},
												[]any{alSym("!="), alSym("k"), alSym("cobj")},
											},
											[]any{
												alSym("$x10"),
												alSym("j"),
												[]any{alSym("and"), []any{alSym("+"), alSym("j"), 1}, alSym("mask")},
												alSym("k"),
												[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("k"), alSym("cobj")},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("obj_p"),
												alSym("f"),
												[]any{
													alSym("loadx"),
													alSym("i64"),
													alSym("keys"),
													[]any{alSym("+"), alSym("j"), alSym("cap")},
													8,
													0,
												},
											},
											[]any{
												alSym("$x9"),
												[]any{alSym("ctotb"), []any{alSym("shr"), alSym("chdr"), 8}},
												[]any{
													alSym("$x11"),
													[]any{
														alSym("or"),
														[]any{alSym("u>="), alSym("cnt"), []any{alSym("shr"), alSym("cap"), 1}},
														[]any{alSym("u<"), alSym("ctotb"), 16},
														[]any{alSym("u>"), alSym("ctotb"), 64},
														[]any{
															alSym("u>"),
															[]any{alSym("$x40"), alSym("used"), alSym("ctotb"), 48},
															[]any{alSym("load"), alSym("i64"), alSym("stp"), 8},
														},
													},
													[]any{alSym("$x3"), alSym("stp"), 16, alSym("used"), 40, alSym("cnt")},
													[]any{alSym("ret"), alSym("scan"), alSym("f")},
												},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("dst"),
															alSym("ptr"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf_base"), alSym("used")}},
														},
														[]any{alSym("src"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cobj")}},
														[]any{
															alSym("ref"),
															alSym("i64"),
															[]any{alSym("or"), []any{alSym("or"), alSym("used"), []any{alSym("and"), alSym("fw"), 7}}, -9223372036854775808},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("ctotb"), 24},
														[]any{
															alSym("progn"),
															[]any{alSym("$x3"), alSym("dst"), 0, []any{alSym("load"), alSym("i64"), alSym("src"), 0}, 8, []any{alSym("load"), alSym("i64"), alSym("src"), 8}, 16, []any{alSym("load"), alSym("i64"), alSym("src"), 16}},
														},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("off"), alSym("i64"), 0}},
															[]any{alSym("while"), []any{alSym("u<"), alSym("off"), alSym("ctotb")}, []any{alSym("store"), alSym("i64"), alSym("dst"), alSym("off"), []any{alSym("load"), alSym("i64"), alSym("src"), alSym("off")}}, []any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}}},
														},
													},
													[]any{alSym("storex"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0, alSym("cobj")},
													[]any{
														alSym("storex"),
														alSym("i64"),
														alSym("keys"),
														[]any{alSym("+"), alSym("j"), alSym("cap")},
														8,
														0,
														alSym("ref"),
													},
													[]any{alSym("store"), alSym("i64"), alSym("obj_p"), alSym("f"), alSym("ref")},
													[]any{alSym("$x23"), alSym("used"), alSym("ctotb")},
													[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
												},
											},
										},
									},
								},
							},
						},
						[]any{alSym("$x23"), alSym("f"), 8},
					},
				},
				[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
			},
		},
		[]any{alSym("$x3"), alSym("stp"), 16, alSym("used"), 40, alSym("cnt")},
		[]any{alSym("ret"), alSym("scan"), 0},
	}}, []any{
		alSym("routine"),
		"rt_w2p_poa_state",
		nil,
		alSym("i64"),
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("tc"),
				[]any{alSym("tc-load"), alSym("base")},
				alSym("sb"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69632}, 0},
			},
			[]any{alSym("$x14"), []any{alSym("=="), alSym("sb"), 0}, []any{alSym("+"), alSym("tc"), 69952}},
			[]any{alSym("$x12"), []any{alSym("$x6"), alSym("sb"), 2376}, []any{alSym("ret"), 0}},
			[]any{alSym("ret"), []any{alSym("+"), []any{alSym("$x6"), alSym("sb"), 200}, 2672}},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_poa_unref",
		[]any{[]any{alSym("ch"), alSym("i64")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
		[]any{
			alSym("$x16"),
			[]any{
				alSym("=="),
				[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ch")}, 0, -1},
				1,
			},
			"rt_w2p_xf_blk_release",
			alSym("ch"),
			[]any{alSym("$x6"), alSym("ch"), 8},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_poa_drop",
		[]any{[]any{alSym("st"), alSym("i64")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
		[]any{
			alSym("$x9"),
			[]any{alSym("ch"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0}},
			[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("st")}, 0, 0, 8, 0},
			[]any{alSym("$x16"), []any{alSym("!="), alSym("ch"), 0}, "rt_w2p_poa_unref", alSym("ch")},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_poa_alloc",
		[]any{[]any{alSym("$x7"), alSym("st"), alSym("need")}},
		alSym("i64"),
		[]any{
			alSym("$x9"),
			[]any{alSym("sz"), []any{alSym("and"), []any{alSym("+"), alSym("need"), 63}, -64}},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("st"), 0}, []any{alSym("u>"), alSym("sz"), 1398080}},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ch"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
					alSym("top"),
					[]any{alSym("$x6"), alSym("st"), 8},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("ch"), 0},
						[]any{
							alSym("u>"),
							[]any{alSym("+"), alSym("top"), alSym("sz")},
							[]any{alSym("$x6"), alSym("ch"), 8},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("cb"),
							[]any{alSym("if"), []any{alSym("u<="), alSym("sz"), 349504}, 1048576, 4194304},
							alSym("c0"),
							[]any{alSym("call"), "rt_w2p_xf_blk_get", alSym("cb")},
							alSym("c"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("c0"), 0},
								alSym("c0"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("cb"), 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("c"), 0}, []any{alSym("u>"), alSym("c"), -4096}},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("call-void"), "rt_w2p_poa_drop", alSym("st")},
						[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("c")}, 0, 1, 8, alSym("cb")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0, alSym("c")},
						[]any{alSym("$x10"), alSym("ch"), alSym("c"), alSym("top"), 64},
					},
				},
				[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ch")}, 0, 1},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("st")},
					8,
					[]any{alSym("+"), alSym("top"), alSym("sz")},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("m"), []any{alSym("+"), alSym("ch"), alSym("top")}},
					[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("m")}, 0, alSym("ch"), 8, 1, 16, 0},
					[]any{alSym("ret"), alSym("m")},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_xf_small_msg",
		[]any{[]any{alSym("$x7"), alSym("poa"), alSym("allow_small"), alSym("plen")}},
		alSym("i64"),
		[]any{
			alSym("$x9"),
			[]any{
				alSym("am"),
				[]any{alSym("call"), "rt_w2p_poa_alloc", alSym("poa"), []any{alSym("+"), 24, alSym("plen")}},
			},
			[]any{alSym("$x12"), alSym("am"), []any{alSym("ret"), alSym("am")}},
		},
		[]any{
			alSym("$x16"),
			[]any{
				alSym("and"),
				[]any{alSym("!="), alSym("allow_small"), 0},
				[]any{alSym("u<="), alSym("plen"), 232},
			},
			"rt_w2p_smsg_alloc",
		},
		[]any{alSym("tailcall"), "rt_w2p_msg_alloc", alSym("plen")},
	}}
}

// Compact Wave 2 parallel transfer routines (part 5).
// local
func xaAirRtW2pXferG5() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_smsg_alloc",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("sc"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
						0,
					},
				},
				[]any{alSym("$x16"), []any{alSym("=="), alSym("sc"), 0}, "rt_w2p_msg_alloc", 232},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("slk"), alSym("i64"), []any{alSym("+"), alSym("sc"), 2128}},
						[]any{alSym("slkp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("slk")}},
						[]any{
							alSym("shd_a"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2136}},
						},
						[]any{
							alSym("stot_a"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2144}},
						},
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("xchg"), alSym("i64"), alSym("slkp"), 0, 1},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("slk")},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("n"), []any{alSym("load"), alSym("i64"), alSym("shd_a"), 0}},
						[]any{
							alSym("$x12"),
							alSym("n"),
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("shd_a"),
									0,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 0},
								},
								[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
								[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("n")}, 0, 0, 8, 256, 16, 0},
								[]any{alSym("ret"), alSym("n")},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("tot"), []any{alSym("load"), alSym("i64"), alSym("stot_a"), 0}},
						[]any{
							alSym("$x11"),
							[]any{alSym(">="), alSym("tot"), 4096},
							[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
							[]any{alSym("tailcall"), "rt_w2p_msg_alloc", 232},
						},
						[]any{alSym("store"), alSym("i64"), alSym("stot_a"), 0, []any{alSym("+"), alSym("tot"), 64}},
						[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("bm"), []any{alSym("sys"), alSym("mmap"), 0, 16384, 3, 34, -1, 0}},
						[]any{
							alSym("$x11"),
							[]any{alSym("or"), []any{alSym("<="), alSym("bm"), 0}, []any{alSym("u>"), alSym("bm"), -4096}},
							[]any{
								alSym("$x12"),
								[]any{alSym("xchg"), alSym("i64"), alSym("slkp"), 0, 1},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("slk")},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("stot_a"),
								0,
								[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("stot_a"), 0}, 64},
							},
							[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("k"), alSym("i64"), 1}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), 63},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bm"), []any{alSym("shl"), alSym("k"), 8}}},
									0,
									[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), []any{alSym("+"), alSym("k"), 1}, 8}},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("xchg"), alSym("i64"), alSym("slkp"), 0, 1},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("slk")},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("ci"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2152}},
									0,
								},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("<"), alSym("ci"), 64},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("+"), alSym("sc"), 2160}, []any{alSym("shl"), alSym("ci"), 3}},
									},
									0,
									alSym("bm"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2152}},
									0,
									[]any{alSym("+"), alSym("ci"), 1},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bm"), 16128}},
							0,
							[]any{alSym("load"), alSym("i64"), alSym("shd_a"), 0},
						},
						[]any{alSym("store"), alSym("i64"), alSym("shd_a"), 0, []any{alSym("+"), alSym("bm"), 256}},
						[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
						[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("bm")}, 0, 0, 8, 256, 16, 0},
						[]any{alSym("ret"), alSym("bm")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_pack_medium",
			[]any{[]any{alSym("$x7"), alSym("obj"), alSym("tg"), alSym("totb"), alSym("poa")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("am"),
					[]any{alSym("call"), "rt_w2p_poa_alloc", alSym("poa"), []any{alSym("+"), 48, alSym("totb")}},
				},
				[]any{
					alSym("$x12"),
					alSym("am"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("am")}}},
						[]any{
							alSym("$x3"),
							alSym("ap"),
							16,
							[]any{alSym("+"), 24, alSym("totb")},
							24,
							[]any{alSym("or"), alSym("tg"), -9223372036854775808},
							32,
							alSym("totb"),
							40,
							0,
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("am"), 48}},
							[]any{alSym("i64->ptr"), alSym("obj")},
							alSym("totb"),
						},
						[]any{alSym("ret"), alSym("am"), 0},
					},
				},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("bytes"),
					[]any{alSym("call"), "rt_w2p_xf_map_bytes", []any{alSym("+"), 48, alSym("totb")}},
					alSym("cached"),
					[]any{alSym("call"), "rt_w2p_xf_blk_get", alSym("bytes")},
					alSym("msg"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("cached"), 0},
						alSym("cached"),
						[]any{alSym("sys"), alSym("mmap"), 0, alSym("bytes"), 3, 34, -1, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("msg"), 0}, []any{alSym("u>"), alSym("msg"), -4096}},
					[]any{alSym("ret"), 0, 2},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg")}}},
					[]any{
						alSym("$x3"),
						alSym("mp"),
						0,
						0,
						8,
						alSym("bytes"),
						16,
						[]any{alSym("+"), 24, alSym("totb")},
						24,
						[]any{alSym("or"), alSym("tg"), -9223372036854775808},
						32,
						alSym("totb"),
						40,
						0,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg"), 48}},
						[]any{alSym("i64->ptr"), alSym("obj")},
						alSym("totb"),
					},
					[]any{alSym("ret"), alSym("msg"), 0},
				},
			},
		},
	}
}

// Compact Wave 2 parallel transfer routines (part 6).
// local
func xaAirRtW2pXferG6() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w2p_xfer_pack_opt",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("allow_small"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("i64"), alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{
				alSym("!="),
				[]any{alSym("call"), "rt_ext_bytes_prescan_no_host_chk", []any{alSym("val->i64"), alSym("v")}},
				0,
			},
			[]any{alSym("ret"), 0, 4},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("vw"),
				[]any{alSym("val->i64"), alSym("v")},
				alSym("vtg"),
				[]any{alSym("and"), alSym("vw"), 7},
				alSym("poa"),
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("allow_small"), 0},
					[]any{alSym("call"), "rt_w2p_poa_state"},
					0,
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("vtg"), 0},
					[]any{alSym("=="), []any{alSym("and"), alSym("vtg"), 3}, 3},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("msg0"),
						[]any{alSym("call"), "rt_w2p_xf_small_msg", alSym("poa"), alSym("allow_small"), 24},
					},
					[]any{alSym("$x13"), alSym("msg0"), []any{alSym("ret"), 0, 2}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg0")}}},
						[]any{alSym("$x3"), alSym("mp"), 16, 24, 24, alSym("vw"), 32, 0, 40, 0},
						[]any{alSym("ret"), alSym("msg0"), 0},
					},
				},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("vobj"),
					[]any{alSym("-"), alSym("vw"), alSym("vtg")},
					alSym("vhdr"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vobj")}, 0},
					alSym("vsub"),
					[]any{alSym("and"), alSym("vhdr"), 248},
					alSym("vtotb"),
					[]any{alSym("shr"), alSym("vhdr"), 8},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), alSym("vhdr"), 1799}, 0},
						[]any{alSym("u>="), alSym("vtotb"), 16},
						[]any{alSym("u<="), alSym("vtotb"), 4048},
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("vsub"), 16},
							[]any{alSym("=="), alSym("vsub"), 72},
							[]any{alSym("=="), alSym("vsub"), 216},
							[]any{alSym("=="), alSym("vsub"), 48},
							[]any{alSym("=="), alSym("vsub"), 56},
							[]any{alSym("=="), alSym("vsub"), 88},
							[]any{alSym("=="), alSym("vsub"), 136},
							[]any{alSym("=="), alSym("vsub"), 184},
							[]any{alSym("=="), alSym("vsub"), 248},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("msg1"),
							[]any{
								alSym("call"),
								"rt_w2p_xf_small_msg",
								alSym("poa"),
								alSym("allow_small"),
								[]any{alSym("+"), 24, alSym("vtotb")},
							},
						},
						[]any{alSym("$x13"), alSym("msg1"), []any{alSym("ret"), 0, 2}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg1")}}},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg1"), 48}},
								[]any{alSym("i64->ptr"), alSym("vobj")},
								alSym("vtotb"),
							},
							[]any{
								alSym("$x3"),
								alSym("mp"),
								16,
								[]any{alSym("+"), 24, alSym("vtotb")},
								24,
								[]any{alSym("or"), alSym("vtg"), -9223372036854775808},
								32,
								alSym("vtotb"),
								40,
								0,
							},
							[]any{alSym("ret"), alSym("msg1"), 0},
						},
					},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), alSym("vhdr"), 1799}, 0},
						[]any{alSym("u>"), alSym("vtotb"), 4048},
						[]any{alSym("u<"), alSym("vtotb"), 1048576},
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("vsub"), 16},
							[]any{alSym("=="), alSym("vsub"), 56},
							[]any{alSym("=="), alSym("vsub"), 88},
							[]any{alSym("=="), alSym("vsub"), 136},
							[]any{alSym("=="), alSym("vsub"), 184},
							[]any{alSym("=="), alSym("vsub"), 248},
						},
					},
					"rt_w2p_xf_pack_medium",
					alSym("vobj"),
					alSym("vtg"),
					alSym("vtotb"),
					alSym("poa"),
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("vtg"), 5},
						[]any{alSym("=="), alSym("vsub"), 104},
						[]any{alSym("=="), []any{alSym("and"), alSym("vhdr"), 1799}, 0},
						[]any{alSym("u>="), alSym("vtotb"), 16},
						[]any{alSym("u<="), alSym("vtotb"), 4048},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("vlen"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vobj")}, 8},
							alSym("fe"),
							[]any{alSym("+"), 16, []any{alSym("shl"), alSym("vlen"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("fe"), alSym("vtotb")},
							[]any{
								alSym("$x9"),
								[]any{alSym("f"), 16, alSym("all_imm"), 1},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("f"), alSym("fe")},
									[]any{
										alSym("$x9"),
										[]any{alSym("el"), []any{alSym("$x6"), alSym("vobj"), alSym("f")}},
										[]any{
											alSym("$x11"),
											[]any{
												alSym("not"),
												[]any{
													alSym("or"),
													[]any{alSym("=="), []any{alSym("and"), alSym("el"), 7}, 0},
													[]any{
														alSym("and"),
														[]any{alSym(">="), alSym("el"), 0},
														[]any{alSym("=="), []any{alSym("and"), alSym("el"), 3}, 3},
													},
												},
											},
											[]any{alSym("set!"), alSym("all_imm"), 0},
											[]any{alSym("break")},
										},
									},
									[]any{alSym("$x23"), alSym("f"), 8},
								},
								[]any{
									alSym("$x12"),
									alSym("all_imm"),
									[]any{
										alSym("$x9"),
										[]any{
											alSym("msg2"),
											[]any{
												alSym("call"),
												"rt_w2p_xf_small_msg",
												alSym("poa"),
												alSym("allow_small"),
												[]any{alSym("+"), 24, alSym("vtotb")},
											},
										},
										[]any{alSym("$x13"), alSym("msg2"), []any{alSym("ret"), 0, 2}},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg2")}}},
											[]any{
												alSym("memcpy"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg2"), 48}},
												[]any{alSym("i64->ptr"), alSym("vobj")},
												alSym("vtotb"),
											},
											[]any{
												alSym("$x3"),
												alSym("mp"),
												16,
												[]any{alSym("+"), 24, alSym("vtotb")},
												24,
												[]any{alSym("or"), alSym("vtg"), -9223372036854775808},
												32,
												alSym("vtotb"),
												40,
												0,
											},
											[]any{alSym("ret"), alSym("msg2"), 0},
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
			alSym("let"),
			[]any{[]any{alSym("slim"), alSym("i64"), []any{alSym("tc-load"), alSym("stack-limit")}}},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("slim"), 0},
					[]any{
						alSym("and"),
						[]any{alSym("u<="), alSym("slim"), -20481},
						[]any{alSym("u>"), []any{alSym("fp-get")}, []any{alSym("+"), alSym("slim"), 20480}},
					},
				},
				[]any{alSym("tailcall"), "rt_w2p_xf_pack_graph_big", alSym("v"), alSym("allow_small")},
				[]any{alSym("tailcall"), "rt_w2p_xf_pack_graph_small", alSym("v"), alSym("allow_small")},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_xf_pack_graph_big",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("allow_small"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("i64"), alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x2"),
					alSym("st"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 120}},
					alSym("sbuf"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}},
					alSym("sht0"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 512}},
					alSym("sht1"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8192}},
					alSym("sref"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 256}},
				},
				[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
			},
			[]any{
				alSym("$x3"),
				alSym("stp"),
				0,
				alSym("sbuf"),
				8,
				4096,
				16,
				0,
				24,
				alSym("sht0"),
				32,
				32,
				40,
				0,
				48,
				0,
				56,
				0,
				64,
				0,
				72,
				alSym("sref"),
				80,
				32,
				88,
				0,
				96,
				0,
				104,
				alSym("sht1"),
				112,
				0,
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("msg"), alSym("i64")}, []any{alSym("status"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_xf_pack_graph_run", alSym("v"), alSym("allow_small"), alSym("st")},
				[]any{alSym("ret"), alSym("msg"), alSym("status")},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_xf_pack_graph_small",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("allow_small"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("i64"), alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x2"),
					alSym("st"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 120}},
					alSym("sbuf"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 1024}},
					alSym("sht0"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 512}},
					alSym("sref"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 256}},
				},
				[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
			},
			[]any{
				alSym("$x3"),
				alSym("stp"),
				0,
				alSym("sbuf"),
				8,
				1024,
				16,
				0,
				24,
				alSym("sht0"),
				32,
				32,
				40,
				0,
				48,
				0,
				56,
				0,
				64,
				0,
				72,
				alSym("sref"),
				80,
				32,
				88,
				0,
				96,
				0,
				104,
				0,
				112,
				0,
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("msg"), alSym("i64")}, []any{alSym("status"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_xf_pack_graph_run", alSym("v"), alSym("allow_small"), alSym("st")},
				[]any{alSym("ret"), alSym("msg"), alSym("status")},
			},
		},
	}, []any{alSym("routine"), "rt_w2p_xf_pack_graph_run", []any{[]any{alSym("v"), alSym("val")}, []any{alSym("$x7"), alSym("allow_small"), alSym("st")}}, alSym("->"), []any{alSym("i64"), alSym("i64")}, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("let*"),
		[]any{[]any{alSym("$x2"), alSym("root"), 0, alSym("scan"), 0}},
		[]any{alSym("call-void"), "rt_w2p_zero_qwords", []any{alSym("$x6"), alSym("st"), 24}, 256},
		[]any{
			alSym("set!"),
			alSym("root"),
			[]any{alSym("call"), "rt_w2p_xf_val", alSym("st"), []any{alSym("val->i64"), alSym("v")}},
		},
		[]any{
			alSym("while"),
			[]any{
				alSym("and"),
				[]any{alSym("=="), []any{alSym("$x6"), alSym("st"), 48}, 0},
				[]any{alSym("u<"), alSym("scan"), []any{alSym("$x6"), alSym("st"), 16}},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("next_scan"), alSym("i64")}, []any{alSym("field"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_xf_pack_loop", alSym("st"), alSym("scan")},
				[]any{alSym("set!"), alSym("scan"), alSym("next_scan")},
				[]any{
					alSym("$x12"),
					alSym("field"),
					[]any{
						alSym("$x8"),
						[]any{
							alSym("obj_p"),
							[]any{
								alSym("$x40"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
								48,
								alSym("scan"),
							},
							alSym("totb"),
							[]any{alSym("shr"), []any{alSym("$x6"), alSym("obj_p"), 0}, 8},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("fs"), alSym("i64")}, []any{alSym("fe"), alSym("i64")}},
							[]any{alSym("call"), "rt_w2p_xf_fields", alSym("obj_p")},
							[]any{
								alSym("$x9"),
								[]any{alSym("f"), alSym("field")},
								[]any{
									alSym("while"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), []any{alSym("$x6"), alSym("st"), 48}, 0},
										[]any{alSym("u<"), alSym("f"), alSym("fe")},
									},
									[]any{
										alSym("$x8"),
										[]any{
											alSym("fa"),
											[]any{
												alSym("$x40"),
												[]any{
													alSym("+"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
													48,
												},
												alSym("scan"),
												alSym("f"),
											},
											alSym("fw"),
											[]any{alSym("$x6"), alSym("fa"), 0},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym(">"), alSym("fw"), 0},
												[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
												[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 3}, 3},
											},
											[]any{
												alSym("$x9"),
												[]any{alSym("nw"), []any{alSym("call"), "rt_w2p_xf_val", alSym("st"), alSym("fw")}},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{
														alSym("i64->ptr"),
														[]any{
															alSym("$x40"),
															[]any{alSym("+"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0}, 48},
															alSym("scan"),
															alSym("f"),
														},
													},
													0,
													alSym("nw"),
												},
											},
										},
									},
									[]any{alSym("$x23"), alSym("f"), 8},
								},
							},
						},
						[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
					},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{alSym("=="), []any{alSym("$x6"), alSym("st"), 48}, 0},
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("$x6"), alSym("st"), 56}, 0},
					[]any{alSym("!="), []any{alSym("$x6"), alSym("st"), 112}, 0},
				},
			},
			[]any{
				alSym("call"),
				"rt_w2p_xf_reserve",
				alSym("st"),
				[]any{alSym("shl"), []any{alSym("$x6"), alSym("st"), 88}, 3},
			},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("status"),
				[]any{alSym("$x6"), alSym("st"), 48},
				alSym("used"),
				[]any{alSym("$x6"), alSym("st"), 16},
				alSym("nref"),
				[]any{alSym("$x6"), alSym("st"), 88},
				alSym("plen"),
				[]any{alSym("+"), []any{alSym("+"), 24, alSym("used")}, []any{alSym("shl"), alSym("nref"), 3}},
				alSym("need"),
				[]any{alSym("and"), []any{alSym("+"), alSym("plen"), 4119}, -4096},
				alSym("msg"),
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("status"), 0},
						[]any{alSym("=="), alSym("nref"), 0},
						[]any{alSym("!="), alSym("allow_small"), 0},
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("$x6"), alSym("st"), 56}, 0},
							[]any{alSym("u<="), alSym("plen"), 262144},
						},
					},
					[]any{
						alSym("call"),
						"rt_w2p_poa_alloc",
						[]any{alSym("call"), "rt_w2p_poa_state"},
						[]any{alSym("+"), 24, alSym("plen")},
					},
					0,
				},
			},
			[]any{
				alSym("$x12"),
				alSym("msg"),
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg"), 48}},
					[]any{
						alSym("i64->ptr"),
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
							48,
						},
					},
					alSym("used"),
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("status"), 0},
						[]any{alSym("!="), []any{alSym("$x6"), alSym("st"), 56}, 0},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("cap"), []any{alSym("$x6"), alSym("st"), 8}},
						[]any{
							alSym("set!"),
							alSym("msg"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 56, 0},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("keep"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("arch-id")}, 1},
									[]any{alSym("and"), []any{alSym("+"), alSym("need"), 16383}, -16384},
									alSym("need"),
								},
							},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("and"),
									[]any{alSym("<"), []any{alSym("call"), "rt_w2p_xf_blk_cls", alSym("cap")}, 0},
									[]any{alSym(">="), []any{alSym("-"), alSym("cap"), alSym("keep")}, 65536},
								},
								[]any{
									alSym("sys-void"),
									alSym("munmap"),
									[]any{alSym("+"), alSym("msg"), alSym("keep")},
									[]any{alSym("-"), alSym("cap"), alSym("keep")},
								},
								[]any{alSym("set!"), alSym("cap"), alSym("keep")},
							},
						},
						[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("msg")}, 0, 0, 8, alSym("cap")},
					},
					[]any{
						alSym("$x13"),
						alSym("status"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("msg"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("allow_small"), 0},
										[]any{alSym("u<="), alSym("plen"), 232},
									},
									[]any{alSym("call"), "rt_w2p_smsg_alloc"},
									[]any{alSym("call"), "rt_w2p_msg_alloc", alSym("plen")},
								},
							},
							[]any{
								alSym("$x13"),
								alSym("msg"),
								[]any{alSym("set!"), alSym("status"), 2},
								[]any{
									alSym("progn"),
									[]any{
										alSym("$x11"),
										[]any{
											alSym(">"),
											alSym("need"),
											[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
										},
										[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("msg")}, 0, 0, 8, alSym("need")},
									},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg"), 48}},
										[]any{
											alSym("i64->ptr"),
											[]any{
												alSym("+"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
												48,
											},
										},
										alSym("used"),
									},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("$x13"),
				alSym("status"),
				[]any{
					alSym("progn"),
					[]any{
						alSym("$x3"),
						[]any{alSym("i64->ptr"), alSym("msg")},
						16,
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("nref"), 0},
							[]any{alSym("or"), alSym("plen"), 288230376151711744},
							alSym("plen"),
						},
						24,
						alSym("root"),
						32,
						alSym("used"),
						40,
						alSym("nref"),
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nref"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("msg"), 48}, alSym("used")}},
							[]any{alSym("i64->ptr"), []any{alSym("$x6"), alSym("st"), 72}},
							[]any{alSym("shl"), alSym("nref"), 3},
						},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_w2p_xf_release_refs",
					[]any{alSym("$x6"), alSym("st"), 72},
					alSym("nref"),
				},
			},
			[]any{
				alSym("$x12"),
				[]any{alSym("$x6"), alSym("st"), 56},
				[]any{
					alSym("call-void"),
					"rt_w2p_xf_blk_release",
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
					[]any{alSym("$x6"), alSym("st"), 8},
				},
			},
			[]any{
				alSym("$x12"),
				[]any{alSym("$x6"), alSym("st"), 64},
				[]any{
					alSym("call-void"),
					"rt_w2p_xf_blk_release",
					[]any{alSym("$x6"), alSym("st"), 24},
					[]any{alSym("shl"), []any{alSym("$x6"), alSym("st"), 32}, 4},
				},
			},
			[]any{
				alSym("$x12"),
				[]any{alSym("$x6"), alSym("st"), 96},
				[]any{
					alSym("sys-void"),
					alSym("munmap"),
					[]any{alSym("$x6"), alSym("st"), 72},
					[]any{alSym("shl"), []any{alSym("$x6"), alSym("st"), 80}, 3},
				},
			},
			[]any{alSym("ret"), alSym("msg"), alSym("status")},
		},
	}}}
}

// Compact Wave 2 parallel transfer routines (part 7).
// local
func xaAirRtW2pXferG7() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_xfer_pack",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w2p_xfer_pack_opt", alSym("v"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xfer_fail_msg",
			[]any{[]any{alSym("status"), alSym("i64")}},
			alSym("val"),
			[]any{
				alSym("$x14"),
				[]any{alSym("=="), alSym("status"), 4},
				[]any{alSym("data"), "rt_d_w2p_eb_escape"},
			},
			[]any{
				alSym("$x14"),
				[]any{alSym("=="), alSym("status"), 3},
				[]any{alSym("data"), "rt_d_w2p_msg_xfer_big"},
			},
			[]any{
				alSym("$x14"),
				[]any{alSym("=="), alSym("status"), 1},
				[]any{alSym("data"), "rt_d_w2p_msg_xfer_cell"},
			},
			[]any{alSym("ret"), []any{alSym("data"), "rt_d_w2p_msg_xfer_bad"}},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xfer_raise",
			[]any{[]any{alSym("status"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("status"), 2},
				[]any{alSym("call-void"), "rt_gc_oom"},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("m"), alSym("val"), []any{alSym("call"), "rt_w2p_xfer_fail_msg", alSym("status")}}},
				[]any{alSym("tailcall"), "rt_fatal_str", alSym("m")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_reloc_range",
			[]any{[]any{alSym("$x7"), alSym("dst"), alSym("n")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("p"),
					alSym("dst"),
					alSym("end"),
					[]any{alSym("+"), alSym("dst"), alSym("n")},
					alSym("bias"),
					[]any{alSym("xor"), alSym("dst"), -9223372036854775808},
					alSym("has_fut"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("p"), alSym("end")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{
								alSym("$x2"),
								alSym("hdr"),
								[]any{alSym("load"), alSym("i64"), alSym("pp"), 0},
								alSym("sub"),
								[]any{alSym("and"), alSym("hdr"), 248},
								alSym("totb"),
								[]any{alSym("shr"), alSym("hdr"), 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 8},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("w0"),
									[]any{alSym("load"), alSym("i64"), alSym("pp"), 8},
									alSym("w1"),
									[]any{alSym("load"), alSym("i64"), alSym("pp"), 16},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("w0"), 0},
										[]any{alSym("!="), []any{alSym("and"), alSym("w0"), 7}, 0},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("pp"),
										8,
										[]any{alSym("+"), alSym("w0"), alSym("bias")},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("w1"), 0},
										[]any{alSym("!="), []any{alSym("and"), alSym("w1"), 7}, 0},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("pp"),
										16,
										[]any{alSym("+"), alSym("w1"), alSym("bias")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("sub"), 16},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 104},
									[]any{
										alSym("$x8"),
										[]any{
											alSym("fe0"),
											[]any{
												alSym("+"),
												16,
												[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}, 3},
											},
											alSym("fe"),
											[]any{alSym("if"), []any{alSym("u>"), alSym("fe0"), alSym("totb")}, alSym("totb"), alSym("fe0")},
											alSym("f"),
											16,
										},
										[]any{
											alSym("while"),
											[]any{alSym("u<"), alSym("f"), alSym("fe")},
											[]any{
												alSym("$x9"),
												[]any{alSym("w"), []any{alSym("load"), alSym("i64"), alSym("pp"), alSym("f")}},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("<"), alSym("w"), 0},
														[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("pp"),
														alSym("f"),
														[]any{alSym("+"), alSym("w"), alSym("bias")},
													},
												},
											},
											[]any{alSym("$x23"), alSym("f"), 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 232},
										[]any{
											alSym("$x9"),
											[]any{alSym("f"), 16},
											[]any{
												alSym("while"),
												[]any{alSym("u<"), alSym("f"), alSym("totb")},
												[]any{
													alSym("$x9"),
													[]any{alSym("w"), []any{alSym("load"), alSym("i64"), alSym("pp"), alSym("f")}},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("<"), alSym("w"), 0},
															[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															alSym("pp"),
															alSym("f"),
															[]any{alSym("+"), alSym("w"), alSym("bias")},
														},
													},
												},
												[]any{alSym("$x23"), alSym("f"), 8},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sub"), 168},
											[]any{
												alSym("$x9"),
												[]any{alSym("w"), []any{alSym("load"), alSym("i64"), alSym("pp"), 16}},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("<"), alSym("w"), 0},
														[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("pp"),
														16,
														[]any{alSym("+"), alSym("w"), alSym("bias")},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 32},
												[]any{
													alSym("$x9"),
													[]any{alSym("f"), 32},
													[]any{
														alSym("while"),
														[]any{alSym("u<"), alSym("f"), alSym("totb")},
														[]any{
															alSym("$x9"),
															[]any{alSym("w"), []any{alSym("load"), alSym("i64"), alSym("pp"), alSym("f")}},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym("<"), alSym("w"), 0},
																	[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	alSym("pp"),
																	alSym("f"),
																	[]any{alSym("+"), alSym("w"), alSym("bias")},
																},
															},
														},
														[]any{alSym("$x23"), alSym("f"), 8},
													},
												},
												[]any{
													alSym("$x11"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), alSym("sub"), 24},
														[]any{alSym("=="), alSym("sub"), 40},
														[]any{alSym("=="), alSym("sub"), 64},
														[]any{alSym("=="), alSym("sub"), 120},
														[]any{alSym("=="), alSym("sub"), 152},
														[]any{alSym("=="), alSym("sub"), 176},
														[]any{alSym("=="), alSym("sub"), 200},
													},
													[]any{
														alSym("$x9"),
														[]any{alSym("w"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("<"), alSym("w"), 0},
																[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																alSym("pp"),
																8,
																[]any{alSym("+"), alSym("w"), alSym("bias")},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("sub"), 176},
														[]any{
															alSym("$x9"),
															[]any{alSym("pend"), []any{alSym("load"), alSym("i64"), alSym("pp"), 16}},
															[]any{
																alSym("$x15"),
																[]any{
																	alSym("and"),
																	[]any{alSym("!="), alSym("pend"), 0},
																	[]any{alSym("!="), alSym("pend"), 1},
																	[]any{alSym("!="), alSym("pend"), 2},
																},
																alSym("has_fut"),
																1,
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
						[]any{alSym("$x23"), alSym("p"), alSym("totb")},
					},
				},
				[]any{alSym("ret"), alSym("has_fut")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_leaf_sum",
			[]any{[]any{alSym("$x7"), alSym("refs"), alSym("nref")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("sum"), 0, alSym("i"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("nref")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("r"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("refs")}, alSym("i"), 8, 0},
							alSym("rk"),
							[]any{alSym("and"), alSym("r"), 7},
						},
						[]any{
							alSym("$x15"),
							[]any{alSym("or"), []any{alSym("=="), alSym("rk"), 1}, []any{alSym("=="), alSym("rk"), 3}},
							alSym("sum"),
							[]any{
								alSym("+"),
								alSym("sum"),
								[]any{alSym("shr"), []any{alSym("$x6"), []any{alSym("-"), alSym("r"), alSym("rk")}, 16}, 8},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("sum")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_leaf_rebase",
			[]any{[]any{alSym("$x7"), alSym("w"), alSym("refs"), alSym("nref"), alSym("start")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<="), alSym("w"), 0},
						[]any{
							alSym("not"),
							[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("=="), alSym("tg"), 5}},
						},
					},
					[]any{alSym("ret"), alSym("w")},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("obj"),
						[]any{alSym("-"), alSym("w"), alSym("tg")},
						alSym("hdr"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 4}, 0},
							[]any{
								alSym("not"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("tg"), 2},
									[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 144},
								},
							},
						},
						[]any{alSym("ret"), alSym("w")},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("i"), 0, alSym("p"), alSym("start")},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("nref")},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("r"),
									[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("refs")}, alSym("i"), 8, 0},
									alSym("rk"),
									[]any{alSym("and"), alSym("r"), 7},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("rk"), 1}, []any{alSym("=="), alSym("rk"), 3}},
									[]any{
										alSym("$x9"),
										[]any{alSym("m"), []any{alSym("-"), alSym("r"), alSym("rk")}},
										[]any{
											alSym("$x14"),
											[]any{alSym("=="), []any{alSym("+"), alSym("m"), 16}, alSym("obj")},
											[]any{alSym("or"), alSym("p"), alSym("tg")},
										},
										[]any{
											alSym("$x23"),
											alSym("p"),
											[]any{
												alSym("shr"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 16},
												8,
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
				},
				[]any{alSym("ret"), alSym("w")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_leaf_copy",
			[]any{[]any{alSym("$x7"), alSym("dst"), alSym("n"), alSym("refs"), alSym("nref")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("end"),
					[]any{alSym("+"), alSym("dst"), alSym("n")},
					alSym("p"),
					alSym("end"),
					alSym("i"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("nref")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("r"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("refs")}, alSym("i"), 8, 0},
							alSym("rk"),
							[]any{alSym("and"), alSym("r"), 7},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("rk"), 1}, []any{alSym("=="), alSym("rk"), 3}},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("obj"),
									[]any{alSym("+"), []any{alSym("-"), alSym("r"), alSym("rk")}, 16},
									alSym("hdr"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
									alSym("sz"),
									[]any{alSym("shr"), alSym("hdr"), 8},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("p")},
									[]any{alSym("i64->ptr"), alSym("obj")},
									alSym("sz"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("p")},
									0,
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("rk"), 1},
										[]any{alSym("or"), []any{alSym("and"), alSym("hdr"), -249}, 16},
										[]any{alSym("and"), alSym("hdr"), -5},
									},
								},
								[]any{alSym("$x23"), alSym("p"), alSym("sz")},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("set!"), alSym("p"), alSym("dst")},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("p"), alSym("end")},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("fs"), alSym("i64")}, []any{alSym("fe"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_xf_fields", alSym("p")},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("fs"), alSym("fe")},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("slot"),
									[]any{alSym("+"), alSym("p"), alSym("fs")},
									alSym("w"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("slot")},
									0,
									[]any{
										alSym("call"),
										"rt_w2p_xf_leaf_rebase",
										alSym("w"),
										alSym("refs"),
										alSym("nref"),
										alSym("end"),
									},
								},
							},
							[]any{alSym("$x23"), alSym("fs"), 8},
						},
					},
					[]any{
						alSym("$x23"),
						alSym("p"),
						[]any{
							alSym("shr"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
							8,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xfer_unpack",
			[]any{[]any{alSym("msg"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("msg"), 0},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg")}},
					[]any{alSym("nref"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("mp"), 40}},
				},
				[]any{
					alSym("$x12"),
					alSym("nref"),
					[]any{alSym("tailcall"), "rt_w2p_xfer_unpack_refs", alSym("msg")},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("root"),
						[]any{alSym("load"), alSym("i64"), alSym("mp"), 24},
						alSym("n"),
						[]any{alSym("load"), alSym("i64"), alSym("mp"), 32},
					},
					[]any{alSym("$x14"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("i64->val"), alSym("root")}},
					[]any{
						alSym("$x9"),
						[]any{alSym("dst"), []any{alSym("call"), "rt_alloc", alSym("n")}},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("dst")},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg"), 48}},
							alSym("n"),
						},
						[]any{alSym("call"), "rt_w2p_xf_reloc_range", alSym("dst"), alSym("n")},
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
			},
		},
	}
}

// Compact Wave 2 parallel transfer routines (part 8).
// local
func xaAirRtW2pXferG8() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_xfer_unpack_refs",
			[]any{[]any{alSym("msg"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg")}},
					[]any{
						alSym("$x2"),
						alSym("root"),
						[]any{alSym("load"), alSym("i64"), alSym("mp"), 24},
						alSym("n"),
						[]any{alSym("load"), alSym("i64"), alSym("mp"), 32},
						alSym("nref"),
						[]any{alSym("load"), alSym("i64"), alSym("mp"), 40},
						alSym("refs"),
						[]any{alSym("+"), []any{alSym("+"), alSym("msg"), 48}, alSym("n")},
						alSym("sb"),
						[]any{alSym("tc-load"), alSym("sandbox")},
					},
					[]any{
						alSym("capped"),
						alSym("b1"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("sb"), 1},
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{alSym(">"), []any{alSym("call"), "rt_w1s_max_heap_cap"}, 0},
						},
					},
					[]any{
						alSym("$x2"),
						alSym("extra"),
						[]any{
							alSym("if"),
							[]any{alSym("and"), alSym("capped"), []any{alSym(">"), alSym("nref"), 0}},
							[]any{alSym("call"), "rt_w2p_xf_leaf_sum", alSym("refs"), alSym("nref")},
							0,
						},
						alSym("i"),
						0,
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym(">"), alSym("nref"), 0}, []any{alSym("not"), alSym("capped")}},
					[]any{alSym("call-void"), "rt_w2p_hold_gc_pressure"},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("total"),
						[]any{alSym("+"), alSym("n"), alSym("extra")},
						alSym("dst"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("total"), 0},
							0,
							[]any{alSym("call"), "rt_alloc", alSym("total")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("dst")},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg"), 48}},
							alSym("n"),
						},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym(">"), alSym("extra"), 0},
						[]any{
							alSym("call-void"),
							"rt_w2p_xf_leaf_copy",
							alSym("dst"),
							alSym("n"),
							alSym("refs"),
							alSym("nref"),
						},
						[]any{
							alSym("set!"),
							alSym("root"),
							[]any{
								alSym("call"),
								"rt_w2p_xf_leaf_rebase",
								alSym("root"),
								alSym("refs"),
								alSym("nref"),
								[]any{alSym("+"), alSym("dst"), alSym("n")},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("nref")},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("e"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("refs")}, alSym("i"), 8, 0},
								alSym("k"),
								[]any{alSym("and"), alSym("e"), 7},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("not"), alSym("capped")},
									[]any{alSym("or"), []any{alSym("=="), alSym("k"), 1}, []any{alSym("=="), alSym("k"), 3}},
								},
								[]any{
									alSym("$x13"),
									[]any{alSym("call"), "rt_w2p_sbin_register", []any{alSym("-"), alSym("e"), alSym("k")}},
									[]any{alSym("call-void"), "rt_gc_oom"},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("$x14"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("i64->val"), alSym("root")}},
					[]any{
						alSym("$x12"),
						[]any{alSym("call"), "rt_w2p_xf_reloc_range", alSym("dst"), alSym("n")},
						[]any{
							alSym("$x9"),
							[]any{alSym("p"), alSym("dst"), alSym("end"), []any{alSym("+"), alSym("dst"), alSym("n")}},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("p"), alSym("end")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hdr"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 176},
										[]any{
											alSym("$x9"),
											[]any{
												alSym("pend"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 16},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("!="), alSym("pend"), 0},
													[]any{alSym("!="), alSym("pend"), 1},
													[]any{alSym("!="), alSym("pend"), 2},
												},
												[]any{
													alSym("$x13"),
													[]any{alSym("call"), "rt_w1s_fut_weak_reg", alSym("p"), alSym("pend"), 0},
													[]any{alSym("call-void"), "rt_gc_oom"},
													[]any{
														alSym("xadd"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 56}},
														0,
														1,
													},
												},
											},
										},
									},
									[]any{alSym("$x23"), alSym("p"), []any{alSym("shr"), alSym("hdr"), 8}},
								},
							},
						},
					},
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
		},
	}
}

// Compact Wave 2 parallel TCP/socket routines (part 1).
// local
func xaAirRtW2pTcpG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_env_get",
			[]any{[]any{alSym("$x7"), alSym("key_ptr"), alSym("key_len")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ep"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
						0,
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("ep"), 0}, []any{alSym("ret"), 0, 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("ent"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("ent"), 0}, []any{alSym("ret"), 0, 0}},
						[]any{
							alSym("$x9"),
							[]any{alSym("match"), 1, alSym("i"), 0},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("key_len")},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("ce"),
										[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("ent")}, alSym("i")},
										alSym("ck"),
										[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("key_ptr")}, alSym("i")},
									},
									[]any{
										alSym("$x11"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("ce"), 0},
											[]any{alSym("!="), alSym("ce"), alSym("ck")},
										},
										[]any{alSym("set!"), alSym("match"), 0},
										[]any{alSym("break")},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("$x12"),
								alSym("match"),
								[]any{
									alSym("$x9"),
									[]any{alSym("vptr"), []any{alSym("+"), alSym("ent"), alSym("key_len")}, alSym("vlen"), 0},
									[]any{
										alSym("while"),
										[]any{
											alSym("!="),
											[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("vptr")}, alSym("vlen")},
											0,
										},
										[]any{alSym("$x23"), alSym("vlen"), 1},
									},
									[]any{alSym("ret"), alSym("vptr"), alSym("vlen")},
								},
							},
						},
					},
					[]any{alSym("$x23"), alSym("ep"), 8},
				},
				[]any{alSym("ret"), 0, 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_cookie_get",
			nil,
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("vp"), alSym("i64")}, []any{alSym("vl"), alSym("i64")}},
				[]any{
					alSym("call"),
					"rt_w2p_env_get",
					[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_env_cookie"}},
					18,
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("vp"), 0},
						[]any{alSym("<"), alSym("vl"), 16},
						[]any{alSym(">"), alSym("vl"), 256},
					},
					[]any{alSym("ret"), 0, 0},
				},
				[]any{alSym("ret"), alSym("vp"), alSym("vl")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_parse_ipv4",
			[]any{[]any{alSym("$x7"), alSym("s_ptr"), alSym("slen")}},
			alSym("i64"),
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("slen"), 9},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("lc"),
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_localhost"}},
						alSym("eq_p"),
						1,
						alSym("k"),
						0,
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), 9},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("k")},
								},
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("lc")}, alSym("k")},
								},
							},
							[]any{alSym("progn"), []any{alSym("set!"), alSym("eq_p"), 0}, []any{alSym("break")}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{alSym("$x14"), []any{alSym("!="), alSym("eq_p"), 0}, 16777343},
				},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("out"), 0, alSym("shift"), 0, alSym("pos"), 0, alSym("oct"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("oct"), 4},
					[]any{alSym("if"), []any{alSym(">="), alSym("pos"), alSym("slen")}, []any{alSym("ret"), -1}},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("d0"),
							[]any{
								alSym("-"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("pos")},
								},
								48,
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("d0"), 0}, []any{alSym(">"), alSym("d0"), 9}},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("val_o"), alSym("d0")},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("pos"), alSym("slen")},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("d"),
										[]any{
											alSym("-"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("pos")},
											},
											48,
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
										[]any{alSym("break")},
									},
									[]any{alSym("set!"), alSym("val_o"), []any{alSym("$x22"), alSym("val_o"), 10, alSym("d")}},
									[]any{alSym("if"), []any{alSym(">"), alSym("val_o"), 255}, []any{alSym("ret"), -1}},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
							},
							[]any{
								alSym("set!"),
								alSym("out"),
								[]any{alSym("$x20"), alSym("out"), alSym("val_o"), alSym("shift")},
							},
							[]any{alSym("$x23"), alSym("shift"), 8},
							[]any{alSym("set!"), alSym("oct"), []any{alSym("+"), alSym("oct"), 1}},
							[]any{
								alSym("$x11"),
								[]any{alSym("<"), alSym("oct"), 4},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym(">="), alSym("pos"), alSym("slen")},
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("pos")},
											},
											46,
										},
									},
									[]any{alSym("ret"), -1},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
							},
						},
					},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("pos"), alSym("slen")}, []any{alSym("ret"), -1}},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_bind_addr",
			nil,
			alSym("i64"),
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("vp"), alSym("i64")}, []any{alSym("vl"), alSym("i64")}},
				[]any{
					alSym("call"),
					"rt_w2p_env_get",
					[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_env_bind"}},
					16,
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("or"), []any{alSym("=="), alSym("vp"), 0}, []any{alSym("=="), alSym("vl"), 0}},
					16777343,
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("ip"), []any{alSym("call"), "rt_w2p_parse_ipv4", alSym("vp"), alSym("vl")}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("ip"), 0},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_bind"}},
					},
					[]any{alSym("ret"), alSym("ip")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_hmac_sha256_raw",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("k_ptr"),
					alSym("k_len"),
					alSym("m_ptr"),
					alSym("m_len"),
					alSym("out32"),
				},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_hmac_sha256_raw",
				alSym("k_ptr"),
				alSym("k_len"),
				alSym("m_ptr"),
				alSym("m_len"),
				alSym("out32"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_mac",
			[]any{[]any{alSym("$x7"), alSym("lbl8_ptr"), alSym("n1_ptr"), alSym("n2_ptr"), alSym("out32")}},
			alSym("i64"),
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_cookie_get"},
				[]any{alSym("if"), []any{alSym("=="), alSym("ck_p"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 72}}},
					[]any{alSym("memcpy"), alSym("buf"), []any{alSym("i64->ptr"), alSym("lbl8_ptr")}, 8},
					[]any{
						alSym("memcpy"),
						[]any{alSym("ptr+"), alSym("buf"), 8},
						[]any{alSym("i64->ptr"), alSym("n1_ptr")},
						32,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("ptr+"), alSym("buf"), 40},
						[]any{alSym("i64->ptr"), alSym("n2_ptr")},
						32,
					},
					[]any{
						alSym("call-void"),
						"rt_w2p_hmac_sha256_raw",
						alSym("ck_p"),
						alSym("ck_l"),
						[]any{alSym("ptr->i64"), alSym("buf")},
						72,
						alSym("out32"),
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_ct_eq",
			[]any{[]any{alSym("$x7"), alSym("a"), alSym("b"), alSym("n")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("acc"), 0, alSym("i"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("set!"),
						alSym("acc"),
						[]any{
							alSym("or"),
							alSym("acc"),
							[]any{
								alSym("xor"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("a")}, alSym("i")},
								},
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("b")}, alSym("i")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("=="), alSym("acc"), 0}, 1, 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_hs_reg",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("slots"),
					[]any{alSym("sym-addr"), "rt_hs_slots"},
					alSym("v"),
					[]any{alSym("+"), alSym("fd"), 1},
					alSym("e_bit"),
					[]any{alSym("shl"), 1, 40},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 32},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("sp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}, 0},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{alSym("cas"), alSym("i64"), alSym("sp"), 0, 0, alSym("v")},
										[]any{alSym("if"), alSym("ok"), []any{alSym("ret"), 1}},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("start"),
							[]any{
								alSym("and"),
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hs_next"}},
									0,
									1,
								},
								31,
							},
							alSym("d"),
							0,
							alSym("ev_done"),
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("d"), 32},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("idx"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), alSym("start"), alSym("d")}, 31},
									},
									[]any{
										alSym("sp"),
										alSym("ptr"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("idx"), 3}},
										},
									},
									[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("cur"), 0},
										[]any{alSym("u<"), alSym("cur"), alSym("e_bit")},
									},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{
											alSym("cas"),
											alSym("i64"),
											alSym("sp"),
											0,
											alSym("cur"),
											[]any{alSym("or"), alSym("cur"), alSym("e_bit")},
										},
										[]any{
											alSym("$x11"),
											alSym("ok"),
											[]any{alSym("sys-void"), alSym("shutdown"), []any{alSym("-"), alSym("cur"), 1}, 2},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												alSym("sp"),
												0,
												[]any{alSym("or"), alSym("cur"), []any{alSym("shl"), 1, 41}},
											},
											[]any{
												alSym("$x9"),
												[]any{alSym("wt"), 0},
												[]any{
													alSym("while"),
													[]any{
														alSym("and"),
														[]any{alSym("<"), alSym("wt"), 100000},
														[]any{alSym("!="), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}, 0},
													},
													[]any{alSym("sys-void"), alSym("sched_yield")},
													[]any{alSym("$x23"), alSym("wt"), 1},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}, 0},
												[]any{
													alSym("let-mv"),
													[]any{[]any{alSym("o2"), alSym("i64")}, []any{alSym("ok2"), alSym("b1")}},
													[]any{alSym("cas"), alSym("i64"), alSym("sp"), 0, 0, alSym("v")},
													[]any{alSym("if"), alSym("ok2"), []any{alSym("ret"), 1}},
												},
											},
											[]any{alSym("set!"), alSym("ev_done"), 1},
											[]any{alSym("break")},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("+"), alSym("d"), 1}},
						},
						[]any{alSym("$x13"), alSym("ev_done"), []any{alSym("ret"), 0}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
	}
}

// Compact Wave 2 parallel TCP/socket routines (part 2).
// local
func xaAirRtW2pTcpG2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_hs_rel",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("slots"),
					[]any{alSym("sym-addr"), "rt_hs_slots"},
					alSym("v"),
					[]any{alSym("+"), alSym("fd"), 1},
					alSym("e_bit"),
					[]any{alSym("shl"), 1, 40},
					alSym("d_bit"),
					[]any{alSym("shl"), 1, 41},
					alSym("i"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 32},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}}},
							},
							[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("cur"), alSym("v")},
								[]any{alSym("=="), alSym("cur"), []any{alSym("or"), alSym("v"), alSym("e_bit")}},
								[]any{alSym("=="), alSym("cur"), []any{alSym("or"), alSym("v"), alSym("d_bit")}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("cur"), alSym("v")},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{alSym("cas"), alSym("i64"), alSym("sp"), 0, alSym("v"), 0},
										[]any{alSym("if"), alSym("ok"), []any{alSym("ret"), 1}},
									},
								},
								[]any{
									alSym("$x12"),
									[]any{alSym("and"), alSym("cur"), alSym("e_bit")},
									[]any{alSym("progn"), []any{alSym("sys-void"), alSym("sched_yield")}, []any{alSym("continue")}},
								},
								[]any{
									alSym("$x12"),
									[]any{alSym("and"), alSym("cur"), alSym("d_bit")},
									[]any{
										alSym("progn"),
										[]any{alSym("store-rel"), alSym("i64"), alSym("sp"), 0, 0},
										[]any{alSym("ret"), 0},
									},
								},
								[]any{alSym("ret"), 0},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_cpend_claim",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tbl"),
					[]any{alSym("sym-addr"), "rt_conn_pend"},
					alSym("s0"),
					[]any{
						alSym("and"),
						[]any{
							alSym("xadd"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cpend_next"}},
							0,
							1,
						},
						255,
					},
					alSym("idx"),
					[]any{alSym("$x13"), alSym("s0"), 1, alSym("s0")},
					alSym("d"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("d"), 255},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("idx"), 3}}},
							},
							[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}},
						},
						[]any{
							alSym("$x13"),
							[]any{alSym("$x21"), alSym("cur"), 62, 1},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("ng"),
									[]any{alSym("and"), []any{alSym("+"), []any{alSym("shr"), alSym("cur"), 48}, 1}, 8191},
									alSym("nv"),
									[]any{alSym("$x28"), alSym("ng"), 48, []any{alSym("shl"), 1, 62}},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{alSym("cas"), alSym("i64"), alSym("sp"), 0, alSym("cur"), alSym("nv")},
									[]any{
										alSym("$x14"),
										alSym("ok"),
										[]any{alSym("or"), []any{alSym("shl"), alSym("ng"), 8}, alSym("idx")},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
					[]any{alSym("$x15"), []any{alSym(">="), alSym("idx"), 256}, alSym("idx"), 1},
					[]any{alSym("set!"), alSym("d"), []any{alSym("+"), alSym("d"), 1}},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_read_exact",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("buf"), alSym("n")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("off"), alSym("i64"), 0},
					[]any{alSym("pfd"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{
						alSym("$x2"),
						alSym("apfd"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						alSym("ats"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 16}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), alSym("n")},
					[]any{
						alSym("impl"),
						[]any{alSym("static"), []any{alSym("progn")}},
						[]any{
							alSym("linux"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("pfd"),
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
							},
							[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 1}},
							[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
							[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, 100000000},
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
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("prc"), 0}, []any{alSym("=="), alSym("prc"), -4}},
									[]any{alSym("continue")},
								},
							},
						},
						[]any{
							alSym("android"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("pfd"),
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
							},
							[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 1}},
							[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
							[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, 100000000},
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
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("prc"), 0}, []any{alSym("=="), alSym("prc"), -4}},
									[]any{alSym("continue")},
								},
							},
						},
						[]any{
							alSym("apple"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("apfd")},
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
							},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("apfd")},
								4,
								[]any{alSym("trunc"), alSym("i16"), 1},
							},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("apfd")},
								6,
								[]any{alSym("trunc"), alSym("i16"), 0},
							},
							[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("ats")}, 0, 0, 8, 100000000},
							[]any{
								alSym("$x9"),
								[]any{alSym("prc"), []any{alSym("sys"), alSym("ppoll"), alSym("apfd"), 1, alSym("ats"), 0, 8}},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("prc"), 0}, []any{alSym("=="), alSym("prc"), -4}},
									[]any{alSym("continue")},
								},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("rc"),
							[]any{
								alSym("sys"),
								alSym("read"),
								alSym("fd"),
								[]any{alSym("+"), alSym("buf"), alSym("off")},
								[]any{alSym("-"), alSym("n"), alSym("off")},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
						[]any{alSym("if"), []any{alSym("<="), alSym("rc"), 0}, []any{alSym("ret"), 0}},
						[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_tcp_write_until",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("buf"), alSym("cnt"), alSym("dl_ns")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("off"), alSym("i64"), 0},
					[]any{alSym("pfd"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), alSym("cnt")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("rc"),
							[]any{
								alSym("sys"),
								alSym("sendto"),
								alSym("fd"),
								[]any{alSym("+"), alSym("buf"), alSym("off")},
								[]any{alSym("-"), alSym("cnt"), alSym("off")},
								16448,
								0,
								0,
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym(">"), alSym("rc"), 0},
							[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
							[]any{alSym("continue")},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
						[]any{alSym("if"), []any{alSym("!="), alSym("rc"), -11}, []any{alSym("ret"), -1}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("now"), 0},
									[]any{alSym(">="), alSym("now"), alSym("dl_ns")},
								},
								[]any{alSym("ret"), -1},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("dl_ns"), alSym("now")}}},
								[]any{
									alSym("$x3"),
									alSym("ts"),
									0,
									[]any{alSym("udiv"), alSym("rem"), 1000000000},
									8,
									[]any{alSym("urem"), alSym("rem"), 1000000000},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("pfd"),
									0,
									[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
								},
								[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 4}},
								[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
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
									[]any{alSym("if"), []any{alSym("<="), alSym("prc"), 0}, []any{alSym("ret"), -1}},
									[]any{
										alSym("$x9"),
										[]any{
											alSym("rev"),
											[]any{
												alSym("and"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("pfd"), 6}},
												65535,
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 56}, 0},
											[]any{alSym("ret"), -1},
										},
									},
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
			"rt_w2p_tcp_lock_until",
			[]any{[]any{alSym("$x7"), alSym("lock_ptr"), alSym("dl_ns")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lock_ptr")}},
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x13"),
						[]any{alSym("load-acq"), alSym("i64"), alSym("lp"), 0},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{alSym("cas"), alSym("i64"), alSym("lp"), 0, 0, 1},
							[]any{alSym("if"), alSym("ok"), []any{alSym("ret"), 0}},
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
								[]any{alSym(">="), alSym("now"), alSym("dl_ns")},
							},
							[]any{alSym("ret"), -1},
						},
						[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, 100000},
						[]any{alSym("sys-void"), alSym("nanosleep"), []any{alSym("ptr->i64"), alSym("ts")}, 0},
					},
				},
				[]any{alSym("ret"), -1},
			},
		},
	}
}

// Compact Wave 2 parallel TCP/socket routines (part 3).
// local
func xaAirRtW2pTcpG3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_nsec_server_hs",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tv"), alSym("ptr"), []any{alSym("alloca"), 16}}},
				[]any{alSym("$x3"), alSym("tv"), 0, 5, 8, 0},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{
							alSym("sys"),
							alSym("setsockopt"),
							alSym("fd"),
							1,
							20,
							[]any{alSym("ptr->i64"), alSym("tv")},
							16,
						},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_cookie_get"},
					[]any{alSym("if"), []any{alSym("=="), alSym("ck_p"), 0}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sbuf"), alSym("ptr"), []any{alSym("alloca"), 40}},
						[]any{
							alSym("ns_p"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("sbuf")}, 8},
						},
						[]any{alSym("cbuf"), alSym("ptr"), []any{alSym("alloca"), 64}},
						[]any{
							alSym("$x2"),
							alSym("nc_p"),
							[]any{alSym("ptr->i64"), alSym("cbuf")},
							alSym("cmac_p"),
							[]any{alSym("+"), alSym("nc_p"), 32},
							alSym("exp_p"),
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 32}},
							alSym("smac_p"),
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 32}},
						},
					},
					[]any{
						alSym("memcpy"),
						alSym("sbuf"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_magic"}}},
						8,
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("sys"), alSym("getrandom"), alSym("ns_p"), 32, 0}, 32},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("wn1"), []any{alSym("call"), "rt_w1s_now_ns"}},
						[]any{alSym("if"), []any{alSym("<"), alSym("wn1"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{
									alSym("call"),
									"rt_w2p_tcp_write_until",
									alSym("fd"),
									[]any{alSym("ptr->i64"), alSym("sbuf")},
									40,
									[]any{alSym("+"), alSym("wn1"), 5000000000},
								},
								0,
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("rrc"), -4},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("rrc"), -4},
							[]any{
								alSym("set!"),
								alSym("rrc"),
								[]any{alSym("sys"), alSym("recvfrom"), alSym("fd"), alSym("nc_p"), 64, 256, 0, 0},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("rrc"), 64}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("$x13"),
						[]any{
							alSym("call"),
							"rt_w2p_mac",
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_lbl_c"}},
							alSym("ns_p"),
							alSym("nc_p"),
							alSym("exp_p"),
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("$x13"),
						[]any{alSym("call"), "rt_w2p_ct_eq", alSym("exp_p"), alSym("cmac_p"), 32},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("$x13"),
						[]any{
							alSym("call"),
							"rt_w2p_mac",
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_lbl_s"}},
							alSym("nc_p"),
							alSym("ns_p"),
							alSym("smac_p"),
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("$x13"), []any{alSym("call"), "rt_w2p_hs_rel", alSym("fd")}, []any{alSym("ret"), 0}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("cnt_p"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_tcp_conn_cnt"}},
							},
							[]any{alSym("prev"), alSym("i64"), []any{alSym("xadd"), alSym("i64"), alSym("cnt_p"), 0, 1}},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("u>="), alSym("prev"), 128},
							[]any{alSym("xadd"), alSym("i64"), alSym("cnt_p"), 0, -1},
							[]any{
								alSym("$x9"),
								[]any{alSym("wn_c"), []any{alSym("call"), "rt_w1s_now_ns"}},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("wn_c"), 0},
									[]any{
										alSym("call"),
										"rt_w2p_tcp_write_until",
										alSym("fd"),
										[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_magic"}},
										8,
										[]any{alSym("+"), alSym("wn_c"), 5000000000},
									},
								},
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("wn2"), []any{alSym("call"), "rt_w1s_now_ns"}},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("wn2"), 0},
									[]any{
										alSym("<"),
										[]any{
											alSym("call"),
											"rt_w2p_tcp_write_until",
											alSym("fd"),
											alSym("smac_p"),
											32,
											[]any{alSym("+"), alSym("wn2"), 5000000000},
										},
										0,
									},
								},
								[]any{alSym("xadd"), alSym("i64"), alSym("cnt_p"), 0, -1},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{alSym("$x3"), alSym("tv"), 0, 30, 8, 0},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("<"),
								[]any{
									alSym("sys"),
									alSym("setsockopt"),
									alSym("fd"),
									1,
									20,
									[]any{alSym("ptr->i64"), alSym("tv")},
									16,
								},
								0,
							},
							[]any{alSym("xadd"), alSym("i64"), alSym("cnt_p"), 0, -1},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("ret"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_nsec_client_hs",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tv"), alSym("ptr"), []any{alSym("alloca"), 16}}},
				[]any{alSym("$x3"), alSym("tv"), 0, 5, 8, 0},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{
							alSym("sys"),
							alSym("setsockopt"),
							alSym("fd"),
							1,
							20,
							[]any{alSym("ptr->i64"), alSym("tv")},
							16,
						},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_cookie_get"},
					[]any{alSym("if"), []any{alSym("=="), alSym("ck_p"), 0}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sbuf"), alSym("ptr"), []any{alSym("alloca"), 40}},
						[]any{
							alSym("ns_p"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("sbuf")}, 8},
						},
						[]any{alSym("cbuf"), alSym("ptr"), []any{alSym("alloca"), 64}},
						[]any{
							alSym("$x2"),
							alSym("nc_p"),
							[]any{alSym("ptr->i64"), alSym("cbuf")},
							alSym("cmac_p"),
							[]any{alSym("+"), alSym("nc_p"), 32},
							alSym("smac_rx"),
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 32}},
							alSym("smac_exp"),
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 32}},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("r1"), -4},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("r1"), -4},
							[]any{
								alSym("set!"),
								alSym("r1"),
								[]any{
									alSym("sys"),
									alSym("recvfrom"),
									alSym("fd"),
									[]any{alSym("ptr->i64"), alSym("sbuf")},
									40,
									256,
									0,
									0,
								},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), alSym("r1"), 40},
							[]any{alSym("$x13"), alSym("r1"), []any{alSym("ret"), 2}},
							[]any{alSym("if"), []any{alSym(">"), alSym("r1"), 0}, []any{alSym("ret"), 4}},
							[]any{alSym("if"), []any{alSym("=="), alSym("r1"), -11}, []any{alSym("ret"), 3}},
							[]any{alSym("ret"), 5},
						},
					},
					[]any{
						alSym("$x14"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), alSym("sbuf"), 0},
							[]any{alSym("$x6"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_magic"}}, 0},
						},
						0,
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("sys"), alSym("getrandom"), alSym("nc_p"), 32, 0}, 32},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("$x13"),
						[]any{
							alSym("call"),
							"rt_w2p_mac",
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_lbl_c"}},
							alSym("ns_p"),
							alSym("nc_p"),
							alSym("cmac_p"),
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("wn3"), []any{alSym("call"), "rt_w1s_now_ns"}},
						[]any{alSym("if"), []any{alSym("<"), alSym("wn3"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{
									alSym("call"),
									"rt_w2p_tcp_write_until",
									alSym("fd"),
									alSym("nc_p"),
									64,
									[]any{alSym("+"), alSym("wn3"), 5000000000},
								},
								0,
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("r2"), -4},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("r2"), -4},
							[]any{
								alSym("set!"),
								alSym("r2"),
								[]any{alSym("sys"), alSym("recvfrom"), alSym("fd"), alSym("smac_rx"), 32, 256, 0, 0},
							},
						},
						[]any{
							alSym("$x14"),
							[]any{alSym("!="), alSym("r2"), 32},
							[]any{alSym("if"), []any{alSym(">"), alSym("r2"), 0}, 2, 0},
						},
					},
					[]any{
						alSym("$x13"),
						[]any{
							alSym("call"),
							"rt_w2p_mac",
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_lbl_s"}},
							alSym("nc_p"),
							alSym("ns_p"),
							alSym("smac_exp"),
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_w2p_ct_eq", alSym("smac_exp"), alSym("smac_rx"), 32},
							0,
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("$x3"), alSym("tv"), 0, 0, 8, 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("<"),
							[]any{
								alSym("sys"),
								alSym("setsockopt"),
								alSym("fd"),
								1,
								20,
								[]any{alSym("ptr->i64"), alSym("tv")},
								16,
							},
							0,
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_peer_lookup",
			[]any{[]any{alSym("nid"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("plk"),
						[]any{alSym("sym-addr"), "rt_peer_lock"},
						alSym("bkt"),
						[]any{alSym("and"), alSym("nid"), 255},
					},
					[]any{
						alSym("bkts"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_peer_buckets"}},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("plk")},
				[]any{
					alSym("$x9"),
					[]any{alSym("cur"), []any{alSym("loadx"), alSym("i64"), alSym("bkts"), alSym("bkt"), 8, 0}},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("cur"), 0},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								alSym("nid"),
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
							[]any{alSym("ret"), alSym("cur")},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
					[]any{alSym("ret"), 0},
				},
			},
		},
	}
}

// Compact Wave 2 parallel TCP/socket routines (part 4).
// local
func xaAirRtW2pTcpG4() any {
	return []any{[]any{alSym("routine"), "rt_w2p_validate_wire", []any{[]any{alSym("$x7"), alSym("cur"), alSym("end"), alSym("depth"), alSym("sym_bgt_ptr")}}, alSym("i64"), []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym(">="), alSym("depth"), 256},
			[]any{alSym("u>="), alSym("cur"), alSym("end")},
		},
		[]any{alSym("ret"), 0},
	}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sym_bgt_ptr")}},
			[]any{
				alSym("nb"),
				alSym("i64"),
				[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}, 1},
			},
		},
		[]any{alSym("if"), []any{alSym("<"), alSym("nb"), 0}, []any{alSym("ret"), 0}},
		[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("nb")},
	}, []any{
		alSym("$x9"),
		[]any{alSym("op"), []any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("cur")}, 0}},
		[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 1}},
		[]any{
			alSym("$x11"),
			[]any{alSym("=="), alSym("op"), 1},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("xv"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("sar"), []any{alSym("shl"), alSym("xv"), 3}, 3}, alSym("xv")},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("ret"), []any{alSym("+"), alSym("cur"), 8}},
			},
		},
		[]any{alSym("if"), []any{alSym("=="), alSym("op"), 0}, []any{alSym("ret"), alSym("cur")}},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("op"), 5},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("c"), alSym("i64"), alSym("cur")},
					[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sym_bgt_ptr")}},
					[]any{alSym("d1"), alSym("i64"), []any{alSym("+"), alSym("depth"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("handled"), alSym("i64"), 0}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("d1"), 256},
								[]any{alSym("u<"), alSym("c"), alSym("end")},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("eop"), []any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("c")}, 0}},
								[]any{
									alSym("$x13"),
									alSym("eop"),
									[]any{
										alSym("$x9"),
										[]any{alSym("nb1"), []any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}, 1}},
										[]any{alSym("if"), []any{alSym("<"), alSym("nb1"), 0}, []any{alSym("ret"), 0}},
										[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("nb1")},
										[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
										[]any{alSym("set!"), alSym("handled"), 1},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("eop"), 1},
											[]any{alSym("u<="), []any{alSym("+"), alSym("c"), 9}, alSym("end")},
										},
										[]any{
											alSym("$x9"),
											[]any{
												alSym("nb1"),
												[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}, 1},
												alSym("xv"),
												[]any{alSym("$x6"), alSym("c"), 1},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("<"), alSym("nb1"), 0},
													[]any{alSym("!="), []any{alSym("sar"), []any{alSym("shl"), alSym("xv"), 3}, 3}, alSym("xv")},
												},
												[]any{alSym("ret"), 0},
											},
											[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("nb1")},
											[]any{alSym("$x23"), alSym("c"), 9},
											[]any{alSym("set!"), alSym("handled"), 1},
										},
									},
								},
							},
						},
						[]any{
							alSym("$x15"),
							[]any{alSym("=="), alSym("handled"), 0},
							alSym("c"),
							[]any{
								alSym("call"),
								"rt_w2p_validate_wire",
								alSym("c"),
								alSym("end"),
								alSym("d1"),
								alSym("sym_bgt_ptr"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("c"), 0},
							[]any{alSym("u>="), alSym("c"), alSym("end")},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("c")}, 0}, 5},
						[]any{
							alSym("$x9"),
							[]any{alSym("nb2"), []any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}, 1}},
							[]any{alSym("if"), []any{alSym("<"), alSym("nb2"), 0}, []any{alSym("ret"), 0}},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("nb2")},
							[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("d1"), 256},
								[]any{alSym("=="), []any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("c")}, 0}, 0},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("nb3"), []any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}, 1}},
								[]any{alSym("if"), []any{alSym("<"), alSym("nb3"), 0}, []any{alSym("ret"), 0}},
								[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("nb3")},
								[]any{alSym("ret"), []any{alSym("+"), alSym("c"), 1}},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("call"),
									"rt_w2p_validate_wire",
									alSym("c"),
									alSym("end"),
									alSym("d1"),
									alSym("sym_bgt_ptr"),
								},
							},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("or"), []any{alSym("=="), alSym("op"), 3}, []any{alSym("=="), alSym("op"), 22}},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("n"),
					[]any{alSym("$x29"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
					alSym("p0"),
					[]any{alSym("+"), alSym("cur"), 4},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("n"), []any{alSym("-"), alSym("end"), alSym("p0")}},
						0,
						[]any{alSym("+"), alSym("p0"), alSym("n")},
					},
				},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("=="), alSym("op"), 4},
			[]any{
				alSym("$x9"),
				[]any{alSym("bgt"), []any{alSym("$x6"), alSym("sym_bgt_ptr"), 0}},
				[]any{alSym("if"), []any{alSym("<="), alSym("bgt"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("sym_bgt_ptr")},
					0,
					[]any{alSym("-"), alSym("bgt"), 1},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("n"),
					[]any{alSym("$x29"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
					alSym("p0"),
					[]any{alSym("+"), alSym("cur"), 4},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("n"), 4096},
						[]any{alSym("u>"), alSym("n"), []any{alSym("-"), alSym("end"), alSym("p0")}},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("ret"), []any{alSym("+"), alSym("p0"), alSym("n")}},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("or"), []any{alSym("=="), alSym("op"), 6}, []any{alSym("=="), alSym("op"), 7}},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("cnt0"),
					[]any{alSym("$x29"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
					alSym("p0"),
					[]any{alSym("+"), alSym("cur"), 4},
					alSym("rem"),
					[]any{alSym("-"), alSym("end"), alSym("p0")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 7},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("mb"),
							[]any{alSym("-"), []any{alSym("$x6"), alSym("sym_bgt_ptr"), 16}, alSym("cnt0")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("mb"), 0},
								[]any{alSym("u>"), alSym("cnt0"), []any{alSym("shr"), alSym("rem"), 1}},
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("sym_bgt_ptr")},
							16,
							alSym("mb"),
						},
						[]any{alSym("set!"), alSym("cnt0"), []any{alSym("shl"), alSym("cnt0"), 1}},
					},
					[]any{
						alSym("$x14"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("cnt0"), alSym("rem")},
							[]any{alSym("u>"), alSym("cnt0"), []any{alSym("$x6"), alSym("sym_bgt_ptr"), 8}},
						},
						0,
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("c"), alSym("p0"), alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cnt0")},
						[]any{
							alSym("set!"),
							alSym("c"),
							[]any{
								alSym("call"),
								"rt_w2p_validate_wire",
								alSym("c"),
								alSym("end"),
								[]any{alSym("+"), alSym("depth"), 1},
								alSym("sym_bgt_ptr"),
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("c"), 0}, []any{alSym("ret"), 0}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("c")},
				},
			},
		},
		[]any{
			alSym("$x14"),
			[]any{alSym("or"), []any{alSym("=="), alSym("op"), 8}, []any{alSym("=="), alSym("op"), 11}},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
				0,
				[]any{alSym("+"), alSym("cur"), 8},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("=="), alSym("op"), 2},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 12}, alSym("end")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("sg"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
					alSym("nl"),
					[]any{alSym("$x29"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
					alSym("p0"),
					[]any{alSym("+"), alSym("cur"), 12},
					alSym("lb"),
					[]any{alSym("shl"), alSym("nl"), 2},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("and"), []any{alSym("!="), alSym("sg"), 1}, []any{alSym("!="), alSym("sg"), -1}},
						[]any{alSym("=="), alSym("nl"), 0},
						[]any{alSym("u>"), alSym("nl"), 65536},
						[]any{alSym("u>"), alSym("lb"), []any{alSym("-"), alSym("end"), alSym("p0")}},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("$x13"),
					[]any{
						alSym("loadx"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), alSym("p0")},
						[]any{alSym("-"), alSym("nl"), 1},
						4,
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("ret"), []any{alSym("+"), alSym("p0"), alSym("lb")}},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{
				alSym("or"),
				[]any{alSym("=="), alSym("op"), 12},
				[]any{alSym("=="), alSym("op"), 21},
				[]any{alSym("=="), alSym("op"), 15},
				[]any{alSym("=="), alSym("op"), 16},
				[]any{alSym("=="), alSym("op"), 17},
				[]any{alSym("=="), alSym("op"), 18},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("cnt"),
					[]any{alSym("$x29"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
					alSym("p0"),
					[]any{alSym("+"), alSym("cur"), 4},
					alSym("eb"),
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("op"), 12}, []any{alSym("=="), alSym("op"), 21}},
						8,
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("op"), 16}, []any{alSym("=="), alSym("op"), 17}},
							4,
							1,
						},
					},
					alSym("maxc"),
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("op"), 12}, []any{alSym("=="), alSym("op"), 21}},
						33554430,
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("op"), 16}, []any{alSym("=="), alSym("op"), 17}},
							134217724,
							[]any{alSym("if"), []any{alSym("=="), alSym("op"), 15}, 67108864, 268435456},
						},
					},
					alSym("db"),
					[]any{alSym("*"), alSym("cnt"), alSym("eb")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("cnt"), alSym("maxc")},
						[]any{alSym("u>"), alSym("db"), []any{alSym("-"), alSym("end"), alSym("p0")}},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("ret"), []any{alSym("+"), alSym("p0"), alSym("db")}},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("or"), []any{alSym("=="), alSym("op"), 13}, []any{alSym("=="), alSym("op"), 14}},
			[]any{
				alSym("if"),
				[]any{alSym("u>="), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("nf"),
					[]any{alSym("$x29"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
					alSym("top"),
					[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 4}}, 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("nf"), 33554432},
						[]any{alSym("!="), alSym("top"), 4},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("c"),
						[]any{
							alSym("call"),
							"rt_w2p_validate_wire",
							[]any{alSym("+"), alSym("cur"), 4},
							alSym("end"),
							[]any{alSym("+"), alSym("depth"), 1},
							alSym("sym_bgt_ptr"),
						},
						alSym("db"),
						[]any{alSym("shl"), alSym("nf"), 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("c"), 0},
							[]any{alSym("u>"), alSym("db"), []any{alSym("-"), alSym("end"), alSym("c")}},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("ret"), []any{alSym("+"), alSym("c"), alSym("db")}},
				},
			},
		},
		[]any{alSym("ret"), 0},
	}}}
}

// Compact Wave 2 parallel TCP/socket routines (part 5).
// local
func xaAirRtW2pTcpG5() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w2p_tcl_reserve",
		[]any{[]any{alSym("$x7"), alSym("fd"), alSym("tok"), alSym("plen")}},
		alSym("i64"),
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x2"),
					alSym("raw_ab"),
					[]any{alSym("and"), []any{alSym("+"), alSym("plen"), 4119}, -4096},
					alSym("nsz"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
					alSym("ab"),
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("raw_ab"), alSym("nsz")},
						alSym("nsz"),
						alSym("raw_ab"),
					},
					alSym("idx"),
					[]any{alSym("and"), alSym("tok"), 255},
					alSym("gen"),
					[]any{alSym("shr"), alSym("tok"), 8},
				},
				[]any{
					alSym("cslot"),
					alSym("ptr"),
					[]any{
						alSym("i64->ptr"),
						[]any{
							alSym("+"),
							[]any{alSym("sym-addr"), "rt_conn_pend"},
							[]any{alSym("shl"), alSym("idx"), 3},
						},
					},
				},
				[]any{
					alSym("gptr"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_remote_pend"}},
				},
				[]any{
					alSym("$x2"),
					alSym("bms"),
					1,
					alSym("waited"),
					0,
					alSym("t0"),
					[]any{alSym("call"), "rt_w1s_now_ns"},
				},
				[]any{alSym("pfd"), alSym("ptr"), []any{alSym("alloca"), 8}},
				[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
				[]any{alSym("avail"), alSym("ptr"), []any{alSym("alloca"), 8}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), 1, 1},
				[]any{
					alSym("$x9"),
					[]any{alSym("c_ok"), 0, alSym("after_c"), 0},
					[]any{
						alSym("$x13"),
						alSym("idx"),
						[]any{alSym("set!"), alSym("c_ok"), 1},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("cur"),
									[]any{alSym("load-acq"), alSym("i64"), alSym("cslot"), 0},
									alSym("cgen"),
									[]any{alSym("and"), []any{alSym("shr"), alSym("cur"), 48}, 8191},
									alSym("cnt"),
									[]any{alSym("and"), alSym("cur"), 1099511627775},
								},
								[]any{
									alSym("$x11"),
									[]any{alSym("!="), alSym("cgen"), alSym("gen")},
									[]any{alSym("set!"), alSym("c_ok"), 1},
									[]any{alSym("break")},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("cnt"), 0},
										[]any{alSym("u>"), []any{alSym("+"), alSym("cnt"), alSym("ab")}, 16777216},
									},
									[]any{alSym("break")},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{
										alSym("cas"),
										alSym("i64"),
										alSym("cslot"),
										0,
										alSym("cur"),
										[]any{alSym("+"), alSym("cur"), alSym("ab")},
									},
									[]any{
										alSym("$x11"),
										alSym("ok"),
										[]any{
											alSym("$x10"),
											alSym("c_ok"),
											1,
											alSym("after_c"),
											[]any{alSym("+"), alSym("cnt"), alSym("ab")},
										},
										[]any{alSym("break")},
									},
								},
							},
						},
					},
					[]any{
						alSym("$x12"),
						alSym("c_ok"),
						[]any{
							alSym("$x8"),
							[]any{
								alSym("gp"),
								[]any{alSym("xadd"), alSym("i64"), alSym("gptr"), 0, alSym("ab")},
								alSym("gtot"),
								[]any{alSym("+"), alSym("gp"), alSym("ab")},
								alSym("cap"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("idx"), 0},
										[]any{alSym("u<="), alSym("after_c"), 262144},
									},
									301989888,
									268435456,
								},
							},
							[]any{alSym("if"), []any{alSym("u<="), alSym("gtot"), alSym("cap")}, []any{alSym("ret"), 1}},
							[]any{alSym("xadd"), alSym("i64"), alSym("gptr"), 0, []any{alSym("-"), 0, alSym("ab")}},
							[]any{
								alSym("$x12"),
								alSym("idx"),
								[]any{
									alSym("while"),
									[]any{alSym("=="), 1, 1},
									[]any{
										alSym("$x8"),
										[]any{
											alSym("cur"),
											[]any{alSym("load-acq"), alSym("i64"), alSym("cslot"), 0},
											alSym("cgen"),
											[]any{alSym("and"), []any{alSym("shr"), alSym("cur"), 48}, 8191},
											alSym("cnt"),
											[]any{alSym("and"), alSym("cur"), 1099511627775},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("!="), alSym("cgen"), alSym("gen")},
												[]any{alSym("u<"), alSym("cnt"), alSym("ab")},
											},
											[]any{alSym("break")},
										},
										[]any{
											alSym("let-mv"),
											[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
											[]any{
												alSym("cas"),
												alSym("i64"),
												alSym("cslot"),
												0,
												alSym("cur"),
												[]any{alSym("-"), alSym("cur"), alSym("ab")},
											},
											[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym(">="), alSym("t0"), 0}, []any{alSym(">="), alSym("now"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym(">="), []any{alSym("-"), alSym("now"), alSym("t0")}, 30000000000},
								[]any{alSym("ret"), 0},
							},
							[]any{alSym("if"), []any{alSym(">="), alSym("waited"), 30000}, []any{alSym("ret"), 0}},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("pfd"),
						0,
						[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("apple"),
							[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 0}},
						},
						[]any{
							alSym("portable"),
							[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 8192}},
						},
					},
					[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
					[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, []any{alSym("*"), alSym("bms"), 1000000}},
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
						[]any{alSym("if"), []any{alSym("<"), alSym("prc"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("prc"), 0},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("rev"),
									[]any{
										alSym("and"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("pfd"), 6}},
										65535,
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 56}, 0},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("$x12"),
									[]any{alSym("and"), alSym("rev"), 8192},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("i64"), alSym("avail"), 0, 0},
										[]any{
											alSym("$x9"),
											[]any{
												alSym("irc"),
												[]any{
													alSym("sys"),
													alSym("ioctl"),
													alSym("fd"),
													21531,
													[]any{alSym("ptr->i64"), alSym("avail")},
												},
											},
											[]any{
												alSym("$x14"),
												[]any{
													alSym("and"),
													[]any{alSym(">="), alSym("irc"), 0},
													[]any{alSym("u<"), []any{alSym("$x29"), alSym("avail"), 0}, alSym("plen")},
												},
												0,
											},
										},
										[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, []any{alSym("*"), alSym("bms"), 1000000}},
										[]any{alSym("sys-void"), alSym("nanosleep"), []any{alSym("ptr->i64"), alSym("ts")}, 0},
									},
								},
							},
						},
					},
					[]any{alSym("$x23"), alSym("waited"), alSym("bms")},
					[]any{alSym("set!"), alSym("bms"), []any{alSym("shl"), alSym("bms"), 1}},
					[]any{alSym("$x15"), []any{alSym(">"), alSym("bms"), 50}, alSym("bms"), 50},
				},
			},
			[]any{alSym("ret"), 0},
		},
	}}
}

// Compact Wave 2 parallel TCP/socket routines (part 6).
// local
func xaAirRtW2pTcpG6() any {
	return []any{[]any{alSym("routine"), "rt_w2p_tcp_conn_loop", []any{[]any{alSym("fd"), alSym("i64")}}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("$x9"),
		[]any{
			alSym("cnt_a_i"),
			[]any{alSym("sym-addr"), "rt_tcp_conn_cnt"},
			alSym("hs_ok"),
			0,
			alSym("tok"),
			0,
			alSym("claimed"),
			0,
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("u<"),
				[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cnt_a_i")}, 0},
				128,
			},
			[]any{alSym("set!"), alSym("hs_ok"), []any{alSym("call"), "rt_w2p_nsec_server_hs", alSym("fd")}},
		},
		[]any{
			alSym("if"),
			[]any{alSym("!="), alSym("hs_ok"), 1},
			[]any{alSym("call"), "rt_w2p_hs_rel", alSym("fd")},
			[]any{
				alSym("progn"),
				[]any{
					alSym("$x10"),
					alSym("tok"),
					[]any{alSym("call"), "rt_w2p_cpend_claim"},
					alSym("claimed"),
					1,
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("hdr_i"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 16}},
						alSym("bgt_i"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 24}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x13"),
							[]any{alSym("call"), "rt_w2p_read_exact", alSym("fd"), alSym("hdr_i"), 12},
							[]any{alSym("break")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("hp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hdr_i")}},
								[]any{
									alSym("$x2"),
									alSym("plen"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("hp"), 0}},
									alSym("dst_pid"),
									[]any{alSym("load"), alSym("i64"), alSym("hp"), 4},
								},
							},
							[]any{alSym("if"), []any{alSym("u>"), alSym("plen"), 16777216}, []any{alSym("break")}},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("call"), "rt_w2p_tcl_reserve", alSym("fd"), alSym("tok"), alSym("plen")},
									0,
								},
								[]any{alSym("break")},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("msg"), alSym("i64"), []any{alSym("call"), "rt_w2p_msg_alloc", alSym("plen")}}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("msg"), 0},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("raw_ab"),
												alSym("i64"),
												[]any{alSym("and"), []any{alSym("+"), alSym("plen"), 4119}, -4096},
											},
											[]any{
												alSym("nsz"),
												alSym("i64"),
												[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
											},
											[]any{
												alSym("ab"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("<="), alSym("raw_ab"), alSym("nsz")},
													alSym("nsz"),
													alSym("raw_ab"),
												},
											},
											[]any{alSym("cidx"), alSym("i64"), []any{alSym("and"), alSym("tok"), 255}},
											[]any{alSym("cgen0"), alSym("i64"), []any{alSym("shr"), alSym("tok"), 8}},
										},
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_remote_pend"}},
											0,
											[]any{alSym("-"), 0, alSym("ab")},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("cidx"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("csp"),
														alSym("ptr"),
														[]any{
															alSym("i64->ptr"),
															[]any{alSym("+"), []any{alSym("sym-addr"), "rt_conn_pend"}, []any{alSym("shl"), alSym("cidx"), 3}},
														},
													},
												},
												[]any{
													alSym("while"),
													[]any{alSym("=="), 1, 1},
													[]any{
														alSym("let*"),
														[]any{
															[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("csp"), 0}},
															[]any{alSym("cg"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("cur"), 48}, 8191}},
															[]any{alSym("cnt"), alSym("i64"), []any{alSym("and"), alSym("cur"), 1099511627775}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("or"), []any{alSym("!="), alSym("cg"), alSym("cgen0")}, []any{alSym("u<"), alSym("cnt"), alSym("ab")}},
															[]any{alSym("break")},
														},
														[]any{
															alSym("let-mv"),
															[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
															[]any{alSym("cas"), alSym("i64"), alSym("csp"), 0, alSym("cur"), []any{alSym("-"), alSym("cur"), alSym("ab")}},
															[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
														},
													},
												},
											},
										},
										[]any{alSym("break")},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("msg")},
									16,
									[]any{
										alSym("or"),
										[]any{alSym("shl"), 1, 62},
										[]any{alSym("shl"), 1, 61},
										[]any{alSym("shl"), alSym("tok"), 32},
										alSym("plen"),
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">"), alSym("plen"), 0},
										[]any{
											alSym("=="),
											[]any{
												alSym("call"),
												"rt_w2p_read_exact",
												alSym("fd"),
												[]any{alSym("+"), alSym("msg"), 24},
												alSym("plen"),
											},
											0,
										},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
										[]any{alSym("break")},
									},
								},
								[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("bgt_i")}, 0, 1024, 8, 262144, 16, 65536},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("vend"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_w2p_validate_wire",
												[]any{alSym("+"), alSym("msg"), 24},
												[]any{alSym("+"), []any{alSym("+"), alSym("msg"), 24}, alSym("plen")},
												0,
												alSym("bgt_i"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											alSym("vend"),
											[]any{alSym("+"), []any{alSym("+"), alSym("msg"), 24}, alSym("plen")},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
											[]any{alSym("break")},
										},
									},
								},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("dst_node"),
										[]any{alSym("shr"), alSym("dst_pid"), 32},
										alSym("dst_local"),
										[]any{alSym("and"), alSym("dst_pid"), 4294967295},
										alSym("my_node"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
											0,
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("dst_node"), alSym("my_node")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("act"),
													alSym("i64"),
													[]any{alSym("call"), "rt_w2p_actor_lookup", alSym("dst_local")},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("act"), 0},
													[]any{
														alSym("=="),
														[]any{alSym("call"), "rt_w2p_actor_send_if_alive", alSym("act"), alSym("msg")},
														0,
													},
												},
												[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
											},
										},
										[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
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
				[]any{alSym("!="), alSym("claimed"), 0},
				[]any{alSym("!="), []any{alSym("and"), alSym("tok"), 255}, 0},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("idx"), alSym("i64"), []any{alSym("and"), alSym("tok"), 255}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{alSym("sym-addr"), "rt_conn_pend"},
								[]any{alSym("shl"), alSym("idx"), 3},
							},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}}},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{
								alSym("cas"),
								alSym("i64"),
								alSym("sp"),
								0,
								alSym("cur"),
								[]any{alSym("and"), alSym("cur"), []any{alSym("xor"), -1, []any{alSym("shl"), 1, 62}}},
							},
							[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
						},
					},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("hs_ok"), 1},
			[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cnt_a_i")}, 0, -1},
		},
		[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("tc"),
				[]any{alSym("tc-load"), alSym("base")},
				alSym("sb"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584},
				alSym("ssz"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592},
				alSym("tid"),
				[]any{alSym("call"), "rt_pal_thread_handle"},
			},
			[]any{
				alSym("call-void"),
				"rt_w2p_dead_push",
				alSym("sb"),
				alSym("ssz"),
				alSym("tc"),
				alSym("tid"),
			},
		},
	}}}
}

// Compact Wave 2 parallel TCP/socket routines (part 7).
// local
func xaAirRtW2pTcpG7() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_tcp_accept_loop",
			[]any{[]any{alSym("lfd"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("one_i"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 4}},
					alSym("ts_i"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 16}},
					alSym("pfd"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
					alSym("pts"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), alSym("one_i")},
					0,
					[]any{alSym("trunc"), alSym("i32"), 1},
				},
				[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0, 0, 8, 50000000},
				[]any{
					alSym("impl"),
					[]any{alSym("apple"), []any{alSym("call-void"), "rt_pal_fcntl_nonblock", alSym("lfd"), 1}},
					[]any{alSym("portable"), []any{alSym("progn")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{alSym("call-void"), "rt_w2p_reap_dead_threads"},
					[]any{
						alSym("impl"),
						[]any{
							alSym("apple"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("break")},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("pfd")},
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("lfd")},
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
							[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("pts")}, 0, 0, 8, 100000000},
							[]any{
								alSym("$x9"),
								[]any{alSym("prc"), []any{alSym("sys"), alSym("ppoll"), alSym("pfd"), 1, alSym("pts"), 0, 8}},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("prc"), 0}, []any{alSym("=="), alSym("prc"), -4}},
									[]any{alSym("continue")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("break")},
							},
						},
						[]any{alSym("portable"), []any{alSym("progn")}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cfd"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("accept4"), alSym("lfd"), 0, 0, 524288},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("cfd"), -4}, []any{alSym("continue")}},
						[]any{
							alSym("impl"),
							[]any{
								alSym("apple"),
								[]any{alSym("if"), []any{alSym("=="), alSym("cfd"), -11}, []any{alSym("continue")}},
							},
							[]any{alSym("portable"), []any{alSym("progn")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("cfd"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("cfd"), -9},
										[]any{alSym("=="), alSym("cfd"), -22},
										[]any{alSym("=="), alSym("cfd"), -88},
									},
									[]any{alSym("break")},
								},
								[]any{alSym("sys-void"), alSym("nanosleep"), alSym("ts_i"), 0},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("call"), "rt_w2p_hs_reg", alSym("cfd")}, 0},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
								[]any{alSym("continue")},
							},
						},
						[]any{alSym("sys-void"), alSym("setsockopt"), alSym("cfd"), 6, 1, alSym("one_i"), 4},
						[]any{
							alSym("impl"),
							[]any{
								alSym("apple"),
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("tc"),
											alSym("i64"),
											[]any{alSym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tc"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
											[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
											[]any{alSym("continue")},
										},
									},
									[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("tc")}, 584, 0, 592, 0},
									[]any{
										alSym("$x9"),
										[]any{
											alSym("tid"),
											[]any{
												alSym("call"),
												"rt_pal_thread_spawn_tc_lib",
												[]any{alSym("sym-addr"), "rt_w2p_tcp_conn_loop"},
												alSym("cfd"),
												alSym("tc"),
												[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
												1,
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("tid"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
												[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
												[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
											},
										},
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("let"),
									[]any{[]any{alSym("stk"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 2097152, 3, 34, -1, 0}}},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("stk"), 0}, []any{alSym("u>"), alSym("stk"), -4096}},
										[]any{
											alSym("progn"),
											[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
											[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
											[]any{alSym("continue")},
										},
									},
									[]any{alSym("sys-void"), alSym("mprotect"), alSym("stk"), 4096, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("tc"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_w2p_alloc_thread_tc",
													0,
													3,
													0,
													[]any{alSym("+"), alSym("stk"), 131072},
													0,
													0,
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("tc"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
												[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
												[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
												[]any{alSym("continue")},
											},
										},
										[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("tc")}, 584, alSym("stk"), 592, 2097152},
										[]any{
											alSym("$x9"),
											[]any{
												alSym("tid"),
												[]any{
													alSym("call"),
													"rt_pal_spawn_thread",
													[]any{alSym("sym-addr"), "rt_w2p_tcp_conn_loop"},
													alSym("cfd"),
													alSym("stk"),
													2097152,
													alSym("tc"),
													1,
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u>"), alSym("tid"), -4096},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
													[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
													[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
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
					alSym("let"),
					[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
					[]any{
						alSym("call-void"),
						"rt_w2p_dead_push",
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592},
						alSym("tc"),
						[]any{alSym("call"), "rt_pal_thread_handle"},
					},
				},
			},
		},
	}
}

// Compact Wave 2 parallel TCP/socket routines (part 8).
// local
func xaAirRtW2pTcpG8() any {
	return []any{[]any{alSym("routine"), "rt_b_node_listen", []any{[]any{alSym("node_id"), alSym("val")}, []any{alSym("port"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{alSym("call-void"), "rt_w1s_chk_cap", 8}, []any{
		alSym("if"),
		[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{
		alSym("$x9"),
		[]any{
			alSym("wn"),
			[]any{alSym("val->i64"), alSym("node_id")},
			alSym("wp"),
			[]any{alSym("val->i64"), alSym("port")},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 0},
			},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("ni"),
				[]any{alSym("sar"), alSym("wn"), 3},
				alSym("pi"),
				[]any{alSym("sar"), alSym("wp"), 3},
			},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("ni"), 0},
					[]any{alSym("=="), alSym("ni"), 4294967295},
				},
				[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_id0"}},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("ni"), 0},
					[]any{alSym("u>"), alSym("ni"), 4294967295},
					[]any{alSym("<"), alSym("pi"), 0},
					[]any{alSym(">"), alSym("pi"), 65535},
				},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_cookie_get"},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), alSym("ck_p"), 0},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_cookie"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("baddr"), alSym("i64"), []any{alSym("call"), "rt_w2p_bind_addr"}}},
				[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
				[]any{alSym("call"), "rt_w2p_actor_ensure_self"},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
					0,
					alSym("ni"),
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_port"}},
					0,
					alSym("pi"),
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("lid"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("tc-load"), alSym("thread-kind")}, 4294967295},
						},
					},
					[]any{
						alSym("tc-store"),
						alSym("thread-kind"),
						[]any{alSym("or"), []any{alSym("shl"), alSym("ni"), 32}, alSym("lid")},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 2, 524289, 0}}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("fd"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("one"), alSym("ptr"), []any{alSym("alloca"), 4}},
							[]any{alSym("sa"), alSym("ptr"), []any{alSym("alloca"), 16}},
						},
						[]any{alSym("store"), alSym("i32"), alSym("one"), 0, []any{alSym("trunc"), alSym("i32"), 1}},
						[]any{
							alSym("sys-void"),
							alSym("setsockopt"),
							alSym("fd"),
							1,
							2,
							[]any{alSym("ptr->i64"), alSym("one")},
							4,
						},
						[]any{alSym("memset"), alSym("sa"), []any{alSym("trunc"), alSym("i8"), 0}, 16},
						[]any{alSym("store"), alSym("i16"), alSym("sa"), 0, []any{alSym("trunc"), alSym("i16"), 2}},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("sa"),
							2,
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("shr"), alSym("pi"), 8}},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("sa"),
							3,
							[]any{alSym("trunc"), alSym("i8"), alSym("pi")},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("sa"),
							4,
							[]any{alSym("trunc"), alSym("i32"), alSym("baddr")},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("<"),
								[]any{alSym("sys"), alSym("bind"), alSym("fd"), []any{alSym("ptr->i64"), alSym("sa")}, 16},
								0,
							},
							[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("<"), []any{alSym("sys"), alSym("listen"), alSym("fd"), 64}, 0},
							[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
							0,
							alSym("fd"),
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("apple"),
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("tc"),
											alSym("i64"),
											[]any{alSym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0},
										},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("=="), alSym("tc"), 0},
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
										[]any{alSym("ret"), []any{nil}},
									},
									[]any{
										alSym("$x9"),
										[]any{
											alSym("tid"),
											[]any{
												alSym("call"),
												"rt_pal_thread_spawn_tc_lib",
												[]any{alSym("sym-addr"), "rt_w2p_tcp_accept_loop"},
												alSym("fd"),
												alSym("tc"),
												[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
												1,
											},
										},
										[]any{
											alSym("$x11"),
											[]any{alSym("<"), alSym("tid"), 0},
											[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
											[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
											[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
											[]any{alSym("ret"), []any{nil}},
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("true")}},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("let"),
									[]any{[]any{alSym("stk"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 2097152, 3, 34, -1, 0}}},
									[]any{
										alSym("$x11"),
										[]any{alSym("or"), []any{alSym("<="), alSym("stk"), 0}, []any{alSym("u>"), alSym("stk"), -4096}},
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
										[]any{alSym("ret"), []any{nil}},
									},
									[]any{alSym("sys-void"), alSym("mprotect"), alSym("stk"), 4096, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("tc"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_w2p_alloc_thread_tc",
													0,
													3,
													0,
													[]any{alSym("+"), alSym("stk"), 131072},
													0,
													0,
													0,
												},
											},
										},
										[]any{
											alSym("$x11"),
											[]any{alSym("=="), alSym("tc"), 0},
											[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
											[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
											[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
											[]any{alSym("ret"), []any{nil}},
										},
										[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("tc")}, 584, alSym("stk"), 592, 2097152},
										[]any{
											alSym("$x9"),
											[]any{
												alSym("tid"),
												[]any{
													alSym("call"),
													"rt_pal_spawn_thread",
													[]any{alSym("sym-addr"), "rt_w2p_tcp_accept_loop"},
													alSym("fd"),
													alSym("stk"),
													2097152,
													alSym("tc"),
													1,
												},
											},
											[]any{
												alSym("$x11"),
												[]any{alSym("u>"), alSym("tid"), -4096},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
												[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
												[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
												[]any{alSym("ret"), []any{nil}},
											},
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
	}}}
}

// Compact Wave 2 parallel TCP/socket routines (part 9).
// local
func xaAirRtW2pTcpG9() any {
	return []any{[]any{alSym("routine"), "rt_b_node_connect", []any{
		[]any{alSym("node_id"), alSym("val")},
		[]any{alSym("host"), alSym("val")},
		[]any{alSym("port"), alSym("val")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("call-void"), "rt_w1s_chk_cap", 8}, []any{
		alSym("if"),
		[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{alSym("$x9"), []any{
		alSym("wn"),
		[]any{alSym("val->i64"), alSym("node_id")},
		alSym("wh"),
		[]any{alSym("val->i64"), alSym("host")},
		alSym("wp"),
		[]any{alSym("val->i64"), alSym("port")},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
			[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 0},
		},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_err_not_num"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 2},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_err_not_str"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{
		alSym("$x9"),
		[]any{
			alSym("ni"),
			[]any{alSym("sar"), alSym("wn"), 3},
			alSym("pi"),
			[]any{alSym("sar"), alSym("wp"), 3},
		},
		[]any{
			alSym("$x11"),
			[]any{
				alSym("or"),
				[]any{alSym("=="), alSym("ni"), 0},
				[]any{alSym("=="), alSym("ni"), 4294967295},
			},
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_id0"}},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("<"), alSym("ni"), 0},
				[]any{alSym("u>"), alSym("ni"), 4294967295},
				[]any{alSym("<"), alSym("pi"), 1},
				[]any{alSym(">"), alSym("pi"), 65535},
			},
			[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
		},
		[]any{
			alSym("let-mv"),
			[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
			[]any{alSym("call"), "rt_w2p_cookie_get"},
			[]any{
				alSym("$x11"),
				[]any{alSym("=="), alSym("ck_p"), 0},
				[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_cookie"}},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
		[]any{alSym("call"), "rt_w2p_actor_ensure_self"},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("ho"),
				[]any{alSym("-"), []any{alSym("val->i64"), alSym("host")}, 2},
				alSym("hlen"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ho")}, 8},
				alSym("ip"),
				[]any{alSym("call"), "rt_w2p_parse_ipv4", []any{alSym("+"), alSym("ho"), 16}, alSym("hlen")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("ip"), 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 2, 524289, 0}}},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("fd"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("one"), alSym("ptr"), []any{alSym("alloca"), 4}},
						[]any{alSym("sa"), alSym("ptr"), []any{alSym("alloca"), 16}},
					},
					[]any{alSym("store"), alSym("i32"), alSym("one"), 0, []any{alSym("trunc"), alSym("i32"), 1}},
					[]any{
						alSym("sys-void"),
						alSym("setsockopt"),
						alSym("fd"),
						6,
						1,
						[]any{alSym("ptr->i64"), alSym("one")},
						4,
					},
					[]any{alSym("memset"), alSym("sa"), []any{alSym("trunc"), alSym("i8"), 0}, 16},
					[]any{alSym("store"), alSym("i16"), alSym("sa"), 0, []any{alSym("trunc"), alSym("i16"), 2}},
					[]any{
						alSym("store"),
						alSym("i8"),
						alSym("sa"),
						2,
						[]any{alSym("trunc"), alSym("i8"), []any{alSym("shr"), alSym("pi"), 8}},
					},
					[]any{
						alSym("store"),
						alSym("i8"),
						alSym("sa"),
						3,
						[]any{alSym("trunc"), alSym("i8"), alSym("pi")},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("sa"),
						4,
						[]any{alSym("trunc"), alSym("i32"), alSym("ip")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("crc"),
								[]any{alSym("sys"), alSym("connect"), alSym("fd"), []any{alSym("ptr->i64"), alSym("sa")}, 16},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("crc"), -4}, []any{alSym("continue")}},
							[]any{
								alSym("$x11"),
								[]any{alSym("<"), alSym("crc"), 0},
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{alSym("break")},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("hrc"), []any{alSym("call"), "rt_w2p_nsec_client_hs", alSym("fd")}},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), alSym("hrc"), 1},
							[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("emsg"), alSym("val"), []any{alSym("data"), "rt_d_w2p_msg_auth"}}},
								[]any{
									alSym("$x15"),
									[]any{alSym("=="), alSym("hrc"), 2},
									alSym("emsg"),
									[]any{alSym("data"), "rt_d_w2p_msg_nc_cap"},
								},
								[]any{
									alSym("$x15"),
									[]any{alSym("=="), alSym("hrc"), 3},
									alSym("emsg"),
									[]any{alSym("data"), "rt_d_w2p_msg_nc_to"},
								},
								[]any{
									alSym("$x15"),
									[]any{alSym("=="), alSym("hrc"), 4},
									alSym("emsg"),
									[]any{alSym("data"), "rt_d_w2p_msg_nc_sh"},
								},
								[]any{
									alSym("$x15"),
									[]any{alSym("=="), alSym("hrc"), 5},
									alSym("emsg"),
									[]any{alSym("data"), "rt_d_w2p_msg_nc_rst"},
								},
								[]any{alSym("call-void"), "rt_fatal_str", alSym("emsg")},
							},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("plk"),
							[]any{alSym("sym-addr"), "rt_peer_lock"},
							alSym("bkt"),
							[]any{alSym("and"), alSym("ni"), 255},
							alSym("bkts_i"),
							[]any{alSym("sym-addr"), "rt_peer_buckets"},
							alSym("new_p"),
							0,
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("plk")},
						[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 64},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cur"),
									alSym("i64"),
									[]any{
										alSym("loadx"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("bkts_i")},
										alSym("bkt"),
										8,
										0,
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("!="), alSym("cur"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										alSym("ni"),
									},
									[]any{alSym("break")},
								},
								[]any{
									alSym("set!"),
									alSym("cur"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
								},
							},
							[]any{
								alSym("$x12"),
								alSym("cur"),
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 64},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
									[]any{alSym("call-void"), "rt_spin_lock", []any{alSym("+"), alSym("cur"), 16}},
									[]any{
										alSym("$x9"),
										[]any{
											alSym("old_fd"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
										},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8, alSym("fd")},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("old_fd"), 0},
											[]any{alSym("sys-void"), alSym("close"), alSym("old_fd")},
										},
									},
									[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("cur"), 16}},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
							},
							[]any{alSym("set!"), alSym("new_p"), []any{alSym("call"), "rt_perm_alloc_try", 32}},
							[]any{
								alSym("$x13"),
								alSym("new_p"),
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 64},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("call-void"), "rt_gc_oom"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("np"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("new_p")}}},
								[]any{alSym("store"), alSym("i64"), alSym("np"), 0, alSym("ni")},
								[]any{alSym("store-rel"), alSym("i64"), alSym("np"), 8, alSym("fd")},
								[]any{
									alSym("$x3"),
									alSym("np"),
									16,
									0,
									24,
									[]any{
										alSym("loadx"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("bkts_i")},
										alSym("bkt"),
										8,
										0,
									},
								},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("bkts_i")},
									alSym("bkt"),
									8,
									0,
									alSym("new_p"),
								},
							},
							[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 64},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
							[]any{alSym("ret"), []any{alSym("true")}},
						},
					},
				},
			},
		},
	}}}}
}

// Compact Wave 2 parallel pool-grow routines (part 1).
// local
func xaAirRtW2pGrowG1() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w2p_pool_cap_of",
		[]any{[]any{alSym("ncpu"), alSym("i64")}},
		alSym("i64"),
		[]any{
			alSym("$x9"),
			[]any{alSym("lim"), 7},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("set!"), alSym("lim"), 15}},
				[]any{alSym("portable"), []any{alSym("progn")}},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("ncpu"), 1},
					1,
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("ncpu"), alSym("lim")},
						alSym("lim"),
						[]any{alSym("-"), alSym("ncpu"), 1},
					},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_pool_chunk_workers",
		nil,
		alSym("i64"),
		[]any{
			alSym("$x9"),
			[]any{
				alSym("cap"),
				[]any{
					alSym("shr"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
						0,
					},
					8,
				},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("cap"), 15},
					15,
					[]any{alSym("if"), []any{alSym("<"), alSym("cap"), 1}, 1, alSym("cap")},
				},
			},
		},
	}, []any{alSym("routine"), "rt_w2p_pool_grow", []any{[]any{alSym("want"), alSym("i64")}}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{alSym("$x8"), []any{
		alSym("iv"),
		[]any{
			alSym("load-acq"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
			0,
		},
		alSym("cap"),
		[]any{alSym("shr"), alSym("iv"), 8},
		alSym("tgt"),
		[]any{alSym("if"), []any{alSym("<"), alSym("want"), alSym("cap")}, alSym("want"), alSym("cap")},
	}, []any{
		alSym("if"),
		[]any{
			alSym("<="),
			alSym("tgt"),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
				0,
			},
		},
		[]any{alSym("ret")},
	}, []any{alSym("$x9"), []any{alSym("plk"), []any{alSym("sym-addr"), "rt_pool_lock"}}, []any{alSym("call-void"), "rt_spin_lock", alSym("plk")}, []any{alSym("let-mv"), []any{[]any{alSym("wsz0"), alSym("i64")}, []any{alSym("mfl0"), alSym("i64")}}, []any{alSym("call"), "rt_w2p_pool_nursery_sz"}, []any{
		alSym("$x9"),
		[]any{
			alSym("nw"),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
				0,
			},
			alSym("nid"),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
				0,
			},
			alSym("failed"),
			0,
		},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("nw"), alSym("tgt")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("blk"),
					[]any{alSym("sys"), alSym("mmap"), 0, 2228224, 3, 34, -1, 0},
					alSym("ns"),
					0,
					alSym("wsz"),
					alSym("wsz0"),
					alSym("mfl"),
					alSym("mfl0"),
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("blk"), 0}, []any{alSym("u>"), alSym("blk"), -4096}},
					[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("blk"), 4096, 0}, 0},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
					[]any{alSym("set!"), alSym("failed"), 1},
					[]any{alSym("break")},
				},
				[]any{
					alSym("set!"),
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
					alSym("$x11"),
					[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
					[]any{alSym("set!"), alSym("failed"), 1},
					[]any{alSym("break")},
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
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
							0,
							[]any{alSym("+"), alSym("nw"), 1},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("tid"), 0},
							[]any{
								alSym("impl"),
								[]any{
									alSym("apple"),
									[]any{
										alSym("$x8"),
										[]any{
											alSym("hout"),
											[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
											alSym("rc"),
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
										[]any{
											alSym("set!"),
											alSym("tid"),
											[]any{
												alSym("if"),
												[]any{alSym("<"), alSym("rc"), 0},
												alSym("rc"),
												[]any{alSym("$x13"), []any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}}, 0}, 0, []any{alSym("$x20"), []any{alSym("$x6"), alSym("hout"), 0}, 1, 63}},
											},
										},
									},
								},
								[]any{
									alSym("android"),
									[]any{
										alSym("$x8"),
										[]any{
											alSym("hout"),
											[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
											alSym("rc"),
											[]any{
												alSym("call"),
												"rt_pal_thread_spawn_tc",
												[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
												0,
												alSym("tc"),
												alSym("hout"),
											},
										},
										[]any{
											alSym("set!"),
											alSym("tid"),
											[]any{
												alSym("if"),
												[]any{alSym("<"), alSym("rc"), 0},
												alSym("rc"),
												[]any{alSym("$x6"), alSym("hout"), 0},
											},
										},
									},
								},
								[]any{
									alSym("portable"),
									[]any{
										alSym("set!"),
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
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("u>"), alSym("tid"), -4096},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
									0,
									alSym("nw"),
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
								[]any{alSym("sys-void"), alSym("munmap"), alSym("ns"), alSym("wsz")},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
								[]any{alSym("set!"), alSym("failed"), 1},
								[]any{alSym("break")},
							},
							[]any{
								alSym("impl"),
								[]any{alSym("static"), []any{alSym("progn")}},
								[]any{
									alSym("linux"),
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ep"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("sym-addr"), "rt_lib_pool_thr"}, []any{alSym("shl"), alSym("nw"), 4}}},
											},
										},
										[]any{alSym("$x3"), alSym("ep"), 0, alSym("tid"), 8, alSym("tc")},
									},
								},
								[]any{
									alSym("android"),
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ep"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("sym-addr"), "rt_lib_pool_thr"}, []any{alSym("shl"), alSym("nw"), 4}}},
											},
										},
										[]any{alSym("$x3"), alSym("ep"), 0, alSym("tid"), 8, alSym("tc")},
									},
								},
								[]any{
									alSym("apple"),
									[]any{
										alSym("$x12"),
										alSym("tid"),
										[]any{
											alSym("let"),
											[]any{[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("sym-addr"), "rt_lib_pool_thr"}, []any{alSym("shl"), alSym("nw"), 4}}}}},
											[]any{alSym("$x3"), alSym("ep"), 0, alSym("tid"), 8, alSym("tc")},
										},
									},
								},
							},
						},
					},
				},
				[]any{alSym("$x23"), alSym("nw"), 1},
			},
		},
		[]any{
			alSym("$x12"),
			alSym("failed"),
			[]any{
				alSym("store-rel"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
				0,
				[]any{alSym("$x20"), 1, alSym("nw"), 8},
			},
		},
		[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
	}}}}}}
}

// Compact Wave 2 parallel pool-grow routines (part 2).
// local
func xaAirRtW2pGrowG2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_pool_park_trim",
			[]any{[]any{alSym("$x7"), alSym("trim_gen"), alSym("gen")}},
			alSym("i64"),
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("progn")}},
				[]any{alSym("portable"), []any{alSym("ret"), -1}},
			},
			[]any{
				alSym("$x14"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("trim_gen"), 0},
					[]any{alSym("=="), alSym("trim_gen"), alSym("gen")},
				},
				alSym("trim_gen"),
			},
			[]any{
				alSym("if"),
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
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ns"),
					[]any{alSym("tc-load"), alSym("nursery-start")},
					alSym("ne"),
					[]any{alSym("tc-load"), alSym("nursery-end")},
					alSym("os"),
					[]any{alSym("tc-load"), alSym("old-start")},
					alSym("oe"),
					[]any{alSym("tc-load"), alSym("old-end")},
					alSym("ks"),
					[]any{alSym("and"), []any{alSym("+"), alSym("ns"), 3145727}, -2097152},
					alSym("nlen"),
					[]any{alSym("and"), []any{alSym("-"), alSym("ne"), alSym("ks")}, -4096},
					alSym("olen"),
					[]any{alSym("and"), []any{alSym("-"), alSym("oe"), alSym("os")}, -4096},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("ns"), 0}, []any{alSym("ret"), -1}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u>"), alSym("ne"), alSym("ks")},
						[]any{alSym(">"), alSym("nlen"), 0},
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("sys"), alSym("madvise"), alSym("ks"), alSym("nlen"), 4},
						[]any{alSym("ret"), -1},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("os"), 0},
						[]any{alSym("u>"), alSym("oe"), alSym("os")},
						[]any{alSym(">"), alSym("olen"), 0},
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("sys"), alSym("madvise"), alSym("os"), alSym("olen"), 4},
						[]any{alSym("ret"), -1},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_w2p_poa_drop",
					[]any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69952},
				},
				[]any{alSym("ret"), alSym("gen")},
			},
		},
	}
}

// Raw compact cross-thread transfer routine group for w2_par_tcp.
// local
func xaAirRtW2pXferRaw() any {
	return append(
		xaAirRtW2pXferG1(),
		append(
			xaAirRtW2pXferG2(),
			append(
				xaAirRtW2pXferG3(),
				append(
					xaAirRtW2pXferG4(),
					append(
						xaAirRtW2pXferG5(),
						append(xaAirRtW2pXferG6(), append(xaAirRtW2pXferG7(), xaAirRtW2pXferG8())),
					),
				),
			),
		),
	)
}

// Raw compact TCP/socket routine group for w2_par_tcp.
// local
func xaAirRtW2pTcpRaw() any {
	return append(
		xaAirRtW2pTcpG1(),
		append(
			xaAirRtW2pTcpG2(),
			append(
				xaAirRtW2pTcpG3(),
				append(
					xaAirRtW2pTcpG4(),
					append(
						xaAirRtW2pTcpG5(),
						append(
							xaAirRtW2pTcpG6(),
							append(xaAirRtW2pTcpG7(), append(xaAirRtW2pTcpG8(), xaAirRtW2pTcpG9())),
						),
					),
				),
			),
		),
	)
}

// Raw compact pool-grow routine group for w2_par_tcp.
// local
func xaAirRtW2pGrowRaw() any {
	return append(xaAirRtW2pGrowG1(), xaAirRtW2pGrowG2())
}

// Public export returning Wave 2 parallel cross-thread transfer Alien-S v2 routines (eagerly expanded).
func xaAirRtW2pXferRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2pXferRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy cross-thread transfer routines expanded on demand only when reachable.
func xaAirRtW2pXferRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW2pXferRaw(), alSym("w2p"), nil, nil)
}

// Public export returning Wave 2 parallel TCP/socket Alien-S v2 routines (eagerly expanded).
func xaAirRtW2pTcpRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2pTcpRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy TCP/socket routines expanded on demand only when reachable.
func xaAirRtW2pTcpRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW2pTcpRaw(), alSym("w2p"), nil, nil)
}

// Public export returning Wave 2 parallel pool-grow Alien-S v2 routines (eagerly expanded).
func xaAirRtW2pPoolGrowRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2pGrowRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy pool-grow routines expanded on demand only when reachable.
func xaAirRtW2pPoolGrowRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW2pGrowRaw(), alSym("w2p"), nil, nil)
}

