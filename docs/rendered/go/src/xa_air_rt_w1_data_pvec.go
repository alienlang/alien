// [Alien pure view (go) | 22 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }

// Typed Alien-S raw byte-scan leaf (`rt_w1d_find_byte_raw`, flattened slice + start + target -> i64, noguard).
// Scans from `max(0, start)` 8 bytes at a time (SWAR zero-byte test of `word xor target*0x01..01`: borrows
// only mark lanes above a match, so the lowest marked lane is the first match), then byte by byte; a target
// outside 0..255 can never match a byte, so it returns -1 at once. All reads are checked and proven in bounds.
func xaAirRtW1dFindByteRawRoutine() any {
	return xaAirRtSExpand(
		[]any{
			alSym("def"),
			alSym("rt_w1d_find_byte_raw"),
			[]any{
				[]any{alSym("bytes"), []any{alSym("slice"), alSym("u8")}},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("target"), alSym("i64")},
			},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("n"), alSym("i64"), []any{alSym("len"), alSym("bytes")}},
					[]any{
						alSym("i"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("<"), alSym("start"), 0}, 0, alSym("start")},
					},
				},
				[]any{alSym("if"), []any{alSym("u>"), alSym("target"), 255}, []any{alSym("return"), -1}},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("n"), 8},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("n"), 8}},
							[]any{alSym("ones"), alSym("i64"), 72340172838076673},
							[]any{alSym("highs"), alSym("i64"), -9187201950435737472},
							[]any{alSym("pat"), alSym("i64"), []any{alSym("*"), alSym("target"), alSym("ones")}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), alSym("i"), alSym("last")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("x"),
										alSym("i64"),
										[]any{alSym("bit-xor"), []any{alSym("load-u64"), alSym("bytes"), alSym("i")}, alSym("pat")},
									},
									[]any{
										alSym("hit"),
										alSym("i64"),
										[]any{
											alSym("bit-and"),
											[]any{
												alSym("bit-and"),
												[]any{alSym("-"), alSym("x"), alSym("ones")},
												[]any{alSym("bit-xor"), alSym("x"), -1},
											},
											alSym("highs"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hit"), 0},
									[]any{
										alSym("return"),
										[]any{alSym("+"), alSym("i"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hit")}, 3}},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym("="), []any{alSym("at"), alSym("bytes"), alSym("i")}, alSym("target")},
						[]any{alSym("return"), alSym("i")},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("return"), -1},
			},
		},
	)
}

// Part 1 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_b_i64_vecp` .. `rt_w1d_i64_vec_set_slow` (7 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart01() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_i64_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("ret"),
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
							136,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							136,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("w")},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i64_vec_make_slow",
			[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("call-void"),
					"rt_w1d_sb_charge",
					[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("iv"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("init")}},
					[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 136},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{alSym("storex"), alSym("i64"), alSym("pp"), alSym("i"), 8, 16, alSym("iv")},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_make",
			[]any{[]any{alSym("n_v"), alSym("val")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("n_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("n"), 33554432},
						[]any{alSym("tailcall"), "rt_w1d_err_vsz_val", 33554432},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("init")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							},
							[]any{alSym("tailcall"), "rt_w1d_i64_vec_make_slow", alSym("n"), alSym("init")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
								[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
								[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
								[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
									[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
								},
								[]any{alSym("tailcall"), "rt_w1d_i64_vec_make_slow", alSym("n"), alSym("init")},
							},
							[]any{alSym("hp-set"), alSym("nxt")},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
									[]any{alSym("iv"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
									[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
									[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("pp"),
									0,
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 136},
								},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
								[]any{
									alSym("while"),
									[]any{alSym(">"), alSym("k"), 0},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("iv")},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("iv")},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("iv")},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("iv")},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 32, alSym("iv")},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 40, alSym("iv")},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 48, alSym("iv")},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 56, alSym("iv")},
									[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 64}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 7}},
								[]any{
									alSym("while"),
									[]any{alSym(">"), alSym("k"), 0},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("iv")},
									[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_from_list",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("lst")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 33554432},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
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
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("c2"), alSym("val"), alSym("lst")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 136},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{alSym("ev"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("el")}},
							},
							[]any{
								alSym("storex"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("i"),
								8,
								16,
								alSym("ev"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("ov"), -5}, 248},
							136,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ov"), 3}},
								[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>="), alSym("i"), alSym("n")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("i"), 0},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("i"), alSym("n")},
										[]any{alSym("tailcall"), "rt_prim_oob_val"},
									},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("x"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), alSym("ov"), alSym("i"), 8, 11},
									},
									[]any{alSym("sx"), alSym("i64"), []any{alSym("shl"), alSym("x"), 3}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("sar"), alSym("sx"), 3}, alSym("x")},
									[]any{alSym("ret"), []any{alSym("fix-word"), alSym("sx")}},
								},
								[]any{alSym("tailcall"), "rt_w1d_i64_to_val", alSym("x")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i64_vec_set_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							8,
						},
					},
					[]any{alSym("nv"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("val_v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("p")},
						[]any{alSym("i64->ptr"), alSym("ov")},
						alSym("totb"),
					},
					[]any{
						alSym("storex"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("p")},
						alSym("i"),
						8,
						16,
						alSym("nv"),
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
	}
}

// Part 2 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_b_i64_vec_set` .. `rt_b_i64_vec_sum` (5 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart02() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_set",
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
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							136,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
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
								[]any{alSym("u>="), alSym("i"), alSym("n")},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 0},
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
											[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
											[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
											[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
												[]any{alSym("u<="), alSym("nxt"), alSym("lim")},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("hp-set"), alSym("nxt")},
												[]any{
													alSym("memcpy"),
													[]any{alSym("i64->ptr"), alSym("cur")},
													[]any{alSym("i64->ptr"), alSym("ov")},
													alSym("totb"),
												},
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("cur")},
													alSym("i"),
													8,
													16,
													[]any{alSym("sar"), alSym("wv"), 3},
												},
												[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
											},
										},
									},
								},
								[]any{alSym("tailcall"), "rt_w1d_i64_vec_set_slow", alSym("v"), alSym("i"), alSym("val_v")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_fbip_i64_vec_set_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("nv"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("val_v")}}},
				[]any{
					alSym("storex"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					alSym("i"),
					8,
					16,
					alSym("nv"),
				},
				[]any{alSym("ret"), alSym("v")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_i64_vec_set",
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
				[]any{alSym("tailcall"), "rt_b_i64_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							136,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("w")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{
								alSym("lo"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("ns"), alSym("ab")}, alSym("ab"), alSym("ns")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("ov"), alSym("lo")},
									[]any{alSym("u>="), alSym("ov"), alSym("ne")},
								},
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("ab"), 0},
									[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{
										alSym("and"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
									},
									[]any{alSym("u<"), alSym("ov"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("u>="), alSym("ov"), []any{alSym("tc-load"), alSym("old-bump")}},
								},
							},
							[]any{alSym("tailcall"), "rt_b_i64_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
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
									[]any{alSym("u>="), alSym("i"), alSym("n")},
									[]any{alSym("tailcall"), "rt_prim_oob_val"},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("storex"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ov")},
												alSym("i"),
												8,
												16,
												[]any{alSym("sar"), alSym("wv"), 3},
											},
											[]any{alSym("ret"), alSym("v")},
										},
									},
									[]any{alSym("tailcall"), "rt_w1d_fbip_i64_vec_set_slow", alSym("v"), alSym("i"), alSym("val_v")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i64_sum_lanes",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
					[]any{alSym("sh"), alSym("i64"), 0},
					[]any{alSym("sl"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("set!"),
						alSym("sl"),
						[]any{
							alSym("+"),
							alSym("sl"),
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 0}},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 8}},
								},
								[]any{
									alSym("+"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 16}},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 24}},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("sh"),
						[]any{
							alSym("+"),
							alSym("sh"),
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("sar"), []any{alSym("load"), alSym("i64"), alSym("c"), 0}, 32},
									[]any{alSym("sar"), []any{alSym("load"), alSym("i64"), alSym("c"), 8}, 32},
								},
								[]any{
									alSym("+"),
									[]any{alSym("sar"), []any{alSym("load"), alSym("i64"), alSym("c"), 16}, 32},
									[]any{alSym("sar"), []any{alSym("load"), alSym("i64"), alSym("c"), 24}, 32},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 32}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("set!"),
						alSym("sl"),
						[]any{
							alSym("+"),
							alSym("sl"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 0}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("sh"),
						[]any{
							alSym("+"),
							alSym("sh"),
							[]any{alSym("sar"), []any{alSym("load"), alSym("i64"), alSym("c"), 0}, 32},
						},
					},
					[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 8}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{alSym("ret"), alSym("sh"), alSym("sl")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_sum",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							136,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("sh"), alSym("i64")}, []any{alSym("sl"), alSym("i64")}},
							[]any{
								alSym("call"),
								"rt_w1d_i64_sum_lanes",
								[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
								alSym("n"),
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("lo"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("shl"), alSym("sh"), 32}, alSym("sl")},
									},
									[]any{
										alSym("hi"),
										alSym("i64"),
										[]any{
											alSym("+"),
											[]any{alSym("sar"), alSym("sh"), 32},
											[]any{alSym("if"), []any{alSym("u<"), alSym("lo"), alSym("sl")}, 1, 0},
										},
									},
								},
								[]any{alSym("tailcall"), "rt_w1d_i128_to_val", alSym("lo"), alSym("hi")},
							},
						},
					},
				},
			},
		},
	}
}

// Part 3 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_b_f64_vecp` .. `rt_w1d_fbip_f64_vec_set_slow` (7 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart03() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f64_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("ret"),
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
							56,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							56,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("w")},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_from_list",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("lst")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 33554432},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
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
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("c2"), alSym("val"), alSym("lst")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{alSym("fv"), alSym("f64"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("el")}},
							},
							[]any{
								alSym("storex"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("i"),
								8,
								16,
								alSym("fv"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("ov"), -5}, 248},
							56,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ov"), 3}},
								[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>="), alSym("i"), alSym("n")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("i"), 0},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("i"), alSym("n")},
										[]any{alSym("tailcall"), "rt_prim_oob_val"},
									},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_f64_box",
								[]any{alSym("loadx"), alSym("f64"), alSym("ov"), alSym("i"), 8, 11},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_vec_set_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							8,
						},
					},
					[]any{alSym("fv"), alSym("f64"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("val_v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("p")},
						[]any{alSym("i64->ptr"), alSym("ov")},
						alSym("totb"),
					},
					[]any{
						alSym("storex"),
						alSym("f64"),
						[]any{alSym("i64->ptr"), alSym("p")},
						alSym("i"),
						8,
						16,
						alSym("fv"),
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_set",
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
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							56,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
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
								[]any{alSym("u>="), alSym("i"), alSym("n")},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}},
										[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("wv"), 7}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("tg"), 0},
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("tg"), 5},
												[]any{
													alSym("=="),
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
													216,
												},
											},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("fv"),
													alSym("f64"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("tg"), 0},
														[]any{alSym("i64->f64"), []any{alSym("sar"), alSym("wv"), 3}},
														[]any{
															alSym("load"),
															alSym("f64"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
															8,
														},
													},
												},
												[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
												[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
												[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
												[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
													[]any{alSym("u<="), alSym("nxt"), alSym("lim")},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("hp-set"), alSym("nxt")},
													[]any{
														alSym("memcpy"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														[]any{alSym("i64->ptr"), alSym("ov")},
														alSym("totb"),
													},
													[]any{
														alSym("storex"),
														alSym("f64"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														alSym("i"),
														8,
														16,
														alSym("fv"),
													},
													[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
												},
											},
										},
									},
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_f64_vec_set_slow", alSym("v"), alSym("i"), alSym("val_v")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_fbip_f64_vec_set_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("fv"), alSym("f64"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("val_v")}}},
				[]any{
					alSym("storex"),
					alSym("f64"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					alSym("i"),
					8,
					16,
					alSym("fv"),
				},
				[]any{alSym("ret"), alSym("v")},
			},
		},
	}
}

// Part 4 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_fbip_f64_vec_set`, verbatim in template order.
// local
func xaAirRtW1dPvecPart04() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_fbip_f64_vec_set",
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
				[]any{alSym("tailcall"), "rt_b_f64_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							56,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("w")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{
								alSym("lo"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("ns"), alSym("ab")}, alSym("ab"), alSym("ns")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("ov"), alSym("lo")},
									[]any{alSym("u>="), alSym("ov"), alSym("ne")},
								},
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("ab"), 0},
									[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{
										alSym("and"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
									},
									[]any{alSym("u<"), alSym("ov"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("u>="), alSym("ov"), []any{alSym("tc-load"), alSym("old-bump")}},
								},
							},
							[]any{alSym("tailcall"), "rt_b_f64_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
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
									[]any{alSym("u>="), alSym("i"), alSym("n")},
									[]any{alSym("tailcall"), "rt_prim_oob_val"},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}},
										[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("wv"), 7}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("tg"), 5},
											[]any{
												alSym("=="),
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
												216,
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("storex"),
												alSym("f64"),
												[]any{alSym("i64->ptr"), alSym("ov")},
												alSym("i"),
												8,
												16,
												[]any{
													alSym("load"),
													alSym("f64"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
													8,
												},
											},
											[]any{alSym("ret"), alSym("v")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tg"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("storex"),
												alSym("f64"),
												[]any{alSym("i64->ptr"), alSym("ov")},
												alSym("i"),
												8,
												16,
												[]any{alSym("i64->f64"), []any{alSym("sar"), alSym("wv"), 3}},
											},
											[]any{alSym("ret"), alSym("v")},
										},
									},
									[]any{alSym("tailcall"), "rt_w1d_fbip_f64_vec_set_slow", alSym("v"), alSym("i"), alSym("val_v")},
								},
							},
						},
					},
				},
			},
		},
	}
}

// Part 5 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_w1d_f64_sum_chunk`, verbatim in template order.
// local
func xaAirRtW1dPvecPart05() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f64_sum_chunk",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("m"), alSym("i64")},
				[]any{alSym("has_avx"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("has_avx"), 0}, []any{alSym("<"), alSym("m"), 4}},
							[]any{alSym("tailcall"), "rt_w1x_f64_sum_sse", alSym("cur"), alSym("m")},
						},
						[]any{alSym("tailcall"), "rt_w1x_f64_sum_avx", alSym("cur"), alSym("m")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("has_avx"), 0}, []any{alSym("<"), alSym("m"), 4}},
							[]any{alSym("tailcall"), "rt_w1x_f64_sum_sse", alSym("cur"), alSym("m")},
						},
						[]any{alSym("tailcall"), "rt_w1x_f64_sum_avx", alSym("cur"), alSym("m")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("has_avx"), 0}, []any{alSym(">="), alSym("m"), 4}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("y00"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y01"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y02"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y03"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y10"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y11"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y12"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y13"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y20"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y21"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y22"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y23"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y30"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y31"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y32"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y33"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("lim16")},
									[]any{
										alSym("set!"),
										alSym("y00"),
										[]any{alSym("fadd"), alSym("y00"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
									[]any{
										alSym("set!"),
										alSym("y01"),
										[]any{alSym("fadd"), alSym("y01"), []any{alSym("load"), alSym("f64"), alSym("cur"), 8}},
									},
									[]any{
										alSym("set!"),
										alSym("y02"),
										[]any{alSym("fadd"), alSym("y02"), []any{alSym("load"), alSym("f64"), alSym("cur"), 16}},
									},
									[]any{
										alSym("set!"),
										alSym("y03"),
										[]any{alSym("fadd"), alSym("y03"), []any{alSym("load"), alSym("f64"), alSym("cur"), 24}},
									},
									[]any{
										alSym("set!"),
										alSym("y10"),
										[]any{alSym("fadd"), alSym("y10"), []any{alSym("load"), alSym("f64"), alSym("cur"), 32}},
									},
									[]any{
										alSym("set!"),
										alSym("y11"),
										[]any{alSym("fadd"), alSym("y11"), []any{alSym("load"), alSym("f64"), alSym("cur"), 40}},
									},
									[]any{
										alSym("set!"),
										alSym("y12"),
										[]any{alSym("fadd"), alSym("y12"), []any{alSym("load"), alSym("f64"), alSym("cur"), 48}},
									},
									[]any{
										alSym("set!"),
										alSym("y13"),
										[]any{alSym("fadd"), alSym("y13"), []any{alSym("load"), alSym("f64"), alSym("cur"), 56}},
									},
									[]any{
										alSym("set!"),
										alSym("y20"),
										[]any{alSym("fadd"), alSym("y20"), []any{alSym("load"), alSym("f64"), alSym("cur"), 64}},
									},
									[]any{
										alSym("set!"),
										alSym("y21"),
										[]any{alSym("fadd"), alSym("y21"), []any{alSym("load"), alSym("f64"), alSym("cur"), 72}},
									},
									[]any{
										alSym("set!"),
										alSym("y22"),
										[]any{alSym("fadd"), alSym("y22"), []any{alSym("load"), alSym("f64"), alSym("cur"), 80}},
									},
									[]any{
										alSym("set!"),
										alSym("y23"),
										[]any{alSym("fadd"), alSym("y23"), []any{alSym("load"), alSym("f64"), alSym("cur"), 88}},
									},
									[]any{
										alSym("set!"),
										alSym("y30"),
										[]any{alSym("fadd"), alSym("y30"), []any{alSym("load"), alSym("f64"), alSym("cur"), 96}},
									},
									[]any{
										alSym("set!"),
										alSym("y31"),
										[]any{alSym("fadd"), alSym("y31"), []any{alSym("load"), alSym("f64"), alSym("cur"), 104}},
									},
									[]any{
										alSym("set!"),
										alSym("y32"),
										[]any{alSym("fadd"), alSym("y32"), []any{alSym("load"), alSym("f64"), alSym("cur"), 112}},
									},
									[]any{
										alSym("set!"),
										alSym("y33"),
										[]any{alSym("fadd"), alSym("y33"), []any{alSym("load"), alSym("f64"), alSym("cur"), 120}},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 128}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
								},
								[]any{alSym("set!"), alSym("y00"), []any{alSym("fadd"), alSym("y00"), alSym("y10")}},
								[]any{alSym("set!"), alSym("y01"), []any{alSym("fadd"), alSym("y01"), alSym("y11")}},
								[]any{alSym("set!"), alSym("y02"), []any{alSym("fadd"), alSym("y02"), alSym("y12")}},
								[]any{alSym("set!"), alSym("y03"), []any{alSym("fadd"), alSym("y03"), alSym("y13")}},
								[]any{alSym("set!"), alSym("y20"), []any{alSym("fadd"), alSym("y20"), alSym("y30")}},
								[]any{alSym("set!"), alSym("y21"), []any{alSym("fadd"), alSym("y21"), alSym("y31")}},
								[]any{alSym("set!"), alSym("y22"), []any{alSym("fadd"), alSym("y22"), alSym("y32")}},
								[]any{alSym("set!"), alSym("y23"), []any{alSym("fadd"), alSym("y23"), alSym("y33")}},
								[]any{alSym("set!"), alSym("y00"), []any{alSym("fadd"), alSym("y00"), alSym("y20")}},
								[]any{alSym("set!"), alSym("y01"), []any{alSym("fadd"), alSym("y01"), alSym("y21")}},
								[]any{alSym("set!"), alSym("y02"), []any{alSym("fadd"), alSym("y02"), alSym("y22")}},
								[]any{alSym("set!"), alSym("y03"), []any{alSym("fadd"), alSym("y03"), alSym("y23")}},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
									[]any{
										alSym("set!"),
										alSym("y00"),
										[]any{alSym("fadd"), alSym("y00"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
									[]any{
										alSym("set!"),
										alSym("y01"),
										[]any{alSym("fadd"), alSym("y01"), []any{alSym("load"), alSym("f64"), alSym("cur"), 8}},
									},
									[]any{
										alSym("set!"),
										alSym("y02"),
										[]any{alSym("fadd"), alSym("y02"), []any{alSym("load"), alSym("f64"), alSym("cur"), 16}},
									},
									[]any{
										alSym("set!"),
										alSym("y03"),
										[]any{alSym("fadd"), alSym("y03"), []any{alSym("load"), alSym("f64"), alSym("cur"), 24}},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("x0"), alSym("f64"), []any{alSym("fadd"), alSym("y00"), alSym("y02")}},
										[]any{alSym("x1"), alSym("f64"), []any{alSym("fadd"), alSym("y01"), alSym("y03")}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
										[]any{
											alSym("set!"),
											alSym("x0"),
											[]any{alSym("fadd"), alSym("x0"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
										},
										[]any{
											alSym("set!"),
											alSym("x1"),
											[]any{alSym("fadd"), alSym("x1"), []any{alSym("load"), alSym("f64"), alSym("cur"), 8}},
										},
										[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 16}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
									},
									[]any{alSym("set!"), alSym("res"), []any{alSym("fadd"), alSym("x0"), alSym("x1")}},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("k"), alSym("m")},
										[]any{
											alSym("set!"),
											alSym("res"),
											[]any{alSym("fadd"), alSym("res"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("x00"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x01"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x10"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x11"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x20"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x21"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x30"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x31"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("m"), -8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("lim8")},
									[]any{
										alSym("set!"),
										alSym("x00"),
										[]any{alSym("fadd"), alSym("x00"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
									[]any{
										alSym("set!"),
										alSym("x01"),
										[]any{alSym("fadd"), alSym("x01"), []any{alSym("load"), alSym("f64"), alSym("cur"), 8}},
									},
									[]any{
										alSym("set!"),
										alSym("x10"),
										[]any{alSym("fadd"), alSym("x10"), []any{alSym("load"), alSym("f64"), alSym("cur"), 16}},
									},
									[]any{
										alSym("set!"),
										alSym("x11"),
										[]any{alSym("fadd"), alSym("x11"), []any{alSym("load"), alSym("f64"), alSym("cur"), 24}},
									},
									[]any{
										alSym("set!"),
										alSym("x20"),
										[]any{alSym("fadd"), alSym("x20"), []any{alSym("load"), alSym("f64"), alSym("cur"), 32}},
									},
									[]any{
										alSym("set!"),
										alSym("x21"),
										[]any{alSym("fadd"), alSym("x21"), []any{alSym("load"), alSym("f64"), alSym("cur"), 40}},
									},
									[]any{
										alSym("set!"),
										alSym("x30"),
										[]any{alSym("fadd"), alSym("x30"), []any{alSym("load"), alSym("f64"), alSym("cur"), 48}},
									},
									[]any{
										alSym("set!"),
										alSym("x31"),
										[]any{alSym("fadd"), alSym("x31"), []any{alSym("load"), alSym("f64"), alSym("cur"), 56}},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
								},
								[]any{alSym("set!"), alSym("x00"), []any{alSym("fadd"), alSym("x00"), alSym("x10")}},
								[]any{alSym("set!"), alSym("x01"), []any{alSym("fadd"), alSym("x01"), alSym("x11")}},
								[]any{alSym("set!"), alSym("x20"), []any{alSym("fadd"), alSym("x20"), alSym("x30")}},
								[]any{alSym("set!"), alSym("x21"), []any{alSym("fadd"), alSym("x21"), alSym("x31")}},
								[]any{alSym("set!"), alSym("x00"), []any{alSym("fadd"), alSym("x00"), alSym("x20")}},
								[]any{alSym("set!"), alSym("x01"), []any{alSym("fadd"), alSym("x01"), alSym("x21")}},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
									[]any{
										alSym("set!"),
										alSym("x00"),
										[]any{alSym("fadd"), alSym("x00"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
									[]any{
										alSym("set!"),
										alSym("x01"),
										[]any{alSym("fadd"), alSym("x01"), []any{alSym("load"), alSym("f64"), alSym("cur"), 8}},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 16}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
								},
								[]any{alSym("set!"), alSym("res"), []any{alSym("fadd"), alSym("x00"), alSym("x01")}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("res"),
										[]any{alSym("fadd"), alSym("res"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
	}
}

// Part 6 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_w1d_f64_dot_chunk` .. `rt_b_f64_vec_sum` (2 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart06() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f64_dot_chunk",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("m"), alSym("i64")},
				[]any{alSym("has_avx"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
							[]any{
								alSym("cb"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("has_avx"), 0}, []any{alSym("<"), alSym("m"), 4}},
							[]any{alSym("tailcall"), "rt_w1x_f64_dot_sse", alSym("ca"), alSym("cb"), alSym("m")},
						},
						[]any{alSym("tailcall"), "rt_w1x_f64_dot_avx", alSym("ca"), alSym("cb"), alSym("m")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
							[]any{
								alSym("cb"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("has_avx"), 0}, []any{alSym("<"), alSym("m"), 4}},
							[]any{alSym("tailcall"), "rt_w1x_f64_dot_sse", alSym("ca"), alSym("cb"), alSym("m")},
						},
						[]any{alSym("tailcall"), "rt_w1x_f64_dot_avx", alSym("ca"), alSym("cb"), alSym("m")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
							[]any{
								alSym("cb"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("has_avx"), 0}, []any{alSym(">="), alSym("m"), 4}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("y00"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y01"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y02"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y03"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y10"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y11"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y12"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y13"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y20"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y21"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y22"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y23"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y30"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y31"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y32"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y33"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("lim16")},
									[]any{
										alSym("set!"),
										alSym("y00"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
											alSym("y00"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y01"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 8},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 8},
											alSym("y01"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y02"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 16},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 16},
											alSym("y02"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y03"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 24},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 24},
											alSym("y03"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y10"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 32},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 32},
											alSym("y10"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y11"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 40},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 40},
											alSym("y11"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y12"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 48},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 48},
											alSym("y12"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y13"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 56},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 56},
											alSym("y13"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y20"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 64},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 64},
											alSym("y20"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y21"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 72},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 72},
											alSym("y21"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y22"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 80},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 80},
											alSym("y22"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y23"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 88},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 88},
											alSym("y23"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y30"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 96},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 96},
											alSym("y30"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y31"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 104},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 104},
											alSym("y31"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y32"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 112},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 112},
											alSym("y32"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y33"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 120},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 120},
											alSym("y33"),
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 128}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 128}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
								},
								[]any{alSym("set!"), alSym("y00"), []any{alSym("fadd"), alSym("y00"), alSym("y10")}},
								[]any{alSym("set!"), alSym("y01"), []any{alSym("fadd"), alSym("y01"), alSym("y11")}},
								[]any{alSym("set!"), alSym("y02"), []any{alSym("fadd"), alSym("y02"), alSym("y12")}},
								[]any{alSym("set!"), alSym("y03"), []any{alSym("fadd"), alSym("y03"), alSym("y13")}},
								[]any{alSym("set!"), alSym("y20"), []any{alSym("fadd"), alSym("y20"), alSym("y30")}},
								[]any{alSym("set!"), alSym("y21"), []any{alSym("fadd"), alSym("y21"), alSym("y31")}},
								[]any{alSym("set!"), alSym("y22"), []any{alSym("fadd"), alSym("y22"), alSym("y32")}},
								[]any{alSym("set!"), alSym("y23"), []any{alSym("fadd"), alSym("y23"), alSym("y33")}},
								[]any{alSym("set!"), alSym("y00"), []any{alSym("fadd"), alSym("y00"), alSym("y20")}},
								[]any{alSym("set!"), alSym("y01"), []any{alSym("fadd"), alSym("y01"), alSym("y21")}},
								[]any{alSym("set!"), alSym("y02"), []any{alSym("fadd"), alSym("y02"), alSym("y22")}},
								[]any{alSym("set!"), alSym("y03"), []any{alSym("fadd"), alSym("y03"), alSym("y23")}},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
									[]any{
										alSym("set!"),
										alSym("y00"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
											alSym("y00"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y01"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 8},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 8},
											alSym("y01"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y02"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 16},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 16},
											alSym("y02"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y03"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 24},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 24},
											alSym("y03"),
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 32}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 32}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("x0"), alSym("f64"), []any{alSym("fadd"), alSym("y00"), alSym("y02")}},
										[]any{alSym("x1"), alSym("f64"), []any{alSym("fadd"), alSym("y01"), alSym("y03")}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
										[]any{
											alSym("set!"),
											alSym("x0"),
											[]any{
												alSym("fadd"),
												alSym("x0"),
												[]any{
													alSym("fmul"),
													[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
													[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
												},
											},
										},
										[]any{
											alSym("set!"),
											alSym("x1"),
											[]any{
												alSym("fadd"),
												alSym("x1"),
												[]any{
													alSym("fmul"),
													[]any{alSym("load"), alSym("f64"), alSym("ca"), 8},
													[]any{alSym("load"), alSym("f64"), alSym("cb"), 8},
												},
											},
										},
										[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
										[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
									},
									[]any{alSym("set!"), alSym("res"), []any{alSym("fadd"), alSym("x0"), alSym("x1")}},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("k"), alSym("m")},
										[]any{
											alSym("set!"),
											alSym("res"),
											[]any{
												alSym("fadd"),
												alSym("res"),
												[]any{
													alSym("fmul"),
													[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
													[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("x00"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x01"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x10"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x11"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x20"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x21"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x30"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x31"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("m"), -8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("lim8")},
									[]any{
										alSym("set!"),
										alSym("x00"),
										[]any{
											alSym("fadd"),
											alSym("x00"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x01"),
										[]any{
											alSym("fadd"),
											alSym("x01"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 8},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 8},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x10"),
										[]any{
											alSym("fadd"),
											alSym("x10"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 16},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 16},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x11"),
										[]any{
											alSym("fadd"),
											alSym("x11"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 24},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 24},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x20"),
										[]any{
											alSym("fadd"),
											alSym("x20"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 32},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 32},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x21"),
										[]any{
											alSym("fadd"),
											alSym("x21"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 40},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 40},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x30"),
										[]any{
											alSym("fadd"),
											alSym("x30"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 48},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 48},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x31"),
										[]any{
											alSym("fadd"),
											alSym("x31"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 56},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 56},
											},
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
								},
								[]any{alSym("set!"), alSym("x00"), []any{alSym("fadd"), alSym("x00"), alSym("x10")}},
								[]any{alSym("set!"), alSym("x01"), []any{alSym("fadd"), alSym("x01"), alSym("x11")}},
								[]any{alSym("set!"), alSym("x20"), []any{alSym("fadd"), alSym("x20"), alSym("x30")}},
								[]any{alSym("set!"), alSym("x21"), []any{alSym("fadd"), alSym("x21"), alSym("x31")}},
								[]any{alSym("set!"), alSym("x00"), []any{alSym("fadd"), alSym("x00"), alSym("x20")}},
								[]any{alSym("set!"), alSym("x01"), []any{alSym("fadd"), alSym("x01"), alSym("x21")}},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
									[]any{
										alSym("set!"),
										alSym("x00"),
										[]any{
											alSym("fadd"),
											alSym("x00"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x01"),
										[]any{
											alSym("fadd"),
											alSym("x01"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 8},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 8},
											},
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
								},
								[]any{alSym("set!"), alSym("res"), []any{alSym("fadd"), alSym("x00"), alSym("x01")}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("res"),
										[]any{
											alSym("fadd"),
											alSym("res"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
											},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_sum",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							56,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
							[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("has_avx"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("n"), 16384},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("ch"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("n"), 2}, -8}},
										[]any{
											alSym("c0"),
											alSym("f64"),
											[]any{alSym("call"), "rt_w1d_f64_sum_chunk", alSym("v"), 0, alSym("ch"), alSym("has_avx")},
										},
										[]any{
											alSym("c1"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f64_sum_chunk",
												alSym("v"),
												alSym("ch"),
												alSym("ch"),
												alSym("has_avx"),
											},
										},
										[]any{
											alSym("c2"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f64_sum_chunk",
												alSym("v"),
												[]any{alSym("*"), alSym("ch"), 2},
												alSym("ch"),
												alSym("has_avx"),
											},
										},
										[]any{alSym("s3"), alSym("i64"), []any{alSym("*"), alSym("ch"), 3}},
										[]any{
											alSym("c3"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f64_sum_chunk",
												alSym("v"),
												alSym("s3"),
												[]any{alSym("-"), alSym("n"), alSym("s3")},
												alSym("has_avx"),
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											[]any{alSym("fadd"), alSym("c0"), alSym("c1")},
											[]any{alSym("fadd"), alSym("c2"), alSym("c3")},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("call"), "rt_w1d_f64_sum_chunk", alSym("v"), 0, alSym("n"), alSym("has_avx")},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("acc")},
					},
				},
			},
		},
	}
}

// Part 7 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_w1d_f64_add_lanes` .. `rt_b_f64_vec_mul` (4 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart07() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f64_add_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f64_add_sse",
							alSym("dp"),
							alSym("pa"),
							alSym("pb"),
							alSym("n"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_add_avx",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_add_sse",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{
									alSym("fadd"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								8,
								[]any{
									alSym("fadd"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 8},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 8},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								16,
								[]any{
									alSym("fadd"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 16},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 16},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								24,
								[]any{
									alSym("fadd"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 24},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 24},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 32}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 32}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{
									alSym("fadd"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 8}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 8}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_add",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("na"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_add_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_mul_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f64_mul_sse",
							alSym("dp"),
							alSym("pa"),
							alSym("pb"),
							alSym("n"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_mul_avx",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_mul_sse",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{
									alSym("fmul"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								8,
								[]any{
									alSym("fmul"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 8},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 8},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								16,
								[]any{
									alSym("fmul"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 16},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 16},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								24,
								[]any{
									alSym("fmul"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 24},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 24},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 32}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 32}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{
									alSym("fmul"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 8}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 8}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_mul",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("na"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_mul_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
	}
}

// Part 8 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_w1d_f64_scale_lanes` .. `rt_b_f64_vec_axpy` (5 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart08() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f64_scale_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pv"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("sc"), alSym("f64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f64_scale_sse",
							alSym("dp"),
							alSym("pv"),
							alSym("n"),
							alSym("sc"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_scale_avx",
						alSym("dp"),
						alSym("pv"),
						alSym("n"),
						alSym("sc"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_scale_sse",
						alSym("dp"),
						alSym("pv"),
						alSym("n"),
						alSym("sc"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pv")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								8,
								[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 8}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								16,
								[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 16}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								24,
								[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 24}, alSym("sc")},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 32}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 8}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_scale",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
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
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wv")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sc"), alSym("f64"), []any{alSym("call"), "rt_w1d_scalar_f64", alSym("s")}},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
								8,
							},
						},
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_scale_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
							alSym("n"),
							alSym("sc"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_dot",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("has_avx"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
									0,
								},
							},
							[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("na"), 16384},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("ch"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("na"), 2}, -8}},
									[]any{
										alSym("c0"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f64_dot_chunk",
											alSym("a"),
											alSym("b"),
											0,
											alSym("ch"),
											alSym("has_avx"),
										},
									},
									[]any{
										alSym("c1"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f64_dot_chunk",
											alSym("a"),
											alSym("b"),
											alSym("ch"),
											alSym("ch"),
											alSym("has_avx"),
										},
									},
									[]any{
										alSym("c2"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f64_dot_chunk",
											alSym("a"),
											alSym("b"),
											[]any{alSym("*"), alSym("ch"), 2},
											alSym("ch"),
											alSym("has_avx"),
										},
									},
									[]any{alSym("s3"), alSym("i64"), []any{alSym("*"), alSym("ch"), 3}},
									[]any{
										alSym("c3"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f64_dot_chunk",
											alSym("a"),
											alSym("b"),
											alSym("s3"),
											[]any{alSym("-"), alSym("na"), alSym("s3")},
											alSym("has_avx"),
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{
										alSym("fadd"),
										[]any{alSym("fadd"), alSym("c0"), alSym("c1")},
										[]any{alSym("fadd"), alSym("c2"), alSym("c3")},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{
									alSym("call"),
									"rt_w1d_f64_dot_chunk",
									alSym("a"),
									alSym("b"),
									0,
									alSym("na"),
									alSym("has_avx"),
								},
							},
						},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_axpy_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("px"), alSym("i64")},
				[]any{alSym("py"), alSym("i64")},
				[]any{alSym("nf"), alSym("i64")},
				[]any{alSym("nu"), alSym("i64")},
				[]any{alSym("sc"), alSym("f64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nf"), 0},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f64_axpy_avx",
							alSym("dp"),
							alSym("px"),
							alSym("py"),
							alSym("nf"),
							alSym("nu"),
							alSym("sc"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_axpy_sse",
						alSym("dp"),
						alSym("px"),
						alSym("py"),
						alSym("nu"),
						alSym("sc"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nf"), 0},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f64_axpy_avx",
							alSym("dp"),
							alSym("px"),
							alSym("py"),
							alSym("nf"),
							alSym("nu"),
							alSym("sc"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_axpy_sse",
						alSym("dp"),
						alSym("px"),
						alSym("py"),
						alSym("nu"),
						alSym("sc"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("px")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("py")}},
							[]any{alSym("k"), alSym("i64"), alSym("nf")},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{
									alSym("fma"),
									alSym("sc"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								8,
								[]any{
									alSym("fma"),
									alSym("sc"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 8},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 8},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								16,
								[]any{
									alSym("fma"),
									alSym("sc"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 16},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 16},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								24,
								[]any{
									alSym("fma"),
									alSym("sc"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 24},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 24},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 32}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 32}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), alSym("nu")},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{
									alSym("fadd"),
									[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 8}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 8}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_axpy",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("x"), alSym("val")},
				[]any{alSym("y"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sc"), alSym("f64"), []any{alSym("call"), "rt_w1d_scalar_f64", alSym("a")}},
					[]any{alSym("wx"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("wy"), alSym("i64"), []any{alSym("val->i64"), alSym("y")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wx"), 7}, 5},
						[]any{
							alSym("!="),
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
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wx")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wy"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wy"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wy")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("nx"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wx"), 5}},
								8,
							},
						},
						[]any{
							alSym("ny"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wy"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("nx"), alSym("ny")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("nx"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("nx"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{
								alSym("has_avx"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
									0,
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("nx")},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_axpy_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("x")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("y")}, 11},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_avx"), 0},
								[]any{alSym("shr"), alSym("nx"), 2},
								0,
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_avx"), 0},
								[]any{alSym("and"), alSym("nx"), 3},
								alSym("nx"),
							},
							alSym("sc"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
	}
}

// Part 9 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_fbip_f64_vec_axpy` .. `rt_b_f32_vec_from_list` (6 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart09() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_fbip_f64_vec_axpy",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("x"), alSym("val")},
				[]any{alSym("y"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_b_f64_vec_axpy", alSym("a"), alSym("x"), alSym("y")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sc"), alSym("f64"), []any{alSym("call"), "rt_w1d_scalar_f64", alSym("a")}},
					[]any{alSym("wx"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("wy"), alSym("i64"), []any{alSym("val->i64"), alSym("y")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wx"), 7}, 5},
						[]any{
							alSym("!="),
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
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wx")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wy"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wy"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wy")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_w1d_in_nursery", []any{alSym("-"), alSym("wy"), 5}},
						0,
					},
					[]any{alSym("tailcall"), "rt_b_f64_vec_axpy", alSym("a"), alSym("x"), alSym("y")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("nx"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
								8,
							},
						},
						[]any{
							alSym("ny"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("y")}, 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("nx"), alSym("ny")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("nx"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("has_avx"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
									0,
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_axpy_lanes",
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("y")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("x")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("y")}, 11},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_avx"), 0},
								[]any{alSym("shr"), alSym("nx"), 2},
								0,
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_avx"), 0},
								[]any{alSym("and"), alSym("nx"), 3},
								alSym("nx"),
							},
							alSym("sc"),
						},
						[]any{alSym("ret"), alSym("y")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("ret"),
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
							88,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							88,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("w")},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_vec_make_slow",
			[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("fb"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("init")}},
					[]any{
						alSym("totb"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
							-8,
						},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 88},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{alSym("storex"), alSym("i32"), alSym("pp"), alSym("i"), 4, 16, alSym("fb")},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_make",
			[]any{[]any{alSym("n_v"), alSym("val")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("n_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("n"), 134217724},
						[]any{alSym("tailcall"), "rt_w1d_err_vsz_val", 134217724},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("tailcall"), "rt_w1d_f32_vec_make_slow", alSym("n"), alSym("init")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("init")}},
							[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("wi"), 7}},
							[]any{alSym("u32"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("tg"), 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, -5},
										248,
									},
									216,
								},
							},
							[]any{
								alSym("set!"),
								alSym("u32"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("f32->bits"),
										[]any{
											alSym("f64->f32"),
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("wi")}, 3},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("tg"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("iv"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}}},
									[]any{
										alSym("if"),
										[]any{alSym("u>"), []any{alSym("+"), alSym("iv"), 16777216}, 33554432},
										[]any{
											alSym("tailcall"),
											"rt_w1d_f32_vec_make_slow",
											alSym("n"),
											[]any{alSym("i64->val"), alSym("wi")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("u32"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("f32->bits"), []any{alSym("f64->f32"), []any{alSym("i64->f64"), alSym("iv")}}},
										},
									},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_f32_vec_make_slow",
									alSym("n"),
									[]any{alSym("i64->val"), alSym("wi")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("totb"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
										-8,
									},
								},
								[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
								[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
								[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
									[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_f32_vec_make_slow",
									alSym("n"),
									[]any{alSym("i64->val"), alSym("wi")},
								},
							},
							[]any{alSym("hp-set"), alSym("nxt")},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
									[]any{
										alSym("w64"),
										alSym("i64"),
										[]any{alSym("or"), alSym("u32"), []any{alSym("shl"), alSym("u32"), 32}},
									},
									[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
									[]any{alSym("q"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("pp"),
									0,
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 88},
								},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
								[]any{
									alSym("while"),
									[]any{alSym(">"), alSym("q"), 0},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("w64")},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("w64")},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("w64")},
									[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 32}},
									[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
								},
								[]any{alSym("set!"), alSym("q"), []any{alSym("and"), []any{alSym("shr"), alSym("n"), 1}, 3}},
								[]any{
									alSym("while"),
									[]any{alSym(">"), alSym("q"), 0},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
									[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
									[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("n"), 1}, 0},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("u32")},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_from_list",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("lst")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 134217724},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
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
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
								-8,
							},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("c2"), alSym("val"), alSym("lst")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 88},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{alSym("fb"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("el")}},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("i"),
								4,
								16,
								alSym("fb"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
	}
}

// Part 10 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_b_f32_vec_ref` .. `rt_w1d_f32_sum4_lanes` (6 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart10() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("ov"), -5}, 248},
							88,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ov"), 3}},
								[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>="), alSym("i"), alSym("n")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("i"), 0},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("i"), alSym("n")},
										[]any{alSym("tailcall"), "rt_prim_oob_val"},
									},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_f64_box",
								[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("ov"), alSym("i"), 4, 11}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_vec_set_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							8,
						},
					},
					[]any{alSym("fb"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("val_v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
								-8,
							},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("p")},
						[]any{alSym("i64->ptr"), alSym("ov")},
						alSym("totb"),
					},
					[]any{
						alSym("storex"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), alSym("p")},
						alSym("i"),
						4,
						16,
						alSym("fb"),
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_set",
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
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							88,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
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
								[]any{alSym("u>="), alSym("i"), alSym("n")},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
										[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 5},
										[]any{
											alSym("=="),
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
											216,
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("fb"),
												alSym("i32"),
												[]any{
													alSym("f32->bits"),
													[]any{
														alSym("f64->f32"),
														[]any{
															alSym("load"),
															alSym("f64"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
															8,
														},
													},
												},
											},
											[]any{
												alSym("totb"),
												alSym("i64"),
												[]any{
													alSym("and"),
													[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
													-8,
												},
											},
											[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
											[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
											[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
												[]any{alSym("u<="), alSym("nxt"), alSym("lim")},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("hp-set"), alSym("nxt")},
												[]any{
													alSym("memcpy"),
													[]any{alSym("i64->ptr"), alSym("cur")},
													[]any{alSym("i64->ptr"), alSym("ov")},
													alSym("totb"),
												},
												[]any{
													alSym("storex"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("cur")},
													alSym("i"),
													4,
													16,
													alSym("fb"),
												},
												[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
											},
										},
									},
								},
								[]any{alSym("tailcall"), "rt_w1d_f32_vec_set_slow", alSym("v"), alSym("i"), alSym("val_v")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_fbip_f32_vec_set_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("fb"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("val_v")}}},
				[]any{
					alSym("storex"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					alSym("i"),
					4,
					16,
					alSym("fb"),
				},
				[]any{alSym("ret"), alSym("v")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f32_vec_set",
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
				[]any{alSym("tailcall"), "rt_b_f32_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							88,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("w")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{
								alSym("lo"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("ns"), alSym("ab")}, alSym("ab"), alSym("ns")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("ov"), alSym("lo")},
									[]any{alSym("u>="), alSym("ov"), alSym("ne")},
								},
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("ab"), 0},
									[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{
										alSym("and"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
									},
									[]any{alSym("u<"), alSym("ov"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("u>="), alSym("ov"), []any{alSym("tc-load"), alSym("old-bump")}},
								},
							},
							[]any{alSym("tailcall"), "rt_b_f32_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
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
									[]any{alSym("u>="), alSym("i"), alSym("n")},
									[]any{alSym("tailcall"), "rt_prim_oob_val"},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 5},
											[]any{
												alSym("=="),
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
												216,
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("storex"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("ov")},
												alSym("i"),
												4,
												16,
												[]any{
													alSym("f32->bits"),
													[]any{
														alSym("f64->f32"),
														[]any{
															alSym("load"),
															alSym("f64"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
															8,
														},
													},
												},
											},
											[]any{alSym("ret"), alSym("v")},
										},
									},
									[]any{alSym("tailcall"), "rt_w1d_fbip_f32_vec_set_slow", alSym("v"), alSym("i"), alSym("val_v")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_sum4_lanes",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("out"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("k"), alSym("i64"), alSym("nb")},
					[]any{
						alSym("s0"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 0},
					},
					[]any{
						alSym("s1"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 8},
					},
					[]any{
						alSym("s2"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 16},
					},
					[]any{
						alSym("s3"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 24},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("set!"),
						alSym("s0"),
						[]any{
							alSym("fadd"),
							alSym("s0"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("c"), 0}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("s1"),
						[]any{
							alSym("fadd"),
							alSym("s1"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("c"), 4}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("s2"),
						[]any{
							alSym("fadd"),
							alSym("s2"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("c"), 8}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("s3"),
						[]any{
							alSym("fadd"),
							alSym("s3"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("c"), 12}},
						},
					},
					[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 64}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("o"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out")}}},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 0, alSym("s0")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 8, alSym("s1")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 16, alSym("s2")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 24, alSym("s3")},
				},
				[]any{alSym("ret")},
			},
		},
	}
}

// Part 11 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_w1d_f32_dot4_lanes` .. `rt_w1d_f32_red_tiled` (2 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart11() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f32_dot4_lanes",
			[]any{
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("out"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ca"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
					[]any{alSym("cb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
					[]any{alSym("k"), alSym("i64"), alSym("nb")},
					[]any{
						alSym("s0"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 0},
					},
					[]any{
						alSym("s1"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 8},
					},
					[]any{
						alSym("s2"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 16},
					},
					[]any{
						alSym("s3"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 24},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("set!"),
						alSym("s0"),
						[]any{
							alSym("fma"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("ca"), 0}},
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cb"), 0}},
							alSym("s0"),
						},
					},
					[]any{
						alSym("set!"),
						alSym("s1"),
						[]any{
							alSym("fma"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("ca"), 4}},
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cb"), 4}},
							alSym("s1"),
						},
					},
					[]any{
						alSym("set!"),
						alSym("s2"),
						[]any{
							alSym("fma"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("ca"), 8}},
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cb"), 8}},
							alSym("s2"),
						},
					},
					[]any{
						alSym("set!"),
						alSym("s3"),
						[]any{
							alSym("fma"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("ca"), 12}},
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cb"), 12}},
							alSym("s3"),
						},
					},
					[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
					[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("o"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out")}}},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 0, alSym("s0")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 8, alSym("s1")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 16, alSym("s2")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 24, alSym("s3")},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_red_tiled",
			[]any{
				[]any{alSym("ca"), alSym("i64")},
				[]any{alSym("cb"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("dot"), alSym("i64")},
				[]any{alSym("yi"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("yi")}},
					[]any{alSym("j"), alSym("i64"), 0},
					[]any{true, alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), 16},
					[]any{alSym("storex"), alSym("i64"), alSym("y"), alSym("j"), 8, 0, 0},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), true, alSym("nb")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("tb"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("-"), alSym("nb"), true}, 128},
									[]any{alSym("-"), alSym("nb"), true},
									128,
								},
							},
							[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), true, 6}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("dot"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_dot4_lanes",
									[]any{alSym("+"), alSym("ca"), alSym("off")},
									[]any{alSym("+"), alSym("cb"), alSym("off")},
									alSym("tb"),
									alSym("yi"),
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_dot4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 16}},
									[]any{alSym("+"), alSym("cb"), []any{alSym("+"), alSym("off"), 16}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 32},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_dot4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 32}},
									[]any{alSym("+"), alSym("cb"), []any{alSym("+"), alSym("off"), 32}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 64},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_dot4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 48}},
									[]any{alSym("+"), alSym("cb"), []any{alSym("+"), alSym("off"), 48}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 96},
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_sum4_lanes",
									[]any{alSym("+"), alSym("ca"), alSym("off")},
									alSym("tb"),
									alSym("yi"),
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_sum4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 16}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 32},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_sum4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 32}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 64},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_sum4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 48}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 96},
								},
							},
						},
						[]any{alSym("set!"), true, []any{alSym("+"), true, alSym("tb")}},
					},
				},
				[]any{alSym("ret")},
			},
		},
	}
}

// Part 12 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_w1d_f32_red_chunk`, verbatim in template order.
// local
func xaAirRtW1dPvecPart12() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f32_red_chunk",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("m"), alSym("i64")},
				[]any{alSym("has_avx"), alSym("i64")},
				[]any{alSym("dot"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
							[]any{
								alSym("cb"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("has_avx"), 0}, []any{alSym(">="), alSym("m"), 8}},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("dot"), 0},
									[]any{alSym("tailcall"), "rt_w1x_f32_dot_avx", alSym("ca"), alSym("cb"), alSym("m")},
								},
								[]any{alSym("tailcall"), "rt_w1x_f32_sum_avx", alSym("ca"), alSym("m")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("pa"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ca")}},
								[]any{alSym("pb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cb")}},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("dot"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{
												alSym("fmul"),
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 0}},
											},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("pb"), []any{alSym("ptr+"), alSym("pb"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{alSym("ret"), alSym("acc")},
						},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
							[]any{
								alSym("cb"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("has_avx"), 0}, []any{alSym(">="), alSym("m"), 8}},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("dot"), 0},
									[]any{alSym("tailcall"), "rt_w1x_f32_dot_avx", alSym("ca"), alSym("cb"), alSym("m")},
								},
								[]any{alSym("tailcall"), "rt_w1x_f32_sum_avx", alSym("ca"), alSym("m")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("pa"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ca")}},
								[]any{alSym("pb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cb")}},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("dot"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{
												alSym("fmul"),
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 0}},
											},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("pb"), []any{alSym("ptr+"), alSym("pb"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{alSym("ret"), alSym("acc")},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
							[]any{
								alSym("cb"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("has_avx"), 0}, []any{alSym(">="), alSym("m"), 8}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("ys"), alSym("ptr"), []any{alSym("alloca"), 128}},
									[]any{alSym("nb"), alSym("i64"), []any{alSym("shr"), alSym("m"), 4}},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_red_tiled",
									alSym("ca"),
									alSym("cb"),
									alSym("nb"),
									alSym("dot"),
									[]any{alSym("ptr->i64"), alSym("ys")},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("m"), -16}},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("pa"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ca"), []any{alSym("shl"), alSym("k"), 2}}},
										},
										[]any{
											alSym("pb"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cb"), []any{alSym("shl"), alSym("k"), 2}}},
										},
										[]any{
											alSym("y0"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 0},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 32},
											},
										},
										[]any{
											alSym("y1"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 8},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 40},
											},
										},
										[]any{
											alSym("y2"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 16},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 48},
											},
										},
										[]any{
											alSym("y3"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 24},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 56},
											},
										},
										[]any{
											alSym("z0"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 64},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 96},
											},
										},
										[]any{
											alSym("z1"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 72},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 104},
											},
										},
										[]any{
											alSym("z2"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 80},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 112},
											},
										},
										[]any{
											alSym("z3"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 88},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 120},
											},
										},
									},
									[]any{alSym("set!"), alSym("y0"), []any{alSym("fadd"), alSym("y0"), alSym("z0")}},
									[]any{alSym("set!"), alSym("y1"), []any{alSym("fadd"), alSym("y1"), alSym("z1")}},
									[]any{alSym("set!"), alSym("y2"), []any{alSym("fadd"), alSym("y2"), alSym("z2")}},
									[]any{alSym("set!"), alSym("y3"), []any{alSym("fadd"), alSym("y3"), alSym("z3")}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("dot"), 0},
										[]any{
											alSym("while"),
											[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
											[]any{
												alSym("set!"),
												alSym("y0"),
												[]any{
													alSym("fma"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 0}},
													alSym("y0"),
												},
											},
											[]any{
												alSym("set!"),
												alSym("y1"),
												[]any{
													alSym("fma"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 4}},
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 4}},
													alSym("y1"),
												},
											},
											[]any{
												alSym("set!"),
												alSym("y2"),
												[]any{
													alSym("fma"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 8}},
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 8}},
													alSym("y2"),
												},
											},
											[]any{
												alSym("set!"),
												alSym("y3"),
												[]any{
													alSym("fma"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 12}},
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 12}},
													alSym("y3"),
												},
											},
											[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 16}},
											[]any{alSym("set!"), alSym("pb"), []any{alSym("ptr+"), alSym("pb"), 16}},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
											[]any{
												alSym("set!"),
												alSym("y0"),
												[]any{
													alSym("fadd"),
													alSym("y0"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
												},
											},
											[]any{
												alSym("set!"),
												alSym("y1"),
												[]any{
													alSym("fadd"),
													alSym("y1"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 4}},
												},
											},
											[]any{
												alSym("set!"),
												alSym("y2"),
												[]any{
													alSym("fadd"),
													alSym("y2"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 8}},
												},
											},
											[]any{
												alSym("set!"),
												alSym("y3"),
												[]any{
													alSym("fadd"),
													alSym("y3"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 12}},
												},
											},
											[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 16}},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											[]any{
												alSym("fadd"),
												[]any{alSym("fadd"), []any{alSym("fadd"), alSym("acc"), alSym("y0")}, alSym("y1")},
												alSym("y2"),
											},
											alSym("y3"),
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr->i64"), alSym("pa")}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr->i64"), alSym("pb")}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("pa"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ca")}},
								[]any{alSym("pb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cb")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("dot"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{
												alSym("fmul"),
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 0}},
											},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("pb"), []any{alSym("ptr+"), alSym("pb"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
						},
						[]any{alSym("ret"), alSym("acc")},
					},
				},
			},
		},
	}
}

// Part 13 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_b_f32_vec_sum` .. `rt_b_f32_vec_scale` (5 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart13() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_sum",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							88,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
							[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("has_avx"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("n"), 32768},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("ch"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("n"), 2}, -16}},
										[]any{
											alSym("c0"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f32_red_chunk",
												alSym("v"),
												alSym("v"),
												0,
												alSym("ch"),
												alSym("has_avx"),
												0,
											},
										},
										[]any{
											alSym("c1"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f32_red_chunk",
												alSym("v"),
												alSym("v"),
												alSym("ch"),
												alSym("ch"),
												alSym("has_avx"),
												0,
											},
										},
										[]any{
											alSym("c2"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f32_red_chunk",
												alSym("v"),
												alSym("v"),
												[]any{alSym("*"), alSym("ch"), 2},
												alSym("ch"),
												alSym("has_avx"),
												0,
											},
										},
										[]any{alSym("s3"), alSym("i64"), []any{alSym("*"), alSym("ch"), 3}},
										[]any{
											alSym("c3"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f32_red_chunk",
												alSym("v"),
												alSym("v"),
												alSym("s3"),
												[]any{alSym("-"), alSym("n"), alSym("s3")},
												alSym("has_avx"),
												0,
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											[]any{alSym("fadd"), alSym("c0"), alSym("c1")},
											[]any{alSym("fadd"), alSym("c2"), alSym("c3")},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{
										alSym("call"),
										"rt_w1d_f32_red_chunk",
										alSym("v"),
										alSym("v"),
										0,
										alSym("n"),
										alSym("has_avx"),
										0,
									},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_add_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f32_add_sse",
							alSym("dp"),
							alSym("pa"),
							alSym("pb"),
							alSym("n"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f32_add_avx",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_f32_add_sse",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								0,
								[]any{
									alSym("f32-add"),
									[]any{alSym("load"), alSym("f32"), alSym("x"), 0},
									[]any{alSym("load"), alSym("f32"), alSym("y"), 0},
								},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								4,
								[]any{
									alSym("f32-add"),
									[]any{alSym("load"), alSym("f32"), alSym("x"), 4},
									[]any{alSym("load"), alSym("f32"), alSym("y"), 4},
								},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								8,
								[]any{
									alSym("f32-add"),
									[]any{alSym("load"), alSym("f32"), alSym("x"), 8},
									[]any{alSym("load"), alSym("f32"), alSym("y"), 8},
								},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								12,
								[]any{
									alSym("f32-add"),
									[]any{alSym("load"), alSym("f32"), alSym("x"), 12},
									[]any{alSym("load"), alSym("f32"), alSym("y"), 12},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 16}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 16}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 16}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								0,
								[]any{
									alSym("f32-add"),
									[]any{alSym("load"), alSym("f32"), alSym("x"), 0},
									[]any{alSym("load"), alSym("f32"), alSym("y"), 0},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 4}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 4}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 4}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_add",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_f32add_len"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("na"), 4}}, 7},
									-8,
								},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 88},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("na"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_f32_add_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_scale_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pv"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("sc64"), alSym("f64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f32_scale_sse",
							alSym("dp"),
							alSym("pv"),
							alSym("n"),
							alSym("sc64"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f32_scale_avx",
						alSym("dp"),
						alSym("pv"),
						alSym("n"),
						alSym("sc64"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_f32_scale_sse",
						alSym("dp"),
						alSym("pv"),
						alSym("n"),
						alSym("sc64"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pv")}},
							[]any{alSym("sc"), alSym("f32"), []any{alSym("f64->f32"), alSym("sc64")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								0,
								[]any{alSym("f32-mul"), []any{alSym("load"), alSym("f32"), alSym("x"), 0}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								4,
								[]any{alSym("f32-mul"), []any{alSym("load"), alSym("f32"), alSym("x"), 4}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								8,
								[]any{alSym("f32-mul"), []any{alSym("load"), alSym("f32"), alSym("x"), 8}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								12,
								[]any{alSym("f32-mul"), []any{alSym("load"), alSym("f32"), alSym("x"), 12}, alSym("sc")},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 16}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 16}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								0,
								[]any{alSym("f32-mul"), []any{alSym("load"), alSym("f32"), alSym("x"), 0}, alSym("sc")},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 4}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 4}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_scale",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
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
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wv")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("sc"),
							alSym("f32"),
							[]any{alSym("bits->f32"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("s")}},
						},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
								8,
							},
						},
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
								-8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 88},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_f32_scale_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
							alSym("n"),
							[]any{alSym("f32->f64"), alSym("sc")},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
	}
}

// Part 14 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_b_f32_vec_dot` .. `rt_b_i32_vec_from_list` (6 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart14() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_dot",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("has_avx"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
									0,
								},
							},
							[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("na"), 32768},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("ch"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("na"), 2}, -16}},
									[]any{
										alSym("c0"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f32_red_chunk",
											alSym("a"),
											alSym("b"),
											0,
											alSym("ch"),
											alSym("has_avx"),
											1,
										},
									},
									[]any{
										alSym("c1"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f32_red_chunk",
											alSym("a"),
											alSym("b"),
											alSym("ch"),
											alSym("ch"),
											alSym("has_avx"),
											1,
										},
									},
									[]any{
										alSym("c2"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f32_red_chunk",
											alSym("a"),
											alSym("b"),
											[]any{alSym("*"), alSym("ch"), 2},
											alSym("ch"),
											alSym("has_avx"),
											1,
										},
									},
									[]any{alSym("s3"), alSym("i64"), []any{alSym("*"), alSym("ch"), 3}},
									[]any{
										alSym("c3"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f32_red_chunk",
											alSym("a"),
											alSym("b"),
											alSym("s3"),
											[]any{alSym("-"), alSym("na"), alSym("s3")},
											alSym("has_avx"),
											1,
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{
										alSym("fadd"),
										[]any{alSym("fadd"), alSym("c0"), alSym("c1")},
										[]any{alSym("fadd"), alSym("c2"), alSym("c3")},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{
									alSym("call"),
									"rt_w1d_f32_red_chunk",
									alSym("a"),
									alSym("b"),
									0,
									alSym("na"),
									alSym("has_avx"),
									1,
								},
							},
						},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("ret"),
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
							184,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							184,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("w")},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i32_vec_make_slow",
			[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("iv"),
						alSym("i32"),
						[]any{alSym("trunc"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_i32", alSym("init")}},
					},
					[]any{
						alSym("totb"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
							-8,
						},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 184},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{alSym("storex"), alSym("i32"), alSym("pp"), alSym("i"), 4, 16, alSym("iv")},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_make",
			[]any{[]any{alSym("n_v"), alSym("val")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("n_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("n"), 134217724},
						[]any{alSym("tailcall"), "rt_w1d_err_vsz_val", 134217724},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("init")}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("tailcall"),
								"rt_w1d_i32_vec_make_slow",
								alSym("n"),
								[]any{alSym("i64->val"), alSym("wi")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("wi"), 7}, 6},
								[]any{alSym("tailcall"), "rt_w1d_err_i32_rng_val"},
								[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("iv"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("iv"), -2147483648},
									[]any{alSym(">"), alSym("iv"), 2147483647},
								},
								[]any{alSym("tailcall"), "rt_w1d_err_i32_rng_val"},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("totb"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
											-8,
										},
									},
									[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
									[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
									[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
										[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
									},
									[]any{
										alSym("tailcall"),
										"rt_w1d_i32_vec_make_slow",
										alSym("n"),
										[]any{alSym("i64->val"), alSym("wi")},
									},
								},
								[]any{alSym("hp-set"), alSym("nxt")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
										[]any{alSym("u32"), alSym("i64"), []any{alSym("and"), alSym("iv"), 4294967295}},
										[]any{
											alSym("w64"),
											alSym("i64"),
											[]any{alSym("or"), alSym("u32"), []any{alSym("shl"), alSym("u32"), 32}},
										},
										[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
										[]any{alSym("q"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("pp"),
										0,
										[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 184},
									},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
									[]any{
										alSym("while"),
										[]any{alSym(">"), alSym("q"), 0},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("w64")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("w64")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("w64")},
										[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 32}},
										[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
									},
									[]any{alSym("set!"), alSym("q"), []any{alSym("and"), []any{alSym("shr"), alSym("n"), 1}, 3}},
									[]any{
										alSym("while"),
										[]any{alSym(">"), alSym("q"), 0},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
										[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
										[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("n"), 1}, 0},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("u32")},
									},
									[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_from_list",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("lst")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 134217724},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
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
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
								-8,
							},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("c2"), alSym("val"), alSym("lst")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 184},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{
									alSym("iv"),
									alSym("i32"),
									[]any{alSym("trunc"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_i32", alSym("el")}},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("i"),
								4,
								16,
								alSym("iv"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
	}
}

// Part 15 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_b_i32_vec_ref` .. `rt_fbip_i32_vec_set` (4 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart15() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("ov"), -5}, 248},
							184,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ov"), 3}},
								[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>="), alSym("i"), alSym("n")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("i"), 0},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("i"), alSym("n")},
										[]any{alSym("tailcall"), "rt_prim_oob_val"},
									},
								},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{
										alSym("shl"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ov"), alSym("i"), 4, 11},
										},
										3,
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
			"rt_w1d_i32_vec_set_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("iv"), alSym("i32")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							8,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
								-8,
							},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("p")},
						[]any{alSym("i64->ptr"), alSym("ov")},
						alSym("totb"),
					},
					[]any{
						alSym("storex"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), alSym("p")},
						alSym("i"),
						4,
						16,
						alSym("iv"),
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_set",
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
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							184,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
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
								[]any{alSym("u>="), alSym("i"), alSym("n")},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 0},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 6},
										[]any{alSym("tailcall"), "rt_w1d_err_i32_rng_val"},
										[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("iv"), alSym("i64"), []any{alSym("sar"), alSym("wv"), 3}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("<"), alSym("iv"), -2147483648},
											[]any{alSym(">"), alSym("iv"), 2147483647},
										},
										[]any{alSym("tailcall"), "rt_w1d_err_i32_rng_val"},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("totb"),
													alSym("i64"),
													[]any{
														alSym("and"),
														[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
														-8,
													},
												},
												[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
												[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
												[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
													[]any{alSym("u<="), alSym("nxt"), alSym("lim")},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("hp-set"), alSym("nxt")},
													[]any{
														alSym("memcpy"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														[]any{alSym("i64->ptr"), alSym("ov")},
														alSym("totb"),
													},
													[]any{
														alSym("storex"),
														alSym("i32"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														alSym("i"),
														4,
														16,
														[]any{alSym("trunc"), alSym("i32"), alSym("iv")},
													},
													[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
												},
											},
										},
									},
									[]any{
										alSym("tailcall"),
										"rt_w1d_i32_vec_set_slow",
										alSym("v"),
										alSym("i"),
										[]any{alSym("trunc"), alSym("i32"), alSym("iv")},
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
			"rt_fbip_i32_vec_set",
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
				[]any{alSym("tailcall"), "rt_b_i32_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							184,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("w")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{
								alSym("lo"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("ns"), alSym("ab")}, alSym("ab"), alSym("ns")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("ov"), alSym("lo")},
									[]any{alSym("u>="), alSym("ov"), alSym("ne")},
								},
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("ab"), 0},
									[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{
										alSym("and"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
									},
									[]any{alSym("u<"), alSym("ov"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("u>="), alSym("ov"), []any{alSym("tc-load"), alSym("old-bump")}},
								},
							},
							[]any{alSym("tailcall"), "rt_b_i32_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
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
									[]any{alSym("u>="), alSym("i"), alSym("n")},
									[]any{alSym("tailcall"), "rt_prim_oob_val"},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 0},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 6},
											[]any{alSym("tailcall"), "rt_w1d_err_i32_rng_val"},
											[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("iv"), alSym("i64"), []any{alSym("sar"), alSym("wv"), 3}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("<"), alSym("iv"), -2147483648},
												[]any{alSym(">"), alSym("iv"), 2147483647},
											},
											[]any{alSym("tailcall"), "rt_w1d_err_i32_rng_val"},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("ov")},
											alSym("i"),
											4,
											16,
											[]any{alSym("trunc"), alSym("i32"), alSym("iv")},
										},
										[]any{alSym("ret"), alSym("v")},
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

// Part 16 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_w1d_i32_sum_lanes` .. `rt_b_i32_vec_add` (4 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart16() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_i32_sum_lanes",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{alSym("tailcall"), "rt_w1x_i32_sum_avx", alSym("p"), alSym("n")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("i"), alSym("i64"), 0},
							[]any{alSym("n4"), alSym("i64"), []any{alSym("and"), alSym("n"), -4}},
							[]any{alSym("s"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n4")},
							[]any{
								alSym("set!"),
								alSym("s"),
								[]any{
									alSym("+"),
									alSym("s"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 0},
											},
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 4},
											},
										},
										[]any{
											alSym("+"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 8},
											},
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 12},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("set!"),
								alSym("s"),
								[]any{
									alSym("+"),
									alSym("s"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 0},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), alSym("s")},
					},
				},
				[]any{alSym("aarch64"), []any{alSym("tailcall"), "rt_w1x_i32_sum_avx", alSym("p"), alSym("n")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("i"), alSym("i64"), 0},
							[]any{alSym("n4"), alSym("i64"), []any{alSym("and"), alSym("n"), -4}},
							[]any{alSym("s"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n4")},
							[]any{
								alSym("set!"),
								alSym("s"),
								[]any{
									alSym("+"),
									alSym("s"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 0},
											},
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 4},
											},
										},
										[]any{
											alSym("+"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 8},
											},
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 12},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("set!"),
								alSym("s"),
								[]any{
									alSym("+"),
									alSym("s"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 0},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), alSym("s")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_sum",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							184,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_i64_to_val",
							[]any{
								alSym("call"),
								"rt_w1d_i32_sum_lanes",
								[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
								alSym("n"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i32_add_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_i32_add_sse",
							alSym("dp"),
							alSym("pa"),
							alSym("pb"),
							alSym("n"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_i32_add_avx",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_i32_add_sse",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
							[]any{alSym("i"), alSym("i64"), 0},
							[]any{alSym("n2"), alSym("i64"), []any{alSym("and"), alSym("n"), -2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n2")},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("d"),
								alSym("i"),
								4,
								0,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("+"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 0},
										},
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 0},
										},
									},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("d"),
								alSym("i"),
								4,
								4,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("+"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 4},
										},
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 4},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 2}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("d"),
								alSym("i"),
								4,
								0,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("+"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 0},
										},
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 0},
										},
									},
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
			"rt_b_i32_vec_add",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							184,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							184,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_i32add_len"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("na"), 4}}, 7},
									-8,
								},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 184},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("na"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_i32_add_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
	}
}

// Part 17 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_w1d_i32_dot_lanes` .. `rt_b_i32_vec_dot` (2 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart17() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_i32_dot_lanes",
			[]any{
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
					[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{alSym("n8"), alSym("i64"), []any{alSym("and"), alSym("n"), -8}},
					[]any{alSym("sh"), alSym("i64"), 0},
					[]any{alSym("sl"), alSym("i64"), 0},
					[]any{alSym("rsum"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n8")},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("q"), alSym("i64"), 0},
							[]any{
								alSym("p"),
								alSym("i64"),
								[]any{
									alSym("*"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 0},
									},
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 0},
									},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("q"),
							[]any{alSym("+"), alSym("q"), []any{alSym("sar"), alSym("p"), 3}},
						},
						[]any{
							alSym("set!"),
							alSym("rsum"),
							[]any{alSym("+"), alSym("rsum"), []any{alSym("and"), alSym("p"), 7}},
						},
						[]any{
							alSym("set!"),
							alSym("p"),
							[]any{
								alSym("*"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 4},
								},
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 4},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("q"),
							[]any{alSym("+"), alSym("q"), []any{alSym("sar"), alSym("p"), 3}},
						},
						[]any{
							alSym("set!"),
							alSym("rsum"),
							[]any{alSym("+"), alSym("rsum"), []any{alSym("and"), alSym("p"), 7}},
						},
						[]any{
							alSym("set!"),
							alSym("p"),
							[]any{
								alSym("*"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 8},
								},
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 8},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("q"),
							[]any{alSym("+"), alSym("q"), []any{alSym("sar"), alSym("p"), 3}},
						},
						[]any{
							alSym("set!"),
							alSym("rsum"),
							[]any{alSym("+"), alSym("rsum"), []any{alSym("and"), alSym("p"), 7}},
						},
						[]any{
							alSym("set!"),
							alSym("p"),
							[]any{
								alSym("*"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 12},
								},
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 12},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("q"),
							[]any{alSym("+"), alSym("q"), []any{alSym("sar"), alSym("p"), 3}},
						},
						[]any{
							alSym("set!"),
							alSym("rsum"),
							[]any{alSym("+"), alSym("rsum"), []any{alSym("and"), alSym("p"), 7}},
						},
						[]any{
							alSym("set!"),
							alSym("p"),
							[]any{
								alSym("*"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 16},
								},
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 16},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("q"),
							[]any{alSym("+"), alSym("q"), []any{alSym("sar"), alSym("p"), 3}},
						},
						[]any{
							alSym("set!"),
							alSym("rsum"),
							[]any{alSym("+"), alSym("rsum"), []any{alSym("and"), alSym("p"), 7}},
						},
						[]any{
							alSym("set!"),
							alSym("p"),
							[]any{
								alSym("*"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 20},
								},
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 20},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("q"),
							[]any{alSym("+"), alSym("q"), []any{alSym("sar"), alSym("p"), 3}},
						},
						[]any{
							alSym("set!"),
							alSym("rsum"),
							[]any{alSym("+"), alSym("rsum"), []any{alSym("and"), alSym("p"), 7}},
						},
						[]any{
							alSym("set!"),
							alSym("p"),
							[]any{
								alSym("*"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 24},
								},
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 24},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("q"),
							[]any{alSym("+"), alSym("q"), []any{alSym("sar"), alSym("p"), 3}},
						},
						[]any{
							alSym("set!"),
							alSym("rsum"),
							[]any{alSym("+"), alSym("rsum"), []any{alSym("and"), alSym("p"), 7}},
						},
						[]any{
							alSym("set!"),
							alSym("p"),
							[]any{
								alSym("*"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 28},
								},
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 28},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("q"),
							[]any{alSym("+"), alSym("q"), []any{alSym("sar"), alSym("p"), 3}},
						},
						[]any{
							alSym("set!"),
							alSym("rsum"),
							[]any{alSym("+"), alSym("rsum"), []any{alSym("and"), alSym("p"), 7}},
						},
						[]any{
							alSym("set!"),
							alSym("sh"),
							[]any{alSym("+"), alSym("sh"), []any{alSym("sar"), alSym("q"), 29}},
						},
						[]any{
							alSym("set!"),
							alSym("sl"),
							[]any{
								alSym("+"),
								alSym("sl"),
								[]any{alSym("shl"), []any{alSym("and"), alSym("q"), 536870911}, 3},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("qt"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("p"),
									alSym("i64"),
									[]any{
										alSym("*"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 0},
										},
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 0},
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("qt"),
								[]any{alSym("+"), alSym("qt"), []any{alSym("sar"), alSym("p"), 3}},
							},
							[]any{
								alSym("set!"),
								alSym("rsum"),
								[]any{alSym("+"), alSym("rsum"), []any{alSym("and"), alSym("p"), 7}},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("set!"),
						alSym("sh"),
						[]any{alSym("+"), alSym("sh"), []any{alSym("sar"), alSym("qt"), 29}},
					},
					[]any{
						alSym("set!"),
						alSym("sl"),
						[]any{
							alSym("+"),
							alSym("sl"),
							[]any{
								alSym("+"),
								[]any{alSym("shl"), []any{alSym("and"), alSym("qt"), 536870911}, 3},
								alSym("rsum"),
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("sh"), alSym("sl")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_dot",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							184,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							184,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("sh"), alSym("i64")}, []any{alSym("sl"), alSym("i64")}},
						[]any{
							alSym("call"),
							"rt_w1d_i32_dot_lanes",
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("lo"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("shl"), alSym("sh"), 32}, alSym("sl")},
								},
								[]any{
									alSym("hi"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("sar"), alSym("sh"), 32},
										[]any{alSym("if"), []any{alSym("u<"), alSym("lo"), alSym("sl")}, 1, 0},
									},
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_i128_to_val", alSym("lo"), alSym("hi")},
						},
					},
				},
			},
		},
	}
}

// Part 18 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_b_u8_vecp` .. `rt_b_u8_vec_ref` (6 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart18() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_u8_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("ret"),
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
							248,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							248,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_u8_vec_make_slow",
			[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("call-void"),
					"rt_w1d_sb_charge",
					[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 3}, 1},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("bv"),
						alSym("i8"),
						[]any{alSym("trunc"), alSym("i8"), []any{alSym("call"), "rt_w1d_val_to_u8", alSym("init")}},
					},
					[]any{
						alSym("totb"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						[]any{
							alSym("memset"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
							alSym("bv"),
							alSym("n"),
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_make",
			[]any{[]any{alSym("n_v"), alSym("val")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("n_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("n"), 268435456},
						[]any{alSym("tailcall"), "rt_w1d_err_vsz_val", 268435456},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("init")}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("tailcall"),
								"rt_w1d_u8_vec_make_slow",
								alSym("n"),
								[]any{alSym("i64->val"), alSym("wi")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("wi"), 7}, 6},
								[]any{alSym("tailcall"), "rt_w1d_err_u8_rng_val"},
								[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("bv"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}}},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("bv"), 255},
								[]any{alSym("tailcall"), "rt_w1d_err_u8_rng_val"},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("totb"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
									},
									[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
									[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
									[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
										[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
									},
									[]any{
										alSym("tailcall"),
										"rt_w1d_u8_vec_make_slow",
										alSym("n"),
										[]any{alSym("i64->val"), alSym("wi")},
									},
								},
								[]any{alSym("hp-set"), alSym("nxt")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("pp"),
										0,
										[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
									},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("n"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{alSym("w64"), alSym("i64"), []any{alSym("*"), alSym("bv"), 72340172838076673}},
													[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
													[]any{alSym("q"), alSym("i64"), []any{alSym("shr"), alSym("n"), 5}},
												},
												[]any{
													alSym("while"),
													[]any{alSym(">"), alSym("q"), 0},
													[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
													[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("w64")},
													[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("w64")},
													[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("w64")},
													[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 32}},
													[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
												},
												[]any{alSym("set!"), alSym("q"), []any{alSym("and"), []any{alSym("shr"), alSym("n"), 3}, 3}},
												[]any{
													alSym("while"),
													[]any{alSym(">"), alSym("q"), 0},
													[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
													[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
													[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("r"), alSym("i64"), []any{alSym("and"), alSym("n"), 7}}},
													[]any{
														alSym("while"),
														[]any{alSym(">"), alSym("r"), 0},
														[]any{
															alSym("store"),
															alSym("i8"),
															alSym("dp"),
															0,
															[]any{alSym("trunc"), alSym("i8"), alSym("bv")},
														},
														[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 1}},
														[]any{alSym("set!"), alSym("r"), []any{alSym("-"), alSym("r"), 1}},
													},
												},
											},
										},
									},
									[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_from_list",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("lst")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 268435456},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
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
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("c2"), alSym("val"), alSym("lst")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{
									alSym("bv"),
									alSym("i8"),
									[]any{alSym("trunc"), alSym("i8"), []any{alSym("call"), "rt_w1d_val_to_u8", alSym("el")}},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("i"),
								1,
								16,
								alSym("bv"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("ov"), -5}, 248},
							248,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ov"), 3}},
								[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>="), alSym("i"), alSym("n")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("i"), 0},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("i"), alSym("n")},
										[]any{alSym("tailcall"), "rt_prim_oob_val"},
									},
								},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{
										alSym("shl"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i8"), alSym("ov"), alSym("i"), 1, 11},
										},
										3,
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

// Part 19 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_w1d_u8_vec_set_slow` .. `rt_fbip_u8_vec_copy_str` (6 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart19() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_u8_vec_set_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("bv"), alSym("i8")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							8,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("p")},
						[]any{alSym("i64->ptr"), alSym("ov")},
						alSym("totb"),
					},
					[]any{
						alSym("storex"),
						alSym("i8"),
						[]any{alSym("i64->ptr"), alSym("p")},
						alSym("i"),
						1,
						16,
						alSym("bv"),
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_set",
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
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							248,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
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
								[]any{alSym("u>="), alSym("i"), alSym("n")},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 0},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 6},
										[]any{alSym("tailcall"), "rt_w1d_err_u8_rng_val"},
										[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("bv"), alSym("i64"), []any{alSym("sar"), alSym("wv"), 3}}},
									[]any{
										alSym("if"),
										[]any{alSym("u>"), alSym("bv"), 255},
										[]any{alSym("tailcall"), "rt_w1d_err_u8_rng_val"},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("totb"),
													alSym("i64"),
													[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
												},
												[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
												[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
												[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
													[]any{alSym("u<="), alSym("nxt"), alSym("lim")},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("hp-set"), alSym("nxt")},
													[]any{
														alSym("memcpy"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														[]any{alSym("i64->ptr"), alSym("ov")},
														alSym("totb"),
													},
													[]any{
														alSym("storex"),
														alSym("i8"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														alSym("i"),
														1,
														16,
														[]any{alSym("trunc"), alSym("i8"), alSym("bv")},
													},
													[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
												},
											},
										},
									},
									[]any{
										alSym("tailcall"),
										"rt_w1d_u8_vec_set_slow",
										alSym("v"),
										alSym("i"),
										[]any{alSym("trunc"), alSym("i8"), alSym("bv")},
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
			"rt_fbip_u8_vec_set",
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
				[]any{alSym("tailcall"), "rt_b_u8_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							248,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{
								alSym("lo"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("ns"), alSym("ab")}, alSym("ab"), alSym("ns")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("ov"), alSym("lo")},
									[]any{alSym("u>="), alSym("ov"), alSym("ne")},
								},
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("ab"), 0},
									[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{
										alSym("and"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
									},
									[]any{alSym("u<"), alSym("ov"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("u>="), alSym("ov"), []any{alSym("tc-load"), alSym("old-bump")}},
								},
							},
							[]any{alSym("tailcall"), "rt_b_u8_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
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
									[]any{alSym("u>="), alSym("i"), alSym("n")},
									[]any{alSym("tailcall"), "rt_prim_oob_val"},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 0},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 6},
											[]any{alSym("tailcall"), "rt_w1d_err_u8_rng_val"},
											[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("bv"), alSym("i64"), []any{alSym("sar"), alSym("wv"), 3}}},
										[]any{
											alSym("if"),
											[]any{alSym("u>"), alSym("bv"), 255},
											[]any{alSym("tailcall"), "rt_w1d_err_u8_rng_val"},
										},
										[]any{
											alSym("storex"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("ov")},
											alSym("i"),
											1,
											16,
											[]any{alSym("trunc"), alSym("i8"), alSym("bv")},
										},
										[]any{alSym("ret"), alSym("v")},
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
			"rt_w1d_u8_copy_str",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("off"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("affine"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("vw"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("vw"), 5}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("vw"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("vw")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
							248,
						},
						248,
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("vw")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("s")}, 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off")}, 7}, 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), []any{alSym("val->i64"), alSym("off")}, 3}},
						[]any{
							alSym("len"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
						},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("s")}},
								6,
							},
						},
						[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
						[]any{alSym("reuse"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("i"), alSym("len")},
							[]any{alSym("u>"), alSym("n"), []any{alSym("-"), alSym("len"), alSym("i")}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("ret"), alSym("v")}},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("affine"), 0}, []any{alSym("!="), alSym("sb"), 2}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("nursery-start")}},
									[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("arena-base")}},
									[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("nursery-end")}},
								},
								[]any{
									alSym("and"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-base")}, 0},
									[]any{alSym("or"), []any{alSym("=="), alSym("sb"), 0}, []any{alSym("=="), alSym("sb"), 3}},
									[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
								},
							},
							[]any{alSym("set!"), alSym("reuse"), 1},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("reuse"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("total"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("len"), 23}, -8},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sb"), 2},
								[]any{
									alSym("call-void"),
									"rt_w1d_sb_charge",
									[]any{alSym("+"), 1, []any{alSym("shr"), alSym("total"), 6}},
								},
							},
							[]any{alSym("set!"), alSym("obj"), []any{alSym("call"), "rt_alloc", alSym("total")}},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), alSym("obj")},
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
								alSym("total"),
							},
						},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("obj"), 16}, alSym("i")}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
						alSym("n"),
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_copy_str",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("off"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_u8_copy_str", alSym("v"), alSym("off"), alSym("s"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_u8_vec_copy_str",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("off"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_u8_copy_str", alSym("v"), alSym("off"), alSym("s"), 1},
		},
	}
}

// Part 20 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
// `rt_w1d_u8_sum_lanes` .. `rt_w1d_u8_vec_find_full` (4 routines), verbatim in template order.
// local
func xaAirRtW1dPvecPart20() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_u8_sum_lanes",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("nw"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
					[]any{alSym("tot"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("nw"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("blk"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("u<"), alSym("nw"), 128}, alSym("nw"), 128},
							},
							[]any{alSym("ln"), alSym("i64"), 0},
						},
						[]any{alSym("set!"), alSym("nw"), []any{alSym("-"), alSym("nw"), alSym("blk")}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("blk"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 0}}},
								[]any{
									alSym("set!"),
									alSym("ln"),
									[]any{
										alSym("+"),
										alSym("ln"),
										[]any{
											alSym("+"),
											[]any{alSym("and"), alSym("w"), 71777214294589695},
											[]any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, 71777214294589695},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 8}},
							[]any{alSym("set!"), alSym("blk"), []any{alSym("-"), alSym("blk"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("l2"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("and"), alSym("ln"), 281470681808895},
										[]any{alSym("and"), []any{alSym("shr"), alSym("ln"), 16}, 281470681808895},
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
										alSym("+"),
										[]any{alSym("and"), alSym("l2"), 4294967295},
										[]any{alSym("shr"), alSym("l2"), 32},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("r"), alSym("i64"), []any{alSym("and"), alSym("n"), 7}}},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("r"), 0},
						[]any{
							alSym("set!"),
							alSym("tot"),
							[]any{
								alSym("+"),
								alSym("tot"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("c"), 0}},
							},
						},
						[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 1}},
						[]any{alSym("set!"), alSym("r"), []any{alSym("-"), alSym("r"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("tot")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_sum",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							248,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 3}, 1},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("fix-word"),
								[]any{
									alSym("shl"),
									[]any{
										alSym("call"),
										"rt_w1d_u8_sum_lanes",
										[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
										alSym("n"),
									},
									3,
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_find",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("bv"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("bv")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 0},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_u8_vec_find_full", alSym("v"), alSym("bv"), alSym("start")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
						[]any{alSym("target"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("ws"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
									248,
								},
								248,
							},
							[]any{alSym("u>"), alSym("target"), 255},
						},
						[]any{alSym("tailcall"), "rt_w1d_u8_vec_find_full", alSym("v"), alSym("bv"), alSym("start")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("si"), 0},
								[]any{alSym(">"), alSym("si"), alSym("n")},
							},
							[]any{alSym("tailcall"), "rt_w1d_u8_vec_find_full", alSym("v"), alSym("bv"), alSym("start")},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_find_byte_words",
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), 16}},
							alSym("si"),
							alSym("n"),
							alSym("target"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_u8_vec_find_full",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("bv"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							248,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("target"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_u8", alSym("bv")}},
							[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 0},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
										8,
									},
								},
								[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("ws"), 3}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("si"), 0},
									[]any{alSym(">"), alSym("si"), alSym("n")},
								},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("call-void"),
									"rt_w1d_sb_charge",
									[]any{alSym("+"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), alSym("si")}, 3}, 1},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("idx"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_w1d_find_byte_raw",
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
											alSym("n"),
											alSym("si"),
											alSym("target"),
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx"), 3}}},
							},
						},
					},
				},
			},
		},
	}
}

// Returns Wave 1 Data packed typed vector routines (i64, f64, f32, i32, u8),
// FBIP in-place mutators, and chunked arithmetic/reduction/dot/axpy kernels.
func xaAirRtW1dPvecRoutines() any {
	return alCons(xaAirRtW1dFindByteRawRoutine(), xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dPvecPart01(),
			xaAirRtW1dPvecPart02(),
			xaAirRtW1dPvecPart03(),
			xaAirRtW1dPvecPart04(),
			xaAirRtW1dPvecPart05(),
			xaAirRtW1dPvecPart06(),
			xaAirRtW1dPvecPart07(),
			xaAirRtW1dPvecPart08(),
			xaAirRtW1dPvecPart09(),
			xaAirRtW1dPvecPart10(),
			xaAirRtW1dPvecPart11(),
			xaAirRtW1dPvecPart12(),
			xaAirRtW1dPvecPart13(),
			xaAirRtW1dPvecPart14(),
			xaAirRtW1dPvecPart15(),
			xaAirRtW1dPvecPart16(),
			xaAirRtW1dPvecPart17(),
			xaAirRtW1dPvecPart18(),
			xaAirRtW1dPvecPart19(),
			xaAirRtW1dPvecPart20(),
		},
	))
}

