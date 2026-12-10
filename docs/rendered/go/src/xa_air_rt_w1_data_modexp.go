// [Alien pure view (go) | 8 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Static modexp data: lazy CPUID flag word (8 B) and parameter validation error message.
func xaAirRtW1dModexpData() any {
	return []any{
		[]any{alSym("data"), "rt_d_modexp_hw_flags", "raw", []any{0, 0, 0, 0, 0, 0, 0, 0}},
		[]any{
			alSym("data"),
			"rt_d_modexp_bad",
			"string",
			"bytes-modexp-ct: invalid modulus (odd >= 3, 1..512 bytes) or input length (> 512 bytes)\n",
		},
	}
}

// Portable fallback stubs for targets without the x86-64 BMI2+ADX+AVX2 Montgomery leaves.
func xaAirRtW1dModexpNonx64Stubs() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_modexp_hw_probe",
			[]any{[]any{alSym("dummy"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 1},
		},
		[]any{
			alSym("routine"),
			"rt_mont_mul_hw",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("tp"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_mont_sqr_hw",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("tp"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_mont_gather_hw",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("tblp"), alSym("i64")},
				[]any{alSym("idx"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_mont_rmodn_hw",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("tp"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
	}
}

// Lazy HW dispatch probe, portable 64-bit CIOS Montgomery multiply, and mul/sqr dispatch wrappers.
// local
func xaAirRtW1dModexpMulRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_hw_flags",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("fp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_modexp_hw_flags"}}},
					},
					[]any{alSym("f"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("fp"), 0}},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("f"), 0}, []any{alSym("ret"), alSym("f")}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("v"), alSym("i64"), []any{alSym("call"), "rt_modexp_hw_probe", 0}}},
					[]any{alSym("store"), alSym("i64"), alSym("fp"), 0, alSym("v")},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_mont_mul_sw",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("tp"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
					[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ap")}},
					[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("bp")}},
					[]any{alSym("n"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("mp")}},
					[]any{true, alSym("ptr"), []any{alSym("i64->ptr"), alSym("tp")}},
					[]any{
						alSym("n0"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tp")}, 1040},
					},
					[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 3}},
					[]any{alSym("z"), alSym("i64"), 0},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), alSym("z"), alSym("nb")},
					[]any{alSym("store"), alSym("i64"), true, alSym("z"), 0},
					[]any{alSym("set!"), alSym("z"), []any{alSym("+"), alSym("z"), 8}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("nb")},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("bi"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("b"), alSym("i")}},
							[]any{alSym("c"), alSym("i64"), 0},
							[]any{alSym("j"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), alSym("nb")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("aj"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("a"), alSym("j")}},
									[]any{alSym("lo"), alSym("i64"), []any{alSym("*"), alSym("aj"), alSym("bi")}},
									[]any{alSym("hi"), alSym("i64"), []any{alSym("umulh"), alSym("aj"), alSym("bi")}},
									[]any{alSym("tj"), alSym("i64"), []any{alSym("load"), alSym("i64"), true, alSym("j")}},
									[]any{alSym("s1"), alSym("i64"), []any{alSym("+"), alSym("tj"), alSym("lo")}},
									[]any{
										alSym("c1"),
										alSym("i64"),
										[]any{alSym("select"), []any{alSym("u<"), alSym("s1"), alSym("tj")}, 1, 0},
									},
									[]any{alSym("s2"), alSym("i64"), []any{alSym("+"), alSym("s1"), alSym("c")}},
									[]any{
										alSym("c2"),
										alSym("i64"),
										[]any{alSym("select"), []any{alSym("u<"), alSym("s2"), alSym("s1")}, 1, 0},
									},
								},
								[]any{alSym("store"), alSym("i64"), true, alSym("j"), alSym("s2")},
								[]any{
									alSym("set!"),
									alSym("c"),
									[]any{alSym("+"), alSym("hi"), []any{alSym("+"), alSym("c1"), alSym("c2")}},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tn"), alSym("i64"), []any{alSym("load"), alSym("i64"), true, alSym("nb")}},
								[]any{alSym("s3"), alSym("i64"), []any{alSym("+"), alSym("tn"), alSym("c")}},
							},
							[]any{alSym("store"), alSym("i64"), true, alSym("nb"), alSym("s3")},
							[]any{
								alSym("store"),
								alSym("i64"),
								true,
								[]any{alSym("+"), alSym("nb"), 8},
								[]any{alSym("select"), []any{alSym("u<"), alSym("s3"), alSym("tn")}, 1, 0},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("*"), []any{alSym("load"), alSym("i64"), true, 0}, alSym("n0")},
							},
							[]any{alSym("n0w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("n"), 0}},
							[]any{alSym("lo0"), alSym("i64"), []any{alSym("*"), alSym("m"), alSym("n0w")}},
							[]any{alSym("hi0"), alSym("i64"), []any{alSym("umulh"), alSym("m"), alSym("n0w")}},
							[]any{
								alSym("s0"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("load"), alSym("i64"), true, 0}, alSym("lo0")},
							},
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("hi0"),
									[]any{alSym("select"), []any{alSym("u<"), alSym("s0"), alSym("lo0")}, 1, 0},
								},
							},
							[]any{alSym("j"), alSym("i64"), 8},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), alSym("nb")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("nj"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("n"), alSym("j")}},
									[]any{alSym("lo"), alSym("i64"), []any{alSym("*"), alSym("m"), alSym("nj")}},
									[]any{alSym("hi"), alSym("i64"), []any{alSym("umulh"), alSym("m"), alSym("nj")}},
									[]any{alSym("tj"), alSym("i64"), []any{alSym("load"), alSym("i64"), true, alSym("j")}},
									[]any{alSym("s1"), alSym("i64"), []any{alSym("+"), alSym("tj"), alSym("lo")}},
									[]any{
										alSym("c1"),
										alSym("i64"),
										[]any{alSym("select"), []any{alSym("u<"), alSym("s1"), alSym("tj")}, 1, 0},
									},
									[]any{alSym("s2"), alSym("i64"), []any{alSym("+"), alSym("s1"), alSym("c")}},
									[]any{
										alSym("c2"),
										alSym("i64"),
										[]any{alSym("select"), []any{alSym("u<"), alSym("s2"), alSym("s1")}, 1, 0},
									},
								},
								[]any{alSym("store"), alSym("i64"), true, []any{alSym("-"), alSym("j"), 8}, alSym("s2")},
								[]any{
									alSym("set!"),
									alSym("c"),
									[]any{alSym("+"), alSym("hi"), []any{alSym("+"), alSym("c1"), alSym("c2")}},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tn"), alSym("i64"), []any{alSym("load"), alSym("i64"), true, alSym("nb")}},
								[]any{alSym("s3"), alSym("i64"), []any{alSym("+"), alSym("tn"), alSym("c")}},
								[]any{
									alSym("c3"),
									alSym("i64"),
									[]any{alSym("select"), []any{alSym("u<"), alSym("s3"), alSym("tn")}, 1, 0},
								},
							},
							[]any{alSym("store"), alSym("i64"), true, []any{alSym("-"), alSym("nb"), 8}, alSym("s3")},
							[]any{
								alSym("store"),
								alSym("i64"),
								true,
								alSym("nb"),
								[]any{
									alSym("+"),
									[]any{alSym("load"), alSym("i64"), true, []any{alSym("+"), alSym("nb"), 8}},
									alSym("c3"),
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("bor"), alSym("i64"), 0}, []any{alSym("j"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("nb")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tj"), alSym("i64"), []any{alSym("load"), alSym("i64"), true, alSym("j")}},
								[]any{alSym("nj"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("n"), alSym("j")}},
								[]any{alSym("d1"), alSym("i64"), []any{alSym("-"), alSym("tj"), alSym("nj")}},
								[]any{
									alSym("b1"),
									alSym("i64"),
									[]any{alSym("select"), []any{alSym("u<"), alSym("tj"), alSym("nj")}, 1, 0},
								},
								[]any{alSym("d2"), alSym("i64"), []any{alSym("-"), alSym("d1"), alSym("bor")}},
								[]any{
									alSym("b2"),
									alSym("i64"),
									[]any{alSym("select"), []any{alSym("u<"), alSym("d1"), alSym("bor")}, 1, 0},
								},
							},
							[]any{alSym("store"), alSym("i64"), alSym("d"), alSym("j"), alSym("d2")},
							[]any{alSym("set!"), alSym("bor"), []any{alSym("or"), alSym("b1"), alSym("b2")}},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("keep"),
								alSym("i64"),
								[]any{
									alSym("-"),
									0,
									[]any{
										alSym("select"),
										[]any{alSym("u<"), []any{alSym("load"), alSym("i64"), true, alSym("nb")}, alSym("bor")},
										1,
										0,
									},
								},
							},
							[]any{alSym("k"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("nb")},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("tv"), alSym("i64"), []any{alSym("load"), alSym("i64"), true, alSym("k")}},
									[]any{alSym("dv"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("d"), alSym("k")}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("d"),
									alSym("k"),
									[]any{
										alSym("xor"),
										alSym("dv"),
										[]any{alSym("and"), alSym("keep"), []any{alSym("xor"), alSym("tv"), alSym("dv")}},
									},
								},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_mont_mul",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 2}, 0},
				[]any{
					alSym("call-void"),
					"rt_mont_mul_hw",
					alSym("dp"),
					alSym("ap"),
					alSym("bp"),
					alSym("sb"),
					[]any{alSym("+"), alSym("sb"), 3072},
					alSym("nl"),
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_modexp_mont_mul_sw",
					alSym("dp"),
					alSym("ap"),
					alSym("bp"),
					alSym("sb"),
					[]any{alSym("+"), alSym("sb"), 3072},
					alSym("nl"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_mont_sqr_n",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 2}, 0},
				[]any{
					alSym("call-void"),
					"rt_mont_sqr_hw",
					alSym("dp"),
					alSym("dp"),
					alSym("sb"),
					[]any{alSym("+"), alSym("sb"), 3072},
					alSym("nl"),
					alSym("cnt"),
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cnt")},
						[]any{
							alSym("call-void"),
							"rt_w1d_modexp_mont_mul_sw",
							alSym("dp"),
							alSym("dp"),
							alSym("dp"),
							alSym("sb"),
							[]any{alSym("+"), alSym("sb"), 3072},
							alSym("nl"),
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
		},
	}
}

// Constant-time limb arithmetic helpers: fused 2-pass modular doubling and modular addition.
// local
func xaAirRtW1dModexpArithRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_dbl_mod",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("tmp_p"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
					[]any{alSym("n"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("mp")}},
					[]any{alSym("u"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tmp_p")}},
					[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 3}},
					[]any{alSym("carry"), alSym("i64"), 0},
					[]any{alSym("bor"), alSym("i64"), 0},
					[]any{alSym("j"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), alSym("nb")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("x"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("d"), alSym("j")}},
							[]any{
								alSym("y"),
								alSym("i64"),
								[]any{alSym("or"), []any{alSym("shl"), alSym("x"), 1}, alSym("carry")},
							},
							[]any{alSym("nj"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("n"), alSym("j")}},
							[]any{alSym("d1"), alSym("i64"), []any{alSym("-"), alSym("y"), alSym("nj")}},
							[]any{
								alSym("b1"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("y"), alSym("nj")}, 1, 0},
							},
							[]any{alSym("d2"), alSym("i64"), []any{alSym("-"), alSym("d1"), alSym("bor")}},
							[]any{
								alSym("b2"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("d1"), alSym("bor")}, 1, 0},
							},
						},
						[]any{alSym("set!"), alSym("carry"), []any{alSym("shr"), alSym("x"), 63}},
						[]any{alSym("store"), alSym("i64"), alSym("d"), alSym("j"), alSym("y")},
						[]any{alSym("store"), alSym("i64"), alSym("u"), alSym("j"), alSym("d2")},
						[]any{alSym("set!"), alSym("bor"), []any{alSym("or"), alSym("b1"), alSym("b2")}},
					},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("keep"),
							alSym("i64"),
							[]any{
								alSym("-"),
								0,
								[]any{alSym("select"), []any{alSym("u<"), alSym("carry"), alSym("bor")}, 1, 0},
							},
						},
						[]any{alSym("k"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("nb")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("xv"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("d"), alSym("k")}},
								[]any{alSym("uv"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("u"), alSym("k")}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("d"),
								alSym("k"),
								[]any{
									alSym("xor"),
									alSym("uv"),
									[]any{alSym("and"), alSym("keep"), []any{alSym("xor"), alSym("xv"), alSym("uv")}},
								},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_add_mod",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("tmp_p"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
					[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ap")}},
					[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("bp")}},
					[]any{alSym("n"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("mp")}},
					[]any{alSym("u"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tmp_p")}},
					[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 3}},
					[]any{alSym("carry"), alSym("i64"), 0},
					[]any{alSym("bor"), alSym("i64"), 0},
					[]any{alSym("j"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), alSym("nb")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("aj"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("a"), alSym("j")}},
							[]any{alSym("bj"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("b"), alSym("j")}},
							[]any{alSym("s1"), alSym("i64"), []any{alSym("+"), alSym("aj"), alSym("bj")}},
							[]any{
								alSym("c1"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("s1"), alSym("aj")}, 1, 0},
							},
							[]any{alSym("s2"), alSym("i64"), []any{alSym("+"), alSym("s1"), alSym("carry")}},
							[]any{
								alSym("c2"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("s2"), alSym("s1")}, 1, 0},
							},
							[]any{alSym("nj"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("n"), alSym("j")}},
							[]any{alSym("d1"), alSym("i64"), []any{alSym("-"), alSym("s2"), alSym("nj")}},
							[]any{
								alSym("b1"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("s2"), alSym("nj")}, 1, 0},
							},
							[]any{alSym("d2"), alSym("i64"), []any{alSym("-"), alSym("d1"), alSym("bor")}},
							[]any{
								alSym("b2"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("d1"), alSym("bor")}, 1, 0},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("d"), alSym("j"), alSym("s2")},
						[]any{alSym("store"), alSym("i64"), alSym("u"), alSym("j"), alSym("d2")},
						[]any{alSym("set!"), alSym("carry"), []any{alSym("or"), alSym("c1"), alSym("c2")}},
						[]any{alSym("set!"), alSym("bor"), []any{alSym("or"), alSym("b1"), alSym("b2")}},
					},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("keep"),
							alSym("i64"),
							[]any{
								alSym("-"),
								0,
								[]any{alSym("select"), []any{alSym("u<"), alSym("carry"), alSym("bor")}, 1, 0},
							},
						},
						[]any{alSym("k"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("nb")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("sv"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("d"), alSym("k")}},
								[]any{alSym("uv"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("u"), alSym("k")}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("d"),
								alSym("k"),
								[]any{
									alSym("xor"),
									alSym("uv"),
									[]any{alSym("and"), alSym("keep"), []any{alSym("xor"), alSym("sv"), alSym("uv")}},
								},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
					},
				},
			},
		},
	}
}

// Big-endian byte pack/unpack and constant-time masked 16-entry table gather (AVX2 + portable).
// local
func xaAirRtW1dModexpIoRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_unpack_be",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("sp"), alSym("i64")},
				[]any{alSym("blen"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
					[]any{alSym("s"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sp")}},
					[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 3}},
					[]any{alSym("j"), alSym("i64"), 0},
					[]any{alSym("k"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), alSym("nb")},
					[]any{alSym("store"), alSym("i64"), alSym("d"), alSym("j"), 0},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("blen")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("bv"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										alSym("s"),
										[]any{alSym("-"), []any{alSym("-"), alSym("blen"), 1}, alSym("k")},
									},
								},
							},
							[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), []any{alSym("shr"), alSym("k"), 3}, 3}},
							[]any{alSym("sh"), alSym("i64"), []any{alSym("shl"), []any{alSym("and"), alSym("k"), 7}, 3}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("d"),
							alSym("off"),
							[]any{
								alSym("or"),
								[]any{alSym("load"), alSym("i64"), alSym("d"), alSym("off")},
								[]any{alSym("shl"), alSym("bv"), alSym("sh")},
							},
						},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_pack_be",
			[]any{
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("sp"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("o"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("op")}},
					[]any{alSym("s"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sp")}},
					[]any{alSym("k"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("mlen")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("w"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									alSym("s"),
									[]any{alSym("shl"), []any{alSym("shr"), alSym("k"), 3}, 3},
								},
							},
							[]any{
								alSym("bv"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("shr"), alSym("w"), []any{alSym("shl"), []any{alSym("and"), alSym("k"), 7}, 3}},
									255,
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("o"),
							[]any{alSym("-"), []any{alSym("-"), alSym("mlen"), 1}, alSym("k")},
							[]any{alSym("trunc"), alSym("i8"), alSym("bv")},
						},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_ct_gather",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("tblp"), alSym("i64")},
				[]any{alSym("idx"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 2}, 0},
				[]any{
					alSym("call-void"),
					"rt_mont_gather_hw",
					alSym("dp"),
					alSym("tblp"),
					alSym("idx"),
					alSym("nl"),
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
						[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 3}},
						[]any{alSym("j"), alSym("i64"), 0},
						[]any{alSym("k"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("nb")},
						[]any{alSym("store"), alSym("i64"), alSym("d"), alSym("j"), 0},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), 16},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("diff"), alSym("i64"), []any{alSym("xor"), alSym("k"), alSym("idx")}},
								[]any{
									alSym("nz"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("or"), alSym("diff"), []any{alSym("-"), 0, alSym("diff")}}, 63},
								},
								[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), alSym("nz"), 1}},
								[]any{
									alSym("ep"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), alSym("tblp"), []any{alSym("*"), alSym("k"), alSym("nb")}},
									},
								},
								[]any{alSym("o"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("o"), alSym("nb")},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("d"),
									alSym("o"),
									[]any{
										alSym("or"),
										[]any{alSym("load"), alSym("i64"), alSym("d"), alSym("o")},
										[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("ep"), alSym("o")}, alSym("mask")},
									},
								},
								[]any{alSym("set!"), alSym("o"), []any{alSym("+"), alSym("o"), 8}},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
				},
			},
		},
	}
}

// Montgomery setup (`R mod N`, `R^2 mod N`), Horner base reduction, and 4-bit window step.
// local
func xaAirRtW1dModexpPrepRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_setup_r2",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("omp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 1024}},
					[]any{alSym("r2p"), alSym("i64"), []any{alSym("+"), alSym("sb"), 512}},
					[]any{alSym("winp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 2560}},
					[]any{alSym("tmpp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 2048}},
					[]any{alSym("om"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("sb"), 1024}}},
					[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 3}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 2}, 0},
					[]any{
						alSym("call-void"),
						"rt_mont_rmodn_hw",
						alSym("omp"),
						alSym("sb"),
						alSym("tmpp"),
						alSym("nl"),
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("j"), alSym("i64"), 0},
							[]any{alSym("bits"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 6}},
							[]any{alSym("b"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), alSym("nb")},
							[]any{alSym("store"), alSym("i64"), alSym("om"), alSym("j"), 0},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
						},
						[]any{alSym("store"), alSym("i64"), alSym("om"), 0, 1},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("b"), alSym("bits")},
							[]any{
								alSym("call-void"),
								"rt_w1d_modexp_dbl_mod",
								alSym("omp"),
								alSym("sb"),
								alSym("tmpp"),
								alSym("nl"),
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), 1}},
						},
					},
				},
				[]any{alSym("memcpy"), []any{alSym("i64->ptr"), alSym("winp")}, alSym("om"), alSym("nb")},
				[]any{
					alSym("call-void"),
					"rt_w1d_modexp_dbl_mod",
					alSym("winp"),
					alSym("sb"),
					alSym("tmpp"),
					alSym("nl"),
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_modexp_mont_sqr_n",
					alSym("winp"),
					alSym("sb"),
					alSym("nl"),
					6,
					alSym("hw"),
				},
				[]any{alSym("memcpy"), []any{alSym("i64->ptr"), alSym("r2p")}, alSym("om"), alSym("nb")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("e"), alSym("i64"), alSym("nl")}},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("e"), 0},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("e"), 1}, 0},
							[]any{
								alSym("call-void"),
								"rt_w1d_modexp_mont_mul",
								alSym("r2p"),
								alSym("r2p"),
								alSym("winp"),
								alSym("sb"),
								alSym("nl"),
								alSym("hw"),
							},
						},
						[]any{alSym("set!"), alSym("e"), []any{alSym("shr"), alSym("e"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("e"), 0},
							[]any{
								alSym("call-void"),
								"rt_w1d_modexp_mont_sqr_n",
								alSym("winp"),
								alSym("sb"),
								alSym("nl"),
								1,
								alSym("hw"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_reduce_base",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("blen"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("accp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 1536}},
					[]any{alSym("r2p"), alSym("i64"), []any{alSym("+"), alSym("sb"), 512}},
					[]any{alSym("tmpp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 2048}},
					[]any{alSym("winp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 2560}},
					[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("sb"), 1536}}},
					[]any{alSym("cbytes"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 3}},
					[]any{alSym("j"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), alSym("cbytes")},
					[]any{alSym("store"), alSym("i64"), alSym("ap"), alSym("j"), 0},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("blen"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("first"), alSym("i64"), alSym("blen")}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("first"), alSym("cbytes")},
							[]any{alSym("set!"), alSym("first"), []any{alSym("-"), alSym("first"), alSym("cbytes")}},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_modexp_unpack_be",
							alSym("winp"),
							alSym("bp"),
							alSym("first"),
							alSym("nl"),
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_modexp_mont_mul",
							alSym("accp"),
							alSym("winp"),
							alSym("r2p"),
							alSym("sb"),
							alSym("nl"),
							alSym("hw"),
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pos"), alSym("i64"), alSym("first")}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("pos"), alSym("blen")},
								[]any{
									alSym("call-void"),
									"rt_w1d_modexp_mont_mul",
									alSym("tmpp"),
									alSym("accp"),
									alSym("r2p"),
									alSym("sb"),
									alSym("nl"),
									alSym("hw"),
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_modexp_unpack_be",
									alSym("winp"),
									[]any{alSym("+"), alSym("bp"), alSym("pos")},
									alSym("cbytes"),
									alSym("nl"),
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_modexp_mont_mul",
									alSym("accp"),
									alSym("winp"),
									alSym("r2p"),
									alSym("sb"),
									alSym("nl"),
									alSym("hw"),
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_modexp_add_mod",
									alSym("accp"),
									alSym("tmpp"),
									alSym("accp"),
									alSym("sb"),
									alSym("winp"),
									alSym("nl"),
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), alSym("cbytes")}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_step4",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("nib"), alSym("i64")},
				[]any{alSym("nl"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("accp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 1536}},
					[]any{alSym("winp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 2560}},
					[]any{alSym("tblp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 4128}},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_modexp_mont_sqr_n",
					alSym("accp"),
					alSym("sb"),
					alSym("nl"),
					4,
					alSym("hw"),
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_modexp_ct_gather",
					alSym("winp"),
					alSym("tblp"),
					alSym("nib"),
					alSym("nl"),
					alSym("hw"),
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_modexp_mont_mul",
					alSym("accp"),
					alSym("accp"),
					alSym("winp"),
					alSym("sb"),
					alSym("nl"),
					alSym("hw"),
				},
			},
		},
	}
}

// Exponentiation driver and `bytes-modexp-ct` builtin entrypoint.
// local
func xaAirRtW1dModexpEntryRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_raw",
			[]any{
				[]any{alSym("ob"), alSym("i64")},
				[]any{alSym("oe"), alSym("i64")},
				[]any{alSym("om"), alSym("i64")},
				[]any{alSym("oo"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("blen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob")}, 8},
					},
					[]any{
						alSym("elen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oe")}, 8},
					},
					[]any{
						alSym("mlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("om")}, 8},
					},
					[]any{alSym("nl"), alSym("i64"), []any{alSym("shr"), []any{alSym("+"), alSym("mlen"), 7}, 3}},
					[]any{alSym("stride"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 3}},
					[]any{alSym("hw"), alSym("i64"), []any{alSym("call"), "rt_w1d_modexp_hw_flags"}},
					[]any{alSym("scr"), alSym("ptr"), []any{alSym("alloca"), 12800}},
					[]any{alSym("sb"), alSym("i64"), []any{alSym("ptr->i64"), alSym("scr")}},
					[]any{alSym("omp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 1024}},
					[]any{alSym("accp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 1536}},
					[]any{alSym("tmpp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 2048}},
					[]any{alSym("winp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 2560}},
					[]any{alSym("tblp"), alSym("i64"), []any{alSym("+"), alSym("sb"), 4128}},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_modexp_unpack_be",
					alSym("sb"),
					[]any{alSym("+"), alSym("om"), 16},
					alSym("mlen"),
					alSym("nl"),
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("w0"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 0},
						},
						[]any{alSym("inv"), alSym("i64"), 1},
					},
					[]any{
						alSym("set!"),
						alSym("inv"),
						[]any{
							alSym("*"),
							alSym("inv"),
							[]any{alSym("-"), 2, []any{alSym("*"), alSym("w0"), alSym("inv")}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("inv"),
						[]any{
							alSym("*"),
							alSym("inv"),
							[]any{alSym("-"), 2, []any{alSym("*"), alSym("w0"), alSym("inv")}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("inv"),
						[]any{
							alSym("*"),
							alSym("inv"),
							[]any{alSym("-"), 2, []any{alSym("*"), alSym("w0"), alSym("inv")}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("inv"),
						[]any{
							alSym("*"),
							alSym("inv"),
							[]any{alSym("-"), 2, []any{alSym("*"), alSym("w0"), alSym("inv")}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("inv"),
						[]any{
							alSym("*"),
							alSym("inv"),
							[]any{alSym("-"), 2, []any{alSym("*"), alSym("w0"), alSym("inv")}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("inv"),
						[]any{
							alSym("*"),
							alSym("inv"),
							[]any{alSym("-"), 2, []any{alSym("*"), alSym("w0"), alSym("inv")}},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sb"), 3072}},
						1040,
						[]any{alSym("-"), 0, alSym("inv")},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_modexp_setup_r2", alSym("sb"), alSym("nl"), alSym("hw")},
				[]any{
					alSym("call-void"),
					"rt_w1d_modexp_reduce_base",
					alSym("sb"),
					[]any{alSym("+"), alSym("ob"), 16},
					alSym("blen"),
					alSym("nl"),
					alSym("hw"),
				},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), alSym("tblp")},
					[]any{alSym("i64->ptr"), alSym("omp")},
					alSym("stride"),
				},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tblp"), alSym("stride")}},
					[]any{alSym("i64->ptr"), alSym("accp")},
					alSym("stride"),
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("k"), alSym("i64"), 2}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), 16},
						[]any{
							alSym("call-void"),
							"rt_w1d_modexp_mont_mul",
							[]any{alSym("+"), alSym("tblp"), []any{alSym("*"), alSym("k"), alSym("stride")}},
							[]any{
								alSym("+"),
								alSym("tblp"),
								[]any{alSym("*"), []any{alSym("-"), alSym("k"), 1}, alSym("stride")},
							},
							[]any{alSym("+"), alSym("tblp"), alSym("stride")},
							alSym("sb"),
							alSym("nl"),
							alSym("hw"),
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("elen"), 0},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("accp")},
						[]any{alSym("i64->ptr"), alSym("omp")},
						alSym("stride"),
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("es"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("oe"), 16}}},
							[]any{
								alSym("b0"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("es"), 0}},
							},
							[]any{alSym("i"), alSym("i64"), 1},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_modexp_ct_gather",
							alSym("accp"),
							alSym("tblp"),
							[]any{alSym("shr"), alSym("b0"), 4},
							alSym("nl"),
							alSym("hw"),
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_modexp_step4",
							alSym("sb"),
							[]any{alSym("and"), alSym("b0"), 15},
							alSym("nl"),
							alSym("hw"),
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("elen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("eb"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("es"), alSym("i")}},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_modexp_step4",
									alSym("sb"),
									[]any{alSym("shr"), alSym("eb"), 4},
									alSym("nl"),
									alSym("hw"),
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_modexp_step4",
									alSym("sb"),
									[]any{alSym("and"), alSym("eb"), 15},
									alSym("nl"),
									alSym("hw"),
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("j"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("stride")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("winp")}, alSym("j"), 0},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("winp")}, 0, 1},
				[]any{
					alSym("call-void"),
					"rt_w1d_modexp_mont_mul",
					alSym("tmpp"),
					alSym("accp"),
					alSym("winp"),
					alSym("sb"),
					alSym("nl"),
					alSym("hw"),
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_modexp_pack_be",
					[]any{alSym("+"), alSym("oo"), 16},
					alSym("tmpp"),
					alSym("mlen"),
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_aead_zero_buf",
					alSym("scr"),
					[]any{alSym("+"), 4128, []any{alSym("shl"), alSym("stride"), 4}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_modexp_scrub_stack",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 14336}}},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("buf"), 14336},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_modexp_ct",
			[]any{
				[]any{alSym("base"), alSym("val")},
				[]any{alSym("exp"), alSym("val")},
				[]any{alSym("mod"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("base")}},
					[]any{alSym("we"), alSym("i64"), []any{alSym("val->i64"), alSym("exp")}},
					[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("mod")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("we"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 2},
					},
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
							alSym("blen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
								8,
							},
						},
						[]any{
							alSym("elen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("we"), 2}},
								8,
							},
						},
						[]any{
							alSym("mlen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wm"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), []any{alSym("-"), alSym("mlen"), 1}, 511},
							[]any{alSym("u>"), alSym("blen"), 512},
							[]any{alSym("u>"), alSym("elen"), 512},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_modexp_bad"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("mp0"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("wm"), 2}, 16}},
							},
							[]any{
								alSym("last"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), alSym("mp0"), []any{alSym("-"), alSym("mlen"), 1}},
								},
							},
							[]any{alSym("hi_or"), alSym("i64"), 0},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), []any{alSym("-"), alSym("mlen"), 1}},
							[]any{
								alSym("set!"),
								alSym("hi_or"),
								[]any{
									alSym("or"),
									alSym("hi_or"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("mp0"), alSym("i")}},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("bad"),
									alSym("i64"),
									[]any{
										alSym("or"),
										[]any{alSym("xor"), []any{alSym("and"), alSym("last"), 1}, 1},
										[]any{
											alSym("and"),
											[]any{alSym("select"), []any{alSym("=="), alSym("hi_or"), 0}, 1, 0},
											[]any{alSym("select"), []any{alSym("<"), alSym("last"), 3}, 1, 0},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("bad"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_modexp_bad"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("nl"), alSym("i64"), []any{alSym("shr"), []any{alSym("+"), alSym("mlen"), 7}, 3}},
								[]any{alSym("nl2"), alSym("i64"), []any{alSym("*"), alSym("nl"), alSym("nl")}},
							},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{
									alSym("+"),
									[]any{alSym("+"), 1, []any{alSym("shl"), alSym("nl2"), 2}},
									[]any{
										alSym("shr"),
										[]any{alSym("*"), alSym("nl2"), []any{alSym("+"), []any{alSym("shl"), alSym("elen"), 3}, 48}},
										2,
									},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("mlen")}},
							[]any{alSym("ob"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("base")}, 2}},
							[]any{alSym("oe"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("exp")}, 2}},
							[]any{alSym("om"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("mod")}, 2}},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_modexp_raw",
							alSym("ob"),
							alSym("oe"),
							alSym("om"),
							alSym("oo"),
						},
						[]any{alSym("call-void"), "rt_w1d_modexp_scrub_stack"},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
	}
}

// Complete modexp routine list merged into `xa-air-rt-w1d-routines`.
func xaAirRtW1dModexpRoutines() any {
	return xaAppendFast(
		xaAirRtW1dModexpMulRoutines(),
		xaAppendFast(
			xaAirRtW1dModexpArithRoutines(),
			xaAppendFast(
				xaAirRtW1dModexpIoRoutines(),
				xaAppendFast(xaAirRtW1dModexpPrepRoutines(), xaAirRtW1dModexpEntryRoutines()),
			),
		),
	)
}

