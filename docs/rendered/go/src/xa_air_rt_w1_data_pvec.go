// [Alien pure view (go) | 31 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }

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

// Static quoted AIR routine template tables (Part A and Part B) expanded by xa-air-rt-w1d-pvec-expand.
// local
func xaAirRtW1dPvecTmplsA() any {
	return []any{
		[]any{
			alSym("vecp"),
			[]any{alSym("__name__"), alSym("__sub__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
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
								alSym("__sub__"),
							},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
		},
		[]any{
			alSym("len"),
			[]any{alSym("__name__"), alSym("__sub__"), alSym("__err__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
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
						[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
								alSym("__sub__"),
							},
							[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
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
		},
		[]any{
			alSym("from-list"),
			[]any{
				alSym("__name__"),
				alSym("__max__"),
				alSym("__totb__"),
				alSym("__sub__"),
				alSym("__ev__"),
				alSym("__et__"),
				alSym("__ee__"),
				alSym("__sc__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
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
							[]any{alSym(">"), alSym("n"), alSym("__max__")},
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
							[]any{alSym("totb"), alSym("i64"), alSym("__totb__")},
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
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("__sub__")},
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
									[]any{alSym("__ev__"), alSym("__et__"), alSym("__ee__")},
								},
								[]any{
									alSym("storex"),
									alSym("__et__"),
									[]any{alSym("i64->ptr"), alSym("p")},
									alSym("i"),
									alSym("__sc__"),
									16,
									alSym("__ev__"),
								},
								[]any{alSym("set!"), alSym("c2"), alSym("tl")},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("from-list-z"),
			[]any{
				alSym("__name__"),
				alSym("__max__"),
				alSym("__totb__"),
				alSym("__sub__"),
				alSym("__ev__"),
				alSym("__et__"),
				alSym("__ee__"),
				alSym("__sc__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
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
							[]any{alSym(">"), alSym("n"), alSym("__max__")},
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
							[]any{alSym("totb"), alSym("i64"), alSym("__totb__")},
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
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("__sub__")},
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
									[]any{alSym("__ev__"), alSym("__et__"), alSym("__ee__")},
								},
								[]any{
									alSym("storex"),
									alSym("__et__"),
									[]any{alSym("i64->ptr"), alSym("p")},
									alSym("i"),
									alSym("__sc__"),
									16,
									alSym("__ev__"),
								},
								[]any{alSym("set!"), alSym("c2"), alSym("tl")},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("ref"),
			[]any{alSym("__name__"), alSym("__err__"), alSym("__sub__"), alSym("__tail__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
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
						[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ov"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("ov"), -5}, 248},
								alSym("__sub__"),
							},
							[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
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
								alSym("__tail__"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("set-slow"),
			[]any{
				alSym("__name__"),
				alSym("__p3__"),
				alSym("__let__"),
				alSym("__binds__"),
				alSym("__totb__"),
				alSym("__sub__"),
				alSym("__st__"),
				alSym("__sc__"),
				alSym("__sv__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("i"), alSym("i64")}, alSym("__p3__")},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("__let__"),
					alSym("__binds__"),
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
							[]any{alSym("totb"), alSym("i64"), alSym("__totb__")},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 8}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), 8}},
							[]any{alSym("-"), alSym("totb"), 8},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("p")},
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("__sub__")},
						},
						[]any{
							alSym("storex"),
							alSym("__st__"),
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("i"),
							alSym("__sc__"),
							16,
							alSym("__sv__"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("set"),
			[]any{alSym("__name__"), alSym("__err__"), alSym("__sub__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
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
						[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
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
								alSym("__sub__"),
							},
							[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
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
								alSym("__body__"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("set-int"),
			[]any{
				alSym("__name__"),
				alSym("__err__"),
				alSym("__sub__"),
				alSym("__rng__"),
				alSym("__v__"),
				alSym("__chk__"),
				alSym("__totb__"),
				alSym("__st__"),
				alSym("__sc__"),
				alSym("__slow__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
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
						[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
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
								alSym("__sub__"),
							},
							[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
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
									alSym("let"),
									[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 0},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 6},
											[]any{alSym("tailcall"), alSym("__rng__")},
											[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("__v__"), alSym("i64"), []any{alSym("sar"), alSym("wv"), 3}}},
										[]any{alSym("if"), alSym("__chk__"), []any{alSym("tailcall"), alSym("__rng__")}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("totb"), alSym("i64"), alSym("__totb__")},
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
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 8}},
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), 8}},
															[]any{alSym("-"), alSym("totb"), 8},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("cur")},
															0,
															[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("__sub__")},
														},
														[]any{
															alSym("storex"),
															alSym("__st__"),
															[]any{alSym("i64->ptr"), alSym("cur")},
															alSym("i"),
															alSym("__sc__"),
															16,
															[]any{alSym("trunc"), alSym("__st__"), alSym("__v__")},
														},
														[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
													},
												},
											},
										},
										[]any{
											alSym("tailcall"),
											alSym("__slow__"),
											alSym("v"),
											alSym("i"),
											[]any{alSym("trunc"), alSym("__st__"), alSym("__v__")},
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

// local
func xaAirRtW1dPvecTmplsB() any {
	return []any{
		[]any{
			alSym("fbip-slow"),
			[]any{alSym("__name__"), alSym("__v__"), alSym("__t__"), alSym("__fn__"), alSym("__sc__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("v"), alSym("val")},
					[]any{alSym("i"), alSym("i64")},
					[]any{alSym("val_v"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("__v__"), alSym("__t__"), []any{alSym("call"), alSym("__fn__"), alSym("val_v")}}},
					[]any{
						alSym("storex"),
						alSym("__t__"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						alSym("i"),
						alSym("__sc__"),
						16,
						alSym("__v__"),
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("fbip"),
			[]any{
				alSym("__name__"),
				alSym("__bset__"),
				alSym("__err__"),
				alSym("__sub__"),
				alSym("__body__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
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
					[]any{alSym("tailcall"), alSym("__bset__"), alSym("v"), alSym("idx"), alSym("val_v")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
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
								alSym("__sub__"),
							},
							[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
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
								[]any{alSym("tailcall"), alSym("__bset__"), alSym("v"), alSym("idx"), alSym("val_v")},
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
									alSym("__body__"),
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("fbip-int"),
			[]any{
				alSym("__name__"),
				alSym("__bset__"),
				alSym("__err__"),
				alSym("__sub__"),
				alSym("__rng__"),
				alSym("__v__"),
				alSym("__chk__"),
				alSym("__st__"),
				alSym("__sc__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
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
					[]any{alSym("tailcall"), alSym("__bset__"), alSym("v"), alSym("idx"), alSym("val_v")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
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
								alSym("__sub__"),
							},
							[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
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
								[]any{alSym("tailcall"), alSym("__bset__"), alSym("v"), alSym("idx"), alSym("val_v")},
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
										alSym("let"),
										[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 0},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 6},
												[]any{alSym("tailcall"), alSym("__rng__")},
												[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("__v__"), alSym("i64"), []any{alSym("sar"), alSym("wv"), 3}}},
											[]any{alSym("if"), alSym("__chk__"), []any{alSym("tailcall"), alSym("__rng__")}},
											[]any{
												alSym("storex"),
												alSym("__st__"),
												[]any{alSym("i64->ptr"), alSym("ov")},
												alSym("i"),
												alSym("__sc__"),
												16,
												[]any{alSym("trunc"), alSym("__st__"), alSym("__v__")},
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
		},
		[]any{
			alSym("ew-lanes"),
			[]any{
				alSym("__name__"),
				alSym("__sse__"),
				alSym("__avx__"),
				alSym("__ty__"),
				alSym("__op__"),
				alSym("__s1__"),
				alSym("__s2__"),
				alSym("__s3__"),
				alSym("__s4__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("dp"), alSym("i64")},
					[]any{alSym("pa"), alSym("i64")},
					[]any{alSym("pb"), alSym("i64")},
					[]any{alSym("n"), alSym("i64")},
					[]any{alSym("res"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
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
								alSym("__sse__"),
								alSym("dp"),
								alSym("pa"),
								alSym("pb"),
								alSym("n"),
								alSym("res"),
							},
						},
						[]any{
							alSym("tailcall"),
							alSym("__avx__"),
							alSym("dp"),
							alSym("pa"),
							alSym("pb"),
							alSym("n"),
							alSym("res"),
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("tailcall"),
							alSym("__sse__"),
							alSym("dp"),
							alSym("pa"),
							alSym("pb"),
							alSym("n"),
							alSym("res"),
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
									alSym("__ty__"),
									alSym("d"),
									0,
									[]any{
										alSym("__op__"),
										[]any{alSym("load"), alSym("__ty__"), alSym("x"), 0},
										[]any{alSym("load"), alSym("__ty__"), alSym("y"), 0},
									},
								},
								[]any{
									alSym("store"),
									alSym("__ty__"),
									alSym("d"),
									alSym("__s1__"),
									[]any{
										alSym("__op__"),
										[]any{alSym("load"), alSym("__ty__"), alSym("x"), alSym("__s1__")},
										[]any{alSym("load"), alSym("__ty__"), alSym("y"), alSym("__s1__")},
									},
								},
								[]any{
									alSym("store"),
									alSym("__ty__"),
									alSym("d"),
									alSym("__s2__"),
									[]any{
										alSym("__op__"),
										[]any{alSym("load"), alSym("__ty__"), alSym("x"), alSym("__s2__")},
										[]any{alSym("load"), alSym("__ty__"), alSym("y"), alSym("__s2__")},
									},
								},
								[]any{
									alSym("store"),
									alSym("__ty__"),
									alSym("d"),
									alSym("__s3__"),
									[]any{
										alSym("__op__"),
										[]any{alSym("load"), alSym("__ty__"), alSym("x"), alSym("__s3__")},
										[]any{alSym("load"), alSym("__ty__"), alSym("y"), alSym("__s3__")},
									},
								},
								[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), alSym("__s4__")}},
								[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), alSym("__s4__")}},
								[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), alSym("__s4__")}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("k"), 0},
								[]any{
									alSym("store"),
									alSym("__ty__"),
									alSym("d"),
									0,
									[]any{
										alSym("__op__"),
										[]any{alSym("load"), alSym("__ty__"), alSym("x"), 0},
										[]any{alSym("load"), alSym("__ty__"), alSym("y"), 0},
									},
								},
								[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), alSym("__s1__")}},
								[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), alSym("__s1__")}},
								[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), alSym("__s1__")}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
			},
		},
		[]any{
			alSym("add32-slow"),
			[]any{alSym("__name__"), alSym("__lerr__"), alSym("__sub__"), alSym("__lanes__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("a")}},
								3,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							alSym("na"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
								3,
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), alSym("__lerr__")},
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
									[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("na"), 2}}, 7},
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
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("__sub__")},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("na"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						},
						[]any{
							alSym("tailcall"),
							alSym("__lanes__"),
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
							[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
						},
					},
				},
			},
		},
		[]any{
			alSym("ew-fast-32"),
			[]any{
				alSym("__name__"),
				alSym("__sub__"),
				alSym("__err__"),
				alSym("__slow__"),
				alSym("__lanes__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, -5},
									248,
								},
								alSym("__sub__"),
							},
						},
						[]any{alSym("tailcall"), alSym("__err__"), alSym("wa")},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, -5},
									248,
								},
								alSym("__sub__"),
							},
						},
						[]any{alSym("tailcall"), alSym("__err__"), alSym("wb")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("na"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 3},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("!="),
									alSym("na"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 3},
								},
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							},
							[]any{alSym("tailcall"), alSym("__slow__"), alSym("a"), alSym("b")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("totb"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("na"), 2}}, 7},
										-8,
									},
								},
								[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
								[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
									[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
								},
								[]any{alSym("tailcall"), alSym("__slow__"), alSym("a"), alSym("b")},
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
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("__sub__")},
								},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("na"), 0},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
								},
							},
							[]any{
								alSym("tailcall"),
								alSym("__lanes__"),
								[]any{alSym("+"), alSym("cur"), 16},
								[]any{alSym("+"), alSym("wa"), 11},
								[]any{alSym("+"), alSym("wb"), 11},
								alSym("na"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("ew-fast-64"),
			[]any{
				alSym("__name__"),
				alSym("__sub__"),
				alSym("__err__"),
				alSym("__slow__"),
				alSym("__lanes__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, -5},
									248,
								},
								alSym("__sub__"),
							},
						},
						[]any{alSym("tailcall"), alSym("__err__"), alSym("wa")},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, -5},
									248,
								},
								alSym("__sub__"),
							},
						},
						[]any{alSym("tailcall"), alSym("__err__"), alSym("wb")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("na"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 3},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								alSym("na"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 3},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("tailcall"),
								"rt_w1d_f64_ew_slow",
								alSym("a"),
								alSym("b"),
								alSym("na"),
								alSym("__slow__"),
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("na"), 3}}},
								[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
								[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
									[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_f64_ew_slow",
									alSym("a"),
									alSym("b"),
									alSym("na"),
									alSym("__slow__"),
								},
							},
							[]any{alSym("hp-set"), alSym("nxt")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("cur")},
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8, alSym("na")},
							[]any{
								alSym("tailcall"),
								alSym("__lanes__"),
								[]any{alSym("+"), alSym("cur"), 16},
								[]any{alSym("+"), alSym("wa"), 11},
								[]any{alSym("+"), alSym("wb"), 11},
								alSym("na"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("make32-slow"),
			[]any{alSym("__name__"), alSym("__u32__"), alSym("__sub__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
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
						[]any{alSym("u32"), alSym("i64"), alSym("__u32__")},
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
						[]any{alSym("nw"), alSym("i64"), []any{alSym("shr"), alSym("n"), 1}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("__sub__")},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("n"), 1}, 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							[]any{alSym("+"), 16, []any{alSym("shl"), alSym("nw"), 3}},
							alSym("u32"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_fill64",
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
						alSym("nw"),
						[]any{alSym("or"), alSym("u32"), []any{alSym("shl"), alSym("u32"), 32}},
						[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
					},
				},
			},
		},
		[]any{
			alSym("sum-sb"),
			[]any{alSym("__name__"), alSym("__chg__"), alSym("__lanes__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("v"), alSym("val")}},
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
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("v")}},
								3,
							},
						},
					},
					[]any{alSym("call-void"), "rt_w1d_sb_charge", alSym("__chg__")},
					[]any{
						alSym("tailcall"),
						alSym("__lanes__"),
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
						alSym("n"),
					},
				},
			},
		},
		[]any{
			alSym("vec-sum-fast"),
			[]any{
				alSym("__name__"),
				alSym("__sub__"),
				alSym("__err__"),
				alSym("__sb__"),
				alSym("__lanes__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("v"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
									248,
								},
								alSym("__sub__"),
							},
						},
						[]any{alSym("tailcall"), alSym("__err__"), alSym("w")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("tailcall"), alSym("__sb__"), alSym("v")},
					},
					[]any{
						alSym("tailcall"),
						alSym("__lanes__"),
						[]any{alSym("+"), alSym("w"), 11},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 3},
					},
				},
			},
		},
	}
}

// Linear symbol-key lookup in the static quoted pvec template table.
// local
func xaAirRtW1dPvecFind(k any, ts any) any {
	if (ts == nil) {
		panic("xa-air-rt-w1d-pvec-find: unknown template")
	} else if alEq(alHead(alHead(ts)), k) {
		return alHead(ts)
	} else {
		return xaAirRtW1dPvecFind(k, alTail(ts))
	}
}

// Expand a list of static quoted pvec part lists into verbatim AIR routines in a single pass.
// Items with `->` at index 3 are verbatim `(routine ...)` forms; other items are `(routine name kind args...)`.
// local
func xaAirRtW1dPvecExpand(parts any, items any, tmpls any, acc any) any {
	if (!(items == nil)) {
		it := alHead(items)
		r := func() any {
			if alEq(nth(3, it), alSym("->")) {
				return it
			} else {
				e := xaAirRtW1dPvecFind(nth(2, it), tmpls)
				return alHead(xaAirRtSubRows(nth(2, e), nth(1, e), []any{alCons(nth(1, it), alTail(alTail(alTail(it))))}, nil))
			}
		}()
		return xaAirRtW1dPvecExpand(parts, alTail(items), tmpls, alCons(r, acc))
	} else if (parts == nil) {
		return reverse(acc)
	} else {
		return xaAirRtW1dPvecExpand(alTail(parts), alHead(parts), tmpls, acc)
	}
}

// Part 1 of Group D packed vector routines: `rt_b_i64_vecp` .. `rt_w1d_f64_vec_set_slow` (18 routines).
// local
func xaAirRtW1dPvecP01() any {
	return []any{
		[]any{alSym("routine"), "rt_b_i64_vecp", alSym("vecp"), 136},
		[]any{alSym("routine"), "rt_b_i64_vec_len", alSym("len"), 136, "rt_w1d_err_not_i64v_val"},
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
					alSym("tailcall"),
					"rt_w1x_fill64",
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
					alSym("n"),
					alSym("iv"),
					[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
				},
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
									alSym("if"),
									[]any{alSym(">="), alSym("n"), 24},
									[]any{
										alSym("tailcall"),
										"rt_w1x_fill64",
										alSym("dp"),
										alSym("n"),
										alSym("iv"),
										[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), alSym("n")}},
									[]any{
										alSym("while"),
										[]any{alSym(">="), alSym("k"), 8},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("iv")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("iv")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("iv")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("iv")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 32, alSym("iv")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 40, alSym("iv")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 48, alSym("iv")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 56, alSym("iv")},
										[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 64}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 8}},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("k"), 4},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("iv")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("iv")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("iv")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("iv")},
											[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 32}},
											[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 4}},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym(">"), alSym("k"), 0},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("iv")},
										[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
									},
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
			alSym("from-list"),
			33554432,
			[]any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}},
			136,
			alSym("ev"),
			alSym("i64"),
			[]any{alSym("call"), "rt_w1d_val_to_i64", alSym("el")},
			8,
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_ref",
			alSym("ref"),
			"rt_w1d_err_not_i64v_val",
			136,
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
		[]any{
			alSym("routine"),
			"rt_w1d_i64_vec_set_slow",
			alSym("set-slow"),
			[]any{alSym("val_v"), alSym("val")},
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
			[]any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}},
			136,
			alSym("i64"),
			8,
			alSym("nv"),
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_set",
			alSym("set"),
			"rt_w1d_err_not_i64v_val",
			136,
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
							[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
								[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("hp-set"), alSym("nxt")},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 8}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), 8}},
									[]any{alSym("-"), alSym("totb"), 8},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("cur")},
									0,
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 136},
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
		[]any{
			alSym("routine"),
			"rt_w1d_fbip_i64_vec_set_slow",
			alSym("fbip-slow"),
			alSym("nv"),
			alSym("i64"),
			"rt_w1d_val_to_i64",
			8,
		},
		[]any{
			alSym("routine"),
			"rt_fbip_i64_vec_set",
			alSym("fbip"),
			"rt_b_i64_vec_set",
			"rt_w1d_err_not_i64v_val",
			136,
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
		[]any{
			alSym("routine"),
			"rt_w1d_i64_sum_lanes",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">="), alSym("n"), 8},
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
						},
						[]any{alSym("tailcall"), "rt_w1x_i64_sum_avx", alSym("p"), alSym("n")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("n"), 8},
						[]any{alSym("tailcall"), "rt_w1x_i64_sum_avx", alSym("p"), alSym("n")},
					},
				},
			},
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
									[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 4}},
									[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 12}},
								},
								[]any{
									alSym("+"),
									[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 20}},
									[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 28}},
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
							[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 4}},
						},
					},
					[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 8}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("l1"), alSym("i64"), []any{alSym("shl"), alSym("sh"), 32}},
						[]any{alSym("lo"), alSym("i64"), []any{alSym("+"), alSym("l1"), alSym("sl")}},
						[]any{
							alSym("hi"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("sar"), alSym("sh"), 32},
								[]any{alSym("if"), []any{alSym("u<"), alSym("lo"), alSym("l1")}, 1, 0},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("hi"), []any{alSym("sar"), alSym("lo"), 63}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("sx"), alSym("i64"), []any{alSym("shl"), alSym("lo"), 3}}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("sar"), alSym("sx"), 3}, alSym("lo")},
								[]any{alSym("ret"), []any{alSym("fix-word"), alSym("sx")}},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_i128_to_val", alSym("lo"), alSym("hi")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i64_vec_sum_sb",
			alSym("sum-sb"),
			[]any{alSym("+"), alSym("n"), 1},
			"rt_w1d_i64_sum_lanes",
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_sum",
			alSym("vec-sum-fast"),
			136,
			"rt_w1d_err_not_i64v_val",
			"rt_w1d_i64_vec_sum_sb",
			"rt_w1d_i64_sum_lanes",
		},
		[]any{alSym("routine"), "rt_b_f64_vecp", alSym("vecp"), 56},
		[]any{alSym("routine"), "rt_b_f64_vec_len", alSym("len"), 56, "rt_w1d_err_not_f64v_val"},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_from_list",
			alSym("from-list"),
			33554432,
			[]any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}},
			56,
			alSym("fv"),
			alSym("f64"),
			[]any{alSym("call"), "rt_w1d_val_to_f64", alSym("el")},
			8,
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_ref",
			alSym("ref"),
			"rt_w1d_err_not_f64v_val",
			56,
			[]any{
				alSym("tailcall"),
				"rt_f64_box",
				[]any{alSym("loadx"), alSym("f64"), alSym("ov"), alSym("i"), 8, 11},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_vec_set_slow",
			alSym("set-slow"),
			[]any{alSym("val_v"), alSym("val")},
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
			[]any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}},
			56,
			alSym("f64"),
			8,
			alSym("fv"),
		},
	}
}

// Part 2 of Group D packed vector routines: `rt_b_f64_vec_set` .. `rt_fbip_f64_vec_set` (3 routines).
// local
func xaAirRtW1dPvecP02() any {
	return []any{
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
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 8}},
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), 8}},
														[]any{alSym("-"), alSym("totb"), 8},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														0,
														[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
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
			alSym("fbip-slow"),
			alSym("fv"),
			alSym("f64"),
			"rt_w1d_val_to_f64",
			8,
		},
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
							[]any{
								alSym("oh"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
							},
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
									[]any{
										alSym("and"),
										[]any{
											alSym("or"),
											[]any{alSym("u<"), alSym("ov"), []any{alSym("tc-load"), alSym("old-start")}},
											[]any{alSym("u>="), alSym("ov"), []any{alSym("tc-load"), alSym("old-bump")}},
										},
										[]any{
											alSym("not"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), []any{alSym("and"), alSym("ov"), 4095}, 16},
												[]any{alSym("!="), []any{alSym("and"), alSym("oh"), 4}, 0},
												[]any{
													alSym("=="),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, -8},
													1,
												},
												[]any{
													alSym("=="),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), []any{alSym("shr"), alSym("oh"), 8}}},
														0,
													},
													0,
												},
											},
										},
									},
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

// Part 3 of Group D packed vector routines: `rt_w1d_f64_sum_chunk` .. `rt_w1d_f64_sum_chunk` (1 routines).
// local
func xaAirRtW1dPvecP03() any {
	return []any{[]any{alSym("routine"), "rt_w1d_f64_sum_chunk", []any{
		[]any{alSym("v"), alSym("val")},
		[]any{alSym("start"), alSym("i64")},
		[]any{alSym("m"), alSym("i64")},
		[]any{alSym("has_avx"), alSym("i64")},
	}, alSym("->"), []any{alSym("f64")}, []any{alSym("attrs"), alSym("noguard")}, []any{alSym("impl"), []any{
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
				[]any{
					alSym("avx"),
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
				[]any{alSym("and"), []any{alSym("!="), alSym("avx"), 0}, []any{alSym(">="), alSym("m"), 4}},
				[]any{alSym("tailcall"), "rt_w1x_f64_sum_avx", alSym("cur"), alSym("m")},
			},
			[]any{alSym("tailcall"), "rt_w1x_f64_sum_sse", alSym("cur"), alSym("m")},
		},
	}, []any{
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
	}, []any{alSym("portable"), []any{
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
			[]any{alSym(">="), alSym("m"), 4},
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
				},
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
	}}}}}
}

// Part 4 of Group D packed vector routines: `rt_w1d_f64_dot_chunk` .. `rt_w1d_f64_scale_lanes` (8 routines).
// local
func xaAirRtW1dPvecP04() any {
	return []any{[]any{alSym("routine"), "rt_w1d_f64_dot_chunk", []any{
		[]any{alSym("a"), alSym("val")},
		[]any{alSym("b"), alSym("val")},
		[]any{alSym("start"), alSym("i64")},
		[]any{alSym("m"), alSym("i64")},
		[]any{alSym("has_avx"), alSym("i64")},
	}, alSym("->"), []any{alSym("f64")}, []any{alSym("attrs"), alSym("noguard")}, []any{alSym("impl"), []any{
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
				[]any{
					alSym("avx"),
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
				[]any{alSym("!="), alSym("avx"), 0},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("m"), 4},
					[]any{alSym("tailcall"), "rt_w1x_f64_dot_avx", alSym("ca"), alSym("cb"), alSym("m")},
				},
			},
			[]any{alSym("tailcall"), "rt_w1x_f64_dot_sse", alSym("ca"), alSym("cb"), alSym("m")},
		},
	}, []any{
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
	}, []any{alSym("portable"), []any{alSym("let"), []any{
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
	}, []any{alSym("if"), []any{alSym(">="), alSym("m"), 4}, []any{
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
	}, []any{
		alSym("let"),
		[]any{
			[]any{alSym("x00"), alSym("f64"), []any{alSym("f"), 0.0}},
			[]any{alSym("x01"), alSym("f64"), []any{alSym("f"), 0.0}},
		},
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
	}}, []any{alSym("ret"), alSym("res")}}}}}, []any{
		alSym("routine"),
		"rt_b_f64_vec_sum",
		[]any{[]any{alSym("v"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("s"), alSym("f64"), []any{alSym("call"), "rt_b_f64_vec_sum_u", alSym("v")}}},
			[]any{alSym("tailcall"), "rt_f64_box", alSym("s")},
		},
	}, []any{
		alSym("routine"),
		"rt_w1d_f64_add_lanes",
		alSym("ew-lanes"),
		"rt_w1x_f64_add_sse",
		"rt_w1x_f64_add_avx",
		alSym("f64"),
		alSym("fadd"),
		8,
		16,
		24,
		32,
	}, []any{
		alSym("routine"),
		"rt_w1d_f64_ew_slow",
		[]any{
			[]any{alSym("a"), alSym("val")},
			[]any{alSym("b"), alSym("val")},
			[]any{alSym("na"), alSym("i64")},
			[]any{alSym("is_mul"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
			[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("na"), 3}}},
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
				alSym("if"),
				[]any{alSym("=="), alSym("is_mul"), 0},
				[]any{
					alSym("tailcall"),
					"rt_w1d_f64_add_lanes",
					[]any{alSym("+"), alSym("p"), 16},
					[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
					[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
					alSym("na"),
					[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_f64_mul_lanes",
					[]any{alSym("+"), alSym("p"), 16},
					[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
					[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
					alSym("na"),
					[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_f64_vec_add",
		alSym("ew-fast-64"),
		56,
		"rt_w1d_err_not_f64v_val",
		0,
		"rt_w1d_f64_add_lanes",
	}, []any{
		alSym("routine"),
		"rt_w1d_f64_mul_lanes",
		alSym("ew-lanes"),
		"rt_w1x_f64_mul_sse",
		"rt_w1x_f64_mul_avx",
		alSym("f64"),
		alSym("fmul"),
		8,
		16,
		24,
		32,
	}, []any{
		alSym("routine"),
		"rt_b_f64_vec_mul",
		alSym("ew-fast-64"),
		56,
		"rt_w1d_err_not_f64v_val",
		1,
		"rt_w1d_f64_mul_lanes",
	}, []any{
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
	}}
}

// Part 5 of Group D packed vector routines: `rt_b_f64_vec_scale` .. `rt_w1d_f64_vec_make_slow` (11 routines).
// local
func xaAirRtW1dPvecP05() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_scale",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
				},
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
					[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("wv")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
									0,
								},
								248,
							},
							216,
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_err_not_f64_val", alSym("ws")},
				},
				[]any{
					alSym("tailcall"),
					"rt_b_f64_vec_scale_u",
					alSym("v"),
					[]any{
						alSym("load"),
						alSym("f64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
						8,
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
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("s"),
						alSym("f64"),
						[]any{alSym("call"), "rt_b_f64_vec_dot_u", alSym("a"), alSym("b")},
					},
				},
				[]any{alSym("tailcall"), "rt_f64_box", alSym("s")},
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
				[]any{alSym("res"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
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
								alSym("res"),
							},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_axpy_sse",
						alSym("dp"),
						alSym("px"),
						alSym("py"),
						[]any{alSym("+"), []any{alSym("shl"), alSym("nf"), 2}, alSym("nu")},
						alSym("sc"),
						alSym("res"),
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
							alSym("res"),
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
						alSym("res"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("px")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("py")}},
							[]any{
								alSym("tot"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("shl"), alSym("nf"), 2}, alSym("nu")},
							},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("tot"), 2}},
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
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("tot"), 3}},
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
						[]any{alSym("ret"), alSym("res")},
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
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}}},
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
							216,
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_err_not_f64_val", alSym("wa")},
				},
				[]any{
					alSym("tailcall"),
					"rt_b_f64_vec_axpy_u",
					[]any{
						alSym("load"),
						alSym("f64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
						8,
					},
					alSym("x"),
					alSym("y"),
				},
			},
		},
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
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}}},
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
							216,
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_err_not_f64_val", alSym("wa")},
				},
				[]any{
					alSym("tailcall"),
					"rt_fbip_f64_vec_axpy_u",
					[]any{
						alSym("load"),
						alSym("f64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
						8,
					},
					alSym("x"),
					alSym("y"),
				},
			},
		},
		[]any{alSym("routine"), "rt_b_f32_vecp", alSym("vecp"), 88},
		[]any{alSym("routine"), "rt_b_f32_vec_len", alSym("len"), 88, "rt_w1d_err_not_f32v_val"},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_vec_make_slow",
			alSym("make32-slow"),
			[]any{
				alSym("zext"),
				alSym("i64"),
				[]any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("init")},
			},
			88,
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
									[]any{alSym("nw"), alSym("i64"), []any{alSym("shr"), alSym("n"), 1}},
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
									[]any{alSym("!="), []any{alSym("and"), alSym("n"), 1}, 0},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										[]any{alSym("shl"), alSym("nw"), 3},
										alSym("u32"),
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("nw"), 24},
									[]any{
										alSym("tailcall"),
										"rt_w1x_fill64",
										alSym("dp"),
										alSym("nw"),
										alSym("w64"),
										[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("q"), alSym("i64"), alSym("nw")}},
									[]any{
										alSym("while"),
										[]any{alSym(">="), alSym("q"), 4},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("w64")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("w64")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("w64")},
										[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 32}},
										[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 4}},
									},
									[]any{
										alSym("while"),
										[]any{alSym(">"), alSym("q"), 0},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
										[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
										[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
									},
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
			alSym("from-list-z"),
			134217724,
			[]any{
				alSym("and"),
				[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
				-8,
			},
			88,
			alSym("fb"),
			alSym("i32"),
			[]any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("el")},
			4,
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_vec_make_slow",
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
					[]any{
						alSym("bits"),
						alSym("i64"),
						[]any{alSym("f64->bits"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("init")}},
					},
					[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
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
					alSym("if"),
					[]any{alSym("=="), alSym("bits"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("memset"),
							alSym("dp"),
							[]any{alSym("trunc"), alSym("i8"), 0},
							[]any{alSym("shl"), alSym("n"), 3},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1x_fill64",
					alSym("dp"),
					alSym("n"),
					alSym("bits"),
					[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
				},
			},
		},
	}
}

// Part 6 of Group D packed vector routines: `rt_b_f64_vec_make` .. `rt_w1d_f32_dot4_lanes` (8 routines).
// local
func xaAirRtW1dPvecP06() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_make",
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
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("tailcall"), "rt_w1d_f64_vec_make_slow", alSym("n"), alSym("init")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("init")}},
							[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("wi"), 7}},
							[]any{alSym("bits"), alSym("i64"), 0},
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
								alSym("bits"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, 3},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("tg"), 0},
								[]any{
									alSym("set!"),
									alSym("bits"),
									[]any{alSym("f64->bits"), []any{alSym("i64->f64"), []any{alSym("sar"), alSym("wi"), 3}}},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_f64_vec_make_slow",
									alSym("n"),
									[]any{alSym("i64->val"), alSym("wi")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("totb"), 1048576},
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("non-main")}, 2},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("sp"),
											alSym("i64"),
											[]any{alSym("call"), "rt_w1s_worker_slab_alloc", alSym("totb"), 56, alSym("n")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("sp"), 0},
										[]any{
											alSym("tailcall"),
											"rt_w1x_fill64",
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), 16}},
											alSym("n"),
											alSym("bits"),
											[]any{alSym("i64->val"), []any{alSym("or"), alSym("sp"), 5}},
										},
									},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
									[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
										[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
									},
									[]any{
										alSym("tailcall"),
										"rt_w1d_f64_vec_make_slow",
										alSym("n"),
										[]any{alSym("i64->val"), alSym("wi")},
									},
								},
								[]any{alSym("hp-set"), alSym("nxt")},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
										[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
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
										alSym("if"),
										[]any{alSym(">="), alSym("n"), 24},
										[]any{
											alSym("tailcall"),
											"rt_w1x_fill64",
											alSym("dp"),
											alSym("n"),
											alSym("bits"),
											[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("k"), alSym("i64"), alSym("n")}},
										[]any{
											alSym("while"),
											[]any{alSym(">="), alSym("k"), 8},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("bits")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("bits")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("bits")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("bits")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 32, alSym("bits")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 40, alSym("bits")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 48, alSym("bits")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 56, alSym("bits")},
											[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 64}},
											[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 8}},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("k"), 4},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("bits")},
												[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("bits")},
												[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("bits")},
												[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("bits")},
												[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 32}},
												[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 4}},
											},
										},
										[]any{
											alSym("while"),
											[]any{alSym(">"), alSym("k"), 0},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("bits")},
											[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
											[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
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
			"rt_b_f32_vec_ref",
			alSym("ref"),
			"rt_w1d_err_not_f32v_val",
			88,
			[]any{
				alSym("tailcall"),
				"rt_f64_box",
				[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("ov"), alSym("i"), 4, 11}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_vec_set_slow",
			alSym("set-slow"),
			[]any{alSym("val_v"), alSym("val")},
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
				alSym("and"),
				[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
				-8,
			},
			88,
			alSym("i32"),
			4,
			alSym("fb"),
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_set",
			alSym("set"),
			"rt_w1d_err_not_f32v_val",
			88,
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
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 8}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), 8}},
									[]any{alSym("-"), alSym("totb"), 8},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("cur")},
									0,
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 88},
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
		[]any{
			alSym("routine"),
			"rt_w1d_fbip_f32_vec_set_slow",
			alSym("fbip-slow"),
			alSym("fb"),
			alSym("i32"),
			"rt_w1d_val_to_f32_bits",
			4,
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f32_vec_set",
			alSym("fbip"),
			"rt_b_f32_vec_set",
			"rt_w1d_err_not_f32v_val",
			88,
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
	}
}

// Part 7 of Group D packed vector routines: `rt_w1d_f32_red_tiled` .. `rt_w1d_f32_red_chunk` (2 routines).
// local
func xaAirRtW1dPvecP07() any {
	return []any{[]any{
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
	}, []any{alSym("routine"), "rt_w1d_f32_red_chunk", []any{
		[]any{alSym("a"), alSym("val")},
		[]any{alSym("b"), alSym("val")},
		[]any{alSym("start"), alSym("i64")},
		[]any{alSym("m"), alSym("i64")},
		[]any{alSym("has_avx"), alSym("i64")},
		[]any{alSym("dot"), alSym("i64")},
	}, alSym("->"), []any{alSym("f64")}, []any{alSym("attrs"), alSym("noguard")}, []any{alSym("impl"), []any{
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
				[]any{
					alSym("avx"),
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
				[]any{alSym("!="), alSym("avx"), 0},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("m"), 8},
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
	}, []any{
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
	}, []any{alSym("portable"), []any{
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
	}}}}}
}

// Part 8 of Group D packed vector routines: `rt_b_f32_vec_sum` .. `rt_w1d_i32_vec_make_slow` (11 routines).
// local
func xaAirRtW1dPvecP08() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_sum",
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
			alSym("ew-lanes"),
			"rt_w1x_f32_add_sse",
			"rt_w1x_f32_add_avx",
			alSym("f32"),
			alSym("f32-add"),
			4,
			8,
			12,
			16,
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_vec_add_slow",
			alSym("add32-slow"),
			"rt_err_f32add_len",
			88,
			"rt_w1d_f32_add_lanes",
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_add",
			alSym("ew-fast-32"),
			88,
			"rt_w1d_err_not_f32v_val",
			"rt_w1d_f32_vec_add_slow",
			"rt_w1d_f32_add_lanes",
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_scale_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pv"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("sc64"), alSym("f64")},
				[]any{alSym("res"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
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
							alSym("res"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f32_scale_avx",
						alSym("dp"),
						alSym("pv"),
						alSym("n"),
						alSym("sc64"),
						alSym("res"),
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
						alSym("res"),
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
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_vec_scale_slow",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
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
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("v")}},
							3,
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
						alSym("tailcall"),
						"rt_w1d_f32_scale_lanes",
						[]any{alSym("+"), alSym("p"), 16},
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
						alSym("n"),
						[]any{alSym("f32->f64"), alSym("sc")},
						[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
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
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, -5},
								248,
							},
							88,
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("wv")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, -5},
								248,
							},
							216,
						},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_f32_vec_scale_slow", alSym("v"), alSym("s")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, 3},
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
						[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
							[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
						},
						[]any{alSym("tailcall"), "rt_w1d_f32_vec_scale_slow", alSym("v"), alSym("s")},
					},
					[]any{alSym("hp-set"), alSym("nxt")},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
							[]any{
								alSym("sc64"),
								alSym("f64"),
								[]any{
									alSym("f32->f64"),
									[]any{
										alSym("f64->f32"),
										[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("ws")}, 3},
									},
								},
							},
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
							alSym("tailcall"),
							"rt_w1d_f32_scale_lanes",
							[]any{alSym("+"), alSym("cur"), 16},
							[]any{alSym("+"), alSym("wv"), 11},
							alSym("n"),
							alSym("sc64"),
							[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_dot",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
					[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("wa")},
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
					[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("wb")},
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
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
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
		[]any{alSym("routine"), "rt_b_i32_vecp", alSym("vecp"), 184},
		[]any{alSym("routine"), "rt_b_i32_vec_len", alSym("len"), 184, "rt_w1d_err_not_i32v_val"},
		[]any{
			alSym("routine"),
			"rt_w1d_i32_vec_make_slow",
			alSym("make32-slow"),
			[]any{alSym("and"), []any{alSym("call"), "rt_w1d_val_to_i32", alSym("init")}, 4294967295},
			184,
		},
	}
}

// Part 9 of Group D packed vector routines: `rt_b_i32_vec_make` .. `rt_b_i32_vec_add` (11 routines).
// local
func xaAirRtW1dPvecP09() any {
	return []any{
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
										[]any{alSym("nw"), alSym("i64"), []any{alSym("shr"), alSym("n"), 1}},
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
										[]any{alSym("!="), []any{alSym("and"), alSym("n"), 1}, 0},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dp"),
											[]any{alSym("shl"), alSym("nw"), 3},
											alSym("u32"),
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("nw"), 24},
										[]any{
											alSym("tailcall"),
											"rt_w1x_fill64",
											alSym("dp"),
											alSym("nw"),
											alSym("w64"),
											[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("q"), alSym("i64"), alSym("nw")}},
										[]any{
											alSym("while"),
											[]any{alSym(">="), alSym("q"), 4},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("w64")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("w64")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("w64")},
											[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 32}},
											[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 4}},
										},
										[]any{
											alSym("while"),
											[]any{alSym(">"), alSym("q"), 0},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
											[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
											[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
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
			"rt_b_i32_vec_from_list",
			alSym("from-list-z"),
			134217724,
			[]any{
				alSym("and"),
				[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
				-8,
			},
			184,
			alSym("iv"),
			alSym("i32"),
			[]any{alSym("trunc"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_i32", alSym("el")}},
			4,
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_ref",
			alSym("ref"),
			"rt_w1d_err_not_i32v_val",
			184,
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
		[]any{
			alSym("routine"),
			"rt_w1d_i32_vec_set_slow",
			alSym("set-slow"),
			[]any{alSym("iv"), alSym("i32")},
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
				alSym("and"),
				[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
				-8,
			},
			184,
			alSym("i32"),
			4,
			alSym("iv"),
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_set",
			alSym("set-int"),
			"rt_w1d_err_not_i32v_val",
			184,
			"rt_w1d_err_i32_rng_val",
			alSym("iv"),
			[]any{
				alSym("!="),
				[]any{alSym("sext"), alSym("i64"), []any{alSym("trunc"), alSym("i32"), alSym("iv")}},
				alSym("iv"),
			},
			[]any{
				alSym("and"),
				[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 2}}, 7},
				-8,
			},
			alSym("i32"),
			4,
			"rt_w1d_i32_vec_set_slow",
		},
		[]any{
			alSym("routine"),
			"rt_fbip_i32_vec_set",
			alSym("fbip-int"),
			"rt_b_i32_vec_set",
			"rt_w1d_err_not_i32v_val",
			184,
			"rt_w1d_err_i32_rng_val",
			alSym("iv"),
			[]any{
				alSym("!="),
				[]any{alSym("sext"), alSym("i64"), []any{alSym("trunc"), alSym("i32"), alSym("iv")}},
				alSym("iv"),
			},
			alSym("i32"),
			4,
		},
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
				[]any{alSym("res"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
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
							alSym("res"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_i32_add_avx",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
						alSym("res"),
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
						alSym("res"),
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
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i32_vec_add_slow",
			alSym("add32-slow"),
			"rt_err_i32add_len",
			184,
			"rt_w1d_i32_add_lanes",
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_add",
			alSym("ew-fast-32"),
			184,
			"rt_w1d_err_not_i32v_val",
			"rt_w1d_i32_vec_add_slow",
			"rt_w1d_i32_add_lanes",
		},
	}
}

// Part 10 of Group D packed vector routines: `rt_w1d_i32_dot_lanes` .. `rt_w1d_u8_vec_set_slow` (9 routines).
// local
func xaAirRtW1dPvecP10() any {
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
			[]any{alSym("attrs"), alSym("noguard")},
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
					[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("wa")},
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
					[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("wb")},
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
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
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
		[]any{alSym("routine"), "rt_b_u8_vecp", alSym("vecp"), 248},
		[]any{alSym("routine"), "rt_b_u8_vec_len", alSym("len"), 248, "rt_w1d_err_not_u8v_val"},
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
					[]any{
						alSym("a64"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("n"), 512},
								[]any{alSym("<="), alSym("n"), 65536},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							},
							1,
							0,
						},
					},
					[]any{
						alSym("ap"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("n"), 256},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							},
							1,
							0,
						},
					},
					[]any{
						alSym("xtra"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("a64"), 0},
							72,
							[]any{alSym("if"), []any{alSym("!="), alSym("ap"), 0}, 40, 0},
						},
					},
					[]any{
						alSym("p0"),
						alSym("i64"),
						[]any{alSym("call"), "rt_alloc", []any{alSym("+"), alSym("totb"), alSym("xtra")}},
					},
					[]any{
						alSym("am"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("!="), alSym("a64"), 0}, 64, 32},
					},
					[]any{
						alSym("rem"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("ap"), 0},
								[]any{alSym("=="), []any{alSym("and"), alSym("p0"), 7}, 0},
							},
							[]any{alSym("and"), []any{alSym("+"), alSym("p0"), 16}, []any{alSym("-"), alSym("am"), 1}},
							0,
						},
					},
					[]any{
						alSym("pad"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rem"), 0},
							0,
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("rem"), []any{alSym("-"), alSym("am"), 8}},
								[]any{alSym("+"), alSym("am"), 8},
								[]any{alSym("-"), alSym("am"), alSym("rem")},
							},
						},
					},
					[]any{
						alSym("tail"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("ap"), 0},
							[]any{alSym("-"), alSym("xtra"), alSym("pad")},
							0,
						},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("+"), alSym("p0"), alSym("pad")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("pad"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("fp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p0")}}},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("fp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("pad"), 8}, 248},
						},
						[]any{alSym("store"), alSym("i64"), alSym("fp"), 8, 0},
					},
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
					[]any{alSym("!="), alSym("tail"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("tp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("totb")}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("tp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("tail"), 8}, 248},
						},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 8, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("w64"),
								alSym("i64"),
								[]any{alSym("*"), []any{alSym("zext"), alSym("i64"), alSym("bv")}, 72340172838076673},
							},
							[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
							[]any{alSym("nw"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
							[]any{alSym("rem"), alSym("i64"), []any{alSym("and"), alSym("n"), 7}},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("rem"), 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("dp"),
								[]any{alSym("shl"), alSym("nw"), 3},
								[]any{
									alSym("and"),
									alSym("w64"),
									[]any{alSym("-"), []any{alSym("shl"), 1, []any{alSym("shl"), alSym("rem"), 3}}, 1},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("nw"), 24},
							[]any{
								alSym("tailcall"),
								"rt_w1x_fill64",
								alSym("dp"),
								alSym("nw"),
								alSym("w64"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
							},
						},
						[]any{alSym("memset"), alSym("dp"), alSym("bv"), alSym("n")},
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
									[]any{alSym("cur0"), alSym("i64"), []any{alSym("hp-get")}},
									[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
									[]any{
										alSym("a64"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("and"), []any{alSym(">="), alSym("n"), 512}, []any{alSym("<="), alSym("n"), 65536}},
											1,
											0,
										},
									},
									[]any{
										alSym("am"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("!="), alSym("a64"), 0}, 64, 32},
									},
									[]any{
										alSym("rem"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym(">="), alSym("n"), 256},
												[]any{alSym("=="), []any{alSym("and"), alSym("cur0"), 7}, 0},
											},
											[]any{alSym("and"), []any{alSym("+"), alSym("cur0"), 16}, []any{alSym("-"), alSym("am"), 1}},
											0,
										},
									},
									[]any{
										alSym("pad"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rem"), 0},
											0,
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("rem"), []any{alSym("-"), alSym("am"), 8}},
												[]any{alSym("+"), alSym("am"), 8},
												[]any{alSym("-"), alSym("am"), alSym("rem")},
											},
										},
									},
									[]any{alSym("cur"), alSym("i64"), []any{alSym("+"), alSym("cur0"), alSym("pad")}},
									[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u<"), alSym("cur"), alSym("cur0")},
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
									alSym("if"),
									[]any{alSym("!="), alSym("pad"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("fp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur0")}}},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("fp"),
											0,
											[]any{alSym("or"), []any{alSym("shl"), alSym("pad"), 8}, 248},
										},
										[]any{alSym("store"), alSym("i64"), alSym("fp"), 8, 0},
									},
								},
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
											alSym("let*"),
											[]any{
												[]any{alSym("w64"), alSym("i64"), []any{alSym("*"), alSym("bv"), 72340172838076673}},
												[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
												[]any{alSym("nw"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
												[]any{alSym("rem"), alSym("i64"), []any{alSym("and"), alSym("n"), 7}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("rem"), 0},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													[]any{alSym("shl"), alSym("nw"), 3},
													[]any{
														alSym("and"),
														alSym("w64"),
														[]any{alSym("-"), []any{alSym("shl"), 1, []any{alSym("shl"), alSym("rem"), 3}}, 1},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("nw"), 24},
												[]any{
													alSym("tailcall"),
													"rt_w1x_fill64",
													alSym("dp"),
													alSym("nw"),
													alSym("w64"),
													[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
												},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("q"), alSym("i64"), alSym("nw")}},
												[]any{
													alSym("while"),
													[]any{alSym(">="), alSym("q"), 4},
													[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
													[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("w64")},
													[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("w64")},
													[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("w64")},
													[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 32}},
													[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 4}},
												},
												[]any{
													alSym("while"),
													[]any{alSym(">"), alSym("q"), 0},
													[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
													[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
													[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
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
			alSym("from-list-z"),
			268435456,
			[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
			248,
			alSym("bv"),
			alSym("i8"),
			[]any{alSym("trunc"), alSym("i8"), []any{alSym("call"), "rt_w1d_val_to_u8", alSym("el")}},
			1,
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_ref",
			alSym("ref"),
			"rt_w1d_err_not_u8v_val",
			248,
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
		[]any{
			alSym("routine"),
			"rt_w1d_u8_vec_set_slow",
			alSym("set-slow"),
			[]any{alSym("bv"), alSym("i8")},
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
			[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
			248,
			alSym("i8"),
			1,
			alSym("bv"),
		},
	}
}

// Part 11 of Group D packed vector routines: `rt_b_u8_vec_set` .. `rt_w1d_u8_vec_find_full` (11 routines).
// local
func xaAirRtW1dPvecP11() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_set",
			alSym("set-int"),
			"rt_w1d_err_not_u8v_val",
			248,
			"rt_w1d_err_u8_rng_val",
			alSym("bv"),
			[]any{alSym("u>"), alSym("bv"), 255},
			[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
			alSym("i8"),
			1,
			"rt_w1d_u8_vec_set_slow",
		},
		[]any{
			alSym("routine"),
			"rt_fbip_u8_vec_set",
			alSym("fbip-int"),
			"rt_b_u8_vec_set",
			"rt_w1d_err_not_u8v_val",
			248,
			"rt_w1d_err_u8_rng_val",
			alSym("bv"),
			[]any{alSym("u>"), alSym("bv"), 255},
			alSym("i8"),
			1,
		},
		[]any{
			alSym("routine"),
			"rt_w1d_u8_copy_str_alloc",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("len"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("v")}},
							3,
						},
					},
					[]any{
						alSym("total"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), alSym("len"), 23}, -8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("total"), 6}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("obj"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("total")}},
						[]any{alSym("src"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 8}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("src"), 8}},
						[]any{alSym("-"), alSym("total"), 8},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("obj")},
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("total"), 8}, 248},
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
			"rt_w1d_u8_copy_str",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("off"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("affine"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("vw"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("vw"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vw")}, -5},
								248,
							},
							248,
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("vw")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("len"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vw")}, 3},
						},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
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
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("n"), 0},
						[]any{alSym("ret"), []any{alSym("i64->val"), alSym("vw")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("affine"), 0},
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_u8_copy_str_alloc",
							[]any{alSym("i64->val"), alSym("vw")},
							alSym("i"),
							[]any{alSym("i64->val"), alSym("ws")},
							alSym("n"),
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("vw"), 5}},
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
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
									[]any{alSym("u<"), alSym("obj"), alSym("lo")},
									[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("nursery-end")}},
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
									[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_u8_copy_str_alloc",
								[]any{alSym("i64->val"), alSym("vw")},
								alSym("i"),
								[]any{alSym("i64->val"), alSym("ws")},
								alSym("n"),
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dp"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), alSym("vw"), 11}, alSym("i")},
							},
							[]any{alSym("sp"), alSym("i64"), []any{alSym("+"), alSym("ws"), 14}},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("n"), 64},
									[]any{
										alSym("tailcall"),
										"rt_w1f_u8_copy_short",
										[]any{alSym("i64->val"), alSym("vw")},
										alSym("dp"),
										alSym("sp"),
										alSym("n"),
									},
									[]any{
										alSym("tailcall"),
										"rt_w1f_u8_copy_avx_ret",
										[]any{alSym("i64->val"), alSym("vw")},
										alSym("dp"),
										alSym("sp"),
										alSym("n"),
									},
								},
							},
							[]any{
								alSym("aarch64"),
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("n"), 64},
									[]any{
										alSym("tailcall"),
										"rt_w1f_u8_copy_short",
										[]any{alSym("i64->val"), alSym("vw")},
										alSym("dp"),
										alSym("sp"),
										alSym("n"),
									},
									[]any{
										alSym("tailcall"),
										"rt_w1f_u8_copy_avx_ret",
										[]any{alSym("i64->val"), alSym("vw")},
										alSym("dp"),
										alSym("sp"),
										alSym("n"),
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("progn"),
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), alSym("dp")},
										[]any{alSym("i64->ptr"), alSym("sp")},
										alSym("n"),
									},
									[]any{alSym("ret"), []any{alSym("i64->val"), alSym("vw")}},
								},
							},
						},
					},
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
		[]any{
			alSym("routine"),
			"rt_w1d_u8_sum_lanes",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{
						alSym("m0f"),
						alSym("i64"),
						[]any{alSym("or"), 71777214294589695, []any{alSym("and"), alSym("n"), 0}},
					},
					[]any{alSym("nq"), alSym("i64"), []any{alSym("shr"), alSym("n"), 5}},
					[]any{alSym("tot"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("nq"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("blk"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("u<"), alSym("nq"), 64}, alSym("nq"), 64},
							},
							[]any{alSym("ln0"), alSym("i64"), 0},
							[]any{alSym("ln1"), alSym("i64"), 0},
						},
						[]any{alSym("set!"), alSym("nq"), []any{alSym("-"), alSym("nq"), alSym("blk")}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("blk"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 0}}},
								[]any{
									alSym("set!"),
									alSym("ln0"),
									[]any{
										alSym("+"),
										alSym("ln0"),
										[]any{
											alSym("+"),
											[]any{alSym("and"), alSym("w"), alSym("m0f")},
											[]any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, alSym("m0f")},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 8}}},
								[]any{
									alSym("set!"),
									alSym("ln0"),
									[]any{
										alSym("+"),
										alSym("ln0"),
										[]any{
											alSym("+"),
											[]any{alSym("and"), alSym("w"), alSym("m0f")},
											[]any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, alSym("m0f")},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 16}}},
								[]any{
									alSym("set!"),
									alSym("ln1"),
									[]any{
										alSym("+"),
										alSym("ln1"),
										[]any{
											alSym("+"),
											[]any{alSym("and"), alSym("w"), alSym("m0f")},
											[]any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, alSym("m0f")},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 24}}},
								[]any{
									alSym("set!"),
									alSym("ln1"),
									[]any{
										alSym("+"),
										alSym("ln1"),
										[]any{
											alSym("+"),
											[]any{alSym("and"), alSym("w"), alSym("m0f")},
											[]any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, alSym("m0f")},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 32}},
							[]any{alSym("set!"), alSym("blk"), []any{alSym("-"), alSym("blk"), 1}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("a0"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("and"), alSym("ln0"), 281470681808895},
										[]any{alSym("and"), []any{alSym("shr"), alSym("ln0"), 16}, 281470681808895},
									},
								},
								[]any{
									alSym("a1"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("and"), alSym("ln1"), 281470681808895},
										[]any{alSym("and"), []any{alSym("shr"), alSym("ln1"), 16}, 281470681808895},
									},
								},
								[]any{alSym("aa"), alSym("i64"), []any{alSym("+"), alSym("a0"), alSym("a1")}},
							},
							[]any{
								alSym("set!"),
								alSym("tot"),
								[]any{
									alSym("+"),
									alSym("tot"),
									[]any{
										alSym("+"),
										[]any{alSym("and"), alSym("aa"), 4294967295},
										[]any{alSym("shr"), alSym("aa"), 32},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("nw"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("n"), 3}, 3}},
						[]any{alSym("ln"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("nw"), 0},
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
										[]any{alSym("and"), alSym("w"), alSym("m0f")},
										[]any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, alSym("m0f")},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 8}},
						[]any{alSym("set!"), alSym("nw"), []any{alSym("-"), alSym("nw"), 1}},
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
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("tot"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_u8_vec_sum_sb",
			alSym("sum-sb"),
			[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 3}, 1},
			"rt_w1d_u8_sum_lanes",
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_sum",
			alSym("vec-sum-fast"),
			248,
			"rt_w1d_err_not_u8v_val",
			"rt_w1d_u8_vec_sum_sb",
			"rt_w1d_u8_sum_lanes",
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

// Part 12 of Group D packed vector routines: `rt_w1d_i32_filter_write` .. `rt_b_i32_vec_filter_range` (3 routines).
// local
func xaAirRtW1dPvecP12() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1d_i32_filter_write",
		[]any{
			[]any{alSym("vp"), alSym("ptr")},
			[]any{alSym("dst"), alSym("ptr")},
			[]any{alSym("lo"), alSym("i64")},
			[]any{alSym("hi"), alSym("i64")},
			[]any{alSym("min_v"), alSym("i64")},
			[]any{alSym("span"), alSym("i64")},
			[]any{alSym("k_lim"), alSym("i64")},
		},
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
					[]any{
						alSym("tailcall"),
						"rt_w1x_i32_filter_write_avx",
						alSym("vp"),
						alSym("dst"),
						alSym("lo"),
						alSym("hi"),
						alSym("min_v"),
						[]any{alSym("+"), alSym("min_v"), alSym("span")},
						alSym("k_lim"),
					},
				},
			},
			[]any{
				alSym("aarch64"),
				[]any{
					alSym("tailcall"),
					"rt_w1x_i32_filter_write_avx",
					alSym("vp"),
					alSym("dst"),
					alSym("lo"),
					alSym("hi"),
					alSym("min_v"),
					[]any{alSym("+"), alSym("min_v"), alSym("span")},
					alSym("k_lim"),
				},
			},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("i"), alSym("i64"), alSym("lo")},
				[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("hi"), 3}},
				[]any{alSym("k"), alSym("i64"), 0},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("lim4")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("m0"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{
									alSym("u<="),
									[]any{
										alSym("-"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 0},
										},
										alSym("min_v"),
									},
									alSym("span"),
								},
								1,
								0,
							},
						},
						[]any{
							alSym("m1"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{
									alSym("u<="),
									[]any{
										alSym("-"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 4},
										},
										alSym("min_v"),
									},
									alSym("span"),
								},
								1,
								0,
							},
						},
						[]any{
							alSym("m2"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{
									alSym("u<="),
									[]any{
										alSym("-"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 8},
										},
										alSym("min_v"),
									},
									alSym("span"),
								},
								1,
								0,
							},
						},
						[]any{
							alSym("m3"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{
									alSym("u<="),
									[]any{
										alSym("-"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 12},
										},
										alSym("min_v"),
									},
									alSym("span"),
								},
								1,
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<="), []any{alSym("+"), alSym("k"), 4}, alSym("k_lim")},
						[]any{
							alSym("progn"),
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("dst"),
								alSym("k"),
								4,
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("i")},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), alSym("m0")}},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("dst"),
								alSym("k"),
								4,
								0,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), alSym("m1")}},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("dst"),
								alSym("k"),
								4,
								0,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("i"), 2}},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), alSym("m2")}},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("dst"),
								alSym("k"),
								4,
								0,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("i"), 3}},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), alSym("m3")}},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m0"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("storex"),
										alSym("i32"),
										alSym("dst"),
										alSym("k"),
										4,
										0,
										[]any{alSym("trunc"), alSym("i32"), alSym("i")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m1"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("storex"),
										alSym("i32"),
										alSym("dst"),
										alSym("k"),
										4,
										0,
										[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("i"), 1}},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m2"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("storex"),
										alSym("i32"),
										alSym("dst"),
										alSym("k"),
										4,
										0,
										[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("i"), 2}},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m3"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("storex"),
										alSym("i32"),
										alSym("dst"),
										alSym("k"),
										4,
										0,
										[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("i"), 3}},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("hi")},
				[]any{
					alSym("if"),
					[]any{
						alSym("u<="),
						[]any{
							alSym("-"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 0},
							},
							alSym("min_v"),
						},
						alSym("span"),
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("dst"),
							alSym("k"),
							4,
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("i")},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
			[]any{alSym("ret"), alSym("k")},
		},
	}, []any{
		alSym("routine"),
		"rt_w1d_i32_filter_count",
		[]any{
			[]any{alSym("vp"), alSym("ptr")},
			[]any{alSym("lo"), alSym("i64")},
			[]any{alSym("hi"), alSym("i64")},
			[]any{alSym("min_v"), alSym("i64")},
			[]any{alSym("span"), alSym("i64")},
		},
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
					[]any{
						alSym("tailcall"),
						"rt_w1x_i32_filter_count_avx",
						alSym("vp"),
						alSym("lo"),
						alSym("hi"),
						alSym("min_v"),
						[]any{alSym("+"), alSym("min_v"), alSym("span")},
					},
				},
			},
			[]any{
				alSym("aarch64"),
				[]any{
					alSym("tailcall"),
					"rt_w1x_i32_filter_count_avx",
					alSym("vp"),
					alSym("lo"),
					alSym("hi"),
					alSym("min_v"),
					[]any{alSym("+"), alSym("min_v"), alSym("span")},
				},
			},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("i"), alSym("i64"), alSym("lo")},
				[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("hi"), 7}},
				[]any{alSym("k"), alSym("i64"), 0},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("lim8")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("c0"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{
									alSym("select"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 0},
											},
											alSym("min_v"),
										},
										alSym("span"),
									},
									1,
									0,
								},
								[]any{
									alSym("select"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 4},
											},
											alSym("min_v"),
										},
										alSym("span"),
									},
									1,
									0,
								},
							},
						},
						[]any{
							alSym("c1"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{
									alSym("select"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 8},
											},
											alSym("min_v"),
										},
										alSym("span"),
									},
									1,
									0,
								},
								[]any{
									alSym("select"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 12},
											},
											alSym("min_v"),
										},
										alSym("span"),
									},
									1,
									0,
								},
							},
						},
						[]any{
							alSym("c2"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{
									alSym("select"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 16},
											},
											alSym("min_v"),
										},
										alSym("span"),
									},
									1,
									0,
								},
								[]any{
									alSym("select"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 20},
											},
											alSym("min_v"),
										},
										alSym("span"),
									},
									1,
									0,
								},
							},
						},
						[]any{
							alSym("c3"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{
									alSym("select"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 24},
											},
											alSym("min_v"),
										},
										alSym("span"),
									},
									1,
									0,
								},
								[]any{
									alSym("select"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 28},
											},
											alSym("min_v"),
										},
										alSym("span"),
									},
									1,
									0,
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("k"),
						[]any{
							alSym("+"),
							alSym("k"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("c0"), alSym("c1")},
								[]any{alSym("+"), alSym("c2"), alSym("c3")},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("hi")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("d0"),
							alSym("i64"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 0},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("k"),
						[]any{
							alSym("+"),
							alSym("k"),
							[]any{
								alSym("select"),
								[]any{alSym("u<="), []any{alSym("-"), alSym("d0"), alSym("min_v")}, alSym("span")},
								1,
								0,
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
			[]any{alSym("ret"), alSym("k")},
		},
	}, []any{alSym("routine"), "rt_b_i32_vec_filter_range", []any{
		[]any{alSym("v"), alSym("val")},
		[]any{alSym("lo_v"), alSym("val")},
		[]any{alSym("hi_v"), alSym("val")},
		[]any{alSym("min_val"), alSym("val")},
		[]any{alSym("max_val"), alSym("val")},
	}, alSym("->"), []any{alSym("val")}, []any{
		alSym("let"),
		[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
			[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("wv")},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, -5},
					248,
				},
				184,
			},
			[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("wv")},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("wlo"), alSym("i64"), []any{alSym("val->i64"), alSym("lo_v")}},
				[]any{alSym("whi"), alSym("i64"), []any{alSym("val->i64"), alSym("hi_v")}},
				[]any{alSym("wmn"), alSym("i64"), []any{alSym("val->i64"), alSym("min_val")}},
				[]any{alSym("wmx"), alSym("i64"), []any{alSym("val->i64"), alSym("max_val")}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wlo"), 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("whi"), 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("wmn"), 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("wmx"), 7}, 0},
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, 3},
					},
					[]any{alSym("lo"), alSym("i64"), []any{alSym("sar"), alSym("wlo"), 3}},
					[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("whi"), 3}},
					[]any{alSym("mn"), alSym("i64"), []any{alSym("sar"), alSym("wmn"), 3}},
					[]any{alSym("mx"), alSym("i64"), []any{alSym("sar"), alSym("wmx"), 3}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("lo"), 0},
						[]any{alSym("<"), alSym("hi"), alSym("lo")},
						[]any{alSym(">"), alSym("hi"), alSym("n")},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("mn"), -2147483648},
						[]any{alSym(">"), alSym("mn"), 2147483647},
						[]any{alSym("<"), alSym("mx"), -2147483648},
						[]any{alSym(">"), alSym("mx"), 2147483647},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_i32_rng_val"},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("cnt"), alSym("i64"), []any{alSym("-"), alSym("hi"), alSym("lo")}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("cnt"), 5}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("cnt"), 0},
							[]any{alSym(">"), alSym("mn"), alSym("mx")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("p0"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
								[]any{alSym("pp0"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p0")}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("pp0"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), 16, 8}, 184},
							},
							[]any{alSym("store"), alSym("i64"), alSym("pp0"), 8, 0},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p0"), 5}}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("span"), alSym("i64"), []any{alSym("-"), alSym("mx"), alSym("mn")}}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("cnt"), 4096},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("sbuf"), alSym("ptr"), []any{alSym("alloca"), 16416}},
									[]any{alSym("sbuf_i"), alSym("i64"), []any{alSym("ptr->i64"), alSym("sbuf")}},
									[]any{
										alSym("k"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_w1d_i32_filter_write",
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11}},
											alSym("sbuf"),
											alSym("lo"),
											alSym("hi"),
											alSym("mn"),
											alSym("span"),
											4104,
										},
									},
									[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("k"), 2}},
									[]any{
										alSym("totb"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("nb")}, 7}, -8},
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
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("k")},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("nb"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), []any{alSym("-"), alSym("totb"), 8}}},
											0,
											0,
										},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
											[]any{alSym("i64->ptr"), alSym("sbuf_i")},
											alSym("nb"),
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("k"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_w1d_i32_filter_count",
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11}},
											alSym("lo"),
											alSym("hi"),
											alSym("mn"),
											alSym("span"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("k"), 0},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("p0"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
											[]any{alSym("pp0"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p0")}},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("pp0"),
											0,
											[]any{alSym("or"), []any{alSym("shl"), 16, 8}, 184},
										},
										[]any{alSym("store"), alSym("i64"), alSym("pp0"), 8, 0},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p0"), 5}}},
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
												[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("k"), 2}}, 7},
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
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("k")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), []any{alSym("-"), alSym("totb"), 8}}},
										0,
										0,
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("_k2"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_w1d_i32_filter_write",
													[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11}},
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
													alSym("lo"),
													alSym("hi"),
													alSym("mn"),
													alSym("span"),
													alSym("k"),
												},
											},
										},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
									},
								},
							},
						},
					},
				},
			},
		},
	}}}
}

// Part 13 of Group D packed vector routines: `rt_b_f64_vec_filter_sel` .. `rt_b_f64_vec_filter_sel` (1 routines).
// local
func xaAirRtW1dPvecP13() any {
	return []any{[]any{alSym("routine"), "rt_b_f64_vec_filter_sel", []any{
		[]any{alSym("v"), alSym("val")},
		[]any{alSym("sel"), alSym("val")},
		[]any{alSym("op_v"), alSym("val")},
		[]any{alSym("lo_v"), alSym("val")},
		[]any{alSym("hi_v"), alSym("val")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("let"), []any{
		[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
		[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("sel")}},
		[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("op_v")}},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, -5},
					248,
				},
				56,
			},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("wv")},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, -5},
					248,
				},
				184,
			},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("ws")},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
		[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
	}, []any{alSym("let*"), []any{[]any{alSym("op"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}}}, []any{
		alSym("if"),
		[]any{alSym("or"), []any{alSym("<"), alSym("op"), 0}, []any{alSym(">"), alSym("op"), 2}},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{alSym("let*"), []any{
		[]any{alSym("lo"), alSym("f64"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("lo_v")}},
		[]any{alSym("hi"), alSym("f64"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("hi_v")}},
		[]any{
			alSym("vn"),
			alSym("i64"),
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("v")}},
				3,
			},
		},
		[]any{
			alSym("sn"),
			alSym("i64"),
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("sel")}},
				3,
			},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		[]any{
			alSym("call-void"),
			"rt_w1d_sb_charge",
			[]any{alSym("+"), 1, []any{alSym("shr"), alSym("sn"), 5}},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("sn"), 0},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("p0"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
				[]any{alSym("pp0"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p0")}},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("pp0"),
				0,
				[]any{alSym("or"), []any{alSym("shl"), 16, 8}, 184},
			},
			[]any{alSym("store"), alSym("i64"), alSym("pp0"), 8, 0},
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p0"), 5}}},
		},
	}, []any{alSym("if"), []any{alSym("<="), alSym("sn"), 4096}, []any{alSym("let*"), []any{
		[]any{alSym("sbuf"), alSym("ptr"), []any{alSym("alloca"), 16388}},
		[]any{alSym("sbuf_i"), alSym("i64"), []any{alSym("ptr->i64"), alSym("sbuf")}},
		[]any{
			alSym("vp"),
			alSym("ptr"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11}},
		},
		[]any{
			alSym("sp"),
			alSym("ptr"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("sel")}, 11}},
		},
		[]any{alSym("j"), alSym("i64"), 0},
		[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("sn"), 3}},
		[]any{alSym("k"), alSym("i64"), 0},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("op"), 0},
		[]any{
			alSym("progn"),
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("j"), alSym("lim4")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("r0"),
							alSym("i64"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 0},
							},
						},
						[]any{
							alSym("r1"),
							alSym("i64"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 4},
							},
						},
						[]any{
							alSym("r2"),
							alSym("i64"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 8},
							},
						},
						[]any{
							alSym("r3"),
							alSym("i64"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 12},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>="), alSym("r0"), alSym("vn")},
							[]any{alSym("u>="), alSym("r1"), alSym("vn")},
							[]any{alSym("u>="), alSym("r2"), alSym("vn")},
							[]any{alSym("u>="), alSym("r3"), alSym("vn")},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("x0"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r0"), 8, 0},
							},
							[]any{
								alSym("x1"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r1"), 8, 0},
							},
							[]any{
								alSym("x2"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r2"), 8, 0},
							},
							[]any{
								alSym("x3"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r3"), 8, 0},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("sbuf"),
							alSym("k"),
							4,
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("r0")},
						},
						[]any{
							alSym("set!"),
							alSym("k"),
							[]any{
								alSym("+"),
								alSym("k"),
								[]any{
									alSym("and"),
									[]any{alSym("select"), []any{alSym("f>="), alSym("x0"), alSym("lo")}, 1, 0},
									[]any{alSym("select"), []any{alSym("f<="), alSym("x0"), alSym("hi")}, 1, 0},
								},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("sbuf"),
							alSym("k"),
							4,
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("r1")},
						},
						[]any{
							alSym("set!"),
							alSym("k"),
							[]any{
								alSym("+"),
								alSym("k"),
								[]any{
									alSym("and"),
									[]any{alSym("select"), []any{alSym("f>="), alSym("x1"), alSym("lo")}, 1, 0},
									[]any{alSym("select"), []any{alSym("f<="), alSym("x1"), alSym("hi")}, 1, 0},
								},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("sbuf"),
							alSym("k"),
							4,
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("r2")},
						},
						[]any{
							alSym("set!"),
							alSym("k"),
							[]any{
								alSym("+"),
								alSym("k"),
								[]any{
									alSym("and"),
									[]any{alSym("select"), []any{alSym("f>="), alSym("x2"), alSym("lo")}, 1, 0},
									[]any{alSym("select"), []any{alSym("f<="), alSym("x2"), alSym("hi")}, 1, 0},
								},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("sbuf"),
							alSym("k"),
							4,
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("r3")},
						},
						[]any{
							alSym("set!"),
							alSym("k"),
							[]any{
								alSym("+"),
								alSym("k"),
								[]any{
									alSym("and"),
									[]any{alSym("select"), []any{alSym("f>="), alSym("x3"), alSym("lo")}, 1, 0},
									[]any{alSym("select"), []any{alSym("f<="), alSym("x3"), alSym("hi")}, 1, 0},
								},
							},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 4}},
					},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("j"), alSym("sn")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("r"),
							alSym("i64"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 0},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("r"), alSym("vn")},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("x"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r"), 8, 0},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("sbuf"),
							alSym("k"),
							4,
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("r")},
						},
						[]any{
							alSym("set!"),
							alSym("k"),
							[]any{
								alSym("+"),
								alSym("k"),
								[]any{
									alSym("and"),
									[]any{alSym("select"), []any{alSym("f>="), alSym("x"), alSym("lo")}, 1, 0},
									[]any{alSym("select"), []any{alSym("f<="), alSym("x"), alSym("hi")}, 1, 0},
								},
							},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("op"), 1},
			[]any{
				alSym("progn"),
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), alSym("lim4")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("r0"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 0},
								},
							},
							[]any{
								alSym("r1"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 4},
								},
							},
							[]any{
								alSym("r2"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 8},
								},
							},
							[]any{
								alSym("r3"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 12},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u>="), alSym("r0"), alSym("vn")},
								[]any{alSym("u>="), alSym("r1"), alSym("vn")},
								[]any{alSym("u>="), alSym("r2"), alSym("vn")},
								[]any{alSym("u>="), alSym("r3"), alSym("vn")},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("x0"),
									alSym("f64"),
									[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r0"), 8, 0},
								},
								[]any{
									alSym("x1"),
									alSym("f64"),
									[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r1"), 8, 0},
								},
								[]any{
									alSym("x2"),
									alSym("f64"),
									[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r2"), 8, 0},
								},
								[]any{
									alSym("x3"),
									alSym("f64"),
									[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r3"), 8, 0},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("sbuf"),
								alSym("k"),
								4,
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("r0")},
							},
							[]any{
								alSym("set!"),
								alSym("k"),
								[]any{
									alSym("+"),
									alSym("k"),
									[]any{alSym("select"), []any{alSym("f<"), alSym("x0"), alSym("hi")}, 1, 0},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("sbuf"),
								alSym("k"),
								4,
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("r1")},
							},
							[]any{
								alSym("set!"),
								alSym("k"),
								[]any{
									alSym("+"),
									alSym("k"),
									[]any{alSym("select"), []any{alSym("f<"), alSym("x1"), alSym("hi")}, 1, 0},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("sbuf"),
								alSym("k"),
								4,
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("r2")},
							},
							[]any{
								alSym("set!"),
								alSym("k"),
								[]any{
									alSym("+"),
									alSym("k"),
									[]any{alSym("select"), []any{alSym("f<"), alSym("x2"), alSym("hi")}, 1, 0},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("sbuf"),
								alSym("k"),
								4,
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("r3")},
							},
							[]any{
								alSym("set!"),
								alSym("k"),
								[]any{
									alSym("+"),
									alSym("k"),
									[]any{alSym("select"), []any{alSym("f<"), alSym("x3"), alSym("hi")}, 1, 0},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 4}},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), alSym("sn")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("r"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 0},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("r"), alSym("vn")},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("x"),
									alSym("f64"),
									[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r"), 8, 0},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("sbuf"),
								alSym("k"),
								4,
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("r")},
							},
							[]any{
								alSym("set!"),
								alSym("k"),
								[]any{
									alSym("+"),
									alSym("k"),
									[]any{alSym("select"), []any{alSym("f<"), alSym("x"), alSym("hi")}, 1, 0},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
					},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("j"), alSym("sn")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("r"),
							alSym("i64"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 0},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("r"), alSym("vn")},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("x"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r"), 8, 0},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("sbuf"),
							alSym("k"),
							4,
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("r")},
						},
						[]any{
							alSym("set!"),
							alSym("k"),
							[]any{
								alSym("+"),
								alSym("k"),
								[]any{alSym("select"), []any{alSym("f>"), alSym("x"), alSym("lo")}, 1, 0},
							},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
				},
			},
		},
	}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("k"), 2}},
			[]any{
				alSym("totb"),
				alSym("i64"),
				[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("nb")}, 7}, -8},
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
		[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("k")},
		[]any{
			alSym("if"),
			[]any{alSym(">"), alSym("nb"), 0},
			[]any{
				alSym("progn"),
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), []any{alSym("-"), alSym("totb"), 8}}},
					0,
					0,
				},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
					[]any{alSym("i64->ptr"), alSym("sbuf_i")},
					alSym("nb"),
				},
			},
		},
		[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
	}}}, []any{
		alSym("let"),
		[]any{
			[]any{
				alSym("vp0"),
				alSym("ptr"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11}},
			},
			[]any{
				alSym("sp0"),
				alSym("ptr"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("sel")}, 11}},
			},
			[]any{alSym("j"), alSym("i64"), 0},
			[]any{alSym("k_tot"), alSym("i64"), 0},
		},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("j"), alSym("sn")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("r"),
						alSym("i64"),
						[]any{
							alSym("sext"),
							alSym("i64"),
							[]any{alSym("loadx"), alSym("i32"), alSym("sp0"), alSym("j"), 4, 0},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("r"), alSym("vn")},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("x"),
							alSym("f64"),
							[]any{alSym("loadx"), alSym("f64"), alSym("vp0"), alSym("r"), 8, 0},
						},
					},
					[]any{
						alSym("set!"),
						alSym("k_tot"),
						[]any{
							alSym("+"),
							alSym("k_tot"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("op"), 0},
								[]any{
									alSym("and"),
									[]any{alSym("select"), []any{alSym("f>="), alSym("x"), alSym("lo")}, 1, 0},
									[]any{alSym("select"), []any{alSym("f<="), alSym("x"), alSym("hi")}, 1, 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("op"), 1},
									[]any{alSym("select"), []any{alSym("f<"), alSym("x"), alSym("hi")}, 1, 0},
									[]any{alSym("select"), []any{alSym("f>"), alSym("x"), alSym("lo")}, 1, 0},
								},
							},
						},
					},
				},
			},
			[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("k_tot"), 0},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p0"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
					[]any{alSym("pp0"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p0")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp0"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), 16, 8}, 184},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp0"), 8, 0},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p0"), 5}}},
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
						[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("k_tot"), 2}}, 7},
						-8,
					},
				},
				[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
				[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				[]any{
					alSym("vp"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11}},
				},
				[]any{
					alSym("sp"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("sel")}, 11}},
				},
				[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
				[]any{alSym("k"), alSym("i64"), 0},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("pp"),
				0,
				[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 184},
			},
			[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("k_tot")},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), []any{alSym("-"), alSym("totb"), 8}}},
				0,
				0,
			},
			[]any{alSym("set!"), alSym("j"), 0},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("j"), alSym("sn")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("r"),
							alSym("i64"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 0},
							},
						},
						[]any{
							alSym("x"),
							alSym("f64"),
							[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("r"), 8, 0},
						},
					},
					[]any{
						alSym("storex"),
						alSym("i32"),
						alSym("dp"),
						alSym("k"),
						4,
						0,
						[]any{alSym("trunc"), alSym("i32"), alSym("r")},
					},
					[]any{
						alSym("set!"),
						alSym("k"),
						[]any{
							alSym("+"),
							alSym("k"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("op"), 0},
								[]any{
									alSym("and"),
									[]any{alSym("select"), []any{alSym("f>="), alSym("x"), alSym("lo")}, 1, 0},
									[]any{alSym("select"), []any{alSym("f<="), alSym("x"), alSym("hi")}, 1, 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("op"), 1},
									[]any{alSym("select"), []any{alSym("f<"), alSym("x"), alSym("hi")}, 1, 0},
									[]any{alSym("select"), []any{alSym("f>"), alSym("x"), alSym("lo")}, 1, 0},
								},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("k"), alSym("k_tot")}, []any{alSym("break")}},
				},
				[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
			},
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
		},
	}}}}}}
}

// Part 14 of Group D packed vector routines: `rt_b_i32_vec_hist` .. `rt_b_f64_vec_scatter_add` (2 routines).
// local
func xaAirRtW1dPvecP14() any {
	return []any{[]any{
		alSym("routine"),
		"rt_b_i32_vec_hist",
		[]any{
			[]any{alSym("idx"), alSym("val")},
			[]any{alSym("lo_v"), alSym("val")},
			[]any{alSym("hi_v"), alSym("val")},
			[]any{alSym("nb_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				[]any{alSym("wlo"), alSym("i64"), []any{alSym("val->i64"), alSym("lo_v")}},
				[]any{alSym("whi"), alSym("i64"), []any{alSym("val->i64"), alSym("hi_v")}},
				[]any{alSym("wnb"), alSym("i64"), []any{alSym("val->i64"), alSym("nb_v")}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 5},
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, -5},
							248,
						},
						184,
					},
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("wi")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wlo"), 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("whi"), 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("wnb"), 7}, 0},
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, 3},
					},
					[]any{alSym("lo"), alSym("i64"), []any{alSym("sar"), alSym("wlo"), 3}},
					[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("whi"), 3}},
					[]any{alSym("nb"), alSym("i64"), []any{alSym("sar"), alSym("wnb"), 3}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("lo"), 0},
						[]any{alSym("<"), alSym("hi"), alSym("lo")},
						[]any{alSym(">"), alSym("hi"), alSym("n")},
						[]any{alSym("<"), alSym("nb"), 0},
						[]any{alSym(">"), alSym("nb"), 1048576},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{
							alSym("+"),
							[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("-"), alSym("hi"), alSym("lo")}, 5}},
							[]any{alSym("shr"), alSym("nb"), 3},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("nb"), 3}}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 136},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("nb")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nb"), 0},
						[]any{
							alSym("memset"),
							alSym("dp"),
							[]any{alSym("trunc"), alSym("i8"), 0},
							[]any{alSym("shl"), alSym("nb"), 3},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ip"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("idx")}, 11}},
							},
							[]any{alSym("i"), alSym("i64"), alSym("lo")},
							[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("hi"), 3}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("lim4")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("g0"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ip"), alSym("i"), 4, 0},
										},
									},
									[]any{
										alSym("g1"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ip"), alSym("i"), 4, 4},
										},
									},
									[]any{
										alSym("g2"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ip"), alSym("i"), 4, 8},
										},
									},
									[]any{
										alSym("g3"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ip"), alSym("i"), 4, 12},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("g0"), alSym("nb")},
									[]any{
										alSym("storex"),
										alSym("i64"),
										alSym("dp"),
										alSym("g0"),
										8,
										0,
										[]any{alSym("+"), []any{alSym("loadx"), alSym("i64"), alSym("dp"), alSym("g0"), 8, 0}, 1},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("g1"), alSym("nb")},
									[]any{
										alSym("storex"),
										alSym("i64"),
										alSym("dp"),
										alSym("g1"),
										8,
										0,
										[]any{alSym("+"), []any{alSym("loadx"), alSym("i64"), alSym("dp"), alSym("g1"), 8, 0}, 1},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("g2"), alSym("nb")},
									[]any{
										alSym("storex"),
										alSym("i64"),
										alSym("dp"),
										alSym("g2"),
										8,
										0,
										[]any{alSym("+"), []any{alSym("loadx"), alSym("i64"), alSym("dp"), alSym("g2"), 8, 0}, 1},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("g3"), alSym("nb")},
									[]any{
										alSym("storex"),
										alSym("i64"),
										alSym("dp"),
										alSym("g3"),
										8,
										0,
										[]any{alSym("+"), []any{alSym("loadx"), alSym("i64"), alSym("dp"), alSym("g3"), 8, 0}, 1},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("hi")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("g"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ip"), alSym("i"), 4, 0},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("g"), alSym("nb")},
									[]any{
										alSym("storex"),
										alSym("i64"),
										alSym("dp"),
										alSym("g"),
										8,
										0,
										[]any{alSym("+"), []any{alSym("loadx"), alSym("i64"), alSym("dp"), alSym("g"), 8, 0}, 1},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_f64_vec_scatter_add",
		[]any{
			[]any{alSym("idx"), alSym("val")},
			[]any{alSym("vals"), alSym("val")},
			[]any{alSym("lo_v"), alSym("val")},
			[]any{alSym("hi_v"), alSym("val")},
			[]any{alSym("nb_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("vals")}},
				[]any{alSym("wlo"), alSym("i64"), []any{alSym("val->i64"), alSym("lo_v")}},
				[]any{alSym("whi"), alSym("i64"), []any{alSym("val->i64"), alSym("hi_v")}},
				[]any{alSym("wnb"), alSym("i64"), []any{alSym("val->i64"), alSym("nb_v")}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 5},
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, -5},
							248,
						},
						184,
					},
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("wi")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, -5},
							248,
						},
						56,
					},
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("wv")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wlo"), 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("whi"), 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("wnb"), 7}, 0},
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("ni"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, 3},
					},
					[]any{
						alSym("nv"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, 3},
					},
					[]any{alSym("lo"), alSym("i64"), []any{alSym("sar"), alSym("wlo"), 3}},
					[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("whi"), 3}},
					[]any{alSym("nb"), alSym("i64"), []any{alSym("sar"), alSym("wnb"), 3}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("lo"), 0},
						[]any{alSym("<"), alSym("hi"), alSym("lo")},
						[]any{alSym(">"), alSym("hi"), alSym("ni")},
						[]any{alSym(">"), alSym("hi"), alSym("nv")},
						[]any{alSym("<"), alSym("nb"), 0},
						[]any{alSym(">"), alSym("nb"), 1048576},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{
							alSym("+"),
							[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("-"), alSym("hi"), alSym("lo")}, 5}},
							[]any{alSym("shr"), alSym("nb"), 3},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("nb"), 3}}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("nb")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nb"), 0},
						[]any{
							alSym("memset"),
							alSym("dp"),
							[]any{alSym("trunc"), alSym("i8"), 0},
							[]any{alSym("shl"), alSym("nb"), 3},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ip"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("idx")}, 11}},
							},
							[]any{
								alSym("vp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("vals")}, 11}},
							},
							[]any{alSym("i"), alSym("i64"), alSym("lo")},
							[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("hi"), 3}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("lim4")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("g0"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ip"), alSym("i"), 4, 0},
										},
									},
									[]any{
										alSym("g1"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ip"), alSym("i"), 4, 4},
										},
									},
									[]any{
										alSym("g2"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ip"), alSym("i"), 4, 8},
										},
									},
									[]any{
										alSym("g3"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ip"), alSym("i"), 4, 12},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("g0"), alSym("nb")},
									[]any{
										alSym("storex"),
										alSym("f64"),
										alSym("dp"),
										alSym("g0"),
										8,
										0,
										[]any{
											alSym("fadd"),
											[]any{alSym("loadx"), alSym("f64"), alSym("dp"), alSym("g0"), 8, 0},
											[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("i"), 8, 0},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("g1"), alSym("nb")},
									[]any{
										alSym("storex"),
										alSym("f64"),
										alSym("dp"),
										alSym("g1"),
										8,
										0,
										[]any{
											alSym("fadd"),
											[]any{alSym("loadx"), alSym("f64"), alSym("dp"), alSym("g1"), 8, 0},
											[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("i"), 8, 8},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("g2"), alSym("nb")},
									[]any{
										alSym("storex"),
										alSym("f64"),
										alSym("dp"),
										alSym("g2"),
										8,
										0,
										[]any{
											alSym("fadd"),
											[]any{alSym("loadx"), alSym("f64"), alSym("dp"), alSym("g2"), 8, 0},
											[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("i"), 8, 16},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("g3"), alSym("nb")},
									[]any{
										alSym("storex"),
										alSym("f64"),
										alSym("dp"),
										alSym("g3"),
										8,
										0,
										[]any{
											alSym("fadd"),
											[]any{alSym("loadx"), alSym("f64"), alSym("dp"), alSym("g3"), 8, 0},
											[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("i"), 8, 24},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("hi")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("g"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ip"), alSym("i"), 4, 0},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("g"), alSym("nb")},
									[]any{
										alSym("storex"),
										alSym("f64"),
										alSym("dp"),
										alSym("g"),
										8,
										0,
										[]any{
											alSym("fadd"),
											[]any{alSym("loadx"), alSym("f64"), alSym("dp"), alSym("g"), 8, 0},
											[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("i"), 8, 0},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
	}}
}

// Part 15 of Group D packed vector routines: `rt_b_i64_vec_radix_part8` .. `rt_b_i64_vec_radix_part8` (1 routines).
// local
func xaAirRtW1dPvecP15() any {
	return []any{[]any{alSym("routine"), "rt_b_i64_vec_radix_part8", []any{
		[]any{alSym("keys"), alSym("val")},
		[]any{alSym("vals"), alSym("val")},
		[]any{alSym("lo_v"), alSym("val")},
		[]any{alSym("hi_v"), alSym("val")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("let"), []any{
		[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("keys")}},
		[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("vals")}},
		[]any{alSym("wlo"), alSym("i64"), []any{alSym("val->i64"), alSym("lo_v")}},
		[]any{alSym("whi"), alSym("i64"), []any{alSym("val->i64"), alSym("hi_v")}},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wk")}, -5},
					248,
				},
				136,
			},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("wk")},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, -5},
					248,
				},
				56,
			},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("wv")},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wlo"), 7}, 0},
			[]any{alSym("!="), []any{alSym("and"), alSym("whi"), 7}, 0},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
	}, []any{alSym("let"), []any{
		[]any{
			alSym("nk"),
			alSym("i64"),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wk")}, 3},
		},
		[]any{
			alSym("nv"),
			alSym("i64"),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, 3},
		},
		[]any{alSym("lo"), alSym("i64"), []any{alSym("sar"), alSym("wlo"), 3}},
		[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("whi"), 3}},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("<"), alSym("lo"), 0},
			[]any{alSym("<"), alSym("hi"), alSym("lo")},
			[]any{alSym(">"), alSym("hi"), alSym("nk")},
			[]any{alSym(">"), alSym("hi"), alSym("nv")},
			[]any{alSym(">"), []any{alSym("-"), alSym("hi"), alSym("lo")}, 8388608},
		},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{alSym("let"), []any{[]any{alSym("n"), alSym("i64"), []any{alSym("-"), alSym("hi"), alSym("lo")}}}, []any{
		alSym("if"),
		[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		[]any{
			alSym("call-void"),
			"rt_w1d_sb_charge",
			[]any{alSym("+"), 1, []any{alSym("shr"), alSym("n"), 4}},
		},
	}, []any{
		alSym("let"),
		[]any{
			[]any{alSym("cnts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 64}}},
			[]any{alSym("cur_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 64}}},
		},
		[]any{
			alSym("memset"),
			[]any{alSym("i64->ptr"), alSym("cnts_i")},
			[]any{alSym("trunc"), alSym("i8"), 0},
			64,
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("kp0"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("keys")}, 11}},
				},
				[]any{alSym("cnts0"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cnts_i")}},
				[]any{alSym("i"), alSym("i64"), alSym("lo")},
				[]any{alSym("lim2"), alSym("i64"), []any{alSym("-"), alSym("hi"), 1}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("lim2")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("k0"),
							alSym("i64"),
							[]any{alSym("loadx"), alSym("i64"), alSym("kp0"), alSym("i"), 8, 0},
						},
						[]any{
							alSym("k1"),
							alSym("i64"),
							[]any{alSym("loadx"), alSym("i64"), alSym("kp0"), alSym("i"), 8, 8},
						},
						[]any{
							alSym("b0"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{
									alSym("*"),
									[]any{alSym("xor"), alSym("k0"), []any{alSym("shr"), alSym("k0"), 32}},
									-7046029254386353131,
								},
								61,
							},
						},
						[]any{
							alSym("b1"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{
									alSym("*"),
									[]any{alSym("xor"), alSym("k1"), []any{alSym("shr"), alSym("k1"), 32}},
									-7046029254386353131,
								},
								61,
							},
						},
					},
					[]any{
						alSym("storex"),
						alSym("i64"),
						alSym("cnts0"),
						alSym("b0"),
						8,
						0,
						[]any{alSym("+"), []any{alSym("loadx"), alSym("i64"), alSym("cnts0"), alSym("b0"), 8, 0}, 1},
					},
					[]any{
						alSym("storex"),
						alSym("i64"),
						alSym("cnts0"),
						alSym("b1"),
						8,
						0,
						[]any{alSym("+"), []any{alSym("loadx"), alSym("i64"), alSym("cnts0"), alSym("b1"), 8, 0}, 1},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 2}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("i"), alSym("hi")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("k"),
							alSym("i64"),
							[]any{alSym("loadx"), alSym("i64"), alSym("kp0"), alSym("i"), 8, 0},
						},
						[]any{
							alSym("b"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{
									alSym("*"),
									[]any{alSym("xor"), alSym("k"), []any{alSym("shr"), alSym("k"), 32}},
									-7046029254386353131,
								},
								61,
							},
						},
					},
					[]any{
						alSym("storex"),
						alSym("i64"),
						alSym("cnts0"),
						alSym("b"),
						8,
						0,
						[]any{alSym("+"), []any{alSym("loadx"), alSym("i64"), alSym("cnts0"), alSym("b"), 8, 0}, 1},
					},
				},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("po"), alSym("i64"), []any{alSym("call"), "rt_alloc", 88}},
				[]any{alSym("ppo"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("po")}},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("ppo"),
				0,
				[]any{alSym("or"), []any{alSym("shl"), 88, 8}, 136},
			},
			[]any{alSym("store"), alSym("i64"), alSym("ppo"), 8, 9},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("offs_v"),
						alSym("val"),
						[]any{alSym("i64->val"), []any{alSym("or"), alSym("po"), 5}},
					},
					[]any{alSym("tot_b"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("acc"), alSym("i64"), 0},
						[]any{alSym("cnts1"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cnts_i")}},
						[]any{alSym("cur1"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_i")}},
						[]any{alSym("b"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("b"), 8},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("po"), 16}},
							alSym("b"),
							8,
							0,
							alSym("acc"),
						},
						[]any{alSym("storex"), alSym("i64"), alSym("cur1"), alSym("b"), 8, 0, alSym("acc")},
						[]any{
							alSym("set!"),
							alSym("acc"),
							[]any{
								alSym("+"),
								alSym("acc"),
								[]any{alSym("loadx"), alSym("i64"), alSym("cnts1"), alSym("b"), 8, 0},
							},
						},
						[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), 1}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("po"), 16}},
						64,
						alSym("acc"),
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("pk"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("tot_b")}},
						[]any{alSym("ppk"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pk")}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("ppk"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("tot_b"), 8}, 136},
					},
					[]any{alSym("store"), alSym("i64"), alSym("ppk"), 8, alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("pks_v"),
								alSym("val"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("pk"), 5}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("pv"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("tot_b")}},
								[]any{alSym("ppv"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pv")}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("ppv"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("tot_b"), 8}, 56},
							},
							[]any{alSym("store"), alSym("i64"), alSym("ppv"), 8, alSym("n")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("pvs_v"),
										alSym("val"),
										[]any{alSym("i64->val"), []any{alSym("or"), alSym("pv"), 5}},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("kp"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("keys")}, 11}},
										},
										[]any{
											alSym("vp"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("vals")}, 11}},
										},
										[]any{
											alSym("dk"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("pks_v")}, 11}},
										},
										[]any{
											alSym("dv"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("pvs_v")}, 11}},
										},
										[]any{alSym("cur2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_i")}},
										[]any{alSym("i"), alSym("i64"), alSym("lo")},
										[]any{alSym("lim2"), alSym("i64"), []any{alSym("-"), alSym("hi"), 1}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("lim2")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("k0"), alSym("i64"), []any{alSym("loadx"), alSym("i64"), alSym("kp"), alSym("i"), 8, 0}},
												[]any{alSym("k1"), alSym("i64"), []any{alSym("loadx"), alSym("i64"), alSym("kp"), alSym("i"), 8, 8}},
												[]any{alSym("v0"), alSym("f64"), []any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("i"), 8, 0}},
												[]any{alSym("v1"), alSym("f64"), []any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("i"), 8, 8}},
												[]any{alSym("b0"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), []any{alSym("xor"), alSym("k0"), []any{alSym("shr"), alSym("k0"), 32}}, -7046029254386353131}, 61}},
												[]any{alSym("b1"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), []any{alSym("xor"), alSym("k1"), []any{alSym("shr"), alSym("k1"), 32}}, -7046029254386353131}, 61}},
												[]any{alSym("p0"), alSym("i64"), []any{alSym("loadx"), alSym("i64"), alSym("cur2"), alSym("b0"), 8, 0}},
											},
											[]any{
												alSym("storex"),
												alSym("i64"),
												alSym("cur2"),
												alSym("b0"),
												8,
												0,
												[]any{alSym("+"), alSym("p0"), 1},
											},
											[]any{alSym("storex"), alSym("i64"), alSym("dk"), alSym("p0"), 8, 0, alSym("k0")},
											[]any{alSym("storex"), alSym("f64"), alSym("dv"), alSym("p0"), 8, 0, alSym("v0")},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("p1"), alSym("i64"), []any{alSym("loadx"), alSym("i64"), alSym("cur2"), alSym("b1"), 8, 0}}},
												[]any{alSym("storex"), alSym("i64"), alSym("cur2"), alSym("b1"), 8, 0, []any{alSym("+"), alSym("p1"), 1}},
												[]any{alSym("storex"), alSym("i64"), alSym("dk"), alSym("p1"), 8, 0, alSym("k1")},
												[]any{alSym("storex"), alSym("f64"), alSym("dv"), alSym("p1"), 8, 0, alSym("v1")},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 2}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("i"), alSym("hi")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("k"), alSym("i64"), []any{alSym("loadx"), alSym("i64"), alSym("kp"), alSym("i"), 8, 0}},
												[]any{alSym("b"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), []any{alSym("xor"), alSym("k"), []any{alSym("shr"), alSym("k"), 32}}, -7046029254386353131}, 61}},
												[]any{alSym("pos"), alSym("i64"), []any{alSym("loadx"), alSym("i64"), alSym("cur2"), alSym("b"), 8, 0}},
											},
											[]any{
												alSym("storex"),
												alSym("i64"),
												alSym("cur2"),
												alSym("b"),
												8,
												0,
												[]any{alSym("+"), alSym("pos"), 1},
											},
											[]any{alSym("storex"), alSym("i64"), alSym("dk"), alSym("pos"), 8, 0, alSym("k")},
											[]any{
												alSym("storex"),
												alSym("f64"),
												alSym("dv"),
												alSym("pos"),
												8,
												0,
												[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("i"), 8, 0},
											},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("tail_v"),
											alSym("val"),
											[]any{alSym("call"), "rt_b_cons", alSym("pks_v"), alSym("pvs_v")},
										},
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("offs_v"), alSym("tail_v")}},
								},
							},
						},
					},
				},
			},
		},
	}}}}}}
}

// Part 16 of Group D packed vector routines: `rt_b_i32_vec_pack_cond` .. `rt_b_i64_vec_count_distinct_sel` (3 routines).
// local
func xaAirRtW1dPvecP16() any {
	return []any{[]any{
		alSym("routine"),
		"rt_b_i32_vec_pack_cond",
		[]any{
			[]any{alSym("a"), alSym("val")},
			[]any{alSym("b"), alSym("val")},
			[]any{alSym("sh_v"), alSym("val")},
			[]any{alSym("cv"), alSym("val")},
			[]any{alSym("lo_v"), alSym("val")},
			[]any{alSym("hi_v"), alSym("val")},
			[]any{alSym("disc_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
				[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				[]any{alSym("wc"), alSym("i64"), []any{alSym("val->i64"), alSym("cv")}},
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
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, -5},
							248,
						},
						184,
					},
					[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, -5},
							248,
						},
						184,
					},
					[]any{alSym("!="), []any{alSym("and"), alSym("wc"), 7}, 5},
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wc")}, -5},
							248,
						},
						184,
					},
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("wa")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wsh"), alSym("i64"), []any{alSym("val->i64"), alSym("sh_v")}},
					[]any{alSym("wlo"), alSym("i64"), []any{alSym("val->i64"), alSym("lo_v")}},
					[]any{alSym("whi"), alSym("i64"), []any{alSym("val->i64"), alSym("hi_v")}},
					[]any{alSym("wds"), alSym("i64"), []any{alSym("val->i64"), alSym("disc_v")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wsh"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wlo"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("whi"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wds"), 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 3},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 3},
						},
						[]any{
							alSym("nc"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wc")}, 3},
						},
						[]any{alSym("sh"), alSym("i64"), []any{alSym("sar"), alSym("wsh"), 3}},
						[]any{alSym("mn"), alSym("i64"), []any{alSym("sar"), alSym("wlo"), 3}},
						[]any{alSym("mx"), alSym("i64"), []any{alSym("sar"), alSym("whi"), 3}},
						[]any{alSym("disc"), alSym("i64"), []any{alSym("sar"), alSym("wds"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), alSym("n"), alSym("nb")},
							[]any{alSym("!="), alSym("n"), alSym("nc")},
							[]any{alSym("<"), alSym("sh"), 0},
							[]any{alSym(">"), alSym("sh"), 30},
							[]any{alSym(">"), alSym("mn"), alSym("mx")},
							[]any{alSym("<"), alSym("disc"), -2147483648},
							[]any{alSym(">"), alSym("disc"), 2147483647},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("n"), 5}},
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
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{
								alSym("ap"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11}},
							},
							[]any{
								alSym("bp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11}},
							},
							[]any{
								alSym("cp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("cv")}, 11}},
							},
							[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
							[]any{alSym("span"), alSym("i64"), []any{alSym("-"), alSym("mx"), alSym("mn")}},
							[]any{alSym("bmask"), alSym("i64"), []any{alSym("-"), []any{alSym("shl"), 1, alSym("sh")}, 1}},
							[]any{alSym("alim"), alSym("i64"), []any{alSym("shl"), 1, []any{alSym("-"), 31, alSym("sh")}}},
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
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), []any{alSym("-"), alSym("totb"), 8}}},
								0,
								0,
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("cp"), alSym("i"), 4, 0},
										},
									},
									[]any{
										alSym("av"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("ap"), alSym("i"), 4, 0},
										},
									},
									[]any{
										alSym("bv"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("bp"), alSym("i"), 4, 0},
										},
									},
									[]any{
										alSym("in_r"),
										alSym("i64"),
										[]any{
											alSym("select"),
											[]any{alSym("u<="), []any{alSym("-"), alSym("c"), alSym("mn")}, alSym("span")},
											1,
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("in_r"), 0},
										[]any{
											alSym("or"),
											[]any{alSym("u>="), alSym("av"), alSym("alim")},
											[]any{alSym("u>"), alSym("bv"), alSym("bmask")},
										},
									},
									[]any{alSym("tailcall"), "rt_prim_oob_val"},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("pk"),
											alSym("i64"),
											[]any{
												alSym("or"),
												[]any{alSym("shl"), alSym("av"), alSym("sh")},
												[]any{alSym("and"), alSym("bv"), alSym("bmask")},
											},
										},
										[]any{
											alSym("outv"),
											alSym("i64"),
											[]any{alSym("select"), []any{alSym("!="), alSym("in_r"), 0}, alSym("pk"), alSym("disc")},
										},
									},
									[]any{
										alSym("storex"),
										alSym("i32"),
										alSym("dp"),
										alSym("i"),
										4,
										0,
										[]any{alSym("trunc"), alSym("i32"), alSym("outv")},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w1d_cdist_run",
		[]any{
			[]any{alSym("kp"), alSym("ptr")},
			[]any{alSym("sp"), alSym("ptr")},
			[]any{alSym("hkp"), alSym("ptr")},
			[]any{alSym("j_in"), alSym("i64")},
			[]any{alSym("ctx"), alSym("ptr")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("j"), alSym("i64"), alSym("j_in")},
				[]any{alSym("nk"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 0}},
				[]any{alSym("ns"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 8}},
				[]any{alSym("mask"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 16}},
				[]any{alSym("salt"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 24}},
				[]any{alSym("used"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 32}},
				[]any{
					alSym("lim"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("mask"), 33554431},
						[]any{alSym("+"), alSym("mask"), 2},
						[]any{alSym("+"), []any{alSym("shr"), alSym("mask"), 1}, 1},
					},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("j"), alSym("ns")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("r"),
							alSym("i64"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 0},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("u>="), alSym("r"), alSym("nk")}, []any{alSym("ret"), -1}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("k"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), alSym("kp"), alSym("r"), 8, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("k"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 40, 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("x0"), alSym("i64"), []any{alSym("xor"), alSym("k"), alSym("salt")}},
									[]any{
										alSym("h"),
										alSym("i64"),
										[]any{
											alSym("*"),
											[]any{alSym("xor"), alSym("x0"), []any{alSym("shr"), alSym("x0"), 32}},
											-7046029254386353131,
										},
									},
									[]any{
										alSym("s"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("shr"), alSym("h"), 32}, alSym("mask")},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("=="), 0, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ek"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i64"), alSym("hkp"), alSym("s"), 8, 0},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("ek"), alSym("k")}, []any{alSym("break")}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("ek"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("storex"), alSym("i64"), alSym("hkp"), alSym("s"), 8, 0, alSym("k")},
												[]any{alSym("set!"), alSym("used"), []any{alSym("+"), alSym("used"), 1}},
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("used"), alSym("lim")},
													[]any{
														alSym("progn"),
														[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("used")},
														[]any{alSym("ret"), []any{alSym("+"), alSym("j"), 1}},
													},
												},
												[]any{alSym("break")},
											},
										},
										[]any{
											alSym("set!"),
											alSym("s"),
											[]any{alSym("and"), []any{alSym("+"), alSym("s"), 1}, alSym("mask")},
										},
									},
								},
							},
						},
					},
				},
				[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
			},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("used")},
			[]any{alSym("ret"), alSym("j")},
		},
	}, []any{
		alSym("routine"),
		"rt_b_i64_vec_count_distinct_sel",
		[]any{[]any{alSym("keys"), alSym("val")}, []any{alSym("sel"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("keys")}},
				[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("sel")}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 5},
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wk")}, -5},
							248,
						},
						136,
					},
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("wk")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, -5},
							248,
						},
						184,
					},
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("ws")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("nk"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wk")}, 3},
					},
					[]any{
						alSym("ns"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("ns"), 4}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ns"), 0},
					[]any{alSym("ret"), []any{alSym("fix-word"), 0}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("cap"), alSym("i64"), 1024},
						[]any{
							alSym("cmax"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym(">"), alSym("ns"), 262144}, 1048576, 8192},
						},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("cap"), alSym("cmax")},
							[]any{alSym("<"), alSym("cap"), []any{alSym("+"), alSym("ns"), alSym("ns")}},
						},
						[]any{alSym("set!"), alSym("cap"), []any{alSym("shl"), alSym("cap"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hk"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_b_i64_vec_make",
									[]any{alSym("fix-word"), []any{alSym("shl"), alSym("cap"), 3}},
									[]any{alSym("fix-word"), 0},
								},
							},
							[]any{alSym("ctx_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 48}}},
							[]any{alSym("salt"), alSym("i64"), alSym("ctx_i")},
							[]any{alSym("used"), alSym("i64"), 0},
							[]any{alSym("j"), alSym("i64"), 0},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 0, alSym("nk")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 8, alSym("ns")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 24, alSym("salt")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 32, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 40, 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), alSym("ns")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("ctx_i")},
								16,
								[]any{alSym("-"), alSym("cap"), 1},
							},
							[]any{
								alSym("set!"),
								alSym("j"),
								[]any{
									alSym("call"),
									"rt_w1d_cdist_run",
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("keys")}, 11}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("sel")}, 11}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("hk")}, 11}},
									alSym("j"),
									[]any{alSym("i64->ptr"), alSym("ctx_i")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("j"), 0},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("set!"),
								alSym("used"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 32},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("<"), alSym("j"), alSym("ns")},
									[]any{alSym("<"), alSym("cap"), 33554432},
									[]any{alSym(">="), []any{alSym("shl"), alSym("used"), 1}, alSym("cap")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ncap"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("<"), alSym("cap"), 16777216},
													[]any{
														alSym(">"),
														[]any{alSym("udiv"), []any{alSym("*"), alSym("used"), alSym("ns")}, alSym("j")},
														alSym("cap"),
													},
												},
												[]any{alSym("shl"), alSym("cap"), 2},
												[]any{alSym("shl"), alSym("cap"), 1},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
										[]any{
											alSym("call-void"),
											"rt_w1d_sb_charge",
											[]any{alSym("+"), 1, []any{alSym("shr"), alSym("ncap"), 3}},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("nmask"), alSym("i64"), []any{alSym("-"), alSym("ncap"), 1}},
											[]any{
												alSym("nhk"),
												alSym("val"),
												[]any{
													alSym("call"),
													"rt_b_i64_vec_make",
													[]any{alSym("fix-word"), []any{alSym("shl"), alSym("ncap"), 3}},
													[]any{alSym("fix-word"), 0},
												},
											},
											[]any{
												alSym("nhkp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("nhk")}, 11}},
											},
											[]any{
												alSym("ohkp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("hk")}, 11}},
											},
											[]any{alSym("p"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("p"), alSym("cap")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("ek"),
														alSym("i64"),
														[]any{alSym("loadx"), alSym("i64"), alSym("ohkp"), alSym("p"), 8, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("ek"), 0},
													[]any{
														alSym("let*"),
														[]any{
															[]any{alSym("ex0"), alSym("i64"), []any{alSym("xor"), alSym("ek"), alSym("salt")}},
															[]any{
																alSym("eh"),
																alSym("i64"),
																[]any{alSym("*"), []any{alSym("xor"), alSym("ex0"), []any{alSym("shr"), alSym("ex0"), 32}}, -7046029254386353131},
															},
															[]any{
																alSym("es"),
																alSym("i64"),
																[]any{alSym("and"), []any{alSym("shr"), alSym("eh"), 32}, alSym("nmask")},
															},
														},
														[]any{
															alSym("while"),
															[]any{alSym("!="), []any{alSym("loadx"), alSym("i64"), alSym("nhkp"), alSym("es"), 8, 0}, 0},
															[]any{
																alSym("set!"),
																alSym("es"),
																[]any{alSym("and"), []any{alSym("+"), alSym("es"), 1}, alSym("nmask")},
															},
														},
														[]any{alSym("storex"), alSym("i64"), alSym("nhkp"), alSym("es"), 8, 0, alSym("ek")},
													},
												},
											},
											[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
										},
										[]any{alSym("set!"), alSym("hk"), alSym("nhk")},
										[]any{alSym("set!"), alSym("cap"), alSym("ncap")},
									},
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
										alSym("+"),
										alSym("used"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 40},
									},
									3,
								},
							},
						},
					},
				},
			},
		},
	}}
}

// Part 17 of Group D packed vector routines: `rt_w1d_hash_sum_run` .. `rt_b_i64_vec_hash_sum` (2 routines).
// local
func xaAirRtW1dPvecP17() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1d_hash_sum_run",
		[]any{
			[]any{alSym("kp"), alSym("ptr")},
			[]any{alSym("vp"), alSym("ptr")},
			[]any{alSym("hkp"), alSym("ptr")},
			[]any{alSym("hsp"), alSym("ptr")},
			[]any{alSym("i_in"), alSym("i64")},
			[]any{alSym("ctx"), alSym("ptr")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("i"), alSym("i64"), alSym("i_in")},
				[]any{alSym("hi"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 0}},
				[]any{alSym("mask"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 8}},
				[]any{alSym("salt"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 16}},
				[]any{alSym("used"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 24}},
				[]any{
					alSym("lim"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("mask"), 33554431},
						[]any{alSym("+"), alSym("mask"), 2},
						[]any{alSym("+"), []any{alSym("shr"), alSym("mask"), 1}, 1},
					},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("hi")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("k"),
							alSym("i64"),
							[]any{alSym("loadx"), alSym("i64"), alSym("kp"), alSym("i"), 8, 0},
						},
						[]any{
							alSym("xv"),
							alSym("f64"),
							[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("i"), 8, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("k"), 0},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("ctx"), 32}, 0},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, 1},
								[]any{alSym("store"), alSym("f64"), alSym("ctx"), 40, alSym("xv")},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("ctx"),
								40,
								[]any{alSym("fadd"), []any{alSym("load"), alSym("f64"), alSym("ctx"), 40}, alSym("xv")},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("x0"), alSym("i64"), []any{alSym("xor"), alSym("k"), alSym("salt")}},
								[]any{
									alSym("h"),
									alSym("i64"),
									[]any{
										alSym("*"),
										[]any{alSym("xor"), alSym("x0"), []any{alSym("shr"), alSym("x0"), 32}},
										-7046029254386353131,
									},
								},
								[]any{
									alSym("s"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("shr"), alSym("h"), 32}, alSym("mask")},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 0, 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ek"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), alSym("hkp"), alSym("s"), 8, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("ek"), alSym("k")},
										[]any{
											alSym("progn"),
											[]any{
												alSym("storex"),
												alSym("f64"),
												alSym("hsp"),
												alSym("s"),
												8,
												0,
												[]any{
													alSym("fadd"),
													[]any{alSym("loadx"), alSym("f64"), alSym("hsp"), alSym("s"), 8, 0},
													alSym("xv"),
												},
											},
											[]any{alSym("break")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("ek"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("storex"), alSym("i64"), alSym("hkp"), alSym("s"), 8, 0, alSym("k")},
											[]any{alSym("storex"), alSym("f64"), alSym("hsp"), alSym("s"), 8, 0, alSym("xv")},
											[]any{alSym("set!"), alSym("used"), []any{alSym("+"), alSym("used"), 1}},
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("used"), alSym("lim")},
												[]any{
													alSym("progn"),
													[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("used")},
													[]any{alSym("ret"), []any{alSym("+"), alSym("i"), 1}},
												},
											},
											[]any{alSym("break")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("s"),
										[]any{alSym("and"), []any{alSym("+"), alSym("s"), 1}, alSym("mask")},
									},
								},
							},
						},
					},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("used")},
			[]any{alSym("ret"), alSym("i")},
		},
	}, []any{alSym("routine"), "rt_b_i64_vec_hash_sum", []any{
		[]any{alSym("keys"), alSym("val")},
		[]any{alSym("vals"), alSym("val")},
		[]any{alSym("lo_v"), alSym("val")},
		[]any{alSym("hi_v"), alSym("val")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("let"), []any{
		[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("keys")}},
		[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("vals")}},
		[]any{alSym("wlo"), alSym("i64"), []any{alSym("val->i64"), alSym("lo_v")}},
		[]any{alSym("whi"), alSym("i64"), []any{alSym("val->i64"), alSym("hi_v")}},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wk")}, -5},
					248,
				},
				136,
			},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("wk")},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, -5},
					248,
				},
				56,
			},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("wv")},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wlo"), 7}, 0},
			[]any{alSym("!="), []any{alSym("and"), alSym("whi"), 7}, 0},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
	}, []any{alSym("let"), []any{
		[]any{
			alSym("nk"),
			alSym("i64"),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wk")}, 3},
		},
		[]any{
			alSym("nv"),
			alSym("i64"),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, 3},
		},
		[]any{alSym("lo"), alSym("i64"), []any{alSym("sar"), alSym("wlo"), 3}},
		[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("whi"), 3}},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("<"), alSym("lo"), 0},
			[]any{alSym("<"), alSym("hi"), alSym("lo")},
			[]any{alSym(">"), alSym("hi"), alSym("nk")},
			[]any{alSym(">"), alSym("hi"), alSym("nv")},
		},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{alSym("let"), []any{[]any{alSym("n"), alSym("i64"), []any{alSym("-"), alSym("hi"), alSym("lo")}}}, []any{
		alSym("if"),
		[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		[]any{
			alSym("call-void"),
			"rt_w1d_sb_charge",
			[]any{alSym("+"), 1, []any{alSym("shr"), alSym("n"), 4}},
		},
	}, []any{alSym("let"), []any{
		[]any{alSym("cap"), alSym("i64"), 1024},
		[]any{
			alSym("cmax"),
			alSym("i64"),
			[]any{alSym("if"), []any{alSym(">"), alSym("n"), 262144}, 524288, 8192},
		},
	}, []any{
		alSym("while"),
		[]any{
			alSym("and"),
			[]any{alSym("<"), alSym("cap"), alSym("cmax")},
			[]any{alSym("<"), alSym("cap"), alSym("n")},
		},
		[]any{alSym("set!"), alSym("cap"), []any{alSym("shl"), alSym("cap"), 1}},
	}, []any{alSym("let*"), []any{
		[]any{
			alSym("hk"),
			alSym("val"),
			[]any{
				alSym("call"),
				"rt_b_i64_vec_make",
				[]any{alSym("fix-word"), []any{alSym("shl"), alSym("cap"), 3}},
				[]any{alSym("fix-word"), 0},
			},
		},
		[]any{alSym("htot"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("cap"), 3}}},
		[]any{alSym("hsp0"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("htot")}},
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), alSym("hsp0")},
		0,
		[]any{alSym("or"), []any{alSym("shl"), alSym("htot"), 8}, 56},
	}, []any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hsp0")}, 8, alSym("cap")}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("hs"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hsp0"), 5}}},
			[]any{alSym("ctx_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 48}}},
			[]any{alSym("salt"), alSym("i64"), alSym("ctx_i")},
			[]any{alSym("used"), alSym("i64"), 0},
			[]any{alSym("i"), alSym("i64"), alSym("lo")},
		},
		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 0, alSym("hi")},
		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 16, alSym("salt")},
		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 24, 0},
		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 32, 0},
		[]any{
			alSym("store"),
			alSym("f64"),
			[]any{alSym("i64->ptr"), alSym("ctx_i")},
			40,
			[]any{alSym("bits->f64"), 0},
		},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("i"), alSym("hi")},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), alSym("ctx_i")},
				8,
				[]any{alSym("-"), alSym("cap"), 1},
			},
			[]any{
				alSym("set!"),
				alSym("i"),
				[]any{
					alSym("call"),
					"rt_w1d_hash_sum_run",
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("keys")}, 11}},
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("vals")}, 11}},
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("hk")}, 11}},
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("hs")}, 11}},
					alSym("i"),
					[]any{alSym("i64->ptr"), alSym("ctx_i")},
				},
			},
			[]any{
				alSym("set!"),
				alSym("used"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 24},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("<"), alSym("i"), alSym("hi")},
					[]any{alSym("<"), alSym("cap"), 33554432},
					[]any{alSym(">="), []any{alSym("shl"), alSym("used"), 1}, alSym("cap")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("ncap"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("<"), alSym("cap"), 16777216},
									[]any{
										alSym(">"),
										[]any{alSym("udiv"), []any{alSym("*"), alSym("used"), alSym("n")}, []any{alSym("-"), alSym("i"), alSym("lo")}},
										alSym("cap"),
									},
								},
								[]any{alSym("shl"), alSym("cap"), 2},
								[]any{alSym("shl"), alSym("cap"), 1},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("ncap"), 3}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("nmask"), alSym("i64"), []any{alSym("-"), alSym("ncap"), 1}},
							[]any{
								alSym("nhk"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_b_i64_vec_make",
									[]any{alSym("fix-word"), []any{alSym("shl"), alSym("ncap"), 3}},
									[]any{alSym("fix-word"), 0},
								},
							},
							[]any{alSym("ntot"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("ncap"), 3}}},
							[]any{alSym("np0"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("ntot")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("np0")},
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("ntot"), 8}, 56},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("np0")}, 8, alSym("ncap")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("nhs"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("np0"), 5}}},
								[]any{
									alSym("nhkp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("nhk")}, 11}},
								},
								[]any{
									alSym("nhsp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("nhs")}, 11}},
								},
								[]any{
									alSym("ohkp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("hk")}, 11}},
								},
								[]any{
									alSym("ohsp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("hs")}, 11}},
								},
								[]any{alSym("p"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("p"), alSym("cap")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("ek"), alSym("i64"), []any{alSym("loadx"), alSym("i64"), alSym("ohkp"), alSym("p"), 8, 0}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("ek"), 0},
										[]any{alSym("let*"), []any{[]any{alSym("ev"), alSym("f64"), []any{alSym("loadx"), alSym("f64"), alSym("ohsp"), alSym("p"), 8, 0}}, []any{alSym("ex0"), alSym("i64"), []any{alSym("xor"), alSym("ek"), alSym("salt")}}, []any{alSym("eh"), alSym("i64"), []any{alSym("*"), []any{alSym("xor"), alSym("ex0"), []any{alSym("shr"), alSym("ex0"), 32}}, -7046029254386353131}}, []any{alSym("es"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("eh"), 32}, alSym("nmask")}}}, []any{alSym("while"), []any{alSym("!="), []any{alSym("loadx"), alSym("i64"), alSym("nhkp"), alSym("es"), 8, 0}, 0}, []any{alSym("set!"), alSym("es"), []any{alSym("and"), []any{alSym("+"), alSym("es"), 1}, alSym("nmask")}}}, []any{alSym("storex"), alSym("i64"), alSym("nhkp"), alSym("es"), 8, 0, alSym("ek")}, []any{alSym("storex"), alSym("f64"), alSym("nhsp"), alSym("es"), 8, 0, alSym("ev")}},
									},
								},
								[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
							},
							[]any{alSym("set!"), alSym("hk"), alSym("nhk")},
							[]any{alSym("set!"), alSym("hs"), alSym("nhs")},
							[]any{alSym("set!"), alSym("cap"), alSym("ncap")},
						},
					},
				},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("hz"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 32},
				},
				[]any{alSym("total"), alSym("i64"), []any{alSym("+"), alSym("used"), alSym("hz")}},
				[]any{
					alSym("otot"),
					alSym("i64"),
					[]any{alSym("+"), 16, []any{alSym("shl"), alSym("total"), 3}},
				},
				[]any{alSym("okp0"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("otot")}},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), alSym("okp0")},
				0,
				[]any{alSym("or"), []any{alSym("shl"), alSym("otot"), 8}, 136},
			},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("okp0")}, 8, alSym("total")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ok"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("okp0"), 5}}},
					[]any{alSym("osp0"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("otot")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("osp0")},
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("otot"), 8}, 56},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("osp0")}, 8, alSym("total")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("os"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("osp0"), 5}}},
						[]any{
							alSym("okp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("ok")}, 11}},
						},
						[]any{
							alSym("osp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("os")}, 11}},
						},
						[]any{
							alSym("fhkp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("hk")}, 11}},
						},
						[]any{
							alSym("fhsp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("hs")}, 11}},
						},
						[]any{alSym("p"), alSym("i64"), 0},
						[]any{alSym("dst"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("hz"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("storex"), alSym("i64"), alSym("okp"), 0, 8, 0, 0},
							[]any{
								alSym("storex"),
								alSym("f64"),
								alSym("osp"),
								0,
								8,
								0,
								[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("ctx_i")}, 40},
							},
							[]any{alSym("set!"), alSym("dst"), 1},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("p"), alSym("cap")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ek"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i64"), alSym("fhkp"), alSym("p"), 8, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("ek"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("storex"), alSym("i64"), alSym("okp"), alSym("dst"), 8, 0, alSym("ek")},
									[]any{
										alSym("storex"),
										alSym("f64"),
										alSym("osp"),
										alSym("dst"),
										8,
										0,
										[]any{alSym("loadx"), alSym("f64"), alSym("fhsp"), alSym("p"), 8, 0},
									},
									[]any{alSym("set!"), alSym("dst"), []any{alSym("+"), alSym("dst"), 1}},
								},
							},
						},
						[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
					},
					[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("ok"), alSym("os")}},
				},
			},
		},
	}}}}}}}}
}

// Pure-OSS SIMD batch runtime builtins: `i32-vec-simd-batch`, `i32-vec-cms3-add`, `i32-vec-cms3-sum` + `rt_simd_batch_hw`.
// Named SIMD batch / CMS3 specs `(name params rets attrs src)` parsed on demand in lazy mode.
// local
func xaAirRtW1dSimdBatchSpecs() any {
	return []any{
		[]any{
			"rt_simd_batch_hw",
			[]any{
				[]any{alSym("o"), alSym("i64")},
				[]any{alSym("a"), alSym("i64")},
				[]any{alSym("b"), alSym("i64")},
				[]any{alSym("c"), alSym("i64")},
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("e"), alSym("i64")},
			},
			[]any{alSym("i64")},
			[]any{
				alSym("attrs"),
				alSym("noguard"),
				alSym("noinline"),
				alSym("x64-hw-leaf"),
				alSym("a64-media-hw"),
			},
			"(routine \"rt_simd_batch_hw\"((o i64)(a i64)(b i64)(c i64)(d i64)(e i64))->(i64)(attrs noguard noinline x64-hw-leaf a64-media-hw)(ret 0))",
		},
		[]any{
			"rt_w1d_sb_pdate_ok",
			[]any{[]any{alSym("p"), alSym("i64")}},
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_sb_pdate_ok\"((p i64))->(i64)(attrs noguard)(let*((y i64(sar p 9))(m i64(and(sar p 5)15))(d i64(and p 31)))(if(or(u>(+ y 3199)203199)(u>(- m 1)11)(u>(- d 1)30))(ret 0))(if(<= d 28)(ret 1))(let((k i64 30))(if(== m 2)(let*((s i64(+ y 3200))(c i64(shr(*(shr s 2)83887)21)))(set! k(+ 28(if(and(==(and s 3)0)(or(!=(* c 100)s)(==(and c 3)0)))1 0))))(set! k(+ 30(and(+ m(shr m 3))1))))(ret(if(<= d k)1 0)))))",
		},
		[]any{
			"rt_w1d_sb_vec_sw",
			[]any{
				[]any{alSym("o"), alSym("i64")},
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("st"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_sb_vec_sw\"((o i64)(dp i64)(ap i64)(bp i64)(st i64)(n i64))->()(attrs noguard)(let((i i64 st))(while(< i n)(let((f i64(shl i 2))(va i64(sext i64(load i32(i64->ptr(+ ap(shl i 2)))0)))(r i64 0))(if(== o 0)(let*((n1 i64(+(shl(+ va 1888244)2)3))(c i64(shr(* n1 30103606)42))(n2 i64(or(- n1(* c 146097))3))(yc i64(shr(* n2 2939745)32))(n3 i64(+(*(shr(- n2(* yc 1461))2)2141)197913))(mm i64(shr n3 16))(d i64(+(shr(*(and n3 65535)31345)26)1))(j i64(shr(+ mm 3)4)))(set! r(or(shl(-(+(+(* c 100)yc)j)3200)9)(or(shl(- mm(* j 12))5)d))))(if(== o 1)(let*((y i64(sar va 9))(m i64(and(sar va 5)15))(d i64(and va 31))(j i64(if(<= m 2)1 0))(ym i64(+(- y j)3200))(q4 i64(shr ym 2))(c i64(shr(* q4 83887)21))(mp i64(+(- m 3)(* j 12))))(set! r(-(+(+(+(* ym 365)(+(- q4 c)(shr c 2)))(shr(*(+(* mp 153)2)13108)16))d)1888245)))(if(== o 2)(let((s i64(+ va(+(sext i64(load i32(i64->ptr(+ bp f))0))2147483648))))(set! r(if(> s 2147483647)2147483647 s)))(if(== o 3)(let((vb i64(sext i64(load i32(i64->ptr(+ bp f))0))))(set! r(if(< vb va)vb va)))(set! r(if(== o 4)(sar va 9)(if(== o 5)(and(sar va 5)15)(and va 31))))))))(store i32(i64->ptr(+ dp f))0(trunc i32 r))(set! i(+ i 1))))(ret)))",
		},
		[]any{
			"rt_w1d_i32_simd_batch",
			[]any{
				[]any{alSym("ov"), alSym("val")},
				[]any{alSym("dv"), alSym("val")},
				[]any{alSym("av"), alSym("val")},
				[]any{alSym("bv"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
				[]any{alSym("af"), alSym("i64")},
			},
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_i32_simd_batch\"((ov val)(dv val)(av val)(bv val)(nv val)(af i64))->(val)(attrs noguard)(let*((ow i64(val->i64 ov))(dw i64(val->i64 dv))(aw i64(val->i64 av))(bw i64(val->i64 bv))(cw i64(val->i64 nv))(sb i64(tc-load sandbox)))(if(or(!=(and ow 7)0)(!=(and cw 7)0))(tailcall \"rt_prim_oob_val\"))(if(or(!=(and dw 7)5)(!=(and(load i64(i64->ptr dw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" dw))(if(or(!=(and aw 7)5)(!=(and(load i64(i64->ptr aw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" aw))(if(or(!=(and bw 7)5)(!=(and(load i64(i64->ptr bw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" bw))(let*((op i64(sar ow 3))(n i64(sar cw 3))(dl i64(load i64(i64->ptr dw)3))(al i64(load i64(i64->ptr aw)3))(bl i64(load i64(i64->ptr bw)3)))(if(or(u> op 6)(u> n dl)(u> n al)(and(or(== op 2)(== op 3))(u> n bl)))(tailcall \"rt_prim_oob_val\"))(if(== n 0)(ret dv))(if(== sb 2)(call-void \"rt_w1d_sb_charge\"(+ 1(shr n 4))))(let((hm i64 0)(nv2 i64 0))(impl(wasm32(progn))(windows(progn))(aarch64(if(!=(and(call \"rt_w1f_media_hw_flags\")4)0)(progn(set! hm 1)(set! nv2(and n -4)))))(portable(let((fl i64(call \"rt_w1f_media_hw_flags\")))(if(!=(and fl 32)0)(progn(set! hm 3)(set! nv2(and n -16)))(if(!=(and fl 4)0)(progn(set! hm 2)(set! nv2(and n -8))))))))(if(or(== op 0)(== op 1))(let((j i64 nv2)(ap0 i64(+ aw 11)))(while(< j n)(let((v0 i64(sext i64(load i32(i64->ptr(+ ap0(shl j 2)))0))))(if(== op 0)(if(u>(+ v0 1887938)74217275)(tailcall \"rt_w1d_err_i32_rng_val\"))(if(==(call \"rt_w1d_sb_pdate_ok\" v0)0)(tailcall \"rt_w1d_err_i32_rng_val\"))))(set! j(+ j 1)))))(let*((out val(if(and(!= af 0)(!= sb 2)(==(call \"rt_w1d_vec_writable\"(- dw 5))1))dv(call \"rt_w1f_clone_i32v\" dv dl sb)))(dp i64(+(val->i64 out)11))(ap i64(+(val->i64 av)11))(bp i64(+(val->i64 bv)11))(dn i64 0))(if(and(!= hm 0)(> nv2 0))(let((hd i64(call \"rt_simd_batch_hw\"(or op(shl hm 8))dp ap bp nv2 0)))(if(< hd 0)(tailcall \"rt_w1d_err_i32_rng_val\"))(set! dn hd)))(if(< dn n)(call-void \"rt_w1d_sb_vec_sw\" op dp ap bp dn n))(ret out))))))",
		},
		[]any{
			"rt_b_i32_vec_simd_batch",
			[]any{
				[]any{alSym("o"), alSym("val")},
				[]any{alSym("d"), alSym("val")},
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("c"), alSym("val")},
			},
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_b_i32_vec_simd_batch\"((o val)(d val)(a val)(b val)(c val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_simd_batch\" o d a b c 0))",
		},
		[]any{
			"rt_fbip_i32_vec_simd_batch",
			[]any{
				[]any{alSym("o"), alSym("val")},
				[]any{alSym("d"), alSym("val")},
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("c"), alSym("val")},
			},
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_fbip_i32_vec_simd_batch\"((o val)(d val)(a val)(b val)(c val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_simd_batch\" o d a b c 1))",
		},
		[]any{
			"rt_w1d_sb_cms3_sw",
			[]any{
				[]any{alSym("cp"), alSym("i64")},
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("sd"), alSym("i64")},
				[]any{alSym("wt"), alSym("i64")},
				[]any{alSym("st"), alSym("i64")},
				[]any{alSym("kn"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
			},
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_sb_cms3_sw\"((cp i64)(kp i64)(w i64)(sd i64)(wt i64)(st i64)(kn i64)(ap i64))->(i64)(attrs noguard)(let((i i64 st)(ac i64 0)(m1 i64(+(shl 4283543511 32)3981806797))(m2 i64(+(shl 3301882366 32)444984403)))(while(< i kn)(let((h i64(xor(load i64(i64->ptr(+ kp(shl i 3)))0)sd)))(set! h(*(xor h(shr h 33))m1))(set! h(*(xor h(shr h 33))m2))(set! h(xor h(shr h 33)))(let((x i64(and h 4294967295))(s2 i64(or(shr h 32)1))(r i64 0)(bt i64 2147483647))(while(< r 3)(let*((a i64(and(*(xor x(shr x 16))2246822507)4294967295))(b i64(and(*(xor a(shr a 13))3266489909)4294967295))(ce ptr(i64->ptr(+ cp(shl(+(* r w)(shr(* w(xor b(shr b 16)))32))2))))(cu i64(sext i64(load i32 ce 0))))(if(!= ap 0)(let((nv i64(+ cu wt)))(store i32 ce 0(trunc i32(if(> nv 2147483647)2147483647 nv))))(if(< cu bt)(set! bt cu)))(set! x(and(+ x s2)4294967295))(set! r(+ r 1))))(if(== ap 0)(set! ac(+ ac(+ bt 2147483648))))))(set! i(+ i 1)))(ret ac)))",
		},
		[]any{
			"rt_w1d_i32_cms3_add",
			[]any{
				[]any{alSym("cv"), alSym("val")},
				[]any{alSym("kv"), alSym("val")},
				[]any{alSym("wv"), alSym("val")},
				[]any{alSym("sv"), alSym("val")},
				[]any{alSym("tv"), alSym("val")},
				[]any{alSym("md"), alSym("i64")},
			},
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_i32_cms3_add\"((cv val)(kv val)(wv val)(sv val)(tv val)(md i64))->(val)(attrs noguard)(let*((cw i64(val->i64 cv))(kw i64(val->i64 kv))(ww i64(val->i64 wv))(sw i64(val->i64 sv))(tw i64(val->i64 tv))(sb i64(tc-load sandbox)))(if(or(!=(and cw 7)5)(!=(and(load i64(i64->ptr cw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" cw))(if(or(!=(and kw 7)5)(!=(and(load i64(i64->ptr kw)-5)248)136))(tailcall \"rt_w1d_err_not_i64v_val\" kw))(if(or(!=(and ww 7)0)(!=(and sw 7)0)(!=(and tw 7)0))(tailcall \"rt_prim_oob_val\"))(let*((w i64(sar ww 3))(sd i64(sar sw 3))(wt i64(sar tw 3))(ap i64(if(< md 2)1 0))(cl i64(load i64(i64->ptr cw)3))(kn i64(load i64(i64->ptr kw)3)))(if(or(< w 1)(> w 1048576)(!= cl(* w 3))(and(!= ap 0)(u> wt 4294967295)))(tailcall \"rt_prim_oob_val\"))(if(or(== kn 0)(and(!= ap 0)(== wt 0)))(ret(if(!= ap 0)cv(fix-word 0))))(if(== sb 2)(call-void \"rt_w1d_sb_charge\"(+ 1(shr kn 3))))(let*((out val(if(or(== ap 0)(and(== md 1)(!= sb 2)(==(call \"rt_w1d_vec_writable\"(- cw 5))1)))cv(call \"rt_w1f_clone_i32v\" cv cl sb)))(cp i64(+(val->i64 out)11))(kp i64(+(val->i64 kv)11))(dn i64 0)(ac i64 0)(sp ptr(alloca 16)))(store i64 sp 0 sd)(store i64 sp 8 wt)(let((p4 i64(if(!= ap 0)(ptr->i64 sp)sd))(op i64(if(!= ap 0)7 8)))(impl(wasm32(progn))(windows(progn))(aarch64(if(and(!=(and(call \"rt_w1f_media_hw_flags\")4)0)(>= kn 4))(progn(set! dn(and kn -4))(set! ac(call \"rt_simd_batch_hw\"(or op 256)cp kp w dn p4)))))(portable(let((fl i64(call \"rt_w1f_media_hw_flags\")))(if(and(!=(and fl 4)0)(>= kn 8))(progn(set! dn(and kn -8))(set! ac(call \"rt_simd_batch_hw\"(or op(if(!=(and fl 64)0)1024 512))cp kp w dn p4))))))))(if(< dn kn)(set! ac(+ ac(call \"rt_w1d_sb_cms3_sw\" cp kp w sd wt dn kn ap))))(ret(if(!= ap 0)out(fix-word(shl ac 3))))))))",
		},
		[]any{
			"rt_b_i32_vec_cms3_add",
			[]any{
				[]any{alSym("c"), alSym("val")},
				[]any{alSym("k"), alSym("val")},
				[]any{alSym("w"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{true, alSym("val")},
			},
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_b_i32_vec_cms3_add\"((c val)(k val)(w val)(s val)(t val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_cms3_add\" c k w s t 0))",
		},
		[]any{
			"rt_fbip_i32_vec_cms3_add",
			[]any{
				[]any{alSym("c"), alSym("val")},
				[]any{alSym("k"), alSym("val")},
				[]any{alSym("w"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{true, alSym("val")},
			},
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_fbip_i32_vec_cms3_add\"((c val)(k val)(w val)(s val)(t val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_cms3_add\" c k w s t 1))",
		},
		[]any{
			"rt_b_i32_vec_cms3_sum",
			[]any{
				[]any{alSym("c"), alSym("val")},
				[]any{alSym("k"), alSym("val")},
				[]any{alSym("w"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
			},
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_b_i32_vec_cms3_sum\"((c val)(k val)(w val)(s val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_cms3_add\" c k w s(fix-word 0)2))",
		},
	}
}

// Eagerly parse all SIMD batch / CMS3 specs into AIR routine forms.
// local
func xaAirRtW1dSimdBatchLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaAirRtW1dSimdBatchLoop(alTail(xs), alCons(alHead(xaStdParseLisp(nth(4, alHead(xs)))), acc))
	}
}

// Wrap SIMD batch / CMS3 specs as lazy `'parse-one` routine shells preserving exact ABI headers.
// local
func xaAirRtW1dSimdBatchLazyLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		s := alHead(xs)
		return xaAirRtW1dSimdBatchLazyLoop(
			alTail(xs),
			alCons([]any{
				alSym("routine"),
				nth(0, s),
				nth(1, s),
				alSym("->"),
				nth(2, s),
				nth(3, s),
				[]any{alSym("xa-lazy-rt"), alSym("parse-one"), nth(4, s)},
			}, acc),
		)
	}
}

// Exact ABI header map `{tmpl-sym -> (params rets attrs)}` for packed typed vector lazy shells.
// local
func xaAirRtW1dPvecHdrMap() any {
	return xaAirRtW1nIndexTmpls(
		[]any{
			[]any{
				alSym("vecp"),
				[]any{[]any{alSym("x"), alSym("val")}},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{
				alSym("len"),
				[]any{[]any{alSym("v"), alSym("val")}},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{alSym("from-list"), []any{[]any{alSym("lst"), alSym("val")}}, []any{alSym("val")}, nil},
			[]any{alSym("from-list-z"), []any{[]any{alSym("lst"), alSym("val")}}, []any{alSym("val")}, nil},
			[]any{
				alSym("ref"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{
				alSym("set-slow"),
				[]any{alSym("app-p3"), []any{alSym("v"), alSym("val")}, []any{alSym("i"), alSym("i64")}},
				[]any{alSym("val")},
				nil,
			},
			[]any{
				alSym("set"),
				[]any{
					[]any{alSym("v"), alSym("val")},
					[]any{alSym("idx"), alSym("val")},
					[]any{alSym("val_v"), alSym("val")},
				},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{
				alSym("set-int"),
				[]any{
					[]any{alSym("v"), alSym("val")},
					[]any{alSym("idx"), alSym("val")},
					[]any{alSym("val_v"), alSym("val")},
				},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{
				alSym("fbip-slow"),
				[]any{
					[]any{alSym("v"), alSym("val")},
					[]any{alSym("i"), alSym("i64")},
					[]any{alSym("val_v"), alSym("val")},
				},
				[]any{alSym("val")},
				nil,
			},
			[]any{
				alSym("fbip"),
				[]any{
					[]any{alSym("v"), alSym("val")},
					[]any{alSym("idx"), alSym("val")},
					[]any{alSym("val_v"), alSym("val")},
				},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{
				alSym("fbip-int"),
				[]any{
					[]any{alSym("v"), alSym("val")},
					[]any{alSym("idx"), alSym("val")},
					[]any{alSym("val_v"), alSym("val")},
				},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{
				alSym("ew-lanes"),
				[]any{
					[]any{alSym("dp"), alSym("i64")},
					[]any{alSym("pa"), alSym("i64")},
					[]any{alSym("pb"), alSym("i64")},
					[]any{alSym("n"), alSym("i64")},
					[]any{alSym("res"), alSym("val")},
				},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{
				alSym("add32-slow"),
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				[]any{alSym("val")},
				nil,
			},
			[]any{
				alSym("ew-fast-32"),
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{
				alSym("ew-fast-64"),
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{
				alSym("make32-slow"),
				[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("init"), alSym("val")}},
				[]any{alSym("val")},
				nil,
			},
			[]any{alSym("sum-sb"), []any{[]any{alSym("v"), alSym("val")}}, []any{alSym("val")}, nil},
			[]any{
				alSym("vec-sum-fast"),
				[]any{[]any{alSym("v"), alSym("val")}},
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
		},
		map[any]any{},
	)
}

// Public indexed template map for lazy packed typed vector routine expansion (expected O(1) lookup).
func xaAirRtW1dPvecTmpls() any {
	return xaAirRtW1nIndexTmpls(
		xaAppendFast(xaAirRtW1dPvecTmplsA(), xaAirRtW1dPvecTmplsB()),
		map[any]any{},
	)
}

// Public helper expanding a single packed typed vector template item on demand (expected O(1) map lookup).
func xaAirRtW1dPvecExpandOne(it any, tmplsM any) any {
	if alEq(nth(3, it), alSym("->")) {
		return it
	} else {
		e := alGet(tmplsM, nth(2, it))
		if (e == nil) {
			panic("xa-air-rt-w1d-pvec-find: unknown template")
		}
		return alHead(xaAirRtSubRows(nth(2, e), nth(1, e), []any{alCons(nth(1, it), alTail(alTail(alTail(it))))}, nil))
	}
}

// Raw list of Group D packed vector parts 01..17.
// local
func xaAirRtW1dPvecParts() any {
	return []any{
		xaAirRtW1dPvecP01(),
		xaAirRtW1dPvecP02(),
		xaAirRtW1dPvecP03(),
		xaAirRtW1dPvecP04(),
		xaAirRtW1dPvecP05(),
		xaAirRtW1dPvecP06(),
		xaAirRtW1dPvecP07(),
		xaAirRtW1dPvecP08(),
		xaAirRtW1dPvecP09(),
		xaAirRtW1dPvecP10(),
		xaAirRtW1dPvecP11(),
		xaAirRtW1dPvecP12(),
		xaAirRtW1dPvecP13(),
		xaAirRtW1dPvecP14(),
		xaAirRtW1dPvecP15(),
		xaAirRtW1dPvecP16(),
		xaAirRtW1dPvecP17(),
	}
}

// Returns Wave 1 Data packed typed vector routines (i64, f64, f32, i32, u8),
// FBIP in-place mutators, and chunked arithmetic/reduction/dot/axpy kernels (eagerly expanded).
func xaAirRtW1dPvecRoutines() any {
	return alCons(xaAirRtW1dFindByteRawRoutine(), xaAppendFast(
		xaAirRtW1dPvecExpand(
			xaAirRtW1dPvecParts(),
			nil,
			xaAppendFast(xaAirRtW1dPvecTmplsA(), xaAirRtW1dPvecTmplsB()),
			nil,
		),
		xaAirRtW1dSimdBatchLoop(xaAirRtW1dSimdBatchSpecs(), nil),
	))
}

// Lazy Wave 1 Data packed typed vector routines deferring template expansion and parse-lisp until reachable.
func xaAirRtW1dPvecRoutinesLazy() any {
	return alCons(xaAirRtW1dFindByteRawRoutine(), xaAppendFast(
		xaAirRtW1nLazyTmplParts(xaAirRtW1dPvecParts(), nil, alSym("pvec"), xaAirRtW1dPvecHdrMap(), nil),
		xaAirRtW1dSimdBatchLazyLoop(xaAirRtW1dSimdBatchSpecs(), nil),
	))
}

