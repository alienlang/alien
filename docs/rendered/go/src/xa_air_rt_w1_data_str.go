// [Alien pure view (go) | 17 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }

// Part 1 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
// `rt_slice_chk` .. `rt_b_slice_ref` (6 routines), verbatim in template order.
// local
func xaAirRtW1dSlicePart01() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_slice_chk",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("i"), alSym("val")},
				[]any{alSym("j"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
					[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
						[]any{alSym("slen"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("set!"),
							alSym("slen"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ts"), 5},
								[]any{
									alSym("=="),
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
									200,
								},
							},
							[]any{
								alSym("set!"),
								alSym("slen"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
									24,
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("si"), 0},
							[]any{alSym(">"), alSym("si"), alSym("sj")},
							[]any{alSym(">"), alSym("sj"), alSym("slen")},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_slice_alloc_slow",
			[]any{
				[]any{alSym("bstr"), alSym("val")},
				[]any{alSym("off"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8392},
				[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("bstr")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("off")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, alSym("slen")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("w1"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("w2"), alSym("i64"), []any{alSym("val->i64"), alSym("end")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w1"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
						[]any{alSym("bstr"), alSym("val"), alSym("s")},
						[]any{alSym("off0"), alSym("i64"), 0},
						[]any{alSym("len0"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("set!"),
							alSym("len0"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ts"), 5},
								[]any{
									alSym("=="),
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
									200,
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}}}},
								[]any{alSym("set!"), alSym("bstr"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								[]any{alSym("set!"), alSym("off0"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{alSym("set!"), alSym("len0"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							},
							[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("w1"), 3}},
							[]any{alSym("ei"), alSym("i64"), []any{alSym("sar"), alSym("w2"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("si"), 0},
								[]any{alSym(">"), alSym("si"), alSym("ei")},
								[]any{alSym(">"), alSym("ei"), alSym("len0")},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
								[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
								[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), 32}},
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
										alSym("let"),
										[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
										[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8392},
										[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("bstr")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("pp"),
											16,
											[]any{alSym("+"), alSym("off0"), alSym("si")},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("pp"),
											24,
											[]any{alSym("-"), alSym("ei"), alSym("si")},
										},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
									},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_slice_alloc_slow",
								alSym("bstr"),
								[]any{alSym("+"), alSym("off0"), alSym("si")},
								[]any{alSym("-"), alSym("ei"), alSym("si")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slicep",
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
					alSym("let"),
					[]any{
						[]any{
							alSym("hdr"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 200},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice_len",
			[]any{[]any{alSym("sl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sl")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_slice_val"},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, 248},
							200,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_slice_val"},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice_ref",
			[]any{[]any{alSym("sl"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sl")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_slice_val"},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, 248},
							200,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_slice_val"},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("i"), alSym("slen")},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("i"), 0},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("slen")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>="), alSym("i"), alSym("slen")},
									[]any{alSym("tailcall"), "rt_prim_oob_val"},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{
									alSym("b"),
									alSym("i8"),
									[]any{
										alSym("load"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("bstr")}},
										[]any{alSym("+"), []any{alSym("+"), 14, alSym("off")}, alSym("i")},
									},
								},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("zext"), alSym("i64"), alSym("b")}, 3}},
							},
						},
					},
				},
			},
		},
	}
}

// Part 2 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
// `rt_b_slice_eq` .. `rt_b_slice_to_symbol` (5 routines), verbatim in template order.
// local
func xaAirRtW1dSlicePart02() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_slice_eq",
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
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("tailcall"), "rt_w1d_slice_eq_full", alSym("a"), alSym("b")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), alSym("wa"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("wb"), 7}, 2},
							[]any{
								alSym("tailcall"),
								"rt_w1d_eq_bytes_val",
								[]any{alSym("+"), alSym("wa"), 14},
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
									8,
								},
								[]any{alSym("+"), alSym("wb"), 14},
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
									8,
								},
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
									200,
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_slice_eq_full", alSym("a"), alSym("b")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("spb"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}}}},
							[]any{
								alSym("tailcall"),
								"rt_w1d_eq_bytes_val",
								[]any{alSym("+"), alSym("wa"), 14},
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
									8,
								},
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("spb"), 8}},
										14,
									},
									[]any{alSym("load"), alSym("i64"), alSym("spb"), 16},
								},
								[]any{alSym("load"), alSym("i64"), alSym("spb"), 24},
							},
						},
					},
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
							200,
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_slice_eq_full", alSym("a"), alSym("b")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("spa"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}}},
						[]any{
							alSym("pa"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("spa"), 8}},
									14,
								},
								[]any{alSym("load"), alSym("i64"), alSym("spa"), 16},
							},
						},
						[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("spa"), 24}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("wb"), 7}, 2},
						[]any{
							alSym("tailcall"),
							"rt_w1d_eq_bytes_val",
							alSym("pa"),
							alSym("la"),
							[]any{alSym("+"), alSym("wb"), 14},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
								8,
							},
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
								200,
							},
						},
						[]any{alSym("tailcall"), "rt_w1d_slice_eq_full", alSym("a"), alSym("b")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("spb"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}}}},
						[]any{
							alSym("tailcall"),
							"rt_w1d_eq_bytes_val",
							alSym("pa"),
							alSym("la"),
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("spb"), 8}},
									14,
								},
								[]any{alSym("load"), alSym("i64"), alSym("spb"), 16},
							},
							[]any{alSym("load"), alSym("i64"), alSym("spb"), 24},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_slice_eq_full",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}},
					[]any{alSym("tb"), alSym("i64"), []any{alSym("and"), alSym("wb"), 7}},
					[]any{alSym("ba"), alSym("i64"), 0},
					[]any{alSym("la"), alSym("i64"), 0},
					[]any{alSym("bb"), alSym("i64"), 0},
					[]any{alSym("lb"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ta"), 2},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("la"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
								8,
							},
						},
						[]any{alSym("set!"), alSym("ba"), []any{alSym("+"), []any{alSym("-"), alSym("wa"), 2}, 16}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("ta"), 5},
							[]any{
								alSym("=="),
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
								200,
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}}},
								[]any{alSym("bs"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
							},
							[]any{alSym("set!"), alSym("la"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							[]any{
								alSym("set!"),
								alSym("ba"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bs")}, 2}, 16},
									[]any{alSym("load"), alSym("i64"), alSym("sp"), 16},
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_str"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tb"), 2},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("lb"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
								8,
							},
						},
						[]any{alSym("set!"), alSym("bb"), []any{alSym("+"), []any{alSym("-"), alSym("wb"), 2}, 16}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("tb"), 5},
							[]any{
								alSym("=="),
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
								200,
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}}},
								[]any{alSym("bs"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
							},
							[]any{alSym("set!"), alSym("lb"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							[]any{
								alSym("set!"),
								alSym("bb"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bs")}, 2}, 16},
									[]any{alSym("load"), alSym("i64"), alSym("sp"), 16},
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_str"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("la"), alSym("lb")},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("la"), 6}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ba"), alSym("bb")},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("call"), "rt_w1d_eq_bytes_raw", alSym("ba"), alSym("la"), alSym("bb"), alSym("lb")},
							0,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice_to_string",
			[]any{[]any{alSym("sl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sl")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_slice"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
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
						200,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_slice"},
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
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								24,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("slen"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("slen"), 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}},
								[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{
									alSym("b"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
											},
											alSym("off"),
										},
									},
								},
								[]any{
									alSym("tbl"),
									alSym("i64"),
									[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_byte_strs"}},
								},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("i64->val"),
									[]any{alSym("or"), []any{alSym("+"), alSym("tbl"), []any{alSym("*"), alSym("b"), 24}}, 2},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("slen")}},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sl")}, 5}},
							},
							[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
							[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
							[]any{
								alSym("src"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
									alSym("off"),
								},
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
							[]any{alSym("i64->ptr"), alSym("src")},
							alSym("slen"),
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_slice_to_symbol_long",
			[]any{[]any{alSym("sl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_slice_to_string", alSym("sl")}}},
				[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("s")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice_to_symbol",
			[]any{[]any{alSym("sl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sl")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_slice_val"},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, 248},
							200,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_slice_val"},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("slen"), 512},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
									[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
									[]any{
										alSym("src"),
										alSym("i64"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
											alSym("off"),
										},
									},
								},
								[]any{alSym("tailcall"), "rt_intern_buf_ptr", alSym("src"), alSym("slen")},
							},
							[]any{alSym("tailcall"), "rt_w1d_slice_to_symbol_long", alSym("sl")},
						},
					},
				},
			},
		},
	}
}

// Part 3 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
// `rt_str_range_eq` .. `rt_str_range_to_sym` (4 routines), verbatim in template order.
// local
func xaAirRtW1dSlicePart03() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_str_range_eq",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("i"), alSym("val")},
				[]any{alSym("j"), alSym("val")},
				[]any{alSym("other"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
					[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
						[]any{alSym("ba"), alSym("i64"), 0},
						[]any{alSym("slen"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("slen"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
									8,
								},
							},
							[]any{alSym("set!"), alSym("ba"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ts"), 5},
								[]any{
									alSym("=="),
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
									200,
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}}},
									[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								},
								[]any{alSym("set!"), alSym("slen"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
								[]any{
									alSym("set!"),
									alSym("ba"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
										[]any{alSym("load"), alSym("i64"), alSym("sp"), 16},
									},
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("si"), 0},
							[]any{alSym(">"), alSym("si"), alSym("sj")},
							[]any{alSym(">"), alSym("sj"), alSym("slen")},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("other")}},
							[]any{alSym("to"), alSym("i64"), []any{alSym("and"), alSym("wo"), 7}},
							[]any{alSym("bb"), alSym("i64"), 0},
							[]any{alSym("lb"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("to"), 2},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("lb"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wo"), 2}},
										8,
									},
								},
								[]any{alSym("set!"), alSym("bb"), []any{alSym("+"), []any{alSym("-"), alSym("wo"), 2}, 16}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("to"), 5},
									[]any{
										alSym("=="),
										[]any{
											alSym("and"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wo"), 5}},
												0,
											},
											248,
										},
										200,
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("sp2"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wo"), 5}}},
										[]any{alSym("bstr2"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp2"), 8}},
									},
									[]any{alSym("set!"), alSym("lb"), []any{alSym("load"), alSym("i64"), alSym("sp2"), 24}},
									[]any{
										alSym("set!"),
										alSym("bb"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr2")}, 2}, 16},
											[]any{alSym("load"), alSym("i64"), alSym("sp2"), 16},
										},
									},
								},
								[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rlen"), alSym("i64"), []any{alSym("-"), alSym("sj"), alSym("si")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rlen"), alSym("lb")},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("call-void"),
									"rt_w1d_sb_charge",
									[]any{alSym("+"), 1, []any{alSym("shr"), alSym("rlen"), 6}},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("pa"), alSym("i64"), []any{alSym("+"), alSym("ba"), alSym("si")}}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("pa"), alSym("bb")},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rlen"), 16},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
											[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("bb")}},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("rlen"), 8},
											[]any{
												alSym("ret"),
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), alSym("a"), 0},
															[]any{alSym("load"), alSym("i64"), alSym("b"), 0},
														},
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), alSym("a"), []any{alSym("-"), alSym("rlen"), 8}},
															[]any{alSym("load"), alSym("i64"), alSym("b"), []any{alSym("-"), alSym("rlen"), 8}},
														},
													},
													[]any{alSym("true")},
													[]any{nil},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("rlen"), 4},
											[]any{
												alSym("ret"),
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{
															alSym("=="),
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("a"), 0}},
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("b"), 0}},
														},
														[]any{
															alSym("=="),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i32"), alSym("a"), []any{alSym("-"), alSym("rlen"), 4}},
															},
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i32"), alSym("b"), []any{alSym("-"), alSym("rlen"), 4}},
															},
														},
													},
													[]any{alSym("true")},
													[]any{nil},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("rlen"), 2},
											[]any{
												alSym("ret"),
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{
															alSym("=="),
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("a"), 0}},
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("b"), 0}},
														},
														[]any{
															alSym("=="),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i16"), alSym("a"), []any{alSym("-"), alSym("rlen"), 2}},
															},
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i16"), alSym("b"), []any{alSym("-"), alSym("rlen"), 2}},
															},
														},
													},
													[]any{alSym("true")},
													[]any{nil},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rlen"), 1},
											[]any{
												alSym("ret"),
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("a"), 0}},
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("b"), 0}},
													},
													[]any{alSym("true")},
													[]any{nil},
												},
											},
										},
										[]any{alSym("ret"), []any{alSym("true")}},
									},
								},
								[]any{
									alSym("ret"),
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("call"),
												"rt_w1d_eq_bytes_raw",
												alSym("pa"),
												alSym("rlen"),
												alSym("bb"),
												alSym("lb"),
											},
											0,
										},
										[]any{alSym("true")},
										[]any{nil},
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
			"rt_str_range_to_str",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("i"), alSym("val")},
				[]any{alSym("j"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
					[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
						[]any{alSym("slen"), alSym("i64"), 0},
						[]any{alSym("is_slice"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("set!"),
							alSym("slen"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ts"), 5},
								[]any{
									alSym("=="),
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
									200,
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("slen"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
										24,
									},
								},
								[]any{alSym("set!"), alSym("is_slice"), 1},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("si"), 0},
							[]any{alSym(">"), alSym("si"), alSym("sj")},
							[]any{alSym(">"), alSym("sj"), alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rlen"), alSym("i64"), []any{alSym("-"), alSym("sj"), alSym("si")}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rlen"), 0},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("rlen")}},
								[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
								[]any{alSym("src"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("is_slice"), 0},
								[]any{
									alSym("set!"),
									alSym("src"),
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
										[]any{alSym("+"), 16, alSym("si")},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("sp"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 5}},
										},
										[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
										[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
									},
									[]any{
										alSym("set!"),
										alSym("src"),
										[]any{
											alSym("+"),
											[]any{
												alSym("+"),
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2},
												[]any{alSym("+"), 16, alSym("off")},
											},
											alSym("si"),
										},
									},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								[]any{alSym("i64->ptr"), alSym("src")},
								alSym("rlen"),
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_str_range_to_sym_long",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("i"), alSym("val")},
				[]any{alSym("j"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tmp"),
						alSym("val"),
						[]any{alSym("call"), "rt_str_range_to_str", alSym("s"), alSym("i"), alSym("j")},
					},
				},
				[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("tmp")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_range_to_sym",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("i"), alSym("val")},
				[]any{alSym("j"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
					[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("slen"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
										8,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("si"), 0},
									[]any{alSym(">"), alSym("si"), alSym("sj")},
									[]any{alSym(">"), alSym("sj"), alSym("slen")},
								},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("rlen"), alSym("i64"), []any{alSym("-"), alSym("sj"), alSym("si")}}},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("rlen"), 512},
									[]any{
										alSym("tailcall"),
										"rt_intern_buf_ptr",
										[]any{alSym("+"), []any{alSym("+"), alSym("ws"), 14}, alSym("si")},
										alSym("rlen"),
									},
									[]any{alSym("tailcall"), "rt_w1d_str_range_to_sym_long", alSym("s"), alSym("i"), alSym("j")},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("ts"), 5},
							[]any{
								alSym("=="),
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
								200,
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}}},
								[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("si"), 0},
									[]any{alSym(">"), alSym("si"), alSym("sj")},
									[]any{alSym(">"), alSym("sj"), alSym("slen")},
								},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("rlen"), alSym("i64"), []any{alSym("-"), alSym("sj"), alSym("si")}}},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("rlen"), 512},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
											[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
										},
										[]any{
											alSym("tailcall"),
											"rt_intern_buf_ptr",
											[]any{
												alSym("+"),
												[]any{
													alSym("+"),
													[]any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2},
													[]any{alSym("+"), 16, alSym("off")},
												},
												alSym("si"),
											},
											alSym("rlen"),
										},
									},
									[]any{alSym("tailcall"), "rt_w1d_str_range_to_sym_long", alSym("s"), alSym("i"), alSym("j")},
								},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
			},
		},
	}
}

// Part 4 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
// `rt_b_string_eq_at` .. `rt_w1d_eq_bytes_val` (2 routines), verbatim in template order.
// local
func xaAirRtW1dSlicePart04() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_string_eq_at",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("sub"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wsub"), alSym("i64"), []any{alSym("val->i64"), alSym("sub")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{alSym("or"), []any{alSym("xor"), alSym("ws"), 2}, []any{alSym("xor"), alSym("wsub"), 2}},
									alSym("wi"),
								},
								7,
							},
							0,
						},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_string_eq_at_full", alSym("s"), alSym("idx"), alSym("sub")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wsub")}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("slen"), alSym("n")},
							[]any{alSym("u>"), alSym("i"), []any{alSym("-"), alSym("slen"), alSym("n")}},
						},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("a"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), []any{alSym("+"), alSym("i"), 14}}},
							},
							[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wsub"), 14}}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("n"), 16},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("n"), 8},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), alSym("a"), 0},
													[]any{alSym("load"), alSym("i64"), alSym("b"), 0},
												},
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), alSym("a"), []any{alSym("-"), alSym("n"), 8}},
													[]any{alSym("load"), alSym("i64"), alSym("b"), []any{alSym("-"), alSym("n"), 8}},
												},
											},
											[]any{alSym("true")},
											[]any{nil},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("n"), 4},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("=="),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("a"), 0}},
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("b"), 0}},
												},
												[]any{
													alSym("=="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i32"), alSym("a"), []any{alSym("-"), alSym("n"), 4}},
													},
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i32"), alSym("b"), []any{alSym("-"), alSym("n"), 4}},
													},
												},
											},
											[]any{alSym("true")},
											[]any{nil},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("n"), 2},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("=="),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("a"), 0}},
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("b"), 0}},
												},
												[]any{
													alSym("=="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i16"), alSym("a"), []any{alSym("-"), alSym("n"), 2}},
													},
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i16"), alSym("b"), []any{alSym("-"), alSym("n"), 2}},
													},
												},
											},
											[]any{alSym("true")},
											[]any{nil},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("n"), 1},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("a"), 0}},
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("b"), 0}},
											},
											[]any{alSym("true")},
											[]any{nil},
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("true")}},
							},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 4}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{
														alSym("vload"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("a"),
														[]any{alSym("-"), alSym("n"), 16},
													},
													[]any{
														alSym("vload"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("b"),
														[]any{alSym("-"), alSym("n"), 16},
													},
												},
											},
											65535,
										},
										[]any{alSym("ret"), []any{nil}},
									},
									[]any{
										alSym("while"),
										[]any{alSym(">"), alSym("k"), 0},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{
													alSym("vmask"),
													[]any{
														alSym("veq"),
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
													},
												},
												65535,
											},
											[]any{alSym("ret"), []any{nil}},
										},
										[]any{alSym("set!"), alSym("a"), []any{alSym("ptr+"), alSym("a"), 16}},
										[]any{alSym("set!"), alSym("b"), []any{alSym("ptr+"), alSym("b"), 16}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
									},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
							},
							[]any{
								alSym("aarch64"),
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 4}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("vred"),
												alSym("max"),
												[]any{
													alSym("veq"),
													[]any{
														alSym("vload"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("a"),
														[]any{alSym("-"), alSym("n"), 16},
													},
													[]any{
														alSym("vload"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("b"),
														[]any{alSym("-"), alSym("n"), 16},
													},
												},
											},
											0,
										},
										[]any{alSym("ret"), []any{nil}},
									},
									[]any{
										alSym("while"),
										[]any{alSym(">"), alSym("k"), 0},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{
													alSym("vred"),
													alSym("max"),
													[]any{
														alSym("veq"),
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
													},
												},
												0,
											},
											[]any{alSym("ret"), []any{nil}},
										},
										[]any{alSym("set!"), alSym("a"), []any{alSym("ptr+"), alSym("a"), 16}},
										[]any{alSym("set!"), alSym("b"), []any{alSym("ptr+"), alSym("b"), 16}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
									},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_eq_bytes_val",
							[]any{alSym("+"), alSym("ws"), []any{alSym("+"), alSym("i"), 14}},
							alSym("n"),
							[]any{alSym("+"), alSym("wsub"), 14},
							alSym("n"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_eq_bytes_val",
			[]any{
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("lb"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{alSym("if"), []any{alSym("!="), alSym("n"), alSym("lb")}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("pa"), alSym("pb")},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("n"), 16},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
								[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
								[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 4}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("vmask"),
										[]any{
											alSym("veq"),
											[]any{
												alSym("vload"),
												[]any{alSym("vec"), alSym("i8"), 16},
												alSym("a"),
												[]any{alSym("-"), alSym("n"), 16},
											},
											[]any{
												alSym("vload"),
												[]any{alSym("vec"), alSym("i8"), 16},
												alSym("b"),
												[]any{alSym("-"), alSym("n"), 16},
											},
										},
									},
									65535,
								},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("k"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
											},
										},
										65535,
									},
									[]any{alSym("ret"), []any{nil}},
								},
								[]any{alSym("set!"), alSym("a"), []any{alSym("ptr+"), alSym("a"), 16}},
								[]any{alSym("set!"), alSym("b"), []any{alSym("ptr+"), alSym("b"), 16}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{alSym("ret"), []any{alSym("true")}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 8},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), alSym("a"), 0},
											[]any{alSym("load"), alSym("i64"), alSym("b"), 0},
										},
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), alSym("a"), []any{alSym("-"), alSym("n"), 8}},
											[]any{alSym("load"), alSym("i64"), alSym("b"), []any{alSym("-"), alSym("n"), 8}},
										},
									},
									[]any{alSym("true")},
									[]any{nil},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 4},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("a"), 0}},
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("b"), 0}},
										},
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), alSym("a"), []any{alSym("-"), alSym("n"), 4}},
											},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), alSym("b"), []any{alSym("-"), alSym("n"), 4}},
											},
										},
									},
									[]any{alSym("true")},
									[]any{nil},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 2},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("a"), 0}},
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("b"), 0}},
										},
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i16"), alSym("a"), []any{alSym("-"), alSym("n"), 2}},
											},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i16"), alSym("b"), []any{alSym("-"), alSym("n"), 2}},
											},
										},
									},
									[]any{alSym("true")},
									[]any{nil},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 1},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("a"), 0}},
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("b"), 0}},
									},
									[]any{alSym("true")},
									[]any{nil},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{alSym("if"), []any{alSym("!="), alSym("n"), alSym("lb")}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("pa"), alSym("pb")},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("n"), 16},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
								[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
								[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 4}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("vred"),
										alSym("max"),
										[]any{
											alSym("veq"),
											[]any{
												alSym("vload"),
												[]any{alSym("vec"), alSym("i8"), 16},
												alSym("a"),
												[]any{alSym("-"), alSym("n"), 16},
											},
											[]any{
												alSym("vload"),
												[]any{alSym("vec"), alSym("i8"), 16},
												alSym("b"),
												[]any{alSym("-"), alSym("n"), 16},
											},
										},
									},
									0,
								},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("k"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("vred"),
											alSym("max"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
											},
										},
										0,
									},
									[]any{alSym("ret"), []any{nil}},
								},
								[]any{alSym("set!"), alSym("a"), []any{alSym("ptr+"), alSym("a"), 16}},
								[]any{alSym("set!"), alSym("b"), []any{alSym("ptr+"), alSym("b"), 16}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{alSym("ret"), []any{alSym("true")}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 8},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), alSym("a"), 0},
											[]any{alSym("load"), alSym("i64"), alSym("b"), 0},
										},
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), alSym("a"), []any{alSym("-"), alSym("n"), 8}},
											[]any{alSym("load"), alSym("i64"), alSym("b"), []any{alSym("-"), alSym("n"), 8}},
										},
									},
									[]any{alSym("true")},
									[]any{nil},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 4},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("a"), 0}},
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("b"), 0}},
										},
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), alSym("a"), []any{alSym("-"), alSym("n"), 4}},
											},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), alSym("b"), []any{alSym("-"), alSym("n"), 4}},
											},
										},
									},
									[]any{alSym("true")},
									[]any{nil},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 2},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("a"), 0}},
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("b"), 0}},
										},
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i16"), alSym("a"), []any{alSym("-"), alSym("n"), 2}},
											},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i16"), alSym("b"), []any{alSym("-"), alSym("n"), 2}},
											},
										},
									},
									[]any{alSym("true")},
									[]any{nil},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 1},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("a"), 0}},
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("b"), 0}},
									},
									[]any{alSym("true")},
									[]any{nil},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("call"), "rt_w1d_eq_bytes_raw", alSym("pa"), alSym("n"), alSym("pb"), alSym("lb")},
								0,
							},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
		},
	}
}

// Part 5 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
// `rt_w1d_string_eq_at_full` .. `rt_w1d_sfind_verify_resume` (4 routines), verbatim in template order.
// local
func xaAirRtW1dSlicePart05() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_string_eq_at_full",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("sub"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wsub"), alSym("i64"), []any{alSym("val->i64"), alSym("sub")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wsub"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ti"), alSym("i64"), []any{alSym("and"), alSym("wi"), 7}}},
					[]any{alSym("if"), []any{alSym("=="), alSym("ti"), 6}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("ti"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_num"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("sublen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wsub"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("i"), 0},
							[]any{alSym(">"), []any{alSym("+"), alSym("i"), alSym("sublen")}, alSym("slen")},
						},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("sublen"), 6}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("call"),
									"rt_w1d_eq_bytes_raw",
									[]any{alSym("+"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}, alSym("i")},
									alSym("sublen"),
									[]any{alSym("+"), []any{alSym("-"), alSym("wsub"), 2}, 16},
									alSym("sublen"),
								},
								0,
							},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_string_find_sb",
			[]any{
				[]any{alSym("hay"), alSym("val")},
				[]any{alSym("needle"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hay")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("needle")}},
					[]any{
						alSym("hlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wh")}, 6},
					},
					[]any{
						alSym("nlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wn")}, 6},
					},
					[]any{
						alSym("si"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("start")}, 3},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("si"), 0}, []any{alSym("set!"), alSym("si"), 0}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("nlen"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("si"), alSym("hlen")},
								[]any{alSym("i64->val"), -8},
								[]any{alSym("fix-word"), []any{alSym("shl"), alSym("si"), 3}},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("hlen"), alSym("nlen")}}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("si"), alSym("lim")},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c0"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("wn")}, 14},
								},
							},
							[]any{alSym("pos"), alSym("i64"), alSym("si")},
						},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
						[]any{
							alSym("while"),
							[]any{alSym("<="), alSym("pos"), alSym("lim")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hp1"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("hay")}, 14}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("hp1"), alSym("pos")},
										},
										alSym("c0"),
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("pos"), 63}, 0},
											[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("k"), alSym("i64"), 1}, []any{alSym("ok"), alSym("i64"), 1}},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("nlen")},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("and"), alSym("k"), 63}, 0},
												[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("hp2"),
														alSym("ptr"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("hay")}, 14}},
													},
													[]any{
														alSym("np2"),
														alSym("ptr"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("needle")}, 14}},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), alSym("hp2"), []any{alSym("+"), alSym("pos"), alSym("k")}},
														},
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np2"), alSym("k")}},
													},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
												},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("ok"), 0},
											[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
										},
										[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sfind_tail",
			[]any{
				[]any{alSym("hp"), alSym("ptr")},
				[]any{alSym("np"), alSym("ptr")},
				[]any{alSym("si"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
				[]any{alSym("nlen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("last_idx"), alSym("i64"), []any{alSym("-"), alSym("nlen"), 1}},
					[]any{
						alSym("c0"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np"), 0}},
					},
					[]any{
						alSym("clast"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), alSym("np"), alSym("last_idx")},
						},
					},
					[]any{alSym("pos"), alSym("i64"), alSym("si")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), alSym("pos"), alSym("lim")},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("hp"), alSym("pos")}},
								alSym("c0"),
							},
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										alSym("hp"),
										[]any{alSym("+"), alSym("pos"), alSym("last_idx")},
									},
								},
								alSym("clast"),
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("k"), alSym("i64"), 1}, []any{alSym("ok"), alSym("i64"), 1}},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("last_idx")},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), alSym("hp"), []any{alSym("+"), alSym("pos"), alSym("k")}},
										[]any{alSym("load"), alSym("i64"), alSym("np"), alSym("k")},
									},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ok"), 0},
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("last_idx")},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), alSym("hp"), []any{alSym("+"), alSym("pos"), alSym("k")}},
										},
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("np"), alSym("k")}},
									},
									[]any{alSym("set!"), alSym("ok"), 0},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("ok"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("last_idx")},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), alSym("hp"), []any{alSym("+"), alSym("pos"), alSym("k")}},
											},
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np"), alSym("k")}},
										},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("ok"), 0},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
							},
						},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sfind_verify_resume",
			[]any{
				[]any{alSym("hp"), alSym("ptr")},
				[]any{alSym("np"), alSym("ptr")},
				[]any{alSym("pos"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
				[]any{alSym("nlen"), alSym("i64")},
				[]any{alSym("m_in"), alSym("i64")},
				[]any{alSym("step"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("last_idx"), alSym("i64"), []any{alSym("-"), alSym("nlen"), 1}},
					[]any{alSym("mm"), alSym("i64"), alSym("m_in")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("mm"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cand"),
								alSym("ptr"),
								[]any{
									alSym("ptr+"),
									alSym("hp"),
									[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("mm")}},
								},
							},
							[]any{alSym("j"), alSym("i64"), 1},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<="), []any{alSym("+"), alSym("j"), 8}, alSym("last_idx")},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), alSym("cand"), alSym("j")},
									[]any{alSym("load"), alSym("i64"), alSym("np"), alSym("j")},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("<="), []any{alSym("+"), alSym("j"), 4}, alSym("last_idx")},
								[]any{
									alSym("=="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), alSym("cand"), alSym("j")},
									},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("np"), alSym("j")}},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 4}},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("j"), alSym("last_idx")},
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("cand"), alSym("j")}},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np"), alSym("j")}},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("j"), alSym("last_idx")},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{
										alSym("shl"),
										[]any{
											alSym("-"),
											[]any{alSym("ptr->i64"), alSym("cand")},
											[]any{alSym("ptr->i64"), alSym("hp")},
										},
										3,
									},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("mm"),
						[]any{alSym("and"), alSym("mm"), []any{alSym("-"), alSym("mm"), 1}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("pos"), alSym("step")}}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nxt"), alSym("lim")},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("x86-64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("step"), 32},
									[]any{alSym(">="), []any{alSym("-"), alSym("lim"), alSym("nxt")}, 31},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_sfind_avx2",
									alSym("hp"),
									alSym("np"),
									alSym("nxt"),
									alSym("lim"),
									alSym("nlen"),
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_sfind_sse2",
								alSym("hp"),
								alSym("np"),
								alSym("nxt"),
								alSym("lim"),
								alSym("nlen"),
							},
						},
						[]any{
							alSym("aarch64"),
							[]any{
								alSym("tailcall"),
								"rt_w1d_sfind_neon",
								alSym("hp"),
								alSym("np"),
								alSym("nxt"),
								alSym("lim"),
								alSym("nlen"),
							},
						},
						[]any{
							alSym("portable"),
							[]any{
								alSym("tailcall"),
								"rt_w1d_sfind_tail",
								alSym("hp"),
								alSym("np"),
								alSym("nxt"),
								alSym("lim"),
								alSym("nlen"),
							},
						},
					},
				},
			},
		},
	}
}

// Part 6 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
// `rt_w1d_sfind_sse2` .. `rt_w1d_sfind_swar` (4 routines), verbatim in template order.
// local
func xaAirRtW1dSlicePart06() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sfind_sse2",
			[]any{
				[]any{alSym("hp"), alSym("ptr")},
				[]any{alSym("np"), alSym("ptr")},
				[]any{alSym("si"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
				[]any{alSym("nlen"), alSym("i64")},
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
						[]any{alSym("<"), []any{alSym("-"), alSym("lim"), alSym("si")}, 15},
						[]any{
							alSym("tailcall"),
							"rt_w1d_sfind_tail",
							alSym("hp"),
							alSym("np"),
							alSym("si"),
							alSym("lim"),
							alSym("nlen"),
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cur0"), alSym("ptr"), []any{alSym("ptr+"), alSym("hp"), alSym("si")}},
							[]any{
								alSym("cur1"),
								alSym("ptr"),
								[]any{alSym("ptr+"), alSym("cur0"), []any{alSym("-"), alSym("nlen"), 1}},
							},
							[]any{
								alSym("end0"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("hp")}, []any{alSym("-"), alSym("lim"), 15}},
							},
							[]any{
								alSym("vc0"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{
									alSym("vbcast"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np"), 0}},
								},
							},
							[]any{
								alSym("vcl"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{
									alSym("vbcast"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), alSym("np"), []any{alSym("-"), alSym("nlen"), 1}},
									},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<="), []any{alSym("ptr->i64"), alSym("cur0")}, alSym("end0")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur0"), 0},
													alSym("vc0"),
												},
											},
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur1"), 0},
													alSym("vcl"),
												},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("pos"),
												alSym("i64"),
												[]any{
													alSym("-"),
													[]any{alSym("ptr->i64"), alSym("cur0")},
													[]any{alSym("ptr->i64"), alSym("hp")},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("nlen"), 2},
											[]any{
												alSym("ret"),
												[]any{
													alSym("fix-word"),
													[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
												},
											},
										},
										[]any{
											alSym("tailcall"),
											"rt_w1d_sfind_verify_resume",
											alSym("hp"),
											alSym("np"),
											alSym("pos"),
											alSym("lim"),
											alSym("nlen"),
											alSym("m"),
											16,
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("cur0"), []any{alSym("ptr+"), alSym("cur0"), 16}},
							[]any{alSym("set!"), alSym("cur1"), []any{alSym("ptr+"), alSym("cur1"), 16}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("pos"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{alSym("ptr->i64"), alSym("cur0")},
										[]any{alSym("ptr->i64"), alSym("hp")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("pos"), alSym("lim")},
								[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_sfind_tail",
								alSym("hp"),
								alSym("np"),
								alSym("pos"),
								alSym("lim"),
								alSym("nlen"),
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("tailcall"),
						"rt_w1d_sfind_tail",
						alSym("hp"),
						alSym("np"),
						alSym("si"),
						alSym("lim"),
						alSym("nlen"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sfind_avx2",
			[]any{
				[]any{alSym("hp"), alSym("ptr")},
				[]any{alSym("np"), alSym("ptr")},
				[]any{alSym("si"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
				[]any{alSym("nlen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cur0"), alSym("ptr"), []any{alSym("ptr+"), alSym("hp"), alSym("si")}},
							[]any{
								alSym("cur1"),
								alSym("ptr"),
								[]any{alSym("ptr+"), alSym("cur0"), []any{alSym("-"), alSym("nlen"), 1}},
							},
							[]any{
								alSym("end0"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("hp")}, []any{alSym("-"), alSym("lim"), 31}},
							},
							[]any{
								alSym("vc0"),
								[]any{alSym("vec"), alSym("i8"), 32},
								[]any{
									alSym("vbcast"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np"), 0}},
								},
							},
							[]any{
								alSym("vcl"),
								[]any{alSym("vec"), alSym("i8"), 32},
								[]any{
									alSym("vbcast"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), alSym("np"), []any{alSym("-"), alSym("nlen"), 1}},
									},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<="), []any{alSym("ptr->i64"), alSym("cur0")}, alSym("end0")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur0"), 0},
													alSym("vc0"),
												},
											},
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur1"), 0},
													alSym("vcl"),
												},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("vzeroupper")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("pos"),
													alSym("i64"),
													[]any{
														alSym("-"),
														[]any{alSym("ptr->i64"), alSym("cur0")},
														[]any{alSym("ptr->i64"), alSym("hp")},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("nlen"), 2},
												[]any{
													alSym("ret"),
													[]any{
														alSym("fix-word"),
														[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
													},
												},
											},
											[]any{
												alSym("tailcall"),
												"rt_w1d_sfind_verify_resume",
												alSym("hp"),
												alSym("np"),
												alSym("pos"),
												alSym("lim"),
												alSym("nlen"),
												alSym("m"),
												32,
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("cur0"), []any{alSym("ptr+"), alSym("cur0"), 32}},
							[]any{alSym("set!"), alSym("cur1"), []any{alSym("ptr+"), alSym("cur1"), 32}},
						},
						[]any{alSym("vzeroupper")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("pos"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{alSym("ptr->i64"), alSym("cur0")},
										[]any{alSym("ptr->i64"), alSym("hp")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("pos"), alSym("lim")},
								[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_sfind_sse2",
								alSym("hp"),
								alSym("np"),
								alSym("pos"),
								alSym("lim"),
								alSym("nlen"),
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("tailcall"),
						"rt_w1d_sfind_tail",
						alSym("hp"),
						alSym("np"),
						alSym("si"),
						alSym("lim"),
						alSym("nlen"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sfind_neon",
			[]any{
				[]any{alSym("hp"), alSym("ptr")},
				[]any{alSym("np"), alSym("ptr")},
				[]any{alSym("si"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
				[]any{alSym("nlen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), []any{alSym("-"), alSym("lim"), alSym("si")}, 15},
						[]any{
							alSym("tailcall"),
							"rt_w1d_sfind_tail",
							alSym("hp"),
							alSym("np"),
							alSym("si"),
							alSym("lim"),
							alSym("nlen"),
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cur0"), alSym("ptr"), []any{alSym("ptr+"), alSym("hp"), alSym("si")}},
							[]any{
								alSym("cur1"),
								alSym("ptr"),
								[]any{alSym("ptr+"), alSym("cur0"), []any{alSym("-"), alSym("nlen"), 1}},
							},
							[]any{
								alSym("end0"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("hp")}, []any{alSym("-"), alSym("lim"), 15}},
							},
							[]any{
								alSym("vc0"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{
									alSym("vbcast"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np"), 0}},
								},
							},
							[]any{
								alSym("vcl"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{
									alSym("vbcast"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), alSym("np"), []any{alSym("-"), alSym("nlen"), 1}},
									},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<="), []any{alSym("ptr->i64"), alSym("cur0")}, alSym("end0")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("e0"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{
											alSym("veq"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur0"), 0},
											alSym("vc0"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("vred"), alSym("min"), alSym("e0")}, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("m"),
												alSym("i64"),
												[]any{
													alSym("and"),
													[]any{alSym("vmask"), alSym("e0")},
													[]any{
														alSym("vmask"),
														[]any{
															alSym("veq"),
															[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur1"), 0},
															alSym("vcl"),
														},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("m"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("pos"),
														alSym("i64"),
														[]any{
															alSym("-"),
															[]any{alSym("ptr->i64"), alSym("cur0")},
															[]any{alSym("ptr->i64"), alSym("hp")},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("nlen"), 2},
													[]any{
														alSym("ret"),
														[]any{
															alSym("fix-word"),
															[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
														},
													},
												},
												[]any{
													alSym("tailcall"),
													"rt_w1d_sfind_verify_resume",
													alSym("hp"),
													alSym("np"),
													alSym("pos"),
													alSym("lim"),
													alSym("nlen"),
													alSym("m"),
													16,
												},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("cur0"), []any{alSym("ptr+"), alSym("cur0"), 16}},
							[]any{alSym("set!"), alSym("cur1"), []any{alSym("ptr+"), alSym("cur1"), 16}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("pos"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{alSym("ptr->i64"), alSym("cur0")},
										[]any{alSym("ptr->i64"), alSym("hp")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("pos"), alSym("lim")},
								[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_sfind_tail",
								alSym("hp"),
								alSym("np"),
								alSym("pos"),
								alSym("lim"),
								alSym("nlen"),
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("tailcall"),
						"rt_w1d_sfind_tail",
						alSym("hp"),
						alSym("np"),
						alSym("si"),
						alSym("lim"),
						alSym("nlen"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sfind_swar",
			[]any{
				[]any{alSym("hp"), alSym("ptr")},
				[]any{alSym("np"), alSym("ptr")},
				[]any{alSym("si"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
				[]any{alSym("nlen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("last_idx"), alSym("i64"), []any{alSym("-"), alSym("nlen"), 1}},
					[]any{
						alSym("c0"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np"), 0}},
					},
					[]any{
						alSym("clast"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), alSym("np"), alSym("last_idx")},
						},
					},
					[]any{alSym("ones"), alSym("i64"), 72340172838076673},
					[]any{alSym("highs"), alSym("i64"), -9187201950435737472},
					[]any{alSym("pat0"), alSym("i64"), []any{alSym("*"), alSym("c0"), alSym("ones")}},
					[]any{alSym("patl"), alSym("i64"), []any{alSym("*"), alSym("clast"), alSym("ones")}},
					[]any{alSym("swar_lim"), alSym("i64"), []any{alSym("-"), alSym("lim"), 7}},
					[]any{alSym("pos"), alSym("i64"), alSym("si")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), alSym("pos"), alSym("swar_lim")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("x0"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{alSym("load"), alSym("i64"), alSym("hp"), alSym("pos")},
									alSym("pat0"),
								},
							},
							[]any{
								alSym("hz0"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("and"),
										[]any{alSym("-"), alSym("x0"), alSym("ones")},
										[]any{alSym("xor"), alSym("x0"), -1},
									},
									alSym("highs"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("hz0"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("x1"),
										alSym("i64"),
										[]any{
											alSym("xor"),
											[]any{
												alSym("load"),
												alSym("i64"),
												alSym("hp"),
												[]any{alSym("+"), alSym("pos"), alSym("last_idx")},
											},
											alSym("patl"),
										},
									},
									[]any{
										alSym("hz"),
										alSym("i64"),
										[]any{
											alSym("and"),
											alSym("hz0"),
											[]any{
												alSym("and"),
												[]any{
													alSym("and"),
													[]any{alSym("-"), alSym("x1"), alSym("ones")},
													[]any{alSym("xor"), alSym("x1"), -1},
												},
												alSym("highs"),
											},
										},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("!="), alSym("hz"), 0},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("off"), alSym("i64"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hz")}, 3}},
											[]any{alSym("cand"), alSym("i64"), []any{alSym("+"), alSym("pos"), alSym("off")}},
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
														[]any{alSym("load"), alSym("i8"), alSym("hp"), alSym("cand")},
													},
													alSym("c0"),
												},
												[]any{
													alSym("=="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i8"),
															alSym("hp"),
															[]any{alSym("+"), alSym("cand"), alSym("last_idx")},
														},
													},
													alSym("clast"),
												},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("ok"), alSym("i64"), 1}, []any{alSym("k"), alSym("i64"), 1}},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("nlen"), 2},
													[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("cand"), 3}}},
												},
												[]any{
													alSym("while"),
													[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("last_idx")},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{alSym("load"), alSym("i64"), alSym("hp"), []any{alSym("+"), alSym("cand"), alSym("k")}},
															[]any{alSym("load"), alSym("i64"), alSym("np"), alSym("k")},
														},
														[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("ok"), 0},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("k"), alSym("last_idx")},
														[]any{
															alSym("if"),
															[]any{
																alSym("!="),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i8"), alSym("hp"), []any{alSym("+"), alSym("cand"), alSym("k")}},
																},
																[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np"), alSym("k")}},
															},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
														},
														[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("ok"), 0},
													[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("cand"), 3}}},
												},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("hz"),
										[]any{alSym("and"), alSym("hz"), []any{alSym("-"), alSym("hz"), 1}},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("pos"), alSym("lim")},
					[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_sfind_tail",
					alSym("hp"),
					alSym("np"),
					alSym("pos"),
					alSym("lim"),
					alSym("nlen"),
				},
			},
		},
	}
}

// Part 7 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
// `rt_w1d_string_find_dispatch` .. `rt_b_string_find` (2 routines), verbatim in template order.
// local
func xaAirRtW1dSlicePart07() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_string_find_dispatch",
			[]any{
				[]any{alSym("wh"), alSym("i64")},
				[]any{alSym("wn"), alSym("i64")},
				[]any{alSym("si"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("hlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wh")}, 6},
					},
					[]any{
						alSym("nlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wn")}, 6},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("nlen"), 0},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("si"), alSym("hlen")},
							[]any{alSym("i64->val"), -8},
							[]any{alSym("fix-word"), []any{alSym("shl"), alSym("si"), 3}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("nlen"), 1},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("si"), alSym("hlen")},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_find_byte_words",
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wh"), 14}},
							alSym("si"),
							alSym("hlen"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("wn")}, 14},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("hlen"), alSym("nlen")}}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("si"), alSym("lim")},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("x86-64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), []any{alSym("-"), alSym("lim"), alSym("si")}, 31},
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
								[]any{
									alSym("tailcall"),
									"rt_w1d_sfind_avx2",
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wh"), 14}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wn"), 14}},
									alSym("si"),
									alSym("lim"),
									alSym("nlen"),
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_sfind_sse2",
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wh"), 14}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wn"), 14}},
								alSym("si"),
								alSym("lim"),
								alSym("nlen"),
							},
						},
						[]any{
							alSym("aarch64"),
							[]any{
								alSym("tailcall"),
								"rt_w1d_sfind_neon",
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wh"), 14}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wn"), 14}},
								alSym("si"),
								alSym("lim"),
								alSym("nlen"),
							},
						},
						[]any{
							alSym("portable"),
							[]any{
								alSym("tailcall"),
								"rt_w1d_sfind_swar",
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wh"), 14}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wn"), 14}},
								alSym("si"),
								alSym("lim"),
								alSym("nlen"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_find",
			[]any{
				[]any{alSym("hay"), alSym("val")},
				[]any{alSym("needle"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hay")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("needle")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("tailcall"),
						"rt_w1d_string_find_sb",
						[]any{alSym("i64->val"), alSym("wh")},
						[]any{alSym("i64->val"), alSym("wn")},
						[]any{alSym("i64->val"), alSym("ws")},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("ws"), 3}}},
					[]any{alSym("if"), []any{alSym("<"), alSym("si"), 0}, []any{alSym("set!"), alSym("si"), 0}},
					[]any{alSym("tailcall"), "rt_w1d_string_find_dispatch", alSym("wh"), alSym("wn"), alSym("si")},
				},
			},
		},
	}
}

// Returns Wave 1 Data zero-copy string slice routines (slice, ref, eq, conversions)
// along with range-based string equality, search, and join utilities.
func xaAirRtW1dSliceRoutines() any {
	return xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dSlicePart01(),
			xaAirRtW1dSlicePart02(),
			xaAirRtW1dSlicePart03(),
			xaAirRtW1dSlicePart04(),
			xaAirRtW1dSlicePart05(),
			xaAirRtW1dSlicePart06(),
			xaAirRtW1dSlicePart07(),
		},
	)
}

// Part 1 of the Group F SHA-256/HMAC routine bundle assembled by xa-air-rt-w1d-crypto-routines:
// `rt_w1d_sha256_block` .. `rt_w1d_sha_final` (4 routines), verbatim in template order.
// local
func xaAirRtW1dCryptoPart01() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_block",
			[]any{[]any{alSym("st"), alSym("ptr")}, []any{alSym("blk"), alSym("i64")}},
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
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
						0,
					},
					0,
				},
				[]any{alSym("tailcall"), "rt_sha256_blocks_shani", alSym("st"), alSym("blk"), 1},
				[]any{alSym("tailcall"), "rt_w1d_sha256_block_scalar", alSym("st"), alSym("blk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha_init",
			[]any{[]any{alSym("st"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("memcpy"),
				alSym("st"),
				[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}}},
				32,
			},
			[]any{alSym("store"), alSym("i64"), alSym("st"), 32, 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha_update",
			[]any{
				[]any{alSym("st"), alSym("ptr")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tot0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}},
					[]any{alSym("fill"), alSym("i64"), []any{alSym("and"), alSym("tot0"), 63}},
					[]any{alSym("pos"), alSym("i64"), 0},
					[]any{alSym("sbuf"), alSym("i64"), []any{alSym("+"), []any{alSym("ptr->i64"), alSym("st")}, 40}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					32,
					[]any{alSym("+"), alSym("tot0"), alSym("n")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("fill"), 0},
						[]any{alSym(">="), []any{alSym("+"), alSym("fill"), alSym("n")}, 64},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("need"), alSym("i64"), []any{alSym("-"), 64, alSym("fill")}}},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), alSym("fill")}},
							[]any{alSym("i64->ptr"), alSym("buf")},
							alSym("need"),
						},
						[]any{alSym("call-void"), "rt_w1d_sha256_block", alSym("st"), alSym("sbuf")},
						[]any{alSym("set!"), alSym("pos"), alSym("need")},
						[]any{alSym("set!"), alSym("fill"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), alSym("pos")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rem_b"),
								alSym("i64"),
								[]any{alSym("shr"), []any{alSym("-"), alSym("n"), alSym("pos")}, 6},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("rem_b"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("end_p"),
										alSym("i64"),
										[]any{alSym("+"), alSym("pos"), []any{alSym("shl"), alSym("rem_b"), 6}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
											0,
										},
										0,
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("call-void"),
											"rt_sha256_blocks_shani",
											alSym("st"),
											[]any{alSym("+"), alSym("buf"), alSym("pos")},
											alSym("rem_b"),
										},
										[]any{alSym("set!"), alSym("pos"), alSym("end_p")},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("pos"), alSym("end_p")},
										[]any{
											alSym("call-void"),
											"rt_w1d_sha256_block_scalar",
											alSym("st"),
											[]any{alSym("+"), alSym("buf"), alSym("pos")},
										},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 64}},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("n"), alSym("pos")}}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("rem"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), alSym("fill")}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("pos")}},
							alSym("rem"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha_final",
			[]any{[]any{alSym("st"), alSym("ptr")}, []any{alSym("out32"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tot"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}},
					[]any{alSym("fill"), alSym("i64"), []any{alSym("and"), alSym("tot"), 63}},
					[]any{alSym("sbuf"), alSym("i64"), []any{alSym("+"), []any{alSym("ptr->i64"), alSym("st")}, 40}},
					[]any{alSym("sptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sbuf")}},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("sptr"),
					alSym("fill"),
					[]any{alSym("trunc"), alSym("i8"), 128},
				},
				[]any{alSym("set!"), alSym("fill"), []any{alSym("+"), alSym("fill"), 1}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("fill"), 56},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("fill"), 64},
							[]any{
								alSym("memset"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), alSym("fill")}},
								[]any{alSym("trunc"), alSym("i8"), 0},
								[]any{alSym("-"), 64, alSym("fill")},
							},
						},
						[]any{alSym("call-void"), "rt_w1d_sha256_block", alSym("st"), alSym("sbuf")},
						[]any{alSym("set!"), alSym("fill"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("fill"), 56},
					[]any{
						alSym("memset"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), alSym("fill")}},
						[]any{alSym("trunc"), alSym("i8"), 0},
						[]any{alSym("-"), 56, alSym("fill")},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("sptr"),
					56,
					[]any{alSym("bswap64"), []any{alSym("shl"), alSym("tot"), 3}},
				},
				[]any{alSym("call-void"), "rt_w1d_sha256_block", alSym("st"), alSym("sbuf")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out32")}}},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						0,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						4,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						8,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						12,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						16,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						20,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 20}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						24,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 24}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						28,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 28}},
					},
				},
			},
		},
	}
}

// Part 2 of the Group F SHA-256/HMAC routine bundle assembled by xa-air-rt-w1d-crypto-routines:
// `rt_sha256_raw` .. `rt_b_sha256` (2 routines), verbatim in template order.
// local
func xaAirRtW1dCryptoPart02() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_sha256_raw",
			[]any{
				[]any{alSym("msg_ptr"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("out32_ptr"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("scratch"), alSym("ptr"), []any{alSym("alloca"), 96}},
					[]any{alSym("st"), alSym("ptr"), alSym("scratch")},
					[]any{alSym("blk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 32}},
					[]any{
						alSym("h0p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}}},
					},
					[]any{
						alSym("shani"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
							0,
						},
					},
					[]any{alSym("pos"), alSym("i64"), 0},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("st"),
					0,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 0},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("st"),
					16,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 16},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("mlen"), 64},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("nblks"), alSym("i64"), []any{alSym("shr"), alSym("mlen"), 6}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("shani"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_sha256_blocks_shani",
									alSym("st"),
									alSym("msg_ptr"),
									alSym("nblks"),
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("shl"), alSym("nblks"), 6}},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("end_p"), alSym("i64"), []any{alSym("shl"), alSym("nblks"), 6}}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("end_p")},
									[]any{
										alSym("call-void"),
										"rt_w1d_sha256_block_scalar",
										alSym("st"),
										[]any{alSym("+"), alSym("msg_ptr"), alSym("pos")},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 64}},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("mlen"), alSym("pos")}},
						[]any{
							alSym("mptr"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg_ptr"), alSym("pos")}},
						},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("rem")},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("blk"),
							alSym("i"),
							[]any{alSym("load"), alSym("i64"), alSym("mptr"), alSym("i")},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("rem"), 56},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), alSym("blk"), 56, 0},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("rem")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("blk"),
									alSym("i"),
									[]any{alSym("load"), alSym("i8"), alSym("mptr"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("blk"),
								alSym("rem"),
								[]any{alSym("trunc"), alSym("i8"), 128},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("shani"), 0},
								[]any{
									alSym("call-void"),
									"rt_sha256_blocks_shani",
									alSym("st"),
									[]any{alSym("ptr->i64"), alSym("blk")},
									1,
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_sha256_block_scalar",
									alSym("st"),
									[]any{alSym("ptr->i64"), alSym("blk")},
								},
							},
							[]any{alSym("store"), alSym("i64"), alSym("blk"), 0, 0},
							[]any{alSym("store"), alSym("i64"), alSym("blk"), 8, 0},
							[]any{alSym("store"), alSym("i64"), alSym("blk"), 16, 0},
							[]any{alSym("store"), alSym("i64"), alSym("blk"), 24, 0},
							[]any{alSym("store"), alSym("i64"), alSym("blk"), 32, 0},
							[]any{alSym("store"), alSym("i64"), alSym("blk"), 40, 0},
							[]any{alSym("store"), alSym("i64"), alSym("blk"), 48, 0},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("let"),
								[]any{[]any{alSym("z"), alSym("i64"), alSym("i")}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("z"), 56},
									[]any{alSym("store"), alSym("i64"), alSym("blk"), alSym("z"), 0},
									[]any{alSym("set!"), alSym("z"), []any{alSym("+"), alSym("z"), 8}},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("rem")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("blk"),
									alSym("i"),
									[]any{alSym("load"), alSym("i8"), alSym("mptr"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("blk"),
								alSym("rem"),
								[]any{alSym("trunc"), alSym("i8"), 128},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("blk"),
						56,
						[]any{alSym("bswap64"), []any{alSym("shl"), alSym("mlen"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("shani"), 0},
						[]any{
							alSym("call-void"),
							"rt_sha256_blocks_shani",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("blk")},
							1,
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sha256_block_scalar",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("blk")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out32_ptr")}}},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						0,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						4,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						8,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						12,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						16,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						20,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 20}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						24,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 24}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("op"),
						28,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 28}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sha256",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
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
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("slen0"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
									8,
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("slen0"), 6}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("hp0"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
						[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("hp0"), 56}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
							[]any{alSym("u>="), alSym("nxt"), alSym("hp0")},
							[]any{alSym("u<="), alSym("nxt"), alSym("lim")},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("hp-set"), alSym("nxt")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}},
									[]any{alSym("os"), alSym("i64"), []any{alSym("-"), alSym("ws"), 2}},
									[]any{
										alSym("slen"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
									},
								},
								[]any{alSym("store"), alSym("i64"), alSym("op"), 0, 14352},
								[]any{alSym("store"), alSym("i64"), alSym("op"), 8, 32},
								[]any{alSym("store"), alSym("i64"), alSym("op"), 48, 0},
								[]any{
									alSym("call-void"),
									"rt_sha256_raw",
									[]any{alSym("+"), alSym("os"), 16},
									alSym("slen"),
									[]any{alSym("+"), alSym("hp0"), 16},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp0"), 2}}},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 32}},
							[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
							[]any{
								alSym("slen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
							},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
						},
						[]any{
							alSym("call-void"),
							"rt_sha256_raw",
							[]any{alSym("+"), alSym("os"), 16},
							alSym("slen"),
							[]any{alSym("+"), alSym("oo"), 16},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
	}
}

// Piece 1 of the oversized `rt_hmac_sha256_raw` routine form: consecutive child forms of one
// nested list, verbatim, spliced back in order by xa-air-rt-w1d-hmac-sha256-raw-form.
// local
func xaAirRtW1dHmacSha256RawPiece1() any {
	return []any{
		alSym("let*"),
		[]any{
			[]any{alSym("scratch"), alSym("ptr"), []any{alSym("alloca"), 288}},
			[]any{
				alSym("shani"),
				alSym("i64"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
					0,
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("klen"), 32},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("kptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("kp")}},
					[]any{alSym("k0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("kptr"), 0}},
					[]any{alSym("k1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("kptr"), 8}},
					[]any{alSym("k2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("kptr"), 16}},
					[]any{alSym("k3"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("kptr"), 24}},
					[]any{
						alSym("hcp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_hmac_consts"}}},
					},
					[]any{
						alSym("ip16"),
						[]any{alSym("vec"), alSym("i8"), 16},
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 0},
					},
					[]any{
						alSym("op16"),
						[]any{alSym("vec"), alSym("i8"), 16},
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 16},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					32,
					[]any{alSym("xor"), alSym("k0"), 3906369333256140342},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					40,
					[]any{alSym("xor"), alSym("k1"), 3906369333256140342},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					48,
					[]any{alSym("xor"), alSym("k2"), 3906369333256140342},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					56,
					[]any{alSym("xor"), alSym("k3"), 3906369333256140342},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("scratch"),
					64,
					alSym("ip16"),
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("scratch"),
					80,
					alSym("ip16"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					160,
					[]any{alSym("xor"), alSym("k0"), 6655295901103053916},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					168,
					[]any{alSym("xor"), alSym("k1"), 6655295901103053916},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					176,
					[]any{alSym("xor"), alSym("k2"), 6655295901103053916},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					184,
					[]any{alSym("xor"), alSym("k3"), 6655295901103053916},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("scratch"),
					192,
					alSym("op16"),
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("scratch"),
					208,
					alSym("op16"),
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("klen"), 64},
				[]any{
					alSym("progn"),
					[]any{
						alSym("call-void"),
						"rt_sha256_raw",
						alSym("kp"),
						alSym("klen"),
						[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("k0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("scratch"), 32}},
							[]any{alSym("k1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("scratch"), 40}},
							[]any{alSym("k2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("scratch"), 48}},
							[]any{alSym("k3"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("scratch"), 56}},
							[]any{
								alSym("hcp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_hmac_consts"}}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							32,
							[]any{alSym("xor"), alSym("k0"), 3906369333256140342},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							40,
							[]any{alSym("xor"), alSym("k1"), 3906369333256140342},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							48,
							[]any{alSym("xor"), alSym("k2"), 3906369333256140342},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							56,
							[]any{alSym("xor"), alSym("k3"), 3906369333256140342},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ip16"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 0},
								},
								[]any{
									alSym("op16"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 16},
								},
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("i8"), 16},
								alSym("scratch"),
								64,
								alSym("ip16"),
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("i8"), 16},
								alSym("scratch"),
								80,
								alSym("ip16"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("scratch"),
								160,
								[]any{alSym("xor"), alSym("k0"), 6655295901103053916},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("scratch"),
								168,
								[]any{alSym("xor"), alSym("k1"), 6655295901103053916},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("scratch"),
								176,
								[]any{alSym("xor"), alSym("k2"), 6655295901103053916},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("scratch"),
								184,
								[]any{alSym("xor"), alSym("k3"), 6655295901103053916},
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("i8"), 16},
								alSym("scratch"),
								192,
								alSym("op16"),
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("i8"), 16},
								alSym("scratch"),
								208,
								alSym("op16"),
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("kptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("kp")}},
						[]any{alSym("ipad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 32}},
						[]any{alSym("opad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 160}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("klen")},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ipad"),
							alSym("i"),
							[]any{alSym("load"), alSym("i64"), alSym("kptr"), alSym("i")},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("z"), alSym("i64"), alSym("i")}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("z"), 64},
							[]any{alSym("store"), alSym("i64"), alSym("ipad"), alSym("z"), 0},
							[]any{alSym("set!"), alSym("z"), []any{alSym("+"), alSym("z"), 8}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("klen")},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("ipad"),
							alSym("i"),
							[]any{alSym("load"), alSym("i8"), alSym("kptr"), alSym("i")},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("j"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), 8},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("kw"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), alSym("ipad"), alSym("j"), 8, 0},
									},
								},
								[]any{
									alSym("storex"),
									alSym("i64"),
									alSym("ipad"),
									alSym("j"),
									8,
									0,
									[]any{alSym("xor"), alSym("kw"), 3906369333256140342},
								},
								[]any{
									alSym("storex"),
									alSym("i64"),
									alSym("opad"),
									alSym("j"),
									8,
									0,
									[]any{alSym("xor"), alSym("kw"), 6655295901103053916},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
					},
				},
			},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("h0p"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}}},
				},
			},
			[]any{
				alSym("vstore"),
				[]any{alSym("vec"), alSym("i8"), 16},
				alSym("scratch"),
				0,
				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 0},
			},
			[]any{
				alSym("vstore"),
				[]any{alSym("vec"), alSym("i8"), 16},
				alSym("scratch"),
				16,
				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 16},
			},
		},
	}
}

// Piece 2 of the oversized `rt_hmac_sha256_raw` routine form: consecutive child forms of one
// nested list, verbatim, spliced back in order by xa-air-rt-w1d-hmac-sha256-raw-form.
// local
func xaAirRtW1dHmacSha256RawPiece2() any {
	return []any{
		[]any{
			alSym("if"),
			[]any{alSym("<"), alSym("mlen"), 56},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("mptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("mp")}},
					[]any{alSym("mblk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 96}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("mlen")},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("mblk"),
						alSym("i"),
						[]any{alSym("load"), alSym("i64"), alSym("mptr"), alSym("i")},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("z"), alSym("i64"), alSym("i")}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("z"), 56},
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), alSym("z"), 0},
						[]any{alSym("set!"), alSym("z"), []any{alSym("+"), alSym("z"), 8}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("mlen")},
					[]any{
						alSym("store"),
						alSym("i8"),
						alSym("mblk"),
						alSym("i"),
						[]any{alSym("load"), alSym("i8"), alSym("mptr"), alSym("i")},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("mblk"),
					alSym("mlen"),
					[]any{alSym("trunc"), alSym("i8"), 128},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					152,
					[]any{alSym("bswap64"), []any{alSym("shl"), []any{alSym("+"), 64, alSym("mlen")}, 3}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("shani"), 0},
					[]any{
						alSym("call-void"),
						"rt_sha256_blocks_shani",
						alSym("scratch"),
						[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
						2,
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_w1d_sha256_block_scalar",
							alSym("scratch"),
							[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sha256_block_scalar",
							alSym("scratch"),
							[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 96},
						},
					},
				},
			},
			[]any{
				alSym("progn"),
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("shani"), 0},
					[]any{
						alSym("call-void"),
						"rt_sha256_blocks_shani",
						alSym("scratch"),
						[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
						1,
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sha256_block_scalar",
						alSym("scratch"),
						[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pos"), alSym("i64"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("mlen"), 64},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("nblks"), alSym("i64"), []any{alSym("shr"), alSym("mlen"), 6}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("shani"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("call-void"),
										"rt_sha256_blocks_shani",
										alSym("scratch"),
										alSym("mp"),
										alSym("nblks"),
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("shl"), alSym("nblks"), 6}},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("end_p"), alSym("i64"), []any{alSym("shl"), alSym("nblks"), 6}}},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("pos"), alSym("end_p")},
										[]any{
											alSym("call-void"),
											"rt_w1d_sha256_block_scalar",
											alSym("scratch"),
											[]any{alSym("+"), alSym("mp"), alSym("pos")},
										},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 64}},
									},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("mlen"), alSym("pos")}},
							[]any{
								alSym("mptr"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("mp"), alSym("pos")}},
							},
							[]any{alSym("mblk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 96}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("rem")},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("mblk"),
								alSym("i"),
								[]any{alSym("load"), alSym("i64"), alSym("mptr"), alSym("i")},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("rem"), 56},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), alSym("mblk"), 56, 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("rem")},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("mblk"),
										alSym("i"),
										[]any{alSym("load"), alSym("i8"), alSym("mptr"), alSym("i")},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("mblk"),
									alSym("rem"),
									[]any{alSym("trunc"), alSym("i8"), 128},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("shani"), 0},
									[]any{
										alSym("call-void"),
										"rt_sha256_blocks_shani",
										alSym("scratch"),
										[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 96},
										1,
									},
									[]any{
										alSym("call-void"),
										"rt_w1d_sha256_block_scalar",
										alSym("scratch"),
										[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 96},
									},
								},
								[]any{alSym("store"), alSym("i64"), alSym("mblk"), 0, 0},
								[]any{alSym("store"), alSym("i64"), alSym("mblk"), 8, 0},
								[]any{alSym("store"), alSym("i64"), alSym("mblk"), 16, 0},
								[]any{alSym("store"), alSym("i64"), alSym("mblk"), 24, 0},
								[]any{alSym("store"), alSym("i64"), alSym("mblk"), 32, 0},
								[]any{alSym("store"), alSym("i64"), alSym("mblk"), 40, 0},
								[]any{alSym("store"), alSym("i64"), alSym("mblk"), 48, 0},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("let"),
									[]any{[]any{alSym("z"), alSym("i64"), alSym("i")}},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("z"), 56},
										[]any{alSym("store"), alSym("i64"), alSym("mblk"), alSym("z"), 0},
										[]any{alSym("set!"), alSym("z"), []any{alSym("+"), alSym("z"), 8}},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("rem")},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("mblk"),
										alSym("i"),
										[]any{alSym("load"), alSym("i8"), alSym("mptr"), alSym("i")},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("mblk"),
									alSym("rem"),
									[]any{alSym("trunc"), alSym("i8"), 128},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("mblk"),
							56,
							[]any{alSym("bswap64"), []any{alSym("shl"), []any{alSym("+"), 64, alSym("mlen")}, 3}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("shani"), 0},
							[]any{
								alSym("call-void"),
								"rt_sha256_blocks_shani",
								alSym("scratch"),
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 96},
								1,
							},
							[]any{
								alSym("call-void"),
								"rt_w1d_sha256_block_scalar",
								alSym("scratch"),
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 96},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("scratch"),
			224,
			[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 0}},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("scratch"),
			228,
			[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 4}},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("scratch"),
			232,
			[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 8}},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("scratch"),
			236,
			[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 12}},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("scratch"),
			240,
			[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 16}},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("scratch"),
			244,
			[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 20}},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("scratch"),
			248,
			[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 24}},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("scratch"),
			252,
			[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 28}},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("hcp"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_hmac_consts"}}},
				},
				[]any{
					alSym("h0p"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}}},
				},
			},
			[]any{
				alSym("vstore"),
				[]any{alSym("vec"), alSym("i8"), 16},
				alSym("scratch"),
				256,
				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 32},
			},
			[]any{
				alSym("vstore"),
				[]any{alSym("vec"), alSym("i8"), 16},
				alSym("scratch"),
				272,
				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 48},
			},
			[]any{
				alSym("vstore"),
				[]any{alSym("vec"), alSym("i8"), 16},
				alSym("scratch"),
				0,
				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 0},
			},
			[]any{
				alSym("vstore"),
				[]any{alSym("vec"), alSym("i8"), 16},
				alSym("scratch"),
				16,
				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 16},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("!="), alSym("shani"), 0},
			[]any{
				alSym("call-void"),
				"rt_sha256_blocks_shani",
				alSym("scratch"),
				[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 160},
				2,
			},
			[]any{
				alSym("progn"),
				[]any{
					alSym("call-void"),
					"rt_w1d_sha256_block_scalar",
					alSym("scratch"),
					[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 160},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_sha256_block_scalar",
					alSym("scratch"),
					[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 224},
				},
			},
		},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("outp")}}},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("op"),
				0,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 0}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("op"),
				4,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 4}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("op"),
				8,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 8}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("op"),
				12,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 12}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("op"),
				16,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 16}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("op"),
				20,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 20}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("op"),
				24,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 24}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("op"),
				28,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 28}},
			},
		},
	}
}

// Rebuilds the oversized `rt_hmac_sha256_raw` routine form from inline quoted heads and same-shard
// pieces so no helper exceeds the function size cap; the result is `equal` to the original.
// local
func xaAirRtW1dHmacSha256RawForm() any {
	return xaAirRtW1dConcat(
		[]any{
			[]any{
				alSym("routine"),
				"rt_hmac_sha256_raw",
				[]any{
					[]any{alSym("kp"), alSym("i64")},
					[]any{alSym("klen"), alSym("i64")},
					[]any{alSym("mp"), alSym("i64")},
					[]any{alSym("mlen"), alSym("i64")},
					[]any{alSym("outp"), alSym("i64")},
				},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
			},
			[]any{xaAirRtW1dConcat([]any{xaAirRtW1dHmacSha256RawPiece1(), xaAirRtW1dHmacSha256RawPiece2()})},
		},
	)
}

// Part 3 of the Group F SHA-256/HMAC routine bundle assembled by xa-air-rt-w1d-crypto-routines:
// `rt_b_hmac_sha256`, verbatim in template order.
// local
func xaAirRtW1dCryptoPart03() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_hmac_sha256",
			[]any{[]any{alSym("key"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
					[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("msg")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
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
								alSym("klen0"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wk"), 2}},
									8,
								},
							},
							[]any{
								alSym("mlen0"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wm"), 2}},
									8,
								},
							},
							[]any{
								alSym("kcost"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym(">"), alSym("klen0"), 64}, alSym("klen0"), 0},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 2, []any{alSym("shr"), []any{alSym("+"), alSym("kcost"), alSym("mlen0")}, 6}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("hp0"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
						[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("hp0"), 56}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
							[]any{alSym("u>="), alSym("nxt"), alSym("hp0")},
							[]any{alSym("u<="), alSym("nxt"), alSym("lim")},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("hp-set"), alSym("nxt")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}},
									[]any{alSym("ok"), alSym("i64"), []any{alSym("-"), alSym("wk"), 2}},
									[]any{
										alSym("klen"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ok")}, 8},
									},
									[]any{alSym("om"), alSym("i64"), []any{alSym("-"), alSym("wm"), 2}},
									[]any{
										alSym("mlen"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("om")}, 8},
									},
								},
								[]any{alSym("store"), alSym("i64"), alSym("op"), 0, 14352},
								[]any{alSym("store"), alSym("i64"), alSym("op"), 8, 32},
								[]any{alSym("store"), alSym("i64"), alSym("op"), 48, 0},
								[]any{
									alSym("call-void"),
									"rt_hmac_sha256_raw",
									[]any{alSym("+"), alSym("ok"), 16},
									alSym("klen"),
									[]any{alSym("+"), alSym("om"), 16},
									alSym("mlen"),
									[]any{alSym("+"), alSym("hp0"), 16},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp0"), 2}}},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 32}},
							[]any{alSym("ok"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}},
							[]any{
								alSym("klen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ok")}, 8},
							},
							[]any{alSym("om"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2}},
							[]any{
								alSym("mlen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("om")}, 8},
							},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
						},
						[]any{
							alSym("call-void"),
							"rt_hmac_sha256_raw",
							[]any{alSym("+"), alSym("ok"), 16},
							alSym("klen"),
							[]any{alSym("+"), alSym("om"), 16},
							alSym("mlen"),
							[]any{alSym("+"), alSym("oo"), 16},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
	}
}

// Returns Wave 1 Data streaming SHA-256 (init, block compression, update, final) and HMAC-SHA256 routines.
func xaAirRtW1dCryptoRoutines() any {
	return alCons(xaAirRtW1dSha256BlockRoutine(), xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dCryptoPart01(),
			xaAirRtW1dCryptoPart02(),
			[]any{xaAirRtW1dHmacSha256RawForm()},
			xaAirRtW1dCryptoPart03(),
		},
	))
}

// Boxed `vec-make` routines: an inline nursery bump fill and a checked slow path that keeps the old-to-young write
// barrier for a heap fill stored into a vector the allocator placed outside the nursery (or inside an arena).
func xaAirRtW1dVecMakeRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_vec_make_slow",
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
					[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("init")}},
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
					[]any{alSym("k"), alSym("i64"), alSym("n")},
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
					[]any{alSym(">"), alSym("k"), 0},
					[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("wi")},
					[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{alSym("u<"), []any{alSym("-"), []any{alSym("and"), alSym("wi"), 7}, 1}, 6},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
							[]any{
								alSym("u>="),
								[]any{alSym("-"), alSym("p"), alSym("ns")},
								[]any{alSym("-"), alSym("ne"), alSym("ns")},
							},
						},
					},
					[]any{alSym("call-void"), "rt_rem_slot", []any{alSym("+"), alSym("p"), 16}, alSym("wi")},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vec_make",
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
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
						},
						[]any{alSym("tailcall"), "rt_w1d_vec_make_slow", alSym("n"), alSym("init")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
							[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
							[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
								[]any{
									alSym("u>="),
									[]any{alSym("-"), alSym("cur"), alSym("ns")},
									[]any{alSym("-"), []any{alSym("tc-load"), alSym("nursery-end")}, alSym("ns")},
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_vec_make_slow", alSym("n"), alSym("init")},
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
								[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("init")}},
								[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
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
								[]any{alSym(">"), alSym("k"), 0},
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("wi")},
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("wi")},
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("wi")},
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("wi")},
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 32, alSym("wi")},
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 40, alSym("wi")},
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 48, alSym("wi")},
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 56, alSym("wi")},
								[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 64}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 7}},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("k"), 0},
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("wi")},
								[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
						},
					},
				},
			},
		},
	}
}

// Windows x64 one-row gather-dot loop of rt_w1d_f32_dots (src/xa_air_rt_w1_data_bytes.aln, kept here for that file's
// size cap): Win64 allocates only xmm0..xmm5, so the x86-64 arm's eight 8-lane accumulators spill and a spilled
// 256-bit value has no lowering. Each row keeps its own two accumulators (the same 16 canonical lanes, f64 reduction
// xa-air-rt-w1d-f32-red-x64 and unfused tail), so every result is bit-identical to the x86-64 arm.
func xaAirRtW1dF32DotsWin() any {
	return []any{
		alSym("windows"),
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("has"),
					alSym("i64"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
						0,
					},
				},
				[]any{alSym("rb4"), alSym("i64"), []any{alSym("shl"), alSym("rs"), 2}},
				[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("dim"), -16}},
				[]any{alSym("i"), alSym("i64"), 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("has"), 0},
				[]any{
					alSym("progn"),
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cnt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("r"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("idp"), 0},
										[]any{alSym("+"), alSym("start"), alSym("i")},
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), []any{alSym("i64->ptr"), alSym("idp")}, alSym("i"), 4, 0},
										},
									},
								},
							},
							[]any{
								alSym("storex"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), alSym("op")},
								alSym("i"),
								8,
								0,
								[]any{
									alSym("call"),
									"rt_w1d_f32_dot32_sc",
									alSym("qp"),
									[]any{alSym("+"), alSym("fp"), []any{alSym("*"), alSym("r"), alSym("rb4")}},
									alSym("dim"),
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret")},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("cnt")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("r0"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("idp"), 0},
								[]any{alSym("+"), alSym("start"), alSym("i")},
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), []any{alSym("i64->ptr"), alSym("idp")}, alSym("i"), 4, 0},
								},
							},
						},
						[]any{
							alSym("pa"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("fp"), []any{alSym("*"), alSym("r0"), alSym("rb4")}},
							},
						},
						[]any{alSym("pq"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("qp")}},
						[]any{
							alSym("a0"),
							[]any{alSym("vec"), alSym("f32"), 8},
							[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 8}},
						},
						[]any{
							alSym("a1"),
							[]any{alSym("vec"), alSym("f32"), 8},
							[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 8}},
						},
						[]any{alSym("k"), alSym("i64"), 0},
						[]any{alSym("da"), alSym("f64"), []any{alSym("f"), 0.0}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("lim16")},
						[]any{
							alSym("set!"),
							alSym("a0"),
							[]any{
								alSym("vfma"),
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("pa"), 0},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("pq"), 0},
								alSym("a0"),
							},
						},
						[]any{
							alSym("set!"),
							alSym("a1"),
							[]any{
								alSym("vfma"),
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("pa"), 32},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("pq"), 32},
								alSym("a1"),
							},
						},
						[]any{alSym("set!"), alSym("pq"), []any{alSym("ptr+"), alSym("pq"), 64}},
						[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 64}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("dim")},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("a0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("pa"), 0},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("pq"), 0},
									alSym("a0"),
								},
							},
							[]any{alSym("set!"), alSym("pq"), []any{alSym("ptr+"), alSym("pq"), 32}},
							[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
						},
					},
					xaAirRtW1dF32RedX64(alSym("a0"), alSym("a1"), alSym("da")),
					[]any{alSym("vzeroupper")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("dim")},
						[]any{
							alSym("set!"),
							alSym("da"),
							[]any{
								alSym("fadd"),
								alSym("da"),
								[]any{
									alSym("fmul"),
									[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pq"), 0}},
									[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
								},
							},
						},
						[]any{alSym("set!"), alSym("pq"), []any{alSym("ptr+"), alSym("pq"), 4}},
						[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{
						alSym("storex"),
						alSym("f64"),
						[]any{alSym("i64->ptr"), alSym("op")},
						alSym("i"),
						8,
						0,
						alSym("da"),
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
			[]any{alSym("ret")},
		},
	}
}

