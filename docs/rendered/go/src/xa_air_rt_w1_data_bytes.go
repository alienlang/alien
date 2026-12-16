// [Alien pure view (go) | 36 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Statement setting dst to the f64 total of one row's two 8-lane f32 accumulators (lanes 0..7 and 8..15) in the
// canonical order (x86-64 form), emitting `vzeroupper` before 128-bit SSE `vadd`/`fadd` to avoid AVX-SSE stalls.
func xaAirRtW1dF32RedX64(lo any, hi any, dst any) any {
	return []any{
		alSym("let*"),
		[]any{
			[]any{alSym("sv"), []any{alSym("vec"), alSym("f32"), 8}, []any{alSym("vadd"), lo, hi}},
			[]any{
				alSym("wv"),
				[]any{alSym("vec"), alSym("f64"), 4},
				[]any{
					alSym("vadd"),
					[]any{
						alSym("vwiden"),
						[]any{alSym("vec"), alSym("f64"), 4},
						[]any{alSym("vget"), []any{alSym("vec"), alSym("f32"), 4}, alSym("sv"), 0},
					},
					[]any{
						alSym("vwiden"),
						[]any{alSym("vec"), alSym("f64"), 4},
						[]any{alSym("vget"), []any{alSym("vec"), alSym("f32"), 4}, alSym("sv"), 1},
					},
				},
			},
			[]any{
				alSym("lo2"),
				[]any{alSym("vec"), alSym("f64"), 2},
				[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("wv"), 0},
			},
			[]any{
				alSym("hi2"),
				[]any{alSym("vec"), alSym("f64"), 2},
				[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("wv"), 1},
			},
		},
		[]any{alSym("vzeroupper")},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("hv"),
					[]any{alSym("vec"), alSym("f64"), 2},
					[]any{alSym("vadd"), alSym("lo2"), alSym("hi2")},
				},
			},
			[]any{
				alSym("set!"),
				dst,
				[]any{
					alSym("fadd"),
					[]any{alSym("vget"), alSym("f64"), alSym("hv"), 0},
					[]any{alSym("vget"), alSym("f64"), alSym("hv"), 1},
				},
			},
		},
	}
}

// Numeric AIR routine/sub-form templates for w1_data_bytes (part 1).
// local
func xaAirRtW1dBntmpl1() any {
	return []any{
		[]any{
			0,
			[]any{alSym("__nm__"), alSym("__sz__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("ws"),
						[]any{alSym("val->i64"), alSym("s")},
						alSym("wo"),
						[]any{alSym("val->i64"), alSym("off")},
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
						alSym("$x9"),
						[]any{
							alSym("o"),
							[]any{alSym("sar"), alSym("wo"), 3},
							alSym("slen"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("o"), 0},
								[]any{alSym(">"), alSym("o"), []any{alSym("-"), alSym("slen"), alSym("__sz__")}},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						alSym("__body__"),
					},
				},
			},
		},
		[]any{
			1,
			[]any{alSym("__nm__"), alSym("__sz__"), alSym("__a__"), alSym("__b__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("w"),
							[]any{alSym("val->i64"), alSym("x")},
							alSym("v"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
								[]any{alSym("sar"), alSym("w"), 3},
								[]any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")},
							},
							alSym("p"),
							[]any{alSym("call"), "rt_alloc", alSym("__sz__")},
						},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					},
					[]any{alSym("$x3"), alSym("pp"), 0, alSym("__a__"), 8, alSym("__b__")},
					[]any{-70, alSym("__body__")},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
				},
			},
		},
		[]any{
			2,
			[]any{
				alSym("__nm__"),
				alSym("__sz__"),
				alSym("__fn__"),
				alSym("__a__"),
				alSym("__b__"),
				alSym("__body__"),
			},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("val"),
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
					[]any{
						alSym("$x16"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
						alSym("__fn__"),
						alSym("x"),
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("cur"),
							[]any{alSym("hp-get")},
							alSym("lim"),
							[]any{alSym("hl-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("cur"), alSym("__sz__")},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
								[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
							},
							alSym("__fn__"),
							alSym("x"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
							[]any{alSym("$x3"), alSym("pp"), 0, alSym("__a__"), 8, alSym("__b__")},
							[]any{-70, alSym("__body__")},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
						},
					},
				},
			},
		},
		[]any{
			3,
			[]any{alSym("__nm__"), alSym("__w__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
				alSym("val"),
				[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word", alSym("sb"), alSym("x"), alSym("__w__"), 0},
			},
		},
		[]any{
			4,
			[]any{alSym("__nm__"), alSym("__w__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
				alSym("val"),
				[]any{
					alSym("tailcall"),
					"rt_w1d_strbuf_push_word_fbip",
					alSym("sb"),
					alSym("x"),
					alSym("__w__"),
				},
			},
		},
		[]any{
			5,
			[]any{alSym("__nm__"), alSym("__p1__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("__p1__"), alSym("val")}},
				alSym("val"),
				alSym("__body__"),
			},
		},
		[]any{
			6,
			[]any{alSym("__nm__"), alSym("__a__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{[]any{alSym("s"), alSym("val")}},
				alSym("val"),
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("s")}, 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{alSym("tailcall"), "rt_w1d_ascii_case", alSym("s"), alSym("__a__")},
			},
		},
		[]any{
			7,
			[]any{alSym("__nm__"), alSym("__mode__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{
					[]any{alSym("s"), alSym("val")},
					[]any{alSym("start"), alSym("val")},
					[]any{alSym("end"), alSym("val")},
					[]any{alSym("seed"), alSym("val")},
				},
				alSym("val"),
				[]any{
					alSym("tailcall"),
					"rt_w1d_xxh_entry",
					alSym("s"),
					alSym("start"),
					alSym("end"),
					alSym("seed"),
					alSym("__mode__"),
				},
			},
		},
		[]any{
			8,
			[]any{alSym("__nm__"), alSym("__sub__"), alSym("__sh__"), alSym("__max__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{
					[]any{alSym("src"), alSym("val")},
					[]any{alSym("boff_v"), alSym("val")},
					[]any{alSym("cnt_v"), alSym("val")},
				},
				alSym("val"),
				[]any{
					alSym("tailcall"),
					"rt_w1d_bytes_to_pvec",
					alSym("src"),
					alSym("boff_v"),
					alSym("cnt_v"),
					alSym("__sub__"),
					alSym("__sh__"),
					alSym("__max__"),
				},
			},
		},
		[]any{
			9,
			[]any{alSym("__nm__"), alSym("__mode__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{
					[]any{alSym("s"), alSym("val")},
					[]any{alSym("start"), alSym("val")},
					[]any{alSym("end"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("ws"),
						[]any{alSym("val->i64"), alSym("s")},
						alSym("a"),
						[]any{alSym("val->i64"), alSym("start")},
						alSym("b"),
						[]any{alSym("val->i64"), alSym("end")},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{
										alSym("or"),
										[]any{alSym("xor"), alSym("ws"), 2},
										[]any{alSym("or"), alSym("a"), alSym("b")},
									},
									7,
								},
								0,
							},
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						"rt_w1d_bounded_scan",
						alSym("s"),
						alSym("start"),
						alSym("end"),
						alSym("__mode__"),
						0,
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("n"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
							alSym("lo"),
							[]any{alSym("sar"), alSym("a"), 3},
							alSym("hi"),
							[]any{alSym("sar"), alSym("b"), 3},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("hi"), alSym("n")},
								[]any{alSym("u>"), alSym("lo"), alSym("hi")},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("if"), []any{alSym("<"), alSym("hi"), 0}, []any{alSym("set!"), alSym("hi"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("hi"), alSym("n")},
									[]any{alSym("set!"), alSym("hi"), alSym("n")},
								},
								[]any{alSym("if"), []any{alSym("<"), alSym("lo"), 0}, []any{alSym("set!"), alSym("lo"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("lo"), alSym("hi")},
									[]any{alSym("set!"), alSym("lo"), alSym("hi")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("lo"), alSym("hi")},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}}},
						},
						[]any{-70, alSym("__body__")},
					},
				},
			},
		},
		[]any{
			10,
			[]any{alSym("__nm__"), alSym("__params__"), alSym("__avx__"), alSym("__a__"), alSym("__b__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				alSym("__params__"),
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
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
									0,
								},
								0,
							},
							alSym("__avx__"),
						},
					},
					[]any{alSym("aarch64"), alSym("__avx__")},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("bi"), 0, alSym("nb8"), []any{alSym("and"), alSym("nb"), -8}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("bi"), alSym("nb8")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("mw"),
								[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("ptr->i64"), alSym("mp")}, alSym("bi")}, 0},
							},
							[]any{
								alSym("$x13"),
								alSym("mw"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("ptr->i64"), alSym("dp")}, alSym("bi")}},
									0,
									0,
								},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("base"),
										[]any{alSym("+"), alSym("lo"), []any{alSym("shl"), alSym("bi"), 3}},
										alSym("ow"),
										0,
									},
									[]any{
										alSym("while"),
										[]any{alSym("!="), alSym("mw"), 0},
										[]any{
											alSym("$x8"),
											[]any{
												alSym("tz"),
												[]any{alSym("ctz"), alSym("mw")},
												alSym("idx"),
												[]any{alSym("+"), alSym("base"), alSym("tz")},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u>="), alSym("idx"), alSym("vn")},
												[]any{alSym("tailcall"), "rt_prim_oob"},
											},
											alSym("__a__"),
											[]any{
												alSym("set!"),
												alSym("mw"),
												[]any{alSym("and"), alSym("mw"), []any{alSym("-"), alSym("mw"), 1}},
											},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("ptr->i64"), alSym("dp")}, alSym("bi")}},
										0,
										alSym("ow"),
									},
								},
							},
						},
						[]any{alSym("$x23"), alSym("bi"), 8},
					},
					[]any{38, alSym("__b__")},
				},
			},
		},
	}
}

// Numeric AIR routine/sub-form templates for w1_data_bytes (part 2).
// local
func xaAirRtW1dBntmpl2() any {
	return []any{
		[]any{
			11,
			[]any{
				alSym("__nm__"),
				alSym("__c0__"),
				alSym("__c1__"),
				alSym("__c2__"),
				alSym("__a__"),
				alSym("__sc__"),
			},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{
					[]any{alSym("vp"), alSym("ptr")},
					[]any{alSym("mp"), alSym("ptr")},
					[]any{alSym("dp"), alSym("ptr")},
					[]any{alSym("lo"), alSym("i64")},
					[]any{alSym("vn"), alSym("i64")},
					[]any{alSym("nb"), alSym("i64")},
					[]any{alSym("th"), alSym("f64")},
				},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							37,
							[]any{
								[]any{
									alSym("vth"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 4}, alSym("th")},
								},
							},
							[]any{
								[]any{alSym("m0"), alSym("i64"), []any{alSym("vmask"), alSym("__c0__")}},
								[]any{alSym("m1"), alSym("i64"), []any{alSym("vmask"), alSym("__c1__")}},
							},
							[]any{
								alSym("set!"),
								alSym("ob"),
								[]any{
									alSym("$x20"),
									alSym("ob"),
									[]any{
										alSym("select"),
										[]any{
											alSym("__sc__"),
											[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
											alSym("th"),
										},
										1,
										0,
									},
									alSym("tz"),
								},
							},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							36,
							[]any{
								[]any{
									alSym("vth"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 2}, alSym("th")},
								},
							},
							[]any{
								[]any{alSym("m0"), alSym("i64"), []any{alSym("vmask"), alSym("__c0__")}},
								[]any{alSym("m1"), alSym("i64"), []any{alSym("vmask"), alSym("__c1__")}},
								[]any{alSym("m2"), alSym("i64"), []any{alSym("vmask"), alSym("__c2__")}},
								[]any{alSym("m3"), alSym("i64"), []any{alSym("vmask"), alSym("__a__")}},
							},
							[]any{
								alSym("set!"),
								alSym("ob"),
								[]any{
									alSym("$x20"),
									alSym("ob"),
									[]any{
										alSym("select"),
										[]any{
											alSym("__sc__"),
											[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
											alSym("th"),
										},
										1,
										0,
									},
									alSym("tz"),
								},
							},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret")}},
				},
			},
		},
		[]any{
			12,
			[]any{alSym("__nm__"), alSym("__params__"), alSym("__a__"), alSym("__b__"), alSym("__st__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				alSym("__params__"),
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("call"),
							"rt_w1d_f32_dots_chk",
							alSym("q"),
							alSym("fl"),
							alSym("dim_v"),
							alSym("rs_v"),
							alSym("cnt_v"),
							alSym("out"),
						},
						0,
					},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{alSym("$x13"), alSym("__a__"), []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("n"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
							3,
						},
						alSym("cnt"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
						alSym("totb"),
						[]any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}},
						alSym("p"),
						[]any{alSym("call"), "rt_alloc", alSym("totb")},
					},
					[]any{
						alSym("$x3"),
						[]any{alSym("i64->ptr"), alSym("p")},
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
						8,
						alSym("n"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("cnt"), alSym("n")},
						[]any{
							alSym("memcpy"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("+"), alSym("p"), 16}, []any{alSym("shl"), alSym("cnt"), 3}},
							},
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 11},
									[]any{alSym("shl"), alSym("cnt"), 3},
								},
							},
							[]any{alSym("shl"), []any{alSym("-"), alSym("n"), alSym("cnt")}, 3},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_f32_dots",
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("q")}, 11},
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("fl")}, 11},
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("dim_v")}, 3},
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("rs_v")}, 3},
						alSym("__b__"),
						alSym("__st__"),
						alSym("cnt"),
						[]any{alSym("+"), alSym("p"), 16},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			13,
			[]any{
				alSym("__nm__"),
				alSym("__params__"),
				alSym("__a__"),
				alSym("__b__"),
				alSym("__st__"),
				alSym("__fn__"),
			},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				alSym("__params__"),
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("out")}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_w1d_f64v_inplace", alSym("out")}, 0},
						alSym("__fn__"),
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("call"),
								"rt_w1d_f32_dots_chk",
								alSym("q"),
								alSym("fl"),
								alSym("dim_v"),
								alSym("rs_v"),
								alSym("cnt_v"),
								alSym("out"),
							},
							0,
						},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{alSym("$x13"), alSym("__a__"), []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("call-void"),
						"rt_w1d_f32_dots",
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("q")}, 11},
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("fl")}, 11},
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("dim_v")}, 3},
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("rs_v")}, 3},
						alSym("__b__"),
						alSym("__st__"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
						[]any{alSym("+"), alSym("wo"), 11},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			14,
			[]any{alSym("__nm__"), alSym("__a__"), alSym("__b__"), alSym("__c0__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("ws"),
						[]any{alSym("val->i64"), alSym("s")},
						alSym("wstart"),
						[]any{alSym("val->i64"), alSym("start")},
					},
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
						[]any{alSym("!="), []any{alSym("and"), alSym("wstart"), 7}, 0},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("pos"),
							[]any{alSym("sar"), alSym("wstart"), 3},
							alSym("slen"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("pos"), 0}, []any{alSym("set!"), alSym("pos"), 0}},
						[]any{
							alSym("$x11"),
							[]any{alSym(">="), alSym("pos"), alSym("slen")},
							alSym("__a__"),
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
						[]any{
							alSym("let"),
							alSym("__b__"),
							[]any{
								25,
								alSym("__c0__"),
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
							},
							[]any{-70, alSym("__body__")},
						},
					},
				},
			},
		},
		[]any{
			17,
			[]any{alSym("__nm__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__nm__"),
				[]any{[]any{alSym("sb"), alSym("val")}},
				alSym("val"),
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}}},
					[]any{
						alSym("$x16"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						"rt_w1d_strbuf_err",
						alSym("sb"),
					},
					[]any{-70, alSym("__body__")},
				},
			},
		},
		[]any{
			20,
			[]any{alSym("__n__")},
			[]any{
				alSym("if"),
				[]any{alSym(">="), alSym("__n__"), 16},
				[]any{
					alSym("progn"),
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("dst"),
						0,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("src"), 0},
					},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("dst"),
						[]any{alSym("-"), alSym("__n__"), 16},
						[]any{
							alSym("vload"),
							[]any{alSym("vec"), alSym("i8"), 16},
							alSym("src"),
							[]any{alSym("-"), alSym("__n__"), 16},
						},
					},
				},
				[]any{21, alSym("__n__")},
			},
		},
		[]any{
			21,
			[]any{alSym("__n__")},
			[]any{
				alSym("if"),
				[]any{alSym(">="), alSym("__n__"), 8},
				[]any{
					alSym("progn"),
					[]any{
						alSym("$x3"),
						alSym("dst"),
						0,
						[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
						[]any{alSym("-"), alSym("__n__"), 8},
						[]any{alSym("load"), alSym("i64"), alSym("src"), []any{alSym("-"), alSym("__n__"), 8}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("__n__"), 4},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("dst"),
							0,
							[]any{alSym("load"), alSym("i32"), alSym("src"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("dst"),
							[]any{alSym("-"), alSym("__n__"), 4},
							[]any{alSym("load"), alSym("i32"), alSym("src"), []any{alSym("-"), alSym("__n__"), 4}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("__n__"), 2},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i16"),
								alSym("dst"),
								0,
								[]any{alSym("load"), alSym("i16"), alSym("src"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("dst"),
								[]any{alSym("-"), alSym("__n__"), 1},
								[]any{alSym("load"), alSym("i8"), alSym("src"), []any{alSym("-"), alSym("__n__"), 1}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("dst"),
							0,
							[]any{alSym("load"), alSym("i8"), alSym("src"), 0},
						},
					},
				},
			},
		},
		[]any{
			22,
			[]any{alSym("__lo__"), alSym("__src__")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("wb")}}},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("!="),
						[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
						208,
					},
					"rt_w1d_strbuf_copy_span",
					alSym("sb"),
					alSym("s"),
					alSym("__lo__"),
					alSym("count"),
					1,
				},
				[]any{alSym("$x13"), alSym("count"), []any{alSym("ret"), alSym("sb")}},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("obj"),
						[]any{alSym("-"), alSym("wb"), 5},
						alSym("ns"),
						[]any{alSym("tc-load"), alSym("nursery-start")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("arena-base")}},
							[]any{
								alSym("u>="),
								[]any{alSym("-"), alSym("obj"), alSym("ns")},
								[]any{alSym("-"), []any{alSym("tc-load"), alSym("nursery-end")}, alSym("ns")},
							},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("not"),
								[]any{
									27,
									[]any{alSym("tc-load"), alSym("arena-base")},
									[]any{alSym("tc-load"), alSym("sandbox")},
								},
							},
							"rt_w1d_strbuf_copy_span",
							alSym("sb"),
							alSym("s"),
							alSym("__lo__"),
							alSym("count"),
							1,
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("n"),
						[]any{alSym("load"), alSym("i64"), alSym("p"), 3},
						alSym("cap"),
						[]any{alSym("load"), alSym("i64"), alSym("p"), 11},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("u>"), []any{alSym("+"), alSym("n"), alSym("count")}, alSym("cap")},
						"rt_w1d_strbuf_copy_span",
						alSym("sb"),
						alSym("s"),
						alSym("__lo__"),
						alSym("count"),
						1,
					},
					[]any{
						alSym("$x16"),
						[]any{alSym(">"), alSym("count"), 32},
						"rt_w1d_strbuf_copy_long",
						alSym("sb"),
						alSym("__src__"),
						[]any{alSym("+"), alSym("wb"), []any{alSym("+"), alSym("n"), 19}},
						alSym("count"),
						[]any{alSym("+"), alSym("n"), alSym("count")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("src"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("__src__")}},
							[]any{
								alSym("dst"),
								alSym("ptr"),
								[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("n"), 19}},
							},
						},
						[]any{20, alSym("count")},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("p"),
							3,
							[]any{alSym("+"), alSym("n"), alSym("count")},
						},
						[]any{alSym("ret"), alSym("sb")},
					},
				},
			},
		},
	}
}

// Numeric AIR routine/sub-form templates for w1_data_bytes (part 3).
// local
func xaAirRtW1dBntmpl3() any {
	return []any{
		[]any{
			24,
			[]any{alSym("__op__")},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("pos"), alSym("lim4")},
				[]any{
					-65,
					alSym("c0"),
					alSym("pos"),
					alSym("__op__"),
					alSym("c1"),
					[]any{alSym("+"), alSym("pos"), 1},
					alSym("__op__"),
					alSym("c2"),
					[]any{alSym("+"), alSym("pos"), 2},
					alSym("__op__"),
					alSym("c3"),
					[]any{alSym("+"), alSym("pos"), 3},
					alSym("__op__"),
				},
				[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
			},
		},
		[]any{
			25,
			[]any{alSym("__cond__"), alSym("__ret__")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("tc"),
						[]any{alSym("tc-load"), alSym("base")},
						alSym("f"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
							0,
						},
						alSym("start_pos"),
						alSym("pos"),
						alSym("lim"),
						alSym("slen"),
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("<="), alSym("f"), 0},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
						alSym("__ret__"),
					},
					[]any{
						alSym("$x15"),
						[]any{
							alSym("and"),
							[]any{alSym("<="), alSym("f"), 1048576},
							[]any{
								alSym("<"),
								[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
								alSym("slen"),
							},
						},
						alSym("lim"),
						[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("lim")},
						alSym("__cond__"),
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("lim"), alSym("slen")},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("f"), 1}},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{
								alSym("+"),
								1,
								[]any{alSym("shr"), []any{alSym("-"), alSym("slen"), alSym("start_pos")}, 6},
							},
						},
					},
					alSym("__ret__"),
				},
			},
		},
		[]any{
			27,
			[]any{alSym("__a__"), alSym("__b__")},
			[]any{
				alSym("and"),
				[]any{alSym("=="), alSym("__a__"), 0},
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
				[]any{alSym("or"), []any{alSym("=="), alSym("__b__"), 0}, []any{alSym("=="), alSym("__b__"), 3}},
				[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
				[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
			},
		},
		[]any{
			31,
			[]any{alSym("__v__")},
			[]any{
				alSym("vor"),
				[]any{alSym("vgt"), alSym("v32"), alSym("__v__")},
				[]any{
					alSym("vor"),
					[]any{alSym("veq"), alSym("__v__"), alSym("qv")},
					[]any{alSym("veq"), alSym("__v__"), alSym("sv")},
				},
			},
		},
		[]any{
			32,
			[]any{alSym("__a__"), alSym("__b__")},
			[]any{
				alSym("$x12"),
				alSym("__a__"),
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("lut"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
						},
						[]any{
							alSym("__b__"),
							alSym("i64"),
							[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("__a__")}},
						},
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("$x5"), alSym("lut"), []any{alSym("$x5"), alSym("sp"), alSym("__b__")}},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("__b__"), 3}}},
					},
					[]any{
						alSym("set!"),
						alSym("__a__"),
						[]any{alSym("and"), alSym("__a__"), []any{alSym("-"), alSym("__a__"), 1}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("__a__"), 0},
						[]any{
							alSym("$x9"),
							[]any{alSym("idx"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("__a__")}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											alSym("lut"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("idx")}},
										},
									},
									0,
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx"), 3}}},
							},
							[]any{
								alSym("set!"),
								alSym("__a__"),
								[]any{alSym("and"), alSym("__a__"), []any{alSym("-"), alSym("__a__"), 1}},
							},
						},
					},
				},
			},
		},
		[]any{
			36,
			[]any{alSym("__a__"), alSym("__b__"), alSym("__body__")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{-70, alSym("__a__")},
					[]any{
						alSym("$x2"),
						alSym("safe_b"),
						[]any{alSym("shr"), []any{alSym("-"), alSym("vn"), alSym("lo")}, 3},
						alSym("lim_b"),
						[]any{
							alSym("select"),
							[]any{alSym("<"), alSym("nb"), alSym("safe_b")},
							alSym("nb"),
							alSym("safe_b"),
						},
						alSym("bi"),
						0,
					},
					[]any{
						alSym("cur"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("vp"), []any{alSym("shl"), alSym("lo"), 3}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("bi"), alSym("lim_b")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("mb"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i8"), alSym("mp"), alSym("bi"), 1, 0},
								},
							},
							[]any{
								alSym("x0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 0},
							},
							[]any{
								alSym("x1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 16},
							},
							[]any{
								alSym("x2"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 32},
							},
							[]any{
								alSym("x3"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 48},
							},
							[]any{-70, alSym("__b__")},
						},
						[]any{
							alSym("storex"),
							alSym("i8"),
							alSym("dp"),
							alSym("bi"),
							1,
							0,
							[]any{
								alSym("trunc"),
								alSym("i8"),
								[]any{
									alSym("and"),
									alSym("mb"),
									[]any{
										alSym("or"),
										[]any{alSym("$x20"), alSym("m0"), alSym("m1"), 2},
										[]any{alSym("$x20"), []any{alSym("shl"), alSym("m2"), 4}, alSym("m3"), 6},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
						[]any{alSym("set!"), alSym("bi"), []any{alSym("+"), alSym("bi"), 1}},
					},
				},
				[]any{38, alSym("__body__")},
			},
		},
		[]any{
			37,
			[]any{alSym("__a__"), alSym("__b__"), alSym("__body__")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{-70, alSym("__a__")},
					[]any{
						alSym("$x2"),
						alSym("safe_b"),
						[]any{alSym("shr"), []any{alSym("-"), alSym("vn"), alSym("lo")}, 3},
						alSym("lim_b"),
						[]any{
							alSym("select"),
							[]any{alSym("<"), alSym("nb"), alSym("safe_b")},
							alSym("nb"),
							alSym("safe_b"),
						},
						alSym("bi"),
						0,
					},
					[]any{
						alSym("cur"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("vp"), []any{alSym("shl"), alSym("lo"), 3}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("bi"), alSym("lim_b")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("mb"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i8"), alSym("mp"), alSym("bi"), 1, 0},
								},
							},
							[]any{
								alSym("x0"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 0},
							},
							[]any{
								alSym("x1"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 32},
							},
							[]any{-70, alSym("__b__")},
						},
						[]any{
							alSym("storex"),
							alSym("i8"),
							alSym("dp"),
							alSym("bi"),
							1,
							0,
							[]any{
								alSym("trunc"),
								alSym("i8"),
								[]any{
									alSym("and"),
									alSym("mb"),
									[]any{alSym("or"), alSym("m0"), []any{alSym("shl"), alSym("m1"), 4}},
								},
							},
						},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
						[]any{alSym("set!"), alSym("bi"), []any{alSym("+"), alSym("bi"), 1}},
					},
				},
				[]any{alSym("vzeroupper")},
				[]any{38, alSym("__body__")},
			},
		},
		[]any{
			38,
			[]any{alSym("__body__")},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("bi"), alSym("nb")},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("mb"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("loadx"), alSym("i8"), alSym("mp"), alSym("bi"), 1, 0},
						},
						alSym("base"),
						[]any{alSym("+"), alSym("lo"), []any{alSym("shl"), alSym("bi"), 3}},
						alSym("ob"),
						0,
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("mb"), 0},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("tz"),
								[]any{alSym("ctz"), alSym("mb")},
								alSym("idx"),
								[]any{alSym("+"), alSym("base"), alSym("tz")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>="), alSym("idx"), alSym("vn")},
								[]any{alSym("tailcall"), "rt_prim_oob"},
							},
							alSym("__body__"),
							[]any{
								alSym("set!"),
								alSym("mb"),
								[]any{alSym("and"), alSym("mb"), []any{alSym("-"), alSym("mb"), 1}},
							},
						},
					},
					[]any{
						alSym("storex"),
						alSym("i8"),
						alSym("dp"),
						alSym("bi"),
						1,
						0,
						[]any{alSym("trunc"), alSym("i8"), alSym("ob")},
					},
				},
				[]any{alSym("set!"), alSym("bi"), []any{alSym("+"), alSym("bi"), 1}},
			},
		},
		[]any{
			39,
			[]any{alSym("__v__")},
			[]any{
				alSym("and"),
				[]any{
					alSym("vmask"),
					[]any{
						alSym("vor"),
						[]any{alSym("vgt"), alSym("__v__"), alSym("vmn")},
						[]any{alSym("veq"), alSym("__v__"), alSym("vmn")},
					},
				},
				[]any{
					alSym("vmask"),
					[]any{
						alSym("vor"),
						[]any{alSym("vgt"), alSym("vmx"), alSym("__v__")},
						[]any{alSym("veq"), alSym("__v__"), alSym("vmx")},
					},
				},
			},
		},
		[]any{
			49,
			[]any{alSym("__v__"), alSym("__n__")},
			[]any{
				[]any{
					alSym("$x23"),
					alSym("__v__"),
					[]any{alSym("*"), []any{alSym("load"), alSym("i64"), alSym("q"), alSym("__n__")}, alSym("p2")},
				},
				[]any{
					alSym("$x9"),
					[]any{true, []any{alSym("shr"), alSym("__v__"), 33}},
					[]any{
						alSym("set!"),
						alSym("__v__"),
						[]any{alSym("*"), []any{alSym("$x28"), alSym("__v__"), 31, true}, alSym("p1")},
					},
				},
			},
		},
		[]any{
			50,
			[]any{alSym("__v__")},
			[]any{
				[]any{
					alSym("$x10"),
					alSym("__v__"),
					[]any{alSym("*"), alSym("__v__"), alSym("p2")},
					alSym("h"),
					[]any{
						alSym("$x22"),
						[]any{
							alSym("xor"),
							alSym("h"),
							[]any{
								alSym("*"),
								[]any{alSym("$x28"), alSym("__v__"), 31, []any{alSym("shr"), alSym("__v__"), 33}},
								alSym("p1"),
							},
						},
						alSym("p1"),
						-8796714831421723037,
					},
				},
			},
		},
		[]any{
			51,
			[]any{alSym("__v__"), alSym("__n__")},
			[]any{
				[]any{
					alSym("set!"),
					alSym("__v__"),
					[]any{
						alSym("*"),
						[]any{
							alSym("rotr32"),
							[]any{
								alSym("+"),
								alSym("__v__"),
								[]any{alSym("*"), []any{alSym("$x29"), alSym("q"), alSym("__n__")}, -2048144777},
							},
							19,
						},
						-1640531535,
					},
				},
			},
		},
		[]any{
			52,
			[]any{
				alSym("__s__"),
				alSym("__a__"),
				alSym("__b__"),
				alSym("__w__"),
				alSym("__l__"),
				alSym("__r__"),
			},
			[]any{
				[]any{
					alSym("__s__"),
					[]any{alSym("vec"), alSym("f32"), 8},
					[]any{alSym("vadd"), alSym("__a__"), alSym("__b__")},
				},
				[]any{
					alSym("__w__"),
					[]any{alSym("vec"), alSym("f64"), 4},
					[]any{
						alSym("vadd"),
						[]any{
							alSym("vwiden"),
							[]any{alSym("vec"), alSym("f64"), 4},
							[]any{alSym("vget"), []any{alSym("vec"), alSym("f32"), 4}, alSym("__s__"), 0},
						},
						[]any{
							alSym("vwiden"),
							[]any{alSym("vec"), alSym("f64"), 4},
							[]any{alSym("vget"), []any{alSym("vec"), alSym("f32"), 4}, alSym("__s__"), 1},
						},
					},
				},
				[]any{
					alSym("__l__"),
					[]any{alSym("vec"), alSym("f64"), 2},
					[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("__w__"), 0},
				},
				[]any{
					alSym("__r__"),
					[]any{alSym("vec"), alSym("f64"), 2},
					[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("__w__"), 1},
				},
			},
		},
		[]any{
			53,
			[]any{alSym("__a__"), alSym("__b__"), alSym("__p__")},
			[]any{
				[]any{
					alSym("$x10"),
					alSym("__a__"),
					[]any{
						alSym("vfma"),
						[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("__p__"), 0},
						alSym("q0"),
						alSym("__a__"),
					},
					alSym("__b__"),
					[]any{
						alSym("vfma"),
						[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("__p__"), 32},
						alSym("q1"),
						alSym("__b__"),
					},
				},
			},
		},
		[]any{
			55,
			[]any{alSym("__a__"), alSym("__b__"), alSym("__d__")},
			[]any{
				alSym("let*"),
				[]any{-52, alSym("sv"), alSym("__a__"), alSym("__b__"), alSym("wv"), alSym("lo2"), alSym("hi2")},
				[]any{alSym("vzeroupper")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("hv"),
							[]any{alSym("vec"), alSym("f64"), 2},
							[]any{alSym("vadd"), alSym("lo2"), alSym("hi2")},
						},
					},
					[]any{
						alSym("set!"),
						alSym("__d__"),
						[]any{
							alSym("fadd"),
							[]any{alSym("vget"), alSym("f64"), alSym("hv"), 0},
							[]any{alSym("vget"), alSym("f64"), alSym("hv"), 1},
						},
					},
				},
			},
		},
	}
}

// Numeric AIR routine/sub-form templates for w1_data_bytes (part 4).
// local
func xaAirRtW1dBntmpl4() any {
	return []any{
		[]any{
			56,
			[]any{
				alSym("__w__"),
				alSym("__a1__"),
				alSym("__a2__"),
				alSym("__b1__"),
				alSym("__b2__"),
				alSym("__hit__"),
				alSym("__tail__"),
				alSym("__ret__"),
				alSym("__slow__"),
				alSym("__r1__"),
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("z"),
						[]any{alSym("and"), alSym("first"), 0},
						alSym("ca"),
						alSym("__a1__"),
						alSym("cb"),
						alSym("__a2__"),
					},
					[]any{
						alSym("va"),
						[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("ca")},
					},
					[]any{
						alSym("vb"),
						[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("cb")},
					},
					[]any{alSym("$x2"), alSym("i"), 0, alSym("hit"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), []any{alSym("+"), alSym("i"), alSym("__w__")}, alSym("slen")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("v"),
								[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("sp"), alSym("i")},
							},
							[]any{alSym("m"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("__b1__")},
						},
						alSym("__hit__"),
					},
					[]any{alSym("$x23"), alSym("i"), alSym("__w__")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("hit"), 0},
						[]any{alSym("<"), alSym("i"), alSym("slen")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("slen"), alSym("__w__")}},
							[]any{
								alSym("v"),
								[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
								[]any{
									alSym("vload"),
									[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
									alSym("sp"),
									alSym("last"),
								},
							},
							[]any{alSym("m"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("__b1__")},
						},
						alSym("__tail__"),
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("hit"), 0}, alSym("__ret__")},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("totb"),
						[]any{alSym("and"), []any{alSym("+"), alSym("slen"), 24}, -8},
						alSym("cur"),
						[]any{alSym("hp-get")},
						alSym("nxt"),
						[]any{alSym("+"), alSym("cur"), alSym("totb")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>="), alSym("slen"), 262144},
							[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
							[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
						},
						alSym("__slow__"),
					},
					[]any{alSym("hp-set"), alSym("nxt")},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
							[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
							[]any{alSym("c"), alSym("i64"), 0},
						},
						[]any{
							alSym("$x3"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
							8,
							alSym("slen"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
							-8,
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("c"), alSym("__w__")}, alSym("i")},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
								alSym("op"),
								alSym("c"),
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("sp"), alSym("c")},
							},
							[]any{alSym("$x23"), alSym("c"), alSym("__w__")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("c"), alSym("i")},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("k"),
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("i"), alSym("__w__")},
										[]any{alSym("-"), alSym("i"), alSym("__w__")},
										0,
									},
								},
								[]any{
									alSym("vstore"),
									[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
									alSym("op"),
									alSym("k"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("sp"), alSym("k")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("cnot32"), alSym("i64"), []any{alSym("or"), 223, alSym("z")}},
								[]any{
									alSym("vnot32"),
									[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
									[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("cnot32")},
								},
								[]any{alSym("j"), alSym("i64"), alSym("i")},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("j"), alSym("__w__")}, alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("sp"), alSym("j")},
										},
										[]any{alSym("m"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("__b1__")},
									},
									[]any{
										alSym("vstore"),
										[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
										alSym("op"),
										alSym("j"),
										alSym("__b2__"),
									},
								},
								[]any{alSym("$x23"), alSym("j"), alSym("__w__")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("j"), alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("k"), alSym("i64"), []any{alSym("-"), alSym("slen"), alSym("__w__")}},
										[]any{
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("sp"), alSym("k")},
										},
										[]any{alSym("m"), []any{alSym("vec"), alSym("i8"), alSym("__w__")}, alSym("__b1__")},
									},
									[]any{
										alSym("vstore"),
										[]any{alSym("vec"), alSym("i8"), alSym("__w__")},
										alSym("op"),
										alSym("k"),
										alSym("__b2__"),
									},
								},
							},
						},
						alSym("__r1__"),
					},
				},
			},
		},
		[]any{
			58,
			[]any{alSym("__v__"), alSym("__a__"), alSym("__b__")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 2},
				alSym("__a__"),
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("tg"), 5},
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("__v__")}, -5},
								248,
							},
							248,
						},
					},
					alSym("__b__"),
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
			},
		},
		[]any{
			62,
			[]any{alSym("__v__"), alSym("__n__")},
			[]any{
				[]any{
					alSym("set!"),
					alSym("__v__"),
					[]any{
						alSym("vfma"),
						[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("pa"), alSym("__n__")},
						[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("pq"), alSym("__n__")},
						alSym("__v__"),
					},
				},
			},
		},
		[]any{
			65,
			[]any{alSym("__v__"), alSym("__a__"), alSym("__op__")},
			[]any{
				[]any{
					alSym("$x9"),
					[]any{alSym("__v__"), []any{alSym("$x5"), alSym("sp"), alSym("__a__")}},
					[]any{
						alSym("$x14"),
						[]any{alSym("__op__"), []any{alSym("$x5"), alSym("lut"), alSym("__v__")}, 0},
						[]any{alSym("fix-word"), []any{alSym("shl"), alSym("__a__"), 3}},
					},
				},
			},
		},
		[]any{
			67,
			[]any{alSym("__v__"), alSym("__a__")},
			[]any{
				[]any{
					alSym("set!"),
					alSym("__v__"),
					[]any{
						alSym("fadd"),
						alSym("__v__"),
						[]any{
							alSym("fmul"),
							alSym("qv"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("__a__"), 0}},
						},
					},
				},
			},
		},
		[]any{
			68,
			[]any{alSym("__v__"), alSym("__ret__")},
			[]any{
				[]any{alSym("if"), []any{alSym("u>"), alSym("__v__"), 32}, alSym("__ret__")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("__v__"), 32},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("__v__"), 10},
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("__v__"), 9},
								[]any{alSym("!="), alSym("__v__"), 13},
							},
						},
						alSym("__ret__"),
					},
				},
			},
		},
		[]any{
			69,
			[]any{alSym("__v__"), alSym("__a__")},
			[]any{
				[]any{
					alSym("$x14"),
					[]any{alSym("u>"), alSym("__v__"), 32},
					[]any{alSym("fix-word"), []any{alSym("shl"), alSym("__a__"), 3}},
				},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("__v__"), 10},
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("__v__"), 9},
							[]any{alSym("!="), alSym("__v__"), 13},
						},
					},
					[]any{alSym("fix-word"), []any{alSym("shl"), alSym("__a__"), 3}},
				},
			},
		},
		[]any{70, []any{alSym("__a__")}, alSym("__a__")},
		[]any{
			72,
			[]any{alSym("__v__"), alSym("__a__")},
			[]any{
				[]any{
					alSym("__v__"),
					alSym("i64"),
					[]any{
						alSym("sext"),
						alSym("i64"),
						[]any{
							alSym("loadx"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("idp")},
							alSym("__a__"),
							4,
							0,
						},
					},
				},
			},
		},
		[]any{
			73,
			[]any{alSym("__v__"), alSym("__a__")},
			[]any{
				[]any{
					alSym("__v__"),
					alSym("ptr"),
					[]any{
						alSym("i64->ptr"),
						[]any{alSym("+"), alSym("fp"), []any{alSym("*"), alSym("__a__"), alSym("rb4")}},
					},
				},
			},
		},
		[]any{
			74,
			[]any{alSym("__v__"), alSym("__a__")},
			[]any{
				[]any{
					alSym("set!"),
					alSym("__v__"),
					[]any{
						alSym("fadd"),
						[]any{alSym("vget"), alSym("f64"), alSym("__a__"), 0},
						[]any{alSym("vget"), alSym("f64"), alSym("__a__"), 1},
					},
				},
			},
		},
		[]any{
			76,
			[]any{alSym("__a__"), alSym("__p__")},
			[]any{
				[]any{
					alSym("set!"),
					alSym("__a__"),
					[]any{
						alSym("vfma"),
						[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("__p__"), 0},
						alSym("q0"),
						alSym("__a__"),
					},
				},
			},
		},
		[]any{
			79,
			[]any{alSym("__v__"), alSym("__a__"), alSym("__b__")},
			[]any{
				alSym("or"),
				[]any{alSym("shl"), alSym("__v__"), alSym("__a__")},
				[]any{alSym("shr"), alSym("__v__"), alSym("__b__")},
			},
		},
		[]any{
			83,
			[]any{alSym("__a__"), alSym("__b__")},
			[]any{
				alSym("fadd"),
				alSym("__a__"),
				[]any{
					alSym("fmul"),
					[]any{alSym("loadx"), alSym("f64"), alSym("ap"), alSym("__b__"), 8, 0},
					[]any{alSym("loadx"), alSym("f64"), alSym("bp"), alSym("__b__"), 8, 0},
				},
			},
		},
		[]any{
			84,
			[]any{alSym("__p__")},
			[]any{
				[]any{
					alSym("$x3"),
					[]any{alSym("i64->ptr"), alSym("__p__")},
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
					8,
					alSym("nb"),
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("nb"), 0},
					[]any{
						alSym("memset"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("__p__"), 16}},
						[]any{alSym("trunc"), alSym("i8"), 0},
						[]any{alSym("shl"), alSym("nb"), 3},
					},
				},
			},
		},
		[]any{
			85,
			[]any{alSym("__a__"), alSym("__b__")},
			[]any{
				[]any{
					alSym("storex"),
					alSym("f64"),
					alSym("__a__"),
					alSym("g"),
					8,
					0,
					[]any{
						alSym("fadd"),
						[]any{alSym("loadx"), alSym("f64"), alSym("__a__"), alSym("g"), 8, 0},
						[]any{alSym("loadx"), alSym("f64"), alSym("__b__"), alSym("i"), 8, 0},
					},
				},
			},
		},
		[]any{
			91,
			[]any{alSym("__v__"), alSym("__a__"), alSym("__b__")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("__v__"),
					[]any{
						alSym("$x5"),
						[]any{alSym("i64->ptr"), alSym("ws")},
						[]any{alSym("+"), alSym("lo"), alSym("__a__")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("__v__"), 32},
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("__v__"), 32},
							[]any{alSym("!="), alSym("__v__"), 10},
							[]any{alSym("!="), alSym("__v__"), 9},
							[]any{alSym("!="), alSym("__v__"), 13},
						},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("__b__"), 3}}},
				},
			},
		},
	}
}

// Numeric AIR routine/sub-form templates for w1_data_bytes (part 5).
// local
func xaAirRtW1dBntmpl5() any {
	return []any{
		[]any{
			104,
			nil,
			[]any{
				alSym("windows"),
				[]any{
					alSym("$x9"),
					[]any{
						alSym("has"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
							0,
						},
						alSym("rb4"),
						[]any{alSym("shl"), alSym("rs"), 2},
						alSym("lim16"),
						[]any{alSym("and"), alSym("dim"), -16},
						alSym("i"),
						0,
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
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("sv"),
										[]any{alSym("vec"), alSym("f32"), 8},
										[]any{alSym("vadd"), alSym("a0"), alSym("a1")},
									},
									[]any{
										alSym("wv"),
										[]any{alSym("vec"), alSym("f64"), 4},
										[]any{
											alSym("vadd"),
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vget"), []any{alSym("vec"), alSym("f32"), 4}, alSym("sv"), 0},
											},
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vget"), []any{alSym("vec"), alSym("f32"), 4}, alSym("sv"), 1},
											},
										},
									},
									[]any{
										alSym("lo2"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("wv"), 0},
									},
									[]any{
										alSym("hi2"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("wv"), 1},
									},
								},
								[]any{alSym("vzeroupper")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hv"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vadd"), alSym("lo2"), alSym("hi2")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("da"),
										[]any{
											alSym("fadd"),
											[]any{alSym("vget"), alSym("f64"), alSym("hv"), 0},
											[]any{alSym("vget"), alSym("f64"), alSym("hv"), 1},
										},
									},
								},
							},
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
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 1).
// local
func xaAirRtW1dBgrp1() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1d_bytes_byte_slow",
		[]any{[]any{alSym("x"), alSym("val")}},
		alSym("val"),
		[]any{
			alSym("$x8"),
			[]any{
				alSym("w"),
				[]any{alSym("val->i64"), alSym("x")},
				alSym("n"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{alSym("sar"), alSym("w"), 3},
					[]any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")},
				},
				alSym("b"),
				[]any{alSym("and"), alSym("n"), 255},
			},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("i64->val"),
							[]any{
								alSym("or"),
								[]any{
									alSym("+"),
									[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_byte_strs"}},
									[]any{alSym("*"), alSym("b"), 24},
								},
								2,
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("tbl"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_bss_str_cache"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tbl"), 0},
							[]any{alSym("tailcall"), "rt_w1d_byte_str_init_ng", alSym("b")},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("i64->val"),
								[]any{
									alSym("or"),
									[]any{alSym("+"), []any{alSym("+"), alSym("tbl"), 2400}, []any{alSym("*"), alSym("b"), 24}},
									2,
								},
							},
						},
					},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_bytes_byte",
		[]any{[]any{alSym("x"), alSym("val")}},
		alSym("val"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
			[]any{
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
				"rt_w1d_bytes_byte_slow",
				alSym("x"),
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("b"), []any{alSym("and"), []any{alSym("sar"), alSym("w"), 3}, 255}},
				[]any{
					alSym("impl"),
					[]any{
						alSym("wasm32"),
						[]any{
							alSym("ret"),
							[]any{
								alSym("i64->val"),
								[]any{
									alSym("or"),
									[]any{
										alSym("+"),
										[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_byte_strs"}},
										[]any{alSym("*"), alSym("b"), 24},
									},
									2,
								},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("tbl"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_bss_str_cache"}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("tbl"), 0},
								[]any{alSym("tailcall"), "rt_w1d_byte_str_init_ng", alSym("b")},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("i64->val"),
									[]any{
										alSym("or"),
										[]any{alSym("+"), []any{alSym("+"), alSym("tbl"), 2400}, []any{alSym("*"), alSym("b"), 24}},
										2,
									},
								},
							},
						},
					},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w1d_bytes_u32_slow",
		1,
		24,
		6160,
		4,
		[]any{
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("pp"),
				16,
				[]any{alSym("and"), alSym("v"), 4294967295},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_bytes_u32",
		2,
		24,
		"rt_w1d_bytes_u32_slow",
		6160,
		4,
		[]any{
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("pp"),
				16,
				[]any{alSym("and"), []any{alSym("sar"), alSym("w"), 3}, 4294967295},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w1d_bytes_u64_slow",
		1,
		32,
		8208,
		8,
		[]any{[]any{alSym("$x3"), alSym("pp"), 16, alSym("v"), 24, 0}},
	}, []any{
		alSym("routine"),
		"rt_b_bytes_u64",
		2,
		32,
		"rt_w1d_bytes_u64_slow",
		8208,
		8,
		[]any{[]any{alSym("$x3"), alSym("pp"), 16, []any{alSym("sar"), alSym("w"), 3}, 24, 0}},
	}, []any{
		alSym("routine"),
		"rt_b_bytes_concat",
		[]any{[]any{alSym("lst"), alSym("val")}},
		alSym("val"),
		[]any{
			alSym("$x16"),
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
			"rt_w1d_string_join_sb",
			alSym("lst"),
			[]any{alSym("data"), "rt_d_empty"},
		},
		[]any{alSym("tailcall"), "rt_w1d_join_nosep", alSym("lst")},
	}, []any{
		alSym("routine"),
		"rt_b_bytes_u32_at",
		0,
		4,
		[]any{
			alSym("ret"),
			[]any{
				alSym("fix-word"),
				[]any{
					alSym("shl"),
					[]any{alSym("$x29"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}}, 14},
					3,
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_bytes_u64_at",
		0,
		8,
		[]any{
			alSym("$x9"),
			[]any{
				alSym("u"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
					14,
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("shr"), alSym("u"), 60}, 0},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("u"), 3}}},
			},
			[]any{alSym("tailcall"), "rt_w1d_alloc_big2", 1, alSym("u")},
		},
	}, []any{
		alSym("routine"),
		"rt_b_bytes_i64_at",
		0,
		8,
		[]any{
			alSym("$x8"),
			[]any{
				alSym("v"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
					14,
				},
				alSym("sv"),
				[]any{alSym("shl"), alSym("v"), 3},
			},
			[]any{
				alSym("$x14"),
				[]any{alSym("=="), []any{alSym("sar"), alSym("sv"), 3}, alSym("v")},
				[]any{alSym("fix-word"), alSym("sv")},
			},
			[]any{alSym("tailcall"), "rt_w1d_i64_to_val", alSym("v")},
		},
	}, []any{
		alSym("routine"),
		"rt_w1d_find_non_ascii_sb",
		[]any{
			[]any{alSym("s"), alSym("val")},
			[]any{alSym("pos"), alSym("i64")},
			[]any{alSym("n"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("$x9"),
			[]any{alSym("mask"), -9187201950435737472},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("pos"), alSym("n")},
				[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("end"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("-"), alSym("n"), alSym("pos")}, 64},
								[]any{alSym("+"), alSym("pos"), 64},
								alSym("n"),
							},
						},
						[]any{
							alSym("p"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u>="), []any{alSym("-"), alSym("end"), alSym("pos")}, 8},
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), alSym("pos")}, alSym("mask")},
							[]any{alSym("break")},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("end")},
						[]any{
							alSym("$x14"),
							[]any{alSym("u>="), []any{alSym("$x5"), alSym("p"), alSym("pos")}, 128},
							[]any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
		},
	}, []any{alSym("routine"), "rt_b_bytes_find_non_ascii", []any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}}, alSym("val"), []any{alSym("$x9"), []any{
		alSym("ws"),
		[]any{alSym("val->i64"), alSym("s")},
		alSym("wi"),
		[]any{alSym("val->i64"), alSym("start")},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
		[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{alSym("$x8"), []any{
		alSym("n"),
		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
		alSym("pos"),
		[]any{alSym("sar"), alSym("wi"), 3},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("<"), alSym("pos"), 0},
			[]any{alSym(">"), alSym("pos"), alSym("n")},
		},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{
		alSym("$x16"),
		[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		"rt_w1d_find_non_ascii_sb",
		alSym("s"),
		alSym("pos"),
		alSym("n"),
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("pos"), alSym("n")},
		[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
	}, []any{
		alSym("let"),
		[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}}},
		[]any{
			alSym("impl"),
			[]any{
				alSym("x86-64"),
				[]any{
					alSym("$x16"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), []any{alSym("-"), alSym("n"), alSym("pos")}, 64},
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
					"rt_w1x_find_non_ascii_avx",
					alSym("sp"),
					alSym("pos"),
					alSym("n"),
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 32}, alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("v0"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
								},
								[]any{
									alSym("v1"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{
										alSym("vload"),
										[]any{alSym("vec"), alSym("i8"), 16},
										alSym("sp"),
										[]any{alSym("+"), alSym("pos"), 16},
									},
								},
							},
							[]any{
								alSym("$x12"),
								[]any{alSym("vmask"), []any{alSym("vor"), alSym("v0"), alSym("v1")}},
								[]any{
									alSym("$x9"),
									[]any{alSym("m0"), []any{alSym("vmask"), alSym("v0")}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("m0"), 0},
										[]any{
											alSym("ret"),
											[]any{
												alSym("fix-word"),
												[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m0")}}, 3},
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
													[]any{alSym("+"), alSym("pos"), 16},
													[]any{alSym("ctz"), []any{alSym("vmask"), alSym("v1")}},
												},
												3,
											},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 32}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("n")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("m"),
								[]any{
									alSym("vmask"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m"), 0},
								[]any{
									alSym("ret"),
									[]any{
										alSym("fix-word"),
										[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
									},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("pos"), alSym("n")},
							[]any{alSym(">="), alSym("n"), 16},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("last"),
								[]any{alSym("-"), alSym("n"), 16},
								alSym("m"),
								[]any{
									alSym("shr"),
									[]any{
										alSym("vmask"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("last")},
									},
									[]any{alSym("-"), alSym("pos"), alSym("last")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m"), 0},
								[]any{
									alSym("ret"),
									[]any{
										alSym("fix-word"),
										[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
									},
								},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
						},
					},
				},
			},
			[]any{
				alSym("aarch64"),
				[]any{
					alSym("while"),
					[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 32}, alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v0"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
							},
							[]any{
								alSym("v1"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{
									alSym("vload"),
									[]any{alSym("vec"), alSym("i8"), 16},
									alSym("sp"),
									[]any{alSym("+"), alSym("pos"), 16},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{alSym("vred"), alSym("min"), []any{alSym("vor"), alSym("v0"), alSym("v1")}},
								0,
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("m0"), []any{alSym("vmask"), alSym("v0")}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m0"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m0")}}, 3},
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
												[]any{alSym("+"), alSym("pos"), 16},
												[]any{alSym("ctz"), []any{alSym("vmask"), alSym("v1")}},
											},
											3,
										},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 32}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
							},
						},
						[]any{
							alSym("$x14"),
							[]any{alSym("<"), []any{alSym("vred"), alSym("min"), alSym("v")}, 0},
							[]any{
								alSym("fix-word"),
								[]any{
									alSym("shl"),
									[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), []any{alSym("vmask"), alSym("v")}}},
									3,
								},
							},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("pos"), alSym("n")},
						[]any{alSym(">="), alSym("n"), 16},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("n"), 16}},
							[]any{
								alSym("v"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("last")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("vred"), alSym("min"), alSym("v")}, 0},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("m"),
									[]any{
										alSym("shr"),
										[]any{alSym("vmask"), alSym("v")},
										[]any{alSym("-"), alSym("pos"), alSym("last")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("mask"), -9187201950435737472},
			[]any{
				alSym("while"),
				[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 8}, alSym("n")},
				[]any{
					alSym("$x12"),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")},
						alSym("mask"),
					},
					[]any{alSym("break")},
				},
				[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
			},
		},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("pos"), alSym("n")},
			[]any{
				alSym("if"),
				[]any{
					alSym("u>="),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
					128,
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
			},
			[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
		},
		[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
	}}}}}
}

// Compact Group E bytes, vector, and SIMD routines (part 2).
// local
func xaAirRtW1dBgrp2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_patch_u32_slow",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("o"), alSym("i64")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("s")}},
							6,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("slen"), 6}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("wv"),
							[]any{alSym("val->i64"), alSym("val_v")},
							alSym("uv"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 0},
								[]any{alSym("sar"), alSym("wv"), 3},
								[]any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("val_v")},
							},
						},
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("slen")}},
						[]any{
							alSym("$x2"),
							alSym("oo"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
							alSym("os"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
						},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
						alSym("slen"),
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("o")}},
						0,
						[]any{alSym("trunc"), alSym("i32"), alSym("uv")},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_patch_copy_long",
			[]any{[]any{alSym("$x7"), alSym("cur"), alSym("ws"), alSym("slen"), alSym("o"), alSym("uv")}},
			alSym("val"),
			[]any{
				alSym("memcpy"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}},
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}},
				alSym("slen"),
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("cur"), 16}, alSym("o")}},
				0,
				[]any{alSym("trunc"), alSym("i32"), alSym("uv")},
			},
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_patch_fill",
			[]any{[]any{alSym("$x7"), alSym("cur"), alSym("ws"), alSym("slen"), alSym("o"), alSym("uv")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}},
					[]any{alSym("rem"), alSym("i64"), alSym("slen")},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("rem"), 8},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("dp"),
							[]any{alSym("-"), alSym("rem"), 8},
							[]any{alSym("load"), alSym("i64"), alSym("sp"), []any{alSym("-"), alSym("rem"), 8}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("rem"), 8},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("dp"),
								0,
								[]any{alSym("load"), alSym("i64"), alSym("sp"), 0},
							},
							[]any{
								alSym("$x10"),
								alSym("dp"),
								[]any{alSym("ptr+"), alSym("dp"), 8},
								alSym("sp"),
								[]any{alSym("ptr+"), alSym("sp"), 8},
							},
							[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 8}},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("dp"),
							0,
							[]any{alSym("load"), alSym("i32"), alSym("sp"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("dp"),
							[]any{alSym("-"), alSym("rem"), 4},
							[]any{alSym("load"), alSym("i32"), alSym("sp"), []any{alSym("-"), alSym("rem"), 4}},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("cur"), 16}, alSym("o")}},
					0,
					[]any{alSym("trunc"), alSym("i32"), alSym("uv")},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_patch_u32",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("off"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("s")},
					alSym("wo"),
					[]any{alSym("val->i64"), alSym("off")},
					alSym("wv"),
					[]any{alSym("val->i64"), alSym("val_v")},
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
					alSym("$x9"),
					[]any{
						alSym("o"),
						[]any{alSym("sar"), alSym("wo"), 3},
						alSym("slen"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("o"), 0},
							[]any{alSym(">"), alSym("o"), []any{alSym("-"), alSym("slen"), 4}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 0},
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						"rt_w1d_bytes_patch_u32_slow",
						[]any{alSym("i64->val"), alSym("ws")},
						alSym("o"),
						[]any{alSym("i64->val"), alSym("wv")},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("totb"),
							[]any{alSym("and"), []any{alSym("+"), alSym("slen"), 24}, -8},
							alSym("cur"),
							[]any{alSym("hp-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("cur"), alSym("totb")},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							},
							"rt_w1d_bytes_patch_u32_slow",
							[]any{alSym("i64->val"), alSym("ws")},
							alSym("o"),
							[]any{alSym("i64->val"), alSym("wv")},
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
							[]any{
								alSym("$x3"),
								alSym("pp"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
								8,
								alSym("slen"),
							},
							[]any{alSym("$x4"), alSym("pp"), []any{alSym("+"), 16, alSym("slen")}, 0},
						},
						[]any{
							alSym("$x16"),
							[]any{alSym("u>"), alSym("slen"), 64},
							"rt_w1d_bytes_patch_copy_long",
							alSym("cur"),
							alSym("ws"),
							alSym("slen"),
							alSym("o"),
							[]any{alSym("sar"), alSym("wv"), 3},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_bytes_patch_fill",
							alSym("cur"),
							alSym("ws"),
							alSym("slen"),
							alSym("o"),
							[]any{alSym("sar"), alSym("wv"), 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u16_at",
			0,
			2,
			[]any{
				alSym("ret"),
				[]any{
					alSym("fix-word"),
					[]any{
						alSym("shl"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
								14,
							},
						},
						3,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u56_at",
			0,
			7,
			[]any{
				alSym("ret"),
				[]any{
					alSym("fix-word"),
					[]any{
						alSym("shl"),
						[]any{alSym("shr"), []any{alSym("$x6"), []any{alSym("+"), alSym("ws"), alSym("o")}, 13}, 8},
						3,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u16be_at",
			0,
			2,
			[]any{
				alSym("ret"),
				[]any{
					alSym("fix-word"),
					[]any{
						alSym("shl"),
						[]any{
							alSym("and"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("bswap32"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
										12,
									},
								},
							},
							65535,
						},
						3,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u32be_at",
			0,
			4,
			[]any{
				alSym("ret"),
				[]any{
					alSym("fix-word"),
					[]any{
						alSym("shl"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("bswap32"),
								[]any{
									alSym("load"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
									14,
								},
							},
						},
						3,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_word_commit",
			[]any{
				[]any{alSym("out"), alSym("val")},
				[]any{alSym("$x7"), alSym("v"), alSym("k"), alSym("n")},
			},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("k"), 8},
					[]any{alSym("store"), alSym("i64"), alSym("p"), []any{alSym("+"), alSym("n"), 19}, alSym("v")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("k"), 7},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("p"),
								[]any{alSym("+"), alSym("n"), 19},
								[]any{alSym("trunc"), alSym("i32"), alSym("v")},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("p"),
								[]any{alSym("+"), alSym("n"), 22},
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("v"), 24}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("k"), 4},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("p"),
								[]any{alSym("+"), alSym("n"), 19},
								[]any{alSym("trunc"), alSym("i32"), alSym("v")},
							},
							[]any{
								alSym("store"),
								alSym("i16"),
								alSym("p"),
								[]any{alSym("+"), alSym("n"), 19},
								[]any{alSym("trunc"), alSym("i16"), alSym("v")},
							},
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("p"), 3, []any{alSym("+"), alSym("n"), alSym("k")}},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_word",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("x"), alSym("val")},
				[]any{alSym("$x7"), alSym("k"), alSym("unique")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("v"), []any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")}},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
					[]any{alSym("call"), "rt_w1d_strbuf_reserve", alSym("sb"), alSym("k"), alSym("unique")},
					[]any{
						alSym("tailcall"),
						"rt_w1d_strbuf_word_commit",
						alSym("out"),
						alSym("v"),
						alSym("k"),
						alSym("n"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_word_fbip",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("x"), alSym("val")},
				[]any{alSym("k"), alSym("i64")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wx"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("sb")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wx"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					"rt_w1d_strbuf_push_word",
					alSym("sb"),
					alSym("x"),
					alSym("k"),
					1,
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ws")}}},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
							208,
						},
						"rt_w1d_strbuf_push_word",
						alSym("sb"),
						alSym("x"),
						alSym("k"),
						1,
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 3}}},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{
									alSym("u>"),
									[]any{alSym("+"), alSym("n"), alSym("k")},
									[]any{alSym("load"), alSym("i64"), alSym("p"), 11},
								},
								[]any{alSym("=="), []any{alSym("call"), "rt_w1d_strbuf_writable", alSym("sb")}, 0},
							},
							"rt_w1d_strbuf_push_word",
							alSym("sb"),
							alSym("x"),
							alSym("k"),
							1,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_strbuf_word_commit",
							alSym("sb"),
							[]any{alSym("sar"), alSym("wx"), 3},
							alSym("k"),
							alSym("n"),
						},
					},
				},
			},
		},
		[]any{alSym("routine"), "rt_b_strbuf_push_u16", 3, 2},
		[]any{alSym("routine"), "rt_fbip_strbuf_push_u16", 4, 2},
		[]any{alSym("routine"), "rt_b_strbuf_push_u32", 3, 4},
		[]any{alSym("routine"), "rt_fbip_strbuf_push_u32", 4, 4},
		[]any{alSym("routine"), "rt_b_strbuf_push_u56", 3, 7},
		[]any{alSym("routine"), "rt_fbip_strbuf_push_u56", 4, 7},
		[]any{alSym("routine"), "rt_b_strbuf_push_u64", 3, 8},
		[]any{alSym("routine"), "rt_fbip_strbuf_push_u64", 4, 8},
		[]any{
			alSym("routine"),
			"rt_b_bytes_f64_at",
			0,
			8,
			[]any{
				alSym("$x27"),
				[]any{
					alSym("load"),
					alSym("f64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
					14,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_f32_at",
			0,
			4,
			[]any{
				alSym("$x27"),
				[]any{
					alSym("f32->f64"),
					[]any{
						alSym("load"),
						alSym("f32"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
						14,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_f64be_at",
			0,
			8,
			[]any{
				alSym("$x27"),
				[]any{
					alSym("bits->f64"),
					[]any{
						alSym("bswap64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
							14,
						},
					},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 3).
// local
func xaAirRtW1dBgrp3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_ascii_case_slow",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("first"), alSym("i64")},
				[]any{alSym("hit_i"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("s")}},
							6,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("slen"), 6}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("hit_i"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
							},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("u<"),
									[]any{
										alSym("-"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
										alSym("first"),
									},
									26,
								},
								[]any{alSym("set!"), alSym("hit_i"), alSym("i")},
								[]any{alSym("break")},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("hit_i"), 0}, []any{alSym("ret"), alSym("s")}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("out"), alSym("val"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("slen"), 262144},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("$x2"),
									alSym("tb"),
									[]any{alSym("and"), []any{alSym("+"), alSym("slen"), 24}, -8},
									alSym("p"),
									[]any{alSym("call"), "rt_w1s_pfree_large_alloc", alSym("tb")},
								},
								[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							},
							[]any{alSym("$x3"), alSym("pp"), 0, []any{alSym("$x28"), alSym("tb"), 8, 16}, 8, alSym("slen")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("tb")}},
								-8,
								0,
							},
							[]any{alSym("set!"), alSym("out"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
						},
						[]any{alSym("set!"), alSym("out"), []any{alSym("call"), "rt_str_alloc_any", alSym("slen")}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("op"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 14}},
							},
							[]any{
								alSym("sp2"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
							},
							[]any{alSym("j"), alSym("i64"), alSym("hit_i")},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("hit_i"), 0},
							[]any{alSym("memcpy"), alSym("op"), alSym("sp2"), alSym("hit_i")},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("voff"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{
												alSym("vbcast"),
												[]any{alSym("vec"), alSym("i8"), 16},
												[]any{alSym("-"), 128, alSym("first")},
											},
										},
										[]any{
											alSym("vlim"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, -102},
										},
										[]any{
											alSym("vnot32"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, -33},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), []any{alSym("+"), alSym("j"), 16}, alSym("slen")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("v"),
													[]any{alSym("vec"), alSym("i8"), 16},
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp2"), alSym("j")},
												},
												[]any{
													alSym("m"),
													[]any{alSym("vec"), alSym("i8"), 16},
													[]any{alSym("vgt"), alSym("vlim"), []any{alSym("vadd"), alSym("v"), alSym("voff")}},
												},
											},
											[]any{
												alSym("vstore"),
												[]any{alSym("vec"), alSym("i8"), 16},
												alSym("op"),
												alSym("j"),
												[]any{
													alSym("vxor"),
													alSym("v"),
													[]any{alSym("vxor"), []any{alSym("vor"), alSym("m"), alSym("vnot32")}, alSym("vnot32")},
												},
											},
										},
										[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 16}},
									},
								},
							},
							[]any{
								alSym("aarch64"),
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("voff"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{
												alSym("vbcast"),
												[]any{alSym("vec"), alSym("i8"), 16},
												[]any{alSym("-"), 128, alSym("first")},
											},
										},
										[]any{
											alSym("vlim"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, -102},
										},
										[]any{
											alSym("vnot32"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, -33},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), []any{alSym("+"), alSym("j"), 16}, alSym("slen")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("v"),
													[]any{alSym("vec"), alSym("i8"), 16},
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp2"), alSym("j")},
												},
												[]any{
													alSym("m"),
													[]any{alSym("vec"), alSym("i8"), 16},
													[]any{alSym("vgt"), alSym("vlim"), []any{alSym("vadd"), alSym("v"), alSym("voff")}},
												},
											},
											[]any{
												alSym("vstore"),
												[]any{alSym("vec"), alSym("i8"), 16},
												alSym("op"),
												alSym("j"),
												[]any{
													alSym("vxor"),
													alSym("v"),
													[]any{alSym("vxor"), []any{alSym("vor"), alSym("m"), alSym("vnot32")}, alSym("vnot32")},
												},
											},
										},
										[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 16}},
									},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), alSym("slen")},
							[]any{
								alSym("$x9"),
								[]any{alSym("c"), []any{alSym("$x5"), alSym("sp2"), alSym("j")}},
								[]any{
									alSym("$x4"),
									alSym("op"),
									alSym("j"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), []any{alSym("-"), alSym("c"), alSym("first")}, 26},
										[]any{alSym("xor"), alSym("c"), 32},
										alSym("c"),
									},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1x_ascii_case_avx",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("first"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
							},
						},
						[]any{
							56,
							32,
							alSym("first"),
							[]any{alSym("+"), alSym("first"), 25},
							[]any{
								alSym("vor"),
								[]any{alSym("vgt"), alSym("va"), alSym("v")},
								[]any{alSym("vgt"), alSym("v"), alSym("vb")},
							},
							[]any{
								alSym("vxor"),
								alSym("v"),
								[]any{
									alSym("vxor"),
									[]any{alSym("vor"), alSym("m"), alSym("vnot32")},
									[]any{alSym("veq"), alSym("va"), alSym("va")},
								},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("!="), []any{alSym("vmask"), alSym("m")}, 4294967295},
								[]any{alSym("set!"), alSym("hit"), 1},
								[]any{alSym("break")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("vmask"), alSym("m")}, 4294967295},
								[]any{alSym("progn"), []any{alSym("$x10"), alSym("i"), alSym("last"), alSym("hit"), 1}},
							},
							[]any{alSym("progn"), []any{alSym("vzeroupper")}, []any{alSym("ret"), alSym("s")}},
							[]any{
								alSym("progn"),
								[]any{alSym("vzeroupper")},
								[]any{alSym("tailcall"), "rt_w1d_ascii_case_slow", alSym("s"), alSym("first"), alSym("i")},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("vzeroupper")},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("tailcall"), "rt_w1d_ascii_case_slow", alSym("s"), alSym("first"), -1},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 4).
// local
func xaAirRtW1dBgrp4() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_ascii_case",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("first"), alSym("i64")}},
			alSym("val"),
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_w1d_ascii_case_slow", alSym("s"), alSym("first"), -1},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("ws"),
						[]any{alSym("val->i64"), alSym("s")},
						alSym("slen"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
					},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("slen"), 0}, []any{alSym("ret"), alSym("s")}},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("$x16"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("slen"), 64},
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
							"rt_w1x_ascii_case_avx",
							alSym("s"),
							alSym("first"),
							alSym("slen"),
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("slen"), 16},
							[]any{
								56,
								16,
								[]any{alSym("-"), 128, alSym("first")},
								[]any{alSym("or"), 154, alSym("z")},
								[]any{alSym("vgt"), alSym("vb"), []any{alSym("vadd"), alSym("v"), alSym("va")}},
								[]any{
									alSym("vxor"),
									alSym("v"),
									[]any{alSym("vxor"), []any{alSym("vor"), alSym("m"), alSym("vnot32")}, alSym("vnot32")},
								},
								[]any{
									alSym("impl"),
									[]any{
										alSym("aarch64"),
										[]any{
											alSym("$x11"),
											[]any{alSym("<"), []any{alSym("vred"), alSym("min"), alSym("m")}, 0},
											[]any{alSym("set!"), alSym("hit"), 1},
											[]any{alSym("break")},
										},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("$x12"),
											[]any{alSym("vmask"), alSym("m")},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("hit"), 1}, []any{alSym("break")}},
										},
									},
								},
								[]any{
									alSym("impl"),
									[]any{
										alSym("aarch64"),
										[]any{
											alSym("$x11"),
											[]any{alSym("<"), []any{alSym("vred"), alSym("min"), alSym("m")}, 0},
											[]any{alSym("$x10"), alSym("i"), alSym("last"), alSym("hit"), 1},
										},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("$x12"),
											[]any{alSym("vmask"), alSym("m")},
											[]any{alSym("progn"), []any{alSym("$x10"), alSym("i"), alSym("last"), alSym("hit"), 1}},
										},
									},
								},
								[]any{alSym("ret"), alSym("s")},
								[]any{alSym("tailcall"), "rt_w1d_ascii_case_slow", alSym("s"), alSym("first"), alSym("i")},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
							},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("slen"), 16},
							[]any{
								56,
								16,
								[]any{alSym("-"), 128, alSym("first")},
								[]any{alSym("or"), 154, alSym("z")},
								[]any{alSym("vgt"), alSym("vb"), []any{alSym("vadd"), alSym("v"), alSym("va")}},
								[]any{
									alSym("vxor"),
									alSym("v"),
									[]any{alSym("vxor"), []any{alSym("vor"), alSym("m"), alSym("vnot32")}, alSym("vnot32")},
								},
								[]any{
									alSym("impl"),
									[]any{
										alSym("aarch64"),
										[]any{
											alSym("$x11"),
											[]any{alSym("<"), []any{alSym("vred"), alSym("min"), alSym("m")}, 0},
											[]any{alSym("set!"), alSym("hit"), 1},
											[]any{alSym("break")},
										},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("$x12"),
											[]any{alSym("vmask"), alSym("m")},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("hit"), 1}, []any{alSym("break")}},
										},
									},
								},
								[]any{
									alSym("impl"),
									[]any{
										alSym("aarch64"),
										[]any{
											alSym("$x11"),
											[]any{alSym("<"), []any{alSym("vred"), alSym("min"), alSym("m")}, 0},
											[]any{alSym("$x10"), alSym("i"), alSym("last"), alSym("hit"), 1},
										},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("$x12"),
											[]any{alSym("vmask"), alSym("m")},
											[]any{alSym("progn"), []any{alSym("$x10"), alSym("i"), alSym("last"), alSym("hit"), 1}},
										},
									},
								},
								[]any{alSym("ret"), alSym("s")},
								[]any{alSym("tailcall"), "rt_w1d_ascii_case_slow", alSym("s"), alSym("first"), alSym("i")},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("$x2"), alSym("i"), 0, alSym("hit"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("u<"),
								[]any{
									alSym("-"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
									alSym("first"),
								},
								26,
							},
							[]any{alSym("set!"), alSym("hit"), 1},
							[]any{alSym("break")},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("hit"), 0}, []any{alSym("ret"), alSym("s")}},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("totb"),
							[]any{alSym("and"), []any{alSym("+"), alSym("slen"), 24}, -8},
							alSym("cur"),
							[]any{alSym("hp-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("cur"), alSym("totb")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u>="), alSym("slen"), 262144},
								[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							},
							[]any{alSym("tailcall"), "rt_w1d_ascii_case_slow", alSym("s"), alSym("first"), alSym("i")},
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
								[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
								[]any{alSym("j"), alSym("i64"), 0},
							},
							[]any{
								alSym("$x3"),
								alSym("pp"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
								8,
								alSym("slen"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
								-8,
								0,
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("j"), alSym("i")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("op"),
									alSym("j"),
									[]any{alSym("load"), alSym("i8"), alSym("sp"), alSym("j")},
								},
								[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("j"), alSym("slen")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c"),
											alSym("i64"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("j")}},
										},
									},
									[]any{
										alSym("$x4"),
										alSym("op"),
										alSym("j"),
										[]any{
											alSym("if"),
											[]any{alSym("u<"), []any{alSym("-"), alSym("c"), alSym("first")}, 26},
											[]any{alSym("xor"), alSym("c"), 32},
											alSym("c"),
										},
									},
								},
								[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
						},
					},
				},
			},
		},
		[]any{alSym("routine"), "rt_b_bytes_ascii_upcase", 6, 97},
		[]any{alSym("routine"), "rt_b_bytes_ascii_downcase", 6, 65},
		[]any{
			alSym("routine"),
			"rt_w1d_xxh_entry",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
				[]any{alSym("seed"), alSym("val")},
				[]any{alSym("mode"), alSym("i64")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("s")},
					alSym("ta"),
					[]any{alSym("and"), []any{alSym("val->i64"), alSym("start")}, 7},
					alSym("tb"),
					[]any{alSym("and"), []any{alSym("val->i64"), alSym("end")}, 7},
					alSym("tk"),
					[]any{alSym("and"), []any{alSym("val->i64"), alSym("seed")}, 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("or"),
							[]any{alSym("and"), []any{alSym("!="), alSym("ta"), 0}, []any{alSym("!="), alSym("ta"), 6}},
							[]any{alSym("and"), []any{alSym("!="), alSym("tb"), 0}, []any{alSym("!="), alSym("tb"), 6}},
						},
						[]any{alSym("and"), []any{alSym("!="), alSym("tk"), 0}, []any{alSym("!="), alSym("tk"), 6}},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("or"), alSym("ta"), alSym("tb")},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("lo"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("start")}, 3},
						alSym("hi"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("end")}, 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("lo"), 0},
								[]any{alSym("<"), alSym("hi"), alSym("lo")},
							},
							[]any{
								alSym(">"),
								alSym("hi"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
							},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("k"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("tk"), 0},
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("seed")}, 3},
								[]any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("seed")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("-"), alSym("hi"), alSym("lo")}, 6}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("p"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, []any{alSym("+"), alSym("lo"), 14}},
									},
								},
							},
							[]any{
								alSym("$x14"),
								[]any{alSym("=="), alSym("mode"), 0},
								[]any{
									alSym("fix-word"),
									[]any{
										alSym("shl"),
										[]any{
											alSym("call"),
											"rt_w1d_xxh32_core",
											alSym("p"),
											[]any{alSym("-"), alSym("hi"), alSym("lo")},
											[]any{alSym("and"), alSym("k"), 4294967295},
										},
										3,
									},
								},
							},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("h"),
									[]any{
										alSym("call"),
										"rt_w1d_xxh64_core",
										alSym("p"),
										[]any{alSym("-"), alSym("hi"), alSym("lo")},
										alSym("k"),
										-7046029288634856825,
										-4417276706812531889,
									},
								},
								[]any{
									alSym("$x14"),
									[]any{alSym("=="), alSym("mode"), 2},
									[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("h"), 4294967295}, 3}},
								},
								[]any{alSym("tailcall"), "rt_w1d_u64_to_val", alSym("h")},
							},
						},
					},
				},
			},
		},
		[]any{alSym("routine"), "rt_b_bytes_xxh32", 7, 0},
		[]any{alSym("routine"), "rt_b_bytes_xxh64", 7, 1},
		[]any{alSym("routine"), "rt_b_bytes_xxh64_low", 7, 2},
		[]any{
			alSym("routine"),
			"rt_w1d_xxh32_core",
			[]any{[]any{alSym("p"), alSym("ptr")}, []any{alSym("$x7"), alSym("n"), alSym("k")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("h"), alSym("i64"), []any{alSym("+"), alSym("k"), 374761393}},
					[]any{alSym("q"), alSym("ptr"), alSym("p")},
					[]any{alSym("m"), alSym("i64"), alSym("n")},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("n"), 16},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("v1"),
							[]any{alSym("+"), alSym("k"), 606290984},
							alSym("v2"),
							[]any{alSym("+"), alSym("k"), 2246822519},
							alSym("v3"),
							alSym("k"),
							alSym("v4"),
							[]any{alSym("+"), alSym("k"), 1640531535},
							alSym("c"),
							[]any{alSym("shr"), alSym("n"), 4},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("c"), 0},
							[]any{-51, alSym("v1"), 0, alSym("v2"), 4, alSym("v3"), 8, alSym("v4"), 12},
							[]any{alSym("set!"), alSym("q"), []any{alSym("ptr+"), alSym("q"), 16}},
							[]any{alSym("$x24"), alSym("c"), 1},
						},
						[]any{
							alSym("$x10"),
							alSym("h"),
							[]any{
								alSym("$x40"),
								[]any{alSym("rotr32"), alSym("v1"), 31},
								[]any{alSym("rotr32"), alSym("v2"), 25},
								[]any{
									alSym("+"),
									[]any{alSym("rotr32"), alSym("v3"), 20},
									[]any{alSym("rotr32"), alSym("v4"), 14},
								},
							},
							alSym("m"),
							[]any{alSym("and"), alSym("n"), 15},
						},
					},
				},
				[]any{alSym("$x23"), alSym("h"), alSym("n")},
				[]any{
					alSym("while"),
					[]any{alSym(">="), alSym("m"), 4},
					[]any{
						alSym("$x10"),
						alSym("h"),
						[]any{
							alSym("*"),
							[]any{
								alSym("rotr32"),
								[]any{
									alSym("+"),
									alSym("h"),
									[]any{alSym("*"), []any{alSym("$x29"), alSym("q"), 0}, -1028477379},
								},
								15,
							},
							668265263,
						},
						alSym("q"),
						[]any{alSym("ptr+"), alSym("q"), 4},
					},
					[]any{alSym("$x24"), alSym("m"), 4},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("m"), 0},
					[]any{
						alSym("$x10"),
						alSym("h"),
						[]any{
							alSym("*"),
							[]any{
								alSym("rotr32"),
								[]any{alSym("+"), alSym("h"), []any{alSym("*"), []any{alSym("$x5"), alSym("q"), 0}, 374761393}},
								21,
							},
							-1640531535,
						},
						alSym("q"),
						[]any{alSym("ptr+"), alSym("q"), 1},
					},
					[]any{alSym("set!"), alSym("m"), []any{alSym("-"), alSym("m"), 1}},
				},
				[]any{
					alSym("$x10"),
					alSym("h"),
					[]any{alSym("and"), alSym("h"), 4294967295},
					alSym("h"),
					[]any{
						alSym("and"),
						[]any{
							alSym("*"),
							[]any{alSym("xor"), alSym("h"), []any{alSym("shr"), alSym("h"), 15}},
							-2048144777,
						},
						4294967295,
					},
					alSym("h"),
					[]any{
						alSym("and"),
						[]any{
							alSym("*"),
							[]any{alSym("xor"), alSym("h"), []any{alSym("shr"), alSym("h"), 13}},
							-1028477379,
						},
						4294967295,
					},
				},
				[]any{alSym("ret"), []any{alSym("xor"), alSym("h"), []any{alSym("shr"), alSym("h"), 16}}},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 5).
// local
func xaAirRtW1dBgrp5() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_xxh64_core",
			[]any{
				[]any{alSym("p"), alSym("ptr")},
				[]any{alSym("$x7"), alSym("n"), alSym("k"), alSym("p1"), alSym("p2")},
			},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("h"), alSym("i64"), []any{alSym("+"), alSym("k"), 2870177450012600261}},
					[]any{alSym("q"), alSym("ptr"), alSym("p")},
					[]any{alSym("m"), alSym("i64"), alSym("n")},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("n"), 32},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("v1"),
							[]any{alSym("$x40"), alSym("k"), alSym("p1"), alSym("p2")},
							alSym("v2"),
							[]any{alSym("+"), alSym("k"), alSym("p2")},
							alSym("v3"),
							alSym("k"),
							alSym("v4"),
							[]any{alSym("-"), alSym("k"), alSym("p1")},
							alSym("c"),
							[]any{alSym("shr"), alSym("n"), 6},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("c"), 0},
							[]any{
								-49,
								alSym("v1"),
								0,
								alSym("v2"),
								8,
								alSym("v3"),
								16,
								alSym("v4"),
								24,
								alSym("v1"),
								32,
								alSym("v2"),
								40,
								alSym("v3"),
								48,
								alSym("v4"),
								56,
							},
							[]any{alSym("set!"), alSym("q"), []any{alSym("ptr+"), alSym("q"), 64}},
							[]any{alSym("$x24"), alSym("c"), 1},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), alSym("n"), 32},
							[]any{
								alSym("progn"),
								[]any{-49, alSym("v1"), 0, alSym("v2"), 8, alSym("v3"), 16, alSym("v4"), 24},
								[]any{alSym("set!"), alSym("q"), []any{alSym("ptr+"), alSym("q"), 32}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("h"),
							[]any{
								alSym("$x40"),
								[]any{79, alSym("v1"), 1, 63},
								[]any{79, alSym("v2"), 7, 57},
								[]any{alSym("+"), []any{79, alSym("v3"), 12, 52}, []any{79, alSym("v4"), 18, 46}},
							},
						},
						[]any{-50, alSym("v1"), alSym("v2"), alSym("v3"), alSym("v4")},
						[]any{alSym("set!"), alSym("m"), []any{alSym("and"), alSym("n"), 31}},
					},
				},
				[]any{alSym("$x23"), alSym("h"), alSym("n")},
				[]any{
					alSym("while"),
					[]any{alSym(">="), alSym("m"), 8},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("w"),
							[]any{alSym("*"), []any{alSym("load"), alSym("i64"), alSym("q"), 0}, alSym("p2")},
						},
						[]any{
							alSym("$x10"),
							alSym("h"),
							[]any{alSym("xor"), alSym("h"), []any{alSym("*"), []any{79, alSym("w"), 31, 33}, alSym("p1")}},
							alSym("h"),
							[]any{alSym("$x22"), []any{79, alSym("h"), 27, 37}, alSym("p1"), -8796714831421723037},
						},
					},
					[]any{alSym("set!"), alSym("q"), []any{alSym("ptr+"), alSym("q"), 8}},
					[]any{alSym("$x24"), alSym("m"), 8},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym(">="), alSym("m"), 4},
					[]any{
						alSym("$x10"),
						alSym("h"),
						[]any{
							alSym("xor"),
							alSym("h"),
							[]any{alSym("*"), []any{alSym("$x29"), alSym("q"), 0}, alSym("p1")},
						},
						alSym("h"),
						[]any{alSym("$x22"), []any{79, alSym("h"), 23, 41}, alSym("p2"), 1609587929392839161},
						alSym("q"),
						[]any{alSym("ptr+"), alSym("q"), 4},
					},
					[]any{alSym("$x24"), alSym("m"), 4},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("m"), 0},
					[]any{
						alSym("$x10"),
						alSym("h"),
						[]any{
							alSym("xor"),
							alSym("h"),
							[]any{alSym("*"), []any{alSym("$x5"), alSym("q"), 0}, 2870177450012600261},
						},
						alSym("h"),
						[]any{alSym("*"), []any{79, alSym("h"), 11, 53}, alSym("p1")},
						alSym("q"),
						[]any{alSym("ptr+"), alSym("q"), 1},
					},
					[]any{alSym("set!"), alSym("m"), []any{alSym("-"), alSym("m"), 1}},
				},
				[]any{
					alSym("$x10"),
					alSym("h"),
					[]any{
						alSym("*"),
						[]any{alSym("xor"), alSym("h"), []any{alSym("shr"), alSym("h"), 33}},
						alSym("p2"),
					},
					alSym("h"),
					[]any{
						alSym("*"),
						[]any{alSym("xor"), alSym("h"), []any{alSym("shr"), alSym("h"), 29}},
						1609587929392839161,
					},
				},
				[]any{alSym("ret"), []any{alSym("xor"), alSym("h"), []any{alSym("shr"), alSym("h"), 32}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_raw",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("$x7"), alSym("v"), alSym("k"), alSym("unique")},
			},
			alSym("val"),
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
				[]any{alSym("call"), "rt_w1d_strbuf_reserve", alSym("sb"), alSym("k"), alSym("unique")},
				[]any{
					alSym("tailcall"),
					"rt_w1d_strbuf_word_commit",
					alSym("out"),
					alSym("v"),
					alSym("k"),
					alSym("n"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_raw_fbip",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("$x7"), alSym("v"), alSym("k")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("ws"), []any{alSym("val->i64"), alSym("sb")}},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					"rt_w1d_strbuf_push_raw",
					alSym("sb"),
					alSym("v"),
					alSym("k"),
					1,
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ws")}}},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
							208,
						},
						"rt_w1d_strbuf_push_raw",
						alSym("sb"),
						alSym("v"),
						alSym("k"),
						1,
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 3}}},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{
									alSym("u>"),
									[]any{alSym("+"), alSym("n"), alSym("k")},
									[]any{alSym("load"), alSym("i64"), alSym("p"), 11},
								},
								[]any{alSym("=="), []any{alSym("call"), "rt_w1d_strbuf_writable", alSym("sb")}, 0},
							},
							"rt_w1d_strbuf_push_raw",
							alSym("sb"),
							alSym("v"),
							alSym("k"),
							1,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_strbuf_word_commit",
							alSym("sb"),
							alSym("v"),
							alSym("k"),
							alSym("n"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_f64",
			5,
			alSym("x"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_strbuf_push_raw",
				alSym("sb"),
				[]any{alSym("f64->bits"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("x")}},
				8,
				0,
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_f64",
			5,
			alSym("x"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_strbuf_push_raw_fbip",
				alSym("sb"),
				[]any{alSym("f64->bits"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("x")}},
				8,
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_push_bits",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}}},
				[]any{
					alSym("$x14"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("tg"), 6}},
					[]any{alSym("zext"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("x")}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("zext"),
						alSym("i64"),
						[]any{
							alSym("f32->bits"),
							[]any{alSym("f64->f32"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("x")}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_f32",
			5,
			alSym("x"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_strbuf_push_raw",
				alSym("sb"),
				[]any{alSym("call"), "rt_w1d_f32_push_bits", alSym("x")},
				4,
				0,
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_f32",
			5,
			alSym("x"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_strbuf_push_raw_fbip",
				alSym("sb"),
				[]any{alSym("call"), "rt_w1d_f32_push_bits", alSym("x")},
				4,
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_find_byte_words",
			[]any{
				[]any{alSym("sp"), alSym("ptr")},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("target"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("$x16"),
						[]any{
							alSym("and"),
							[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("start")}, 64},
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
						"rt_w1x_find_byte_avx",
						alSym("sp"),
						alSym("start"),
						alSym("slen"),
						alSym("target"),
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_find_byte_sse",
						alSym("sp"),
						alSym("start"),
						alSym("slen"),
						alSym("target"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("$x16"),
						[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("start")}, 16},
						"rt_w1x_find_byte_sse",
						alSym("sp"),
						alSym("start"),
						alSym("slen"),
						alSym("target"),
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("pos"),
							alSym("start"),
							alSym("lim"),
							[]any{alSym("-"), alSym("slen"), 8},
							alSym("ones"),
							72340172838076673,
							alSym("highs"),
							-9187201950435737472,
							alSym("pat"),
							[]any{alSym("*"), alSym("target"), alSym("ones")},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), alSym("pos"), alSym("lim")},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("x"),
									[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")}, alSym("pat")},
									alSym("hz"),
									[]any{
										alSym("and"),
										[]any{
											alSym("and"),
											[]any{alSym("-"), alSym("x"), alSym("ones")},
											[]any{alSym("xor"), alSym("x"), -1},
										},
										alSym("highs"),
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hz"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{
												alSym("shl"),
												[]any{alSym("+"), alSym("pos"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hz")}, 3}},
												3,
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("pos"), alSym("slen")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									alSym("target"),
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("$x8"),
						[]any{
							alSym("pos"),
							alSym("start"),
							alSym("lim"),
							[]any{alSym("-"), alSym("slen"), 8},
							alSym("ones"),
							72340172838076673,
							alSym("highs"),
							-9187201950435737472,
							alSym("pat"),
							[]any{alSym("*"), alSym("target"), alSym("ones")},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), alSym("pos"), alSym("lim")},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("x"),
									[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")}, alSym("pat")},
									alSym("hz"),
									[]any{
										alSym("and"),
										[]any{
											alSym("and"),
											[]any{alSym("-"), alSym("x"), alSym("ones")},
											[]any{alSym("xor"), alSym("x"), -1},
										},
										alSym("highs"),
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hz"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{
												alSym("shl"),
												[]any{alSym("+"), alSym("pos"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hz")}, 3}},
												3,
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("pos"), alSym("slen")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									alSym("target"),
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 6).
// local
func xaAirRtW1dBgrp6() any {
	return []any{[]any{alSym("routine"), "rt_w1d_find_byte_short", []any{
		[]any{alSym("sp"), alSym("ptr")},
		[]any{alSym("$x7"), alSym("p1"), alSym("slen"), alSym("target")},
	}, alSym("val"), []any{
		alSym("impl"),
		[]any{
			alSym("x86-64"),
			[]any{
				alSym("if"),
				[]any{alSym("<="), []any{alSym("+"), alSym("p1"), 16}, alSym("slen")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("vt"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, alSym("target")},
						},
						[]any{
							alSym("m0"),
							alSym("i64"),
							[]any{
								alSym("vmask"),
								[]any{
									alSym("veq"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("p1")},
									alSym("vt"),
								},
							},
						},
					},
					[]any{
						alSym("$x14"),
						[]any{alSym("!="), alSym("m0"), 0},
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("+"), alSym("p1"), []any{alSym("ctz"), alSym("m0")}}, 3},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("pos"),
							[]any{alSym("+"), alSym("p1"), 16},
							alSym("cap"),
							[]any{alSym("+"), alSym("p1"), 144},
						},
						[]any{
							alSym("$x15"),
							[]any{alSym(">"), alSym("cap"), alSym("slen")},
							alSym("cap"),
							alSym("slen"),
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 32}, alSym("cap")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("v0"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{
											alSym("veq"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
											alSym("vt"),
										},
									},
									[]any{
										alSym("v1"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{
											alSym("veq"),
											[]any{
												alSym("vload"),
												[]any{alSym("vec"), alSym("i8"), 16},
												alSym("sp"),
												[]any{alSym("+"), alSym("pos"), 16},
											},
											alSym("vt"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("vmask"), []any{alSym("vor"), alSym("v0"), alSym("v1")}}, 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("ma"), alSym("i64"), []any{alSym("vmask"), alSym("v0")}}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("ma"), 0},
											[]any{
												alSym("ret"),
												[]any{
													alSym("fix-word"),
													[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("ma")}}, 3},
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
															[]any{alSym("+"), alSym("pos"), 16},
															[]any{alSym("ctz"), []any{alSym("vmask"), alSym("v1")}},
														},
														3,
													},
												},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 32}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("cap")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("m1"),
										alSym("i64"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
												alSym("vt"),
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m1"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m1")}}, 3},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("pos"), alSym("slen")},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("-"), alSym("slen"), alSym("pos")}, 16},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("last"),
									[]any{alSym("-"), alSym("slen"), 16},
									alSym("mt"),
									[]any{
										alSym("shr"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("last")},
												alSym("vt"),
											},
										},
										[]any{alSym("-"), alSym("pos"), alSym("last")},
									},
								},
								[]any{
									alSym("ret"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("mt"), 0},
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("mt")}}, 3},
										},
										[]any{alSym("i64->val"), -8},
									},
								},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_find_byte_words",
							alSym("sp"),
							alSym("pos"),
							alSym("slen"),
							alSym("target"),
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), []any{alSym("-"), alSym("slen"), alSym("p1")}, 8},
				[]any{
					alSym("$x9"),
					[]any{alSym("pos"), alSym("p1")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("slen")},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
								alSym("target"),
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
				},
			},
			[]any{
				alSym("tailcall"),
				"rt_w1d_find_byte_words",
				alSym("sp"),
				alSym("p1"),
				alSym("slen"),
				alSym("target"),
			},
		},
		[]any{
			alSym("aarch64"),
			[]any{
				alSym("if"),
				[]any{alSym("<="), []any{alSym("+"), alSym("p1"), 16}, alSym("slen")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("vt"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, alSym("target")},
						},
						[]any{
							alSym("e0"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{
								alSym("veq"),
								[]any{
									alSym("vload"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("ptr+"), alSym("sp"), alSym("p1")},
									0,
								},
								alSym("vt"),
							},
						},
					},
					[]any{
						alSym("$x14"),
						[]any{alSym("!="), []any{alSym("vred"), alSym("min"), alSym("e0")}, 0},
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{alSym("+"), alSym("p1"), []any{alSym("ctz"), []any{alSym("vmask"), alSym("e0")}}},
								3,
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("p2"), []any{alSym("+"), alSym("p1"), 16}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("p2"), alSym("slen")},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("p2"), 16}, alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("e1"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{
											alSym("veq"),
											[]any{
												alSym("vload"),
												[]any{alSym("vec"), alSym("i8"), 16},
												[]any{alSym("ptr+"), alSym("sp"), alSym("p2")},
												0,
											},
											alSym("vt"),
										},
									},
								},
								[]any{
									alSym("$x12"),
									[]any{alSym("vred"), alSym("min"), alSym("e1")},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{
												alSym("shl"),
												[]any{alSym("+"), alSym("p2"), []any{alSym("ctz"), []any{alSym("vmask"), alSym("e1")}}},
												3,
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("+"), alSym("p2"), 16}, alSym("slen")},
									[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_find_byte_words",
									alSym("sp"),
									[]any{alSym("+"), alSym("p2"), 16},
									alSym("slen"),
									alSym("target"),
								},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_find_byte_words",
							alSym("sp"),
							alSym("p2"),
							alSym("slen"),
							alSym("target"),
						},
					},
				},
			},
			[]any{
				alSym("tailcall"),
				"rt_w1d_find_byte_words",
				alSym("sp"),
				alSym("p1"),
				alSym("slen"),
				alSym("target"),
			},
		},
		[]any{
			alSym("portable"),
			[]any{
				alSym("$x16"),
				[]any{alSym(">"), []any{alSym("+"), alSym("p1"), 8}, alSym("slen")},
				"rt_w1d_find_byte_words",
				alSym("sp"),
				alSym("p1"),
				alSym("slen"),
				alSym("target"),
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ones"),
					72340172838076673,
					alSym("pat"),
					[]any{alSym("*"), alSym("target"), alSym("ones")},
					alSym("x0"),
					[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("p1")}, alSym("pat")},
					alSym("hz0"),
					[]any{
						alSym("and"),
						[]any{
							alSym("and"),
							[]any{alSym("-"), alSym("x0"), alSym("ones")},
							[]any{alSym("xor"), alSym("x0"), -1},
						},
						-9187201950435737472,
					},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("!="), alSym("hz0"), 0},
					[]any{
						alSym("fix-word"),
						[]any{
							alSym("shl"),
							[]any{alSym("+"), alSym("p1"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hz0")}, 3}},
							3,
						},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_find_byte_words",
					alSym("sp"),
					[]any{alSym("+"), alSym("p1"), 8},
					alSym("slen"),
					alSym("target"),
				},
			},
		},
	}}, []any{
		alSym("routine"),
		"rt_b_bytes_find_byte",
		[]any{
			[]any{alSym("s"), alSym("val")},
			[]any{alSym("start"), alSym("val")},
			[]any{alSym("byte_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("ws"),
				[]any{alSym("val->i64"), alSym("s")},
				alSym("wstart"),
				[]any{alSym("val->i64"), alSym("start")},
				alSym("wb"),
				[]any{alSym("val->i64"), alSym("byte_v")},
			},
			[]any{
				alSym("$x16"),
				[]any{
					alSym("or"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{alSym("+"), alSym("ws"), 6},
								[]any{alSym("or"), alSym("wstart"), alSym("wb")},
							},
							7,
						},
						0,
					},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				},
				"rt_w1d_bytes_find_byte_full",
				[]any{alSym("i64->val"), alSym("ws")},
				[]any{alSym("i64->val"), alSym("wstart")},
				[]any{alSym("i64->val"), alSym("wb")},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("pos"),
					[]any{alSym("sar"), alSym("wstart"), 3},
					alSym("slen"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("pos"), alSym("slen")},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("pos"), 0},
						[]any{
							alSym("tailcall"),
							"rt_w1d_bytes_find_byte_full",
							[]any{alSym("i64->val"), alSym("ws")},
							[]any{alSym("i64->val"), alSym("wstart")},
							[]any{alSym("i64->val"), alSym("wb")},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_find_byte_short",
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}},
					alSym("pos"),
					alSym("slen"),
					[]any{alSym("and"), []any{alSym("sar"), alSym("wb"), 3}, 255},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_bytes_skip_ws",
		[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
		alSym("val"),
		[]any{
			alSym("$x9"),
			[]any{
				alSym("ws"),
				[]any{alSym("val->i64"), alSym("s")},
				alSym("wstart"),
				[]any{alSym("val->i64"), alSym("start")},
			},
			[]any{
				alSym("$x16"),
				[]any{
					alSym("or"),
					[]any{
						alSym("!="),
						[]any{alSym("and"), []any{alSym("or"), []any{alSym("+"), alSym("ws"), 6}, alSym("wstart")}, 7},
						0,
					},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				},
				"rt_w1d_bytes_skip_ws_full",
				[]any{alSym("i64->val"), alSym("ws")},
				[]any{alSym("i64->val"), alSym("wstart")},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("pos"),
					[]any{alSym("sar"), alSym("wstart"), 3},
					alSym("slen"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("pos"), alSym("slen")},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("pos"), 0},
						[]any{
							alSym("tailcall"),
							"rt_w1d_bytes_skip_ws_full",
							[]any{alSym("i64->val"), alSym("ws")},
							[]any{alSym("i64->val"), alSym("wstart")},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("b0"),
						[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("ws")}, []any{alSym("+"), alSym("pos"), 14}},
					},
					[]any{-68, alSym("b0"), []any{alSym("ret"), []any{alSym("i64->val"), alSym("wstart")}}},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("pos1"), []any{alSym("+"), alSym("pos"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pos1"), alSym("slen")},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("b1"),
							[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("ws")}, []any{alSym("+"), alSym("pos"), 15}},
						},
						[]any{
							-68,
							alSym("b1"),
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), 8}}},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("pos2"), []any{alSym("+"), alSym("pos"), 2}},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("pos2"), alSym("slen")},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{
									alSym("let"),
									[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}}},
									[]any{
										alSym("if"),
										[]any{alSym("<="), []any{alSym("+"), alSym("pos2"), 16}, alSym("slen")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("vsp"),
													[]any{alSym("vec"), alSym("i8"), 16},
													[]any{
														alSym("vload"),
														[]any{alSym("vec"), alSym("i8"), 16},
														[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_ws"}}},
														96,
													},
												},
												[]any{
													alSym("m"),
													alSym("i64"),
													[]any{
														alSym("xor"),
														[]any{
															alSym("vmask"),
															[]any{
																alSym("veq"),
																[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos2")},
																alSym("vsp"),
															},
														},
														65535,
													},
												},
											},
											[]any{
												alSym("$x12"),
												alSym("m"),
												[]any{
													alSym("$x8"),
													[]any{
														alSym("p0"),
														[]any{alSym("+"), alSym("pos2"), []any{alSym("ctz"), alSym("m")}},
														alSym("b"),
														[]any{alSym("$x5"), alSym("sp"), alSym("p0")},
													},
													[]any{-69, alSym("b"), alSym("p0")},
													[]any{
														alSym("tailcall"),
														"rt_w1d_skip_ws_rest",
														[]any{alSym("+"), alSym("ws"), 14},
														[]any{alSym("+"), alSym("p0"), 1},
														alSym("slen"),
													},
												},
											},
											[]any{
												alSym("tailcall"),
												"rt_w1d_skip_ws_rest",
												[]any{alSym("+"), alSym("ws"), 14},
												[]any{alSym("+"), alSym("pos2"), 16},
												alSym("slen"),
											},
										},
									},
									[]any{
										alSym("tailcall"),
										"rt_w1d_skip_ws_rest",
										[]any{alSym("+"), alSym("ws"), 14},
										alSym("pos2"),
										alSym("slen"),
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("tailcall"),
									"rt_w1d_skip_ws_rest",
									[]any{alSym("+"), alSym("ws"), 14},
									alSym("pos2"),
									alSym("slen"),
								},
							},
						},
					},
				},
			},
		},
	}}
}

// Compact Group E bytes, vector, and SIMD routines (part 7).
// local
func xaAirRtW1dBgrp7() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_skip_ws_rest",
			[]any{[]any{alSym("$x7"), alSym("sp_i"), alSym("pos"), alSym("slen")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sp_i")}}},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("vsp"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{
											alSym("vload"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_ws"}}},
											96,
										},
									},
									[]any{
										alSym("m0"),
										alSym("i64"),
										[]any{
											alSym("xor"),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
													alSym("vsp"),
												},
											},
											65535,
										},
									},
								},
								[]any{
									alSym("$x12"),
									alSym("m0"),
									[]any{
										alSym("$x8"),
										[]any{
											alSym("p0"),
											[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m0")}},
											alSym("b0"),
											[]any{alSym("$x5"), alSym("sp"), alSym("p0")},
										},
										[]any{-69, alSym("b0"), alSym("p0")},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("p0"), 1}},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
									[]any{
										alSym("$x9"),
										[]any{alSym("nonsp"), 0},
										[]any{
											alSym("while"),
											[]any{alSym("=="), 1, 1},
											[]any{
												alSym("$x9"),
												[]any{
													alSym("m"),
													[]any{
														alSym("xor"),
														[]any{
															alSym("vmask"),
															[]any{
																alSym("veq"),
																[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
																alSym("vsp"),
															},
														},
														65535,
													},
												},
												[]any{
													alSym("$x13"),
													alSym("m"),
													[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
													[]any{
														alSym("progn"),
														[]any{alSym("$x23"), alSym("pos"), []any{alSym("ctz"), alSym("m")}},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("b"),
																	alSym("i64"),
																	[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
																},
															},
															[]any{-69, alSym("b"), alSym("pos")},
															[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
															[]any{alSym("$x23"), alSym("nonsp"), 1},
															[]any{
																alSym("$x16"),
																[]any{
																	alSym("and"),
																	[]any{alSym(">="), alSym("nonsp"), 2},
																	[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("pos")}, 32},
																	[]any{alSym("!="), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}}, 0}, 0},
																},
																"rt_w1x_skip_ws_avx",
																alSym("sp"),
																alSym("pos"),
																alSym("slen"),
															},
														},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">"), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
												[]any{alSym("break")},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("pos"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("b"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									},
								},
								[]any{
									-68,
									alSym("b"),
									[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("$x16"),
							[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("pos")}, 16},
							"rt_w1x_skip_ws_avx",
							alSym("sp"),
							alSym("pos"),
							alSym("slen"),
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("lut"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_ws"}}},
						},
						[]any{
							alSym("$x2"),
							alSym("lim8"),
							[]any{alSym("-"), alSym("slen"), 7},
							alSym("lim4"),
							[]any{alSym("-"), alSym("slen"), 3},
						},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("pos"), alSym("lim8")},
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")},
								2314885530818453536,
							},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
					},
					[]any{24, alSym("==")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("slen")},
						[]any{-65, alSym("c"), alSym("pos"), alSym("==")},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_scan_atom",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("s")},
					alSym("wstart"),
					[]any{alSym("val->i64"), alSym("start")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("or"), []any{alSym("+"), alSym("ws"), 6}, alSym("wstart")}, 7},
							0,
						},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					"rt_w1d_bytes_scan_atom_full",
					[]any{alSym("i64->val"), alSym("ws")},
					[]any{alSym("i64->val"), alSym("wstart")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
						[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}},
						[]any{alSym("w"), alSym("i64"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}}},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("pos"), alSym("slen")},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("wstart"), 0},
								[]any{
									alSym("tailcall"),
									"rt_w1d_bytes_scan_atom_full",
									[]any{alSym("i64->val"), alSym("ws")},
									[]any{alSym("i64->val"), alSym("wstart")},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), []any{alSym("+"), alSym("pos"), 8}, alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("lut"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("slen")},
									[]any{
										alSym("$x12"),
										[]any{
											alSym("$x5"),
											alSym("lut"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
							},
						},
						[]any{alSym("set!"), alSym("w"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")}},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("m"),
							[]any{alSym("or"), alSym("w"), []any{alSym("-"), alSym("w"), 3255307777713450285}},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("x1"), []any{alSym("xor"), alSym("w"), 4268070197446523707}},
							[]any{
								alSym("set!"),
								alSym("m"),
								[]any{
									alSym("or"),
									alSym("m"),
									[]any{
										alSym("and"),
										[]any{alSym("-"), alSym("x1"), 72340172838076673},
										[]any{alSym("xor"), alSym("x1"), -1},
									},
								},
							},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("x2"), []any{alSym("xor"), alSym("w"), 6944656592455360608}},
							[]any{
								alSym("set!"),
								alSym("m"),
								[]any{
									alSym("and"),
									[]any{
										alSym("or"),
										alSym("m"),
										[]any{
											alSym("and"),
											[]any{alSym("-"), alSym("x2"), 72340172838076673},
											[]any{alSym("xor"), alSym("x2"), -1},
										},
									},
									-9187201950435737472,
								},
							},
						},
						[]any{
							alSym("$x16"),
							[]any{alSym("=="), alSym("m"), 0},
							"rt_w1d_scan_atom_rest",
							alSym("sp"),
							[]any{alSym("+"), []any{alSym("sar"), alSym("wstart"), 3}, 8},
							alSym("slen"),
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("k8"),
								[]any{alSym("and"), []any{alSym("ctz"), alSym("m")}, 56},
								alSym("b"),
								[]any{alSym("$x21"), alSym("w"), alSym("k8"), 255},
							},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("or"),
									[]any{alSym("u>="), alSym("b"), 64},
									[]any{alSym("=="), []any{alSym("$x21"), 576482214255011328, alSym("b"), 1}, 0},
								},
								[]any{
									alSym("$x14"),
									[]any{alSym("=="), alSym("b"), 96},
									[]any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), alSym("k8")}},
								},
								[]any{
									alSym("set!"),
									alSym("m"),
									[]any{alSym("and"), alSym("m"), []any{alSym("-"), alSym("m"), 1}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("lut"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("!="), alSym("m"), 0},
										[]any{
											alSym("$x9"),
											[]any{alSym("k2"), []any{alSym("and"), []any{alSym("ctz"), alSym("m")}, 56}},
											[]any{
												alSym("$x12"),
												[]any{alSym("$x5"), alSym("lut"), []any{alSym("$x21"), alSym("w"), alSym("k2"), 255}},
												[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), alSym("k2")}}},
											},
											[]any{
												alSym("set!"),
												alSym("m"),
												[]any{alSym("and"), alSym("m"), []any{alSym("-"), alSym("m"), 1}},
											},
										},
									},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_scan_atom_rest",
									alSym("sp"),
									[]any{alSym("+"), []any{alSym("sar"), alSym("wstart"), 3}, 8},
									alSym("slen"),
								},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), alSym("k8")}}},
						},
					},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 8).
// local
func xaAirRtW1dBgrp8() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1d_scan_atom_rest",
		[]any{[]any{alSym("sp"), alSym("ptr")}, []any{alSym("$x7"), alSym("pos"), alSym("slen")}},
		alSym("val"),
		[]any{
			alSym("impl"),
			[]any{
				alSym("x86-64"),
				[]any{
					alSym("if"),
					[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ak"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_atom_k"}}},
							},
							[]any{
								alSym("k211"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ak"), 0},
							},
							[]any{
								alSym("k59"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ak"), 32},
							},
							[]any{
								alSym("k96"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ak"), 64},
							},
							[]any{
								alSym("v0"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
							},
							[]any{
								alSym("m0"),
								alSym("i64"),
								[]any{
									alSym("vmask"),
									[]any{
										alSym("vor"),
										[]any{alSym("vor"), []any{alSym("vadd"), alSym("v0"), alSym("k211")}, alSym("v0")},
										[]any{
											alSym("vor"),
											[]any{alSym("veq"), alSym("v0"), alSym("k59")},
											[]any{alSym("veq"), alSym("v0"), alSym("k96")},
										},
									},
								},
							},
						},
						[]any{32, alSym("m0"), alSym("idx0")},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("v1"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
									},
									[]any{
										alSym("m1"),
										alSym("i64"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("vor"),
												[]any{alSym("vor"), []any{alSym("vadd"), alSym("v1"), alSym("k211")}, alSym("v1")},
												[]any{
													alSym("vor"),
													[]any{alSym("veq"), alSym("v1"), alSym("k59")},
													[]any{alSym("veq"), alSym("v1"), alSym("k96")},
												},
											},
										},
									},
								},
								[]any{32, alSym("m1"), alSym("idx1")},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
							},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("pos")}, 32},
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
							"rt_w1x_scan_atom_avx",
							alSym("sp"),
							alSym("pos"),
							alSym("slen"),
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("v"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
									},
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("vor"),
												[]any{alSym("vor"), []any{alSym("vadd"), alSym("v"), alSym("k211")}, alSym("v")},
												[]any{
													alSym("vor"),
													[]any{alSym("veq"), alSym("v"), alSym("k59")},
													[]any{alSym("veq"), alSym("v"), alSym("k96")},
												},
											},
										},
									},
								},
								[]any{
									alSym("$x12"),
									alSym("m"),
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("lut"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
											},
										},
										[]any{
											alSym("while"),
											[]any{alSym("!="), alSym("m"), 0},
											[]any{
												alSym("$x9"),
												[]any{alSym("idx"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i8"),
																alSym("lut"),
																[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("idx")}},
															},
														},
														0,
													},
													[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx"), 3}}},
												},
												[]any{
													alSym("set!"),
													alSym("m"),
													[]any{alSym("and"), alSym("m"), []any{alSym("-"), alSym("m"), 1}},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
							},
						},
					},
				},
			},
			[]any{
				alSym("aarch64"),
				[]any{
					alSym("$x16"),
					[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
					"rt_w1x_scan_atom_avx",
					alSym("sp"),
					alSym("pos"),
					alSym("slen"),
				},
			},
			[]any{
				alSym("portable"),
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("c01"), alSym("i64"), 72340172838076673},
						[]any{
							alSym("lut"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 8}, alSym("slen")},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("w"),
								[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")},
								alSym("m"),
								[]any{alSym("or"), alSym("w"), []any{alSym("-"), alSym("w"), 3255307777713450285}},
								alSym("x"),
								[]any{alSym("xor"), alSym("w"), 4268070197446523707},
							},
							[]any{
								alSym("$x10"),
								alSym("m"),
								[]any{
									alSym("or"),
									alSym("m"),
									[]any{
										alSym("and"),
										[]any{alSym("-"), alSym("x"), alSym("c01")},
										[]any{alSym("xor"), alSym("x"), -1},
									},
								},
								alSym("x"),
								[]any{alSym("xor"), alSym("w"), 6944656592455360608},
								alSym("m"),
								[]any{
									alSym("and"),
									[]any{
										alSym("or"),
										alSym("m"),
										[]any{
											alSym("and"),
											[]any{alSym("-"), alSym("x"), alSym("c01")},
											[]any{alSym("xor"), alSym("x"), -1},
										},
									},
									-9187201950435737472,
								},
							},
							[]any{
								alSym("$x13"),
								alSym("m"),
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("idx"),
										[]any{alSym("+"), alSym("pos"), []any{alSym("shr"), []any{alSym("ctz"), alSym("m")}, 3}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i8"),
													alSym("lut"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("idx")}},
												},
											},
											0,
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx"), 3}}},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("idx"), 1}},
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
				[]any{
					alSym("lut"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("pos"), alSym("slen")},
				[]any{
					alSym("$x12"),
					[]any{
						alSym("$x5"),
						alSym("lut"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
				},
				[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
			},
			[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
		},
	}}
}

// Compact Group E bytes, vector, and SIMD routines (part 9).
// local
func xaAirRtW1dBgrp9() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_json_special",
			[]any{[]any{alSym("$x7"), alSym("sp_i"), alSym("pos"), alSym("lim")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sp_i")}}},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("$x16"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), []any{alSym("-"), alSym("lim"), alSym("pos")}, 64},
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
							"rt_w1x_json_special_avx",
							alSym("sp"),
							alSym("pos"),
							alSym("lim"),
						},
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("lim")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("v32"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, 32},
									},
									[]any{
										alSym("qv"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, 34},
									},
									[]any{
										alSym("sv"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, 92},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("lim")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("w"),
												[]any{alSym("vec"), alSym("i8"), 16},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
											},
											[]any{alSym("hit"), alSym("i64"), []any{alSym("vmask"), []any{31, alSym("w")}}},
										},
										[]any{
											alSym("$x14"),
											[]any{alSym("!="), alSym("hit"), 0},
											[]any{
												alSym("fix-word"),
												[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("hit")}}, 3},
											},
										},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
								},
							},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("lim")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("v32"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, 32},
									},
									[]any{
										alSym("qv"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, 34},
									},
									[]any{
										alSym("sv"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, 92},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 32}, alSym("lim")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("w0"),
												[]any{alSym("vec"), alSym("i8"), 16},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
											},
											[]any{
												alSym("w1"),
												[]any{alSym("vec"), alSym("i8"), 16},
												[]any{
													alSym("vload"),
													[]any{alSym("vec"), alSym("i8"), 16},
													alSym("sp"),
													[]any{alSym("+"), alSym("pos"), 16},
												},
											},
											[]any{alSym("e0"), []any{alSym("vec"), alSym("i8"), 16}, []any{31, alSym("w0")}},
											[]any{alSym("e1"), []any{alSym("vec"), alSym("i8"), 16}, []any{31, alSym("w1")}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("<"),
												[]any{alSym("vred"), alSym("min"), []any{alSym("vor"), alSym("e0"), alSym("e1")}},
												0,
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("m0"), alSym("i64"), []any{alSym("vmask"), alSym("e0")}}},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("m0"), 0},
													[]any{
														alSym("ret"),
														[]any{
															alSym("fix-word"),
															[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m0")}}, 3},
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
																[]any{alSym("+"), alSym("pos"), 16},
																[]any{alSym("ctz"), []any{alSym("vmask"), alSym("e1")}},
															},
															3,
														},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 32}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("lim")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("w"),
												[]any{alSym("vec"), alSym("i8"), 16},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
											},
											[]any{alSym("acc"), []any{alSym("vec"), alSym("i8"), 16}, []any{31, alSym("w")}},
										},
										[]any{
											alSym("$x14"),
											[]any{alSym("<"), []any{alSym("vred"), alSym("min"), alSym("acc")}, 0},
											[]any{
												alSym("fix-word"),
												[]any{
													alSym("shl"),
													[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), []any{alSym("vmask"), alSym("acc")}}},
													3,
												},
											},
										},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
									},
								},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 8}, alSym("lim")},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("w"),
									[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")},
									alSym("q"),
									[]any{alSym("xor"), alSym("w"), 2459565876494606882},
									alSym("b"),
									[]any{alSym("xor"), alSym("w"), 6655295901103053916},
									alSym("low"),
									[]any{alSym("or"), alSym("w"), []any{alSym("-"), alSym("w"), 2314885530818453536}},
									alSym("m"),
									[]any{
										alSym("or"),
										alSym("low"),
										[]any{
											alSym("or"),
											[]any{
												alSym("and"),
												[]any{alSym("-"), alSym("q"), 72340172838076673},
												[]any{alSym("xor"), alSym("q"), -1},
											},
											[]any{
												alSym("and"),
												[]any{alSym("-"), alSym("b"), 72340172838076673},
												[]any{alSym("xor"), alSym("b"), -1},
											},
										},
									},
									alSym("hit"),
									[]any{alSym("and"), alSym("m"), -9187201950435737472},
								},
								[]any{
									alSym("$x14"),
									[]any{alSym("!="), alSym("hit"), 0},
									[]any{
										alSym("fix-word"),
										[]any{
											alSym("shl"),
											[]any{alSym("+"), alSym("pos"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hit")}, 3}},
											3,
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("lim")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("b"), 32},
								[]any{alSym(">="), alSym("b"), 128},
								[]any{alSym("=="), alSym("b"), 34},
								[]any{alSym("=="), alSym("b"), 92},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("lim"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1x_json_special_avx",
			[]any{[]any{alSym("sp"), alSym("ptr")}, []any{alSym("$x7"), alSym("lo"), alSym("hi")}},
			alSym("val"),
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("z"),
								[]any{alSym("and"), alSym("lo"), 0},
								alSym("c32"),
								[]any{alSym("or"), 32, alSym("z")},
								alSym("c34"),
								[]any{alSym("or"), 34, alSym("z")},
								alSym("c92"),
								[]any{alSym("or"), 92, alSym("z")},
							},
							[]any{
								alSym("v32"),
								[]any{alSym("vec"), alSym("i8"), 32},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 32}, alSym("c32")},
							},
							[]any{
								alSym("qv"),
								[]any{alSym("vec"), alSym("i8"), 32},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 32}, alSym("c34")},
							},
							[]any{
								alSym("sv"),
								[]any{alSym("vec"), alSym("i8"), 32},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 32}, alSym("c92")},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("lo"), 64}, alSym("hi")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("w0"),
										[]any{alSym("vec"), alSym("i8"), 32},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("lo")},
									},
									[]any{alSym("m0"), alSym("i64"), []any{alSym("vmask"), []any{31, alSym("w0")}}},
									[]any{
										alSym("w1"),
										[]any{alSym("vec"), alSym("i8"), 32},
										[]any{
											alSym("vload"),
											[]any{alSym("vec"), alSym("i8"), 32},
											alSym("sp"),
											[]any{alSym("+"), alSym("lo"), 32},
										},
									},
									[]any{
										alSym("$x2"),
										alSym("m1"),
										[]any{alSym("vmask"), []any{31, alSym("w1")}},
										alSym("m"),
										[]any{alSym("$x20"), alSym("m0"), alSym("m1"), 32},
									},
								},
								[]any{
									alSym("$x11"),
									[]any{alSym("!="), alSym("m"), 0},
									[]any{alSym("vzeroupper")},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("lo"), []any{alSym("ctz"), alSym("m")}}, 3},
										},
									},
								},
							},
							[]any{alSym("$x23"), alSym("lo"), 64},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("lo"), 32}, alSym("hi")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("w"),
										[]any{alSym("vec"), alSym("i8"), 32},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("lo")},
									},
									[]any{alSym("m"), alSym("i64"), []any{alSym("vmask"), []any{31, alSym("w")}}},
								},
								[]any{
									alSym("$x11"),
									[]any{alSym("!="), alSym("m"), 0},
									[]any{alSym("vzeroupper")},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("lo"), []any{alSym("ctz"), alSym("m")}}, 3},
										},
									},
								},
								[]any{alSym("$x23"), alSym("lo"), 32},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("lo"), alSym("hi")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("hi"), 32}},
									[]any{
										alSym("w"),
										[]any{alSym("vec"), alSym("i8"), 32},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("last")},
									},
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{
											alSym("shr"),
											[]any{alSym("vmask"), []any{31, alSym("w")}},
											[]any{alSym("-"), alSym("lo"), alSym("last")},
										},
									},
								},
								[]any{
									alSym("$x11"),
									[]any{alSym("!="), alSym("m"), 0},
									[]any{alSym("vzeroupper")},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("lo"), []any{alSym("ctz"), alSym("m")}}, 3},
										},
									},
								},
							},
						},
						[]any{alSym("vzeroupper")},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}}},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("tailcall"),
						"rt_w1d_json_special",
						[]any{alSym("ptr->i64"), alSym("sp")},
						alSym("lo"),
						alSym("hi"),
					},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 10).
// local
func xaAirRtW1dBgrp10() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_bytes_find_json_special",
			9,
			1,
			[]any{
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}}},
					[]any{
						alSym("impl"),
						[]any{
							alSym("x86-64"),
							[]any{
								alSym("$x16"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), []any{alSym("-"), alSym("hi"), alSym("lo")}, 64},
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
								"rt_w1x_json_special_avx",
								alSym("sp"),
								alSym("lo"),
								alSym("hi"),
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("n"), 16},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("v32"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, 32},
										},
										[]any{
											alSym("qv"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, 34},
										},
										[]any{
											alSym("sv"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, 92},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), []any{alSym("+"), alSym("lo"), 32}, alSym("hi")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("w0"),
													[]any{alSym("vec"), alSym("i8"), 16},
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("lo")},
												},
												[]any{alSym("m0"), alSym("i64"), []any{alSym("vmask"), []any{31, alSym("w0")}}},
												[]any{
													alSym("w1"),
													[]any{alSym("vec"), alSym("i8"), 16},
													[]any{
														alSym("vload"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("sp"),
														[]any{alSym("+"), alSym("lo"), 16},
													},
												},
												[]any{
													alSym("$x2"),
													alSym("m1"),
													[]any{alSym("vmask"), []any{31, alSym("w1")}},
													alSym("hit"),
													[]any{alSym("or"), alSym("m0"), []any{alSym("shl"), alSym("m1"), 16}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("hit"), 0},
												[]any{
													alSym("ret"),
													[]any{
														alSym("fix-word"),
														[]any{alSym("shl"), []any{alSym("+"), alSym("lo"), []any{alSym("ctz"), alSym("hit")}}, 3},
													},
												},
											},
										},
										[]any{alSym("$x23"), alSym("lo"), 32},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<="), []any{alSym("+"), alSym("lo"), 16}, alSym("hi")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("w"),
													[]any{alSym("vec"), alSym("i8"), 16},
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("lo")},
												},
												[]any{alSym("hit"), alSym("i64"), []any{alSym("vmask"), []any{31, alSym("w")}}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("hit"), 0},
												[]any{
													alSym("ret"),
													[]any{
														alSym("fix-word"),
														[]any{alSym("shl"), []any{alSym("+"), alSym("lo"), []any{alSym("ctz"), alSym("hit")}}, 3},
													},
												},
											},
											[]any{alSym("set!"), alSym("lo"), []any{alSym("+"), alSym("lo"), 16}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("lo"), alSym("hi")},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}}},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("base"),
												alSym("i64"),
												[]any{
													alSym("select"),
													[]any{alSym("<="), []any{alSym("+"), alSym("lo"), 16}, alSym("n")},
													alSym("lo"),
													[]any{alSym("-"), alSym("n"), 16},
												},
											},
											[]any{
												alSym("w"),
												[]any{alSym("vec"), alSym("i8"), 16},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("base")},
											},
											[]any{
												alSym("hit"),
												alSym("i64"),
												[]any{
													alSym("shr"),
													[]any{alSym("vmask"), []any{31, alSym("w")}},
													[]any{alSym("-"), alSym("lo"), alSym("base")},
												},
											},
										},
										[]any{
											alSym("$x12"),
											alSym("hit"),
											[]any{
												alSym("$x9"),
												[]any{alSym("idx"), []any{alSym("+"), alSym("lo"), []any{alSym("ctz"), alSym("hit")}}},
												[]any{
													alSym("ret"),
													[]any{
														alSym("fix-word"),
														[]any{
															alSym("shl"),
															[]any{alSym("select"), []any{alSym("<"), alSym("idx"), alSym("hi")}, alSym("idx"), alSym("hi")},
															3,
														},
													},
												},
											},
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}}},
									},
								},
							},
						},
						[]any{
							alSym("portable"),
							[]any{
								alSym("if"),
								[]any{alSym(">="), []any{alSym("-"), alSym("hi"), alSym("lo")}, 16},
								[]any{
									alSym("tailcall"),
									"rt_w1d_json_special",
									[]any{alSym("+"), alSym("ws"), 14},
									alSym("lo"),
									alSym("hi"),
								},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("lo"), alSym("hi")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("lo")}},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("c"), 32},
									[]any{alSym(">="), alSym("c"), 128},
									[]any{alSym("=="), alSym("c"), 34},
									[]any{alSym("=="), alSym("c"), 92},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("lo"), 3}}},
							},
						},
						[]any{alSym("set!"), alSym("lo"), []any{alSym("+"), alSym("lo"), 1}},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_skip_json_ws",
			9,
			2,
			[]any{
				[]any{91, alSym("b0"), 14, alSym("lo")},
				[]any{
					alSym("$x9"),
					[]any{alSym("p1"), []any{alSym("+"), alSym("lo"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("p1"), alSym("hi")},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}}},
					},
					[]any{91, alSym("b1"), 15, alSym("p1")},
					[]any{
						alSym("$x9"),
						[]any{alSym("p2"), []any{alSym("+"), alSym("lo"), 2}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("p2"), alSym("hi")},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}}},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_skip_ws_rest",
							[]any{alSym("+"), alSym("ws"), 14},
							alSym("p2"),
							alSym("hi"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_alloc",
			[]any{[]any{alSym("cap"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
				"rt_w1d_strbuf_alloc_arena",
				alSym("cap"),
				alSym("n"),
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("size"),
					[]any{alSym("and"), []any{alSym("+"), alSym("cap"), 32}, -8},
					alSym("cur"),
					[]any{alSym("hp-get")},
					alSym("nxt"),
					[]any{alSym("+"), alSym("cur"), alSym("size")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("u<"), alSym("size"), 262144},
						[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
						[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("$x3"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("size"), 8}, 208},
							8,
							alSym("n"),
							16,
							alSym("cap"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
					},
				},
				[]any{alSym("tailcall"), "rt_w1d_strbuf_alloc_slow", alSym("cap"), alSym("n"), alSym("size")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbufp",
			[]any{[]any{alSym("sb"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}}},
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
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
								248,
							},
							208,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_err",
			[]any{[]any{alSym("sb"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("tailcall"),
				"rt_w1d_err_expects_val",
				[]any{alSym("data"), "rt_d_ef_strbuf"},
				[]any{alSym("val->i64"), alSym("sb")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_new",
			[]any{[]any{alSym("cap"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("cap")},
					alSym("n"),
					[]any{alSym("sar"), alSym("w"), 3},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
						[]any{alSym("u>"), alSym("n"), 268435456},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("size"), []any{alSym("if"), []any{alSym("<"), alSym("n"), 32}, 32, alSym("n")}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("size"), 6}},
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_alloc", alSym("size"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_len",
			17,
			[]any{
				[]any{
					alSym("$x16"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
							248,
						},
						208,
					},
					"rt_w1d_strbuf_err",
					alSym("sb"),
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("fix-word"),
						[]any{
							alSym("shl"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 3},
							3,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_writable",
			[]any{[]any{alSym("sb"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("obj"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("sb")}, 5},
					alSym("ns"),
					[]any{alSym("tc-load"), alSym("nursery-start")},
					alSym("ne"),
					[]any{alSym("tc-load"), alSym("nursery-end")},
					alSym("ab"),
					[]any{alSym("tc-load"), alSym("arena-base")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u>="), alSym("obj"), alSym("ns")},
						[]any{alSym("u>="), alSym("obj"), alSym("ab")},
						[]any{alSym("u<"), alSym("obj"), alSym("ne")},
					},
					[]any{alSym("ret"), 1},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("mode"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("and"), []any{alSym("!="), alSym("mode"), 0}, []any{alSym("!="), alSym("mode"), 3}},
							[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
							[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("ab"), 0},
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
						},
						[]any{alSym("ret"), 1},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("obj")}},
							[]any{
								alSym("$x2"),
								alSym("totb"),
								[]any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}, 8},
								alSym("cap"),
								[]any{alSym("load"), alSym("i64"), alSym("p"), 16},
								alSym("ep"),
								[]any{alSym("tc-load"), alSym("arena-epoch")},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ep"), 0},
									[]any{alSym("u>="), alSym("totb"), []any{alSym("+"), alSym("cap"), 33}},
									[]any{
										alSym("=="),
										[]any{alSym("$x6"), []any{alSym("+"), alSym("obj"), []any{alSym("-"), alSym("totb"), 8}}, 0},
										alSym("ep"),
									},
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
			"rt_w1d_strbuf_room",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("extra"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}},
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
						208,
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 3}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("u>"),
								[]any{alSym("+"), alSym("n"), alSym("extra")},
								[]any{alSym("load"), alSym("i64"), alSym("p"), 11},
							},
							[]any{alSym("=="), []any{alSym("call"), "rt_w1d_strbuf_writable", alSym("sb")}, 0},
						},
						[]any{alSym("ret"), -1},
					},
					[]any{alSym("ret"), alSym("n")},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 11).
// local
func xaAirRtW1dBgrp11() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_reserve",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("extra"), alSym("i64")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}}},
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
							208,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call"), "rt_w1d_strbuf_err", alSym("sb")},
						[]any{alSym("ret"), []any{nil}, 0},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("sb")}}},
					[]any{
						alSym("$x2"),
						alSym("n"),
						[]any{alSym("load"), alSym("i64"), alSym("p"), 3},
						alSym("cap"),
						[]any{alSym("load"), alSym("i64"), alSym("p"), 11},
						alSym("need"),
						[]any{alSym("+"), alSym("n"), alSym("extra")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("need"), 268435456},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_prim_oob"},
						[]any{alSym("ret"), []any{nil}, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("extra"), 6}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("extra"), 0},
					[]any{alSym("ret"), alSym("sb"), alSym("n")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("unique"), 0},
						[]any{alSym("<="), alSym("need"), alSym("cap")},
						[]any{alSym("!="), []any{alSym("call"), "rt_w1d_strbuf_writable", alSym("sb")}, 0},
					},
					[]any{alSym("ret"), alSym("sb"), alSym("n")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("next"), alSym("i64"), alSym("cap")}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("next"), alSym("need")},
						[]any{
							alSym("set!"),
							alSym("next"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("next"), 134217728},
								268435456,
								[]any{alSym("shl"), alSym("next"), 1},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("+"), alSym("next"), alSym("n")}, 6}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{alSym("call"), "rt_w1d_strbuf_alloc", alSym("next"), alSym("n")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("d"),
									[]any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 19},
									alSym("s"),
									[]any{alSym("+"), []any{alSym("val->i64"), alSym("sb")}, 19},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("n"), 64},
									[]any{
										alSym("set!"),
										alSym("out"),
										[]any{alSym("call"), "rt_w1f_u8_copy_short", alSym("out"), alSym("d"), alSym("s"), alSym("n")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u<="), alSym("n"), 2048},
										[]any{
											alSym("set!"),
											alSym("out"),
											[]any{alSym("call"), "rt_w1f_u8_copy_avx_ret", alSym("out"), alSym("d"), alSym("s"), alSym("n")},
										},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), alSym("d")},
											[]any{alSym("i64->ptr"), alSym("s")},
											alSym("n"),
										},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("out"), alSym("n")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_byte",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
					[]any{alSym("call"), "rt_w1d_strbuf_reserve", alSym("sb"), 1, alSym("unique")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("p"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
							},
						},
						[]any{
							alSym("$x4"),
							alSym("p"),
							[]any{alSym("+"), alSym("n"), 19},
							[]any{alSym("sar"), alSym("w"), 3},
						},
						[]any{alSym("store"), alSym("i64"), alSym("p"), 3, []any{alSym("+"), alSym("n"), 1}},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_byte",
			5,
			alSym("b"),
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_byte", alSym("sb"), alSym("b"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_byte",
			5,
			alSym("b"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("ws"),
						[]any{alSym("val->i64"), alSym("sb")},
						alSym("mode"),
						[]any{alSym("tc-load"), alSym("sandbox")},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
							[]any{alSym("=="), alSym("mode"), 2},
						},
						"rt_w1d_strbuf_push_byte",
						alSym("sb"),
						alSym("b"),
						1,
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ws")}}},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("!="),
								[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
								208,
							},
							"rt_w1d_strbuf_push_byte",
							alSym("sb"),
							alSym("b"),
							1,
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("n"),
								[]any{alSym("load"), alSym("i64"), alSym("p"), 3},
								alSym("cap"),
								[]any{alSym("load"), alSym("i64"), alSym("p"), 11},
							},
							[]any{
								alSym("$x16"),
								[]any{alSym("u>="), alSym("n"), alSym("cap")},
								"rt_w1d_strbuf_push_byte",
								alSym("sb"),
								alSym("b"),
								1,
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("obj"),
									[]any{alSym("-"), alSym("ws"), 5},
									alSym("ns"),
									[]any{alSym("tc-load"), alSym("nursery-start")},
									alSym("ne"),
									[]any{alSym("tc-load"), alSym("nursery-end")},
									alSym("ab"),
									[]any{alSym("tc-load"), alSym("arena-base")},
								},
								[]any{
									alSym("$x11"),
									[]any{
										alSym("or"),
										[]any{
											alSym("and"),
											[]any{alSym("u>="), alSym("obj"), alSym("ns")},
											[]any{alSym("u>="), alSym("obj"), alSym("ab")},
											[]any{alSym("u<"), alSym("obj"), alSym("ne")},
										},
										[]any{27, alSym("ab"), alSym("mode")},
									},
									[]any{
										alSym("$x4"),
										alSym("p"),
										[]any{alSym("+"), alSym("n"), 19},
										[]any{alSym("sar"), alSym("wb"), 3},
									},
									[]any{alSym("store"), alSym("i64"), alSym("p"), 3, []any{alSym("+"), alSym("n"), 1}},
									[]any{alSym("ret"), alSym("sb")},
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_strbuf_push_byte", alSym("sb"), alSym("b"), 1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_copy_commit",
			[]any{
				[]any{alSym("out"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("$x7"), alSym("lo"), alSym("count"), alSym("n")},
			},
			alSym("val"),
			[]any{alSym("$x13"), alSym("count"), []any{alSym("ret"), alSym("out")}},
			[]any{
				alSym("$x16"),
				[]any{alSym(">"), alSym("count"), 32},
				"rt_w1d_strbuf_copy_long",
				alSym("out"),
				[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}, alSym("lo")},
				[]any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, []any{alSym("+"), alSym("n"), 19}},
				alSym("count"),
				[]any{alSym("+"), alSym("n"), alSym("count")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
					},
					[]any{
						alSym("src"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}, alSym("lo")},
						},
					},
					[]any{
						alSym("dst"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("n"), 19}},
					},
				},
				[]any{20, alSym("count")},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("p"),
					3,
					[]any{alSym("+"), alSym("n"), alSym("count")},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_copy_span",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("$x7"), alSym("lo"), alSym("count"), alSym("unique")},
			},
			alSym("val"),
			[]any{
				alSym("$x12"),
				alSym("unique"),
				[]any{
					alSym("$x9"),
					[]any{alSym("n"), []any{alSym("call"), "rt_w1d_strbuf_room", alSym("sb"), alSym("count")}},
					[]any{
						alSym("$x16"),
						[]any{alSym(">="), alSym("n"), 0},
						"rt_w1d_strbuf_copy_commit",
						alSym("sb"),
						alSym("s"),
						alSym("lo"),
						alSym("count"),
						alSym("n"),
					},
				},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
				[]any{alSym("call"), "rt_w1d_strbuf_reserve", alSym("sb"), alSym("count"), alSym("unique")},
				[]any{
					alSym("tailcall"),
					"rt_w1d_strbuf_copy_commit",
					alSym("out"),
					alSym("s"),
					alSym("lo"),
					alSym("count"),
					alSym("n"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_str",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_strbuf_copy_span",
					alSym("sb"),
					alSym("s"),
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 6},
					alSym("unique"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_str",
			5,
			alSym("s"),
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_str", alSym("sb"), alSym("s"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_str",
			5,
			alSym("s"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("count"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						alSym("wb"),
						[]any{alSym("val->i64"), alSym("sb")},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						"rt_w1d_strbuf_copy_span",
						alSym("sb"),
						alSym("s"),
						0,
						alSym("count"),
						1,
					},
					[]any{22, 0, []any{alSym("+"), alSym("ws"), 14}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_slice",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("s")},
					alSym("a"),
					[]any{alSym("val->i64"), alSym("start")},
					alSym("b"),
					[]any{alSym("val->i64"), alSym("end")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("a"), alSym("b")}, 7}, 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("lo"),
						[]any{alSym("sar"), alSym("a"), 3},
						alSym("hi"),
						[]any{alSym("sar"), alSym("b"), 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("lo"), alSym("hi")},
							[]any{
								alSym("u>"),
								alSym("hi"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 6},
							},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_strbuf_copy_span",
						alSym("sb"),
						alSym("s"),
						alSym("lo"),
						[]any{alSym("-"), alSym("hi"), alSym("lo")},
						alSym("unique"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_slice",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_strbuf_push_slice",
				alSym("sb"),
				alSym("s"),
				alSym("start"),
				alSym("end"),
				0,
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_slice",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("s")},
					alSym("a"),
					[]any{alSym("val->i64"), alSym("start")},
					alSym("b"),
					[]any{alSym("val->i64"), alSym("end")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("a"), alSym("b")}, 7}, 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("lo"),
						[]any{alSym("sar"), alSym("a"), 3},
						alSym("hi"),
						[]any{alSym("sar"), alSym("b"), 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("lo"), alSym("hi")},
							[]any{
								alSym("u>"),
								alSym("hi"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
							},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("count"),
							[]any{alSym("-"), alSym("hi"), alSym("lo")},
							alSym("wb"),
							[]any{alSym("val->i64"), alSym("sb")},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							},
							"rt_w1d_strbuf_copy_span",
							alSym("sb"),
							alSym("s"),
							alSym("lo"),
							alSym("count"),
							1,
						},
						[]any{22, alSym("lo"), []any{alSym("+"), []any{alSym("+"), alSym("ws"), 14}, alSym("lo")}},
					},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 12).
// local
func xaAirRtW1dBgrp12() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_i64",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("value"), alSym("val")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("x"),
					[]any{alSym("call"), "rt_w1d_val_to_i64", alSym("value")},
					alSym("neg"),
					[]any{alSym("if"), []any{alSym("<"), alSym("x"), 0}, 1, 0},
					alSym("m"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("x"), 0},
						[]any{alSym("-"), 0, alSym("x")},
						alSym("x"),
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("m"), 100000000},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("d"),
							[]any{-101, alSym("m")},
							alSym("count"),
							[]any{alSym("+"), alSym("d"), alSym("neg")},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
							[]any{alSym("call"), "rt_w1d_strbuf_reserve", alSym("sb"), alSym("count"), alSym("unique")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("p"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
									},
								},
								[]any{
									alSym("$x12"),
									alSym("neg"),
									[]any{alSym("$x4"), alSym("p"), []any{alSym("+"), alSym("n"), 19}, 45},
								},
								[]any{
									-102,
									[]any{
										alSym("ptr+"),
										alSym("p"),
										[]any{alSym("+"), []any{alSym("+"), alSym("n"), 19}, alSym("neg")},
									},
									alSym("m"),
									alSym("d"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("p"),
									3,
									[]any{alSym("+"), alSym("n"), alSym("count")},
								},
								[]any{alSym("ret"), alSym("out")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("m"), 10000000000000000},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("hi"),
								[]any{alSym("shr"), []any{alSym("umulh"), alSym("m"), -6067343680855748867}, 26},
								alSym("lo"),
								[]any{alSym("-"), alSym("m"), []any{alSym("*"), alSym("hi"), 100000000}},
								alSym("hd"),
								[]any{-101, alSym("hi")},
								alSym("count"),
								[]any{alSym("+"), []any{alSym("+"), alSym("hd"), 8}, alSym("neg")},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
								[]any{alSym("call"), "rt_w1d_strbuf_reserve", alSym("sb"), alSym("count"), alSym("unique")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("p"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
										},
										[]any{
											alSym("dp"),
											alSym("ptr"),
											[]any{
												alSym("ptr+"),
												[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
												[]any{alSym("+"), []any{alSym("+"), alSym("n"), 19}, alSym("neg")},
											},
										},
									},
									[]any{
										alSym("$x12"),
										alSym("neg"),
										[]any{alSym("$x4"), alSym("p"), []any{alSym("+"), alSym("n"), 19}, 45},
									},
									[]any{-102, alSym("dp"), alSym("hi"), alSym("hd")},
									[]any{
										alSym("let*"),
										[]any{-103, alSym("lo"), alSym("dw_lo")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), alSym("hd"), alSym("dw_lo")},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("p"),
										3,
										[]any{alSym("+"), alSym("n"), alSym("count")},
									},
									[]any{alSym("ret"), alSym("out")},
								},
							},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("q1"),
								[]any{alSym("shr"), []any{alSym("umulh"), alSym("m"), -6067343680855748867}, 26},
								alSym("lo"),
								[]any{alSym("-"), alSym("m"), []any{alSym("*"), alSym("q1"), 100000000}},
								alSym("top"),
								[]any{alSym("shr"), []any{alSym("umulh"), alSym("q1"), -6067343680855748867}, 26},
								alSym("mid"),
								[]any{alSym("-"), alSym("q1"), []any{alSym("*"), alSym("top"), 100000000}},
								alSym("td"),
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("top"), 100},
									[]any{alSym("if"), []any{alSym("u<"), alSym("top"), 10}, 1, 2},
									[]any{alSym("if"), []any{alSym("u<"), alSym("top"), 1000}, 3, 4},
								},
								alSym("count"),
								[]any{alSym("+"), []any{alSym("+"), alSym("td"), 16}, alSym("neg")},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
								[]any{alSym("call"), "rt_w1d_strbuf_reserve", alSym("sb"), alSym("count"), alSym("unique")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("p"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
										},
										[]any{
											alSym("dp"),
											alSym("ptr"),
											[]any{
												alSym("ptr+"),
												[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
												[]any{alSym("+"), []any{alSym("+"), alSym("n"), 19}, alSym("neg")},
											},
										},
									},
									[]any{
										alSym("$x12"),
										alSym("neg"),
										[]any{alSym("$x4"), alSym("p"), []any{alSym("+"), alSym("n"), 19}, 45},
									},
									[]any{-102, alSym("dp"), alSym("top"), alSym("td")},
									[]any{
										alSym("let*"),
										[]any{-103, alSym("mid"), alSym("dw_mid")},
										[]any{alSym("store"), alSym("i64"), alSym("dp"), alSym("td"), alSym("dw_mid")},
									},
									[]any{
										alSym("let*"),
										[]any{-103, alSym("lo"), alSym("dw_lo")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dp"),
											[]any{alSym("+"), alSym("td"), 8},
											alSym("dw_lo"),
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("p"),
										3,
										[]any{alSym("+"), alSym("n"), alSym("count")},
									},
									[]any{alSym("ret"), alSym("out")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_i64",
			5,
			alSym("x"),
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_i64",
			5,
			alSym("x"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("wx"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("sb")},
					alSym("mode"),
					[]any{alSym("tc-load"), alSym("sandbox")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wx"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{alSym("=="), alSym("mode"), 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 1},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("wb")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
							208,
						},
						[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 1},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("obj"),
							[]any{alSym("-"), alSym("wb"), 5},
							alSym("ns"),
							[]any{alSym("tc-load"), alSym("nursery-start")},
							alSym("ne"),
							[]any{alSym("tc-load"), alSym("nursery-end")},
							alSym("ab"),
							[]any{alSym("tc-load"), alSym("arena-base")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("not"),
								[]any{
									alSym("or"),
									[]any{
										alSym("and"),
										[]any{alSym("u>="), alSym("obj"), alSym("ns")},
										[]any{alSym("u>="), alSym("obj"), alSym("ab")},
										[]any{alSym("u<"), alSym("obj"), alSym("ne")},
									},
									[]any{27, alSym("ab"), alSym("mode")},
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 1},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("v"),
							[]any{alSym("sar"), alSym("wx"), 3},
							alSym("neg"),
							[]any{alSym("if"), []any{alSym("<"), alSym("v"), 0}, 1, 0},
							alSym("m"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("v"), 0},
								[]any{alSym("-"), 0, alSym("v")},
								alSym("v"),
							},
							alSym("n"),
							[]any{alSym("load"), alSym("i64"), alSym("p"), 3},
							alSym("cap"),
							[]any{alSym("load"), alSym("i64"), alSym("p"), 11},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("m"), 100000000},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("d"),
									[]any{-101, alSym("m")},
									alSym("count"),
									[]any{alSym("+"), alSym("d"), alSym("neg")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), []any{alSym("+"), alSym("n"), alSym("count")}, alSym("cap")},
									[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 1},
								},
								[]any{
									alSym("$x12"),
									alSym("neg"),
									[]any{alSym("$x4"), alSym("p"), []any{alSym("+"), alSym("n"), 19}, 45},
								},
								[]any{
									-102,
									[]any{
										alSym("ptr+"),
										alSym("p"),
										[]any{alSym("+"), []any{alSym("+"), alSym("n"), 19}, alSym("neg")},
									},
									alSym("m"),
									alSym("d"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("p"),
									3,
									[]any{alSym("+"), alSym("n"), alSym("count")},
								},
								[]any{alSym("ret"), alSym("sb")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("m"), 10000000000000000},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("hi"),
										[]any{alSym("shr"), []any{alSym("umulh"), alSym("m"), -6067343680855748867}, 26},
										alSym("lo"),
										[]any{alSym("-"), alSym("m"), []any{alSym("*"), alSym("hi"), 100000000}},
										alSym("hd"),
										[]any{-101, alSym("hi")},
										alSym("count"),
										[]any{alSym("+"), []any{alSym("+"), alSym("hd"), 8}, alSym("neg")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>"), []any{alSym("+"), alSym("n"), alSym("count")}, alSym("cap")},
										[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 1},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("dp"),
												alSym("ptr"),
												[]any{
													alSym("ptr+"),
													alSym("p"),
													[]any{alSym("+"), []any{alSym("+"), alSym("n"), 19}, alSym("neg")},
												},
											},
										},
										[]any{
											alSym("$x12"),
											alSym("neg"),
											[]any{alSym("$x4"), alSym("p"), []any{alSym("+"), alSym("n"), 19}, 45},
										},
										[]any{-102, alSym("dp"), alSym("hi"), alSym("hd")},
										[]any{
											alSym("let*"),
											[]any{-103, alSym("lo"), alSym("dw_lo")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), alSym("hd"), alSym("dw_lo")},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("p"),
											3,
											[]any{alSym("+"), alSym("n"), alSym("count")},
										},
										[]any{alSym("ret"), alSym("sb")},
									},
								},
								[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 1},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_to_str",
			17,
			[]any{
				[]any{
					alSym("$x16"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
							248,
						},
						208,
					},
					"rt_w1d_strbuf_err",
					alSym("sb"),
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 3},
						},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						"rt_w1d_strbuf_to_str_slow",
						alSym("sb"),
						alSym("n"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("n"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("cur"),
							[]any{alSym("hp-get")},
							alSym("totb"),
							[]any{alSym("and"), []any{alSym("+"), alSym("n"), 24}, -8},
							alSym("nxt"),
							[]any{alSym("+"), alSym("cur"), alSym("totb")},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("n"), 65536},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							},
							"rt_w1d_strbuf_to_str_slow",
							alSym("sb"),
							alSym("n"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("cur")},
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
							8,
							alSym("n"),
						},
						[]any{
							alSym("$x16"),
							[]any{alSym("u>"), alSym("n"), 32},
							"rt_w1d_str_fill_long",
							alSym("cur"),
							[]any{alSym("+"), alSym("w"), 19},
							alSym("n"),
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("dst"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
								[]any{alSym("src"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), 19}}},
							},
							[]any{20, alSym("n")},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_clear",
			17,
			[]any{
				[]any{
					alSym("$x16"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
							248,
						},
						208,
					},
					"rt_w1d_strbuf_err",
					alSym("sb"),
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("cap"), []any{alSym("$x6"), alSym("w"), 11}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("cap"), 6}},
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_alloc", alSym("cap"), 0},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 13).
// local
func xaAirRtW1dBgrp13() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_clear",
			17,
			[]any{
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
							208,
						},
						"rt_w1d_strbuf_err",
						alSym("sb"),
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("obj"),
							[]any{alSym("-"), alSym("w"), 5},
							alSym("ns"),
							[]any{alSym("tc-load"), alSym("nursery-start")},
							alSym("ne"),
							[]any{alSym("tc-load"), alSym("nursery-end")},
							alSym("ab"),
							[]any{alSym("tc-load"), alSym("arena-base")},
							alSym("mode"),
							[]any{alSym("tc-load"), alSym("sandbox")},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("or"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("obj"), alSym("ab")},
									[]any{
										alSym("u<"),
										[]any{alSym("-"), alSym("obj"), alSym("ns")},
										[]any{alSym("-"), alSym("ne"), alSym("ns")},
									},
								},
								[]any{27, alSym("ab"), alSym("mode")},
							},
							[]any{alSym("store"), alSym("i64"), alSym("p"), 3, 0},
							[]any{alSym("ret"), alSym("sb")},
						},
						[]any{alSym("tailcall"), "rt_w1d_strbuf_clear_slow", alSym("sb")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_find_byte_full",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("byte_v"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("s")},
					alSym("wstart"),
					[]any{alSym("val->i64"), alSym("start")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("byte_v")},
				},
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
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wstart"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 0},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("pos"),
						[]any{alSym("sar"), alSym("wstart"), 3},
						alSym("slen"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
							8,
						},
						alSym("target"),
						[]any{alSym("and"), []any{alSym("sar"), alSym("wb"), 3}, 255},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("pos"), 0}, []any{alSym("set!"), alSym("pos"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pos"), alSym("slen")},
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
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}},
							},
						},
						[]any{
							25,
							[]any{
								alSym("$x11"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									alSym("target"),
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_sb_charge",
									[]any{
										alSym("+"),
										1,
										[]any{alSym("shr"), []any{alSym("-"), alSym("pos"), alSym("start_pos")}, 6},
									},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
								alSym("target"),
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("pos"), alSym("slen")},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
								alSym("target"),
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("pos"), []any{alSym("-"), alSym("slen"), 16}},
							[]any{
								alSym("tailcall"),
								"rt_w1d_find_byte_words",
								alSym("sp"),
								alSym("pos"),
								alSym("slen"),
								alSym("target"),
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("pos"), alSym("slen")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									alSym("target"),
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_skip_ws_full",
			14,
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
			},
			[]any{
				[]any{
					alSym("sp"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}},
				},
				[]any{
					alSym("lut"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_ws"}}},
				},
				[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("slen"), 7}},
				[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("slen"), 3}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("c"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
					},
				},
				[]any{
					alSym("$x13"),
					[]any{alSym("$x5"), alSym("lut"), alSym("c")},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{
								alSym("+"),
								1,
								[]any{alSym("shr"), []any{alSym("-"), alSym("pos"), alSym("start_pos")}, 6},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
					},
				},
			},
			[]any{
				[]any{
					alSym("$x13"),
					[]any{
						alSym("$x5"),
						alSym("lut"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
				},
				[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("pos"), alSym("lim8")},
						[]any{
							alSym("=="),
							[]any{
								alSym("$x6"),
								[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, []any{alSym("+"), 16, alSym("pos")}},
								0,
							},
							2314885530818453536,
						},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
				},
				[]any{24, alSym("==")},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("slen")},
					[]any{-65, alSym("c"), alSym("pos"), alSym("==")},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_scan_atom_full",
			14,
			[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
			[]any{
				[]any{
					alSym("sp"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}},
				},
				[]any{
					alSym("lut"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("c"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("$x5"), alSym("lut"), alSym("c")},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{
								alSym("+"),
								1,
								[]any{alSym("shr"), []any{alSym("-"), alSym("pos"), alSym("start_pos")}, 6},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
					},
				},
			},
			[]any{
				[]any{
					alSym("let"),
					[]any{[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("slen"), 3}}},
					[]any{24, alSym("!=")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("slen")},
						[]any{-65, alSym("c"), alSym("pos"), alSym("!=")},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_write_file",
			[]any{
				[]any{alSym("data_v"), alSym("val")},
				[]any{alSym("path"), alSym("val")},
				[]any{alSym("mode"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_sb_chk_cap", 4},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("wp"),
						[]any{alSym("val->i64"), alSym("path")},
						alSym("wd"),
						[]any{alSym("val->i64"), alSym("data_v")},
						alSym("wm"),
						[]any{alSym("val->i64"), alSym("mode")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 2},
							[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 2},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_str"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 0},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("plen"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wp"), 2}},
								8,
							},
							alSym("pbuf"),
							[]any{alSym("+"), []any{alSym("-"), alSym("wp"), 2}, 16},
							alSym("i"),
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("plen")},
							[]any{
								alSym("$x13"),
								[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("pbuf")}, alSym("i")},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_nul"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("m"),
								[]any{alSym("and"), []any{alSym("sar"), alSym("wm"), 3}, 4095},
								alSym("oflags"),
								[]any{alSym("if"), []any{alSym("=="), alSym("sb"), 2}, 526913, 524865},
								alSym("fd"),
								[]any{alSym("sys"), alSym("openat"), -100, alSym("pbuf"), alSym("oflags"), alSym("m")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_io"}, []any{alSym("ret"), []any{nil}}},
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
									alSym("if"),
									[]any{alSym("=="), alSym("sb"), 2},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
											[]any{
												alSym("$x2"),
												alSym("src"),
												[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
												alSym("st_mode"),
												[]any{
													alSym("if"),
													[]any{alSym("<"), alSym("src"), 0},
													0,
													[]any{alSym("load"), alSym("i64"), alSym("st"), 0},
												},
											},
										},
										[]any{
											alSym("$x11"),
											[]any{
												alSym("or"),
												[]any{alSym("<"), alSym("src"), 0},
												[]any{alSym("!="), []any{alSym("and"), alSym("st_mode"), 61440}, 32768},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
												0,
												0,
											},
											[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
											[]any{alSym("call-void"), "rt_err_io"},
											[]any{alSym("ret"), []any{nil}},
										},
									},
								},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("dlen"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wd"), 2}},
											8,
										},
										alSym("dbuf"),
										[]any{alSym("+"), []any{alSym("-"), alSym("wd"), 2}, 16},
										alSym("off"),
										0,
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("off"), alSym("dlen")},
										[]any{
											alSym("$x9"),
											[]any{
												alSym("rc"),
												[]any{
													alSym("sys"),
													alSym("write"),
													alSym("fd"),
													[]any{alSym("+"), alSym("dbuf"), alSym("off")},
													[]any{alSym("-"), alSym("dlen"), alSym("off")},
												},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
											[]any{
												alSym("$x11"),
												[]any{alSym("<="), alSym("rc"), 0},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
													0,
													0,
												},
												[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
												[]any{alSym("call-void"), "rt_err_io"},
												[]any{alSym("ret"), []any{nil}},
											},
											[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
										},
									},
									[]any{alSym("sys-void"), alSym("fchmod"), alSym("fd"), alSym("m")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
										0,
										0,
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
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

// Compact Group E bytes, vector, and SIMD routines (part 14).
// local
func xaAirRtW1dBgrp14() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_backref_commit",
			[]any{
				[]any{alSym("out"), alSym("val")},
				[]any{alSym("$x7"), alSym("dist"), alSym("count"), alSym("n")},
			},
			alSym("val"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
					},
					[]any{
						alSym("dst"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("n"), 19}},
					},
					[]any{
						alSym("src"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("dst"), []any{alSym("-"), 0, alSym("dist")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("dist"), 1},
					[]any{
						alSym("memset"),
						alSym("dst"),
						[]any{alSym("load"), alSym("i8"), alSym("src"), 0},
						alSym("count"),
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("made"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("count"), alSym("dist")},
								alSym("count"),
								alSym("dist"),
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("made"), 16},
							[]any{alSym("memcpy"), alSym("dst"), alSym("src"), alSym("made")},
							[]any{21, alSym("made")},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("made"), alSym("count")},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("left"),
									[]any{alSym("-"), alSym("count"), alSym("made")},
									alSym("take"),
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("left"), alSym("made")},
										alSym("left"),
										alSym("made"),
									},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("ptr+"), alSym("dst"), alSym("made")},
									alSym("dst"),
									alSym("take"),
								},
								[]any{alSym("$x23"), alSym("made"), alSym("take")},
							},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("p"),
					3,
					[]any{alSym("+"), alSym("n"), alSym("count")},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_backref",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("distance"), alSym("val")},
				[]any{alSym("length"), alSym("val")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("sb")},
					alSym("d"),
					[]any{alSym("val->i64"), alSym("distance")},
					alSym("k"),
					[]any{alSym("val->i64"), alSym("length")},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					"rt_w1d_strbuf_err",
					alSym("sb"),
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
							208,
						},
						"rt_w1d_strbuf_err",
						alSym("sb"),
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("dist"),
							[]any{alSym("sar"), alSym("d"), 3},
							alSym("count"),
							[]any{alSym("sar"), alSym("k"), 3},
							alSym("n"),
							[]any{alSym("load"), alSym("i64"), alSym("p"), 3},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("d"), alSym("k")}, 7}, 0},
								[]any{alSym("<="), alSym("dist"), 0},
								[]any{alSym("u>"), alSym("dist"), alSym("n")},
								[]any{alSym("<"), alSym("count"), 0},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{alSym("$x13"), alSym("count"), []any{alSym("ret"), alSym("sb")}},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("unique"), 0},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("u<="),
									[]any{alSym("+"), alSym("n"), alSym("count")},
									[]any{alSym("load"), alSym("i64"), alSym("p"), 11},
								},
								[]any{alSym("!="), []any{alSym("call"), "rt_w1d_strbuf_writable", alSym("sb")}, 0},
							},
							"rt_w1d_strbuf_backref_commit",
							alSym("sb"),
							alSym("dist"),
							alSym("count"),
							alSym("n"),
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("used"), alSym("i64")}},
							[]any{alSym("call"), "rt_w1d_strbuf_reserve", alSym("sb"), alSym("count"), alSym("unique")},
							[]any{
								alSym("tailcall"),
								"rt_w1d_strbuf_backref_commit",
								alSym("out"),
								alSym("dist"),
								alSym("count"),
								alSym("used"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_backref",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("distance"), alSym("val")},
				[]any{alSym("length"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_strbuf_push_backref",
				alSym("sb"),
				alSym("distance"),
				alSym("length"),
				0,
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_backref_short",
			[]any{
				[]any{alSym("p"), alSym("ptr")},
				[]any{alSym("dist"), alSym("i64")},
				[]any{alSym("count"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("dst"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("n"), 19}},
					},
					[]any{
						alSym("src"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("dst"), []any{alSym("-"), 0, alSym("dist")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym(">="), alSym("dist"), 8}, []any{alSym(">="), alSym("count"), 8}},
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x3"),
							alSym("dst"),
							0,
							[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
							[]any{alSym("-"), alSym("count"), 8},
							[]any{alSym("load"), alSym("i64"), alSym("src"), []any{alSym("-"), alSym("count"), 8}},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("dst"),
							0,
							[]any{alSym("load"), alSym("i32"), alSym("src"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("dst"),
							[]any{alSym("-"), alSym("count"), 4},
							[]any{alSym("load"), alSym("i32"), alSym("src"), []any{alSym("-"), alSym("count"), 4}},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("p"),
					3,
					[]any{alSym("+"), alSym("n"), alSym("count")},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_backref_wide",
			[]any{
				[]any{alSym("p"), alSym("ptr")},
				[]any{alSym("dist"), alSym("i64")},
				[]any{alSym("count"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("dst"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("n"), 19}},
					},
					[]any{
						alSym("src"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("dst"), []any{alSym("-"), 0, alSym("dist")}},
					},
				},
				[]any{
					alSym("$x3"),
					alSym("dst"),
					0,
					[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
					8,
					[]any{alSym("load"), alSym("i64"), alSym("src"), 8},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym(">"), alSym("count"), 16},
					[]any{
						alSym("$x3"),
						alSym("dst"),
						16,
						[]any{alSym("load"), alSym("i64"), alSym("src"), 16},
						24,
						[]any{alSym("load"), alSym("i64"), alSym("src"), 24},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("p"),
					3,
					[]any{alSym("+"), alSym("n"), alSym("count")},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_backref",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("distance"), alSym("val")},
				[]any{alSym("length"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("sb")},
					alSym("d"),
					[]any{alSym("val->i64"), alSym("distance")},
					alSym("k"),
					[]any{alSym("val->i64"), alSym("length")},
					alSym("dist"),
					[]any{alSym("sar"), alSym("d"), 3},
					alSym("count"),
					[]any{alSym("sar"), alSym("k"), 3},
					alSym("obj"),
					[]any{alSym("-"), alSym("w"), 5},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u<="), []any{alSym("-"), alSym("count"), 4}, 28},
						[]any{alSym(">="), alSym("dist"), 4},
						[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("d"), alSym("k")}, 7}, 0},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("or"),
							[]any{
								alSym("and"),
								[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("nursery-start")}},
								[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("arena-base")}},
								[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("nursery-end")}},
							},
							[]any{
								27,
								[]any{alSym("tc-load"), alSym("arena-base")},
								[]any{alSym("tc-load"), alSym("sandbox")},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
								208,
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("n"),
									[]any{alSym("load"), alSym("i64"), alSym("p"), 3},
									alSym("cap"),
									[]any{alSym("load"), alSym("i64"), alSym("p"), 11},
									alSym("wide"),
									[]any{alSym("if"), []any{alSym("<="), alSym("count"), 16}, 16, 32},
								},
								[]any{
									alSym("$x11"),
									[]any{alSym("u<="), alSym("dist"), alSym("n")},
									[]any{
										alSym("$x11"),
										[]any{
											alSym("and"),
											[]any{alSym(">="), alSym("dist"), 16},
											[]any{alSym("u<="), []any{alSym("+"), alSym("n"), alSym("wide")}, alSym("cap")},
										},
										[]any{
											alSym("call-void"),
											"rt_w1d_strbuf_backref_wide",
											alSym("p"),
											alSym("dist"),
											alSym("count"),
											alSym("n"),
										},
										[]any{alSym("ret"), alSym("sb")},
									},
									[]any{
										alSym("$x11"),
										[]any{
											alSym("and"),
											[]any{alSym("<="), alSym("count"), 16},
											[]any{alSym("or"), []any{alSym(">="), alSym("dist"), 8}, []any{alSym("<="), alSym("count"), 8}},
											[]any{alSym("u<="), []any{alSym("+"), alSym("n"), alSym("count")}, alSym("cap")},
										},
										[]any{
											alSym("call-void"),
											"rt_w1d_strbuf_backref_short",
											alSym("p"),
											alSym("dist"),
											alSym("count"),
											alSym("n"),
										},
										[]any{alSym("ret"), alSym("sb")},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_strbuf_push_backref",
					alSym("sb"),
					alSym("distance"),
					alSym("length"),
					1,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_crc32c",
			[]any{
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("start_v"), alSym("val")},
				[]any{alSym("len_v"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("src")},
					alSym("w0"),
					[]any{alSym("val->i64"), alSym("start_v")},
					alSym("w1"),
					[]any{alSym("val->i64"), alSym("len_v")},
					alSym("tg"),
					[]any{alSym("and"), alSym("ws"), 7},
					alSym("slen"),
					0,
					alSym("base"),
					0,
				},
				[]any{
					58,
					alSym("ws"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x10"),
							alSym("slen"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
							alSym("base"),
							[]any{alSym("+"), alSym("ws"), 14},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x10"),
							alSym("slen"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 3},
							alSym("base"),
							[]any{alSym("+"), alSym("ws"), 11},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w0"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("w1"), 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("st"),
						[]any{alSym("sar"), alSym("w0"), 3},
						alSym("n"),
						[]any{alSym("sar"), alSym("w1"), 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("st"), 0},
							[]any{alSym("<"), alSym("n"), 0},
							[]any{alSym(">"), alSym("st"), alSym("slen")},
							[]any{alSym(">"), alSym("n"), []any{alSym("-"), alSym("slen"), alSym("st")}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("n"), 6}},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("c"),
							[]any{
								alSym("call"),
								"rt_crc32c_raw",
								0,
								[]any{alSym("+"), alSym("base"), alSym("st")},
								alSym("n"),
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("c"), 4294967295}, 3}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_to_pvec_slow",
			[]any{
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("boff"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
				[]any{alSym("poff"), alSym("i64")},
				[]any{alSym("subtag"), alSym("i64")},
				[]any{alSym("nbytes"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("call-void"),
					"rt_w1d_sb_charge",
					[]any{alSym("+"), 1, []any{alSym("shr"), alSym("nbytes"), 6}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("totb"),
						[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 23}, -8},
						alSym("p"),
						[]any{alSym("call"), "rt_alloc", alSym("totb")},
					},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("$x3"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("subtag")},
					8,
					alSym("cnt"),
				},
				[]any{
					alSym("$x11"),
					[]any{alSym(">"), alSym("nbytes"), 0},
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
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("$x40"), []any{alSym("val->i64"), alSym("src")}, alSym("poff"), alSym("boff")},
						},
						alSym("nbytes"),
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 15).
// local
func xaAirRtW1dBgrp15() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_to_pvec",
			[]any{
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("boff_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("$x7"), alSym("subtag"), alSym("shift"), alSym("maxc")},
			},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ws0"),
					[]any{alSym("val->i64"), alSym("src")},
					alSym("w0"),
					[]any{alSym("val->i64"), alSym("boff_v")},
					alSym("w1"),
					[]any{alSym("val->i64"), alSym("cnt_v")},
					alSym("tg"),
					[]any{alSym("and"), alSym("ws0"), 7},
					alSym("slen"),
					0,
					alSym("poff"),
					14,
				},
				[]any{
					58,
					alSym("ws0"),
					[]any{alSym("set!"), alSym("slen"), []any{alSym("$x6"), alSym("ws0"), 6}},
					[]any{
						alSym("progn"),
						[]any{alSym("$x10"), alSym("slen"), []any{alSym("$x6"), alSym("ws0"), 3}, alSym("poff"), 11},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w0"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("w1"), 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("boff"),
						[]any{alSym("sar"), alSym("w0"), 3},
						alSym("cnt"),
						[]any{alSym("sar"), alSym("w1"), 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("boff"), 0},
							[]any{alSym("<"), alSym("cnt"), 0},
							[]any{alSym("u>"), alSym("cnt"), alSym("maxc")},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("nbytes"), []any{alSym("shl"), alSym("cnt"), alSym("shift")}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym(">"), alSym("boff"), alSym("slen")},
								[]any{alSym(">"), alSym("nbytes"), []any{alSym("-"), alSym("slen"), alSym("boff")}},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("u<"), alSym("nbytes"), 262144},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("totb"),
									[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 23}, -8},
									alSym("cur"),
									[]any{alSym("hp-get")},
									alSym("nxt"),
									[]any{alSym("+"), alSym("cur"), alSym("totb")},
								},
								[]any{
									alSym("$x11"),
									[]any{
										alSym("and"),
										[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
										[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
									},
									[]any{alSym("hp-set"), alSym("nxt")},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
											[]any{alSym("res"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
										},
										[]any{
											alSym("$x3"),
											alSym("pp"),
											0,
											[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("subtag")},
											8,
											alSym("cnt"),
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("nbytes"), 0}, []any{alSym("ret"), alSym("res")}},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
										[]any{
											alSym("$x9"),
											[]any{alSym("sp"), []any{alSym("$x40"), alSym("ws0"), alSym("poff"), alSym("boff")}},
											[]any{
												alSym("impl"),
												[]any{
													alSym("x86-64"),
													[]any{
														alSym("if"),
														[]any{alSym("u<="), alSym("nbytes"), 64},
														[]any{
															alSym("tailcall"),
															"rt_w1f_u8_copy_short",
															alSym("res"),
															[]any{alSym("+"), alSym("cur"), 16},
															alSym("sp"),
															alSym("nbytes"),
														},
														[]any{
															alSym("if"),
															[]any{alSym("u<="), alSym("nbytes"), 2048},
															[]any{
																alSym("tailcall"),
																"rt_w1f_u8_copy_avx_ret",
																alSym("res"),
																[]any{alSym("+"), alSym("cur"), 16},
																alSym("sp"),
																alSym("nbytes"),
															},
															[]any{
																alSym("memcpy"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}},
																[]any{alSym("i64->ptr"), alSym("sp")},
																alSym("nbytes"),
															},
														},
													},
												},
												[]any{
													alSym("aarch64"),
													[]any{
														alSym("if"),
														[]any{alSym("u<="), alSym("nbytes"), 64},
														[]any{
															alSym("tailcall"),
															"rt_w1f_u8_copy_short",
															alSym("res"),
															[]any{alSym("+"), alSym("cur"), 16},
															alSym("sp"),
															alSym("nbytes"),
														},
														[]any{
															alSym("tailcall"),
															"rt_w1f_u8_copy_avx_ret",
															alSym("res"),
															[]any{alSym("+"), alSym("cur"), 16},
															alSym("sp"),
															alSym("nbytes"),
														},
													},
												},
												[]any{
													alSym("portable"),
													[]any{
														alSym("memcpy"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}},
														[]any{alSym("i64->ptr"), alSym("sp")},
														alSym("nbytes"),
													},
												},
											},
											[]any{alSym("ret"), alSym("res")},
										},
									},
								},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_bytes_to_pvec_slow",
							alSym("src"),
							alSym("boff"),
							alSym("cnt"),
							alSym("poff"),
							alSym("subtag"),
							alSym("nbytes"),
						},
					},
				},
			},
		},
		[]any{alSym("routine"), "rt_b_bytes_to_i64_vec", 8, 136, 3, 8388608},
		[]any{alSym("routine"), "rt_b_bytes_to_f64_vec", 8, 56, 3, 8388608},
		[]any{alSym("routine"), "rt_b_bytes_to_i32_vec", 8, 184, 2, 16777216},
		[]any{alSym("routine"), "rt_b_bytes_to_f32_vec", 8, 88, 2, 16777216},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_from_tvec_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("st"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
				[]any{alSym("sh"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{alSym("nbytes"), []any{alSym("shl"), alSym("cnt"), alSym("sh")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("nbytes"), 6}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("nbytes")}}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nbytes"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 14}},
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
									[]any{alSym("shl"), alSym("st"), alSym("sh")},
								},
							},
							alSym("nbytes"),
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_from_tvec",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("start_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("wv0"),
					[]any{alSym("val->i64"), alSym("v")},
					alSym("w0"),
					[]any{alSym("val->i64"), alSym("start_v")},
					alSym("w1"),
					[]any{alSym("val->i64"), alSym("cnt_v")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wv0"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_len_type_val", alSym("v")},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("sub"),
						[]any{alSym("and"), []any{alSym("$x6"), alSym("wv0"), -5}, 248},
						alSym("sh"),
						-1,
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 56}, []any{alSym("=="), alSym("sub"), 136}},
						[]any{alSym("set!"), alSym("sh"), 3},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 88}, []any{alSym("=="), alSym("sub"), 184}},
						[]any{alSym("set!"), alSym("sh"), 2},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 248}, []any{alSym("set!"), alSym("sh"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("sh"), 0},
						[]any{alSym("tailcall"), "rt_w1d_err_len_type_val", alSym("v")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("w0"), 7}, 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("w1"), 7}, 0},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("st"),
							[]any{alSym("sar"), alSym("w0"), 3},
							alSym("cnt"),
							[]any{alSym("sar"), alSym("w1"), 3},
							alSym("vlen"),
							[]any{alSym("$x6"), alSym("wv0"), 3},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("st"), 0},
								[]any{alSym("<"), alSym("cnt"), 0},
								[]any{alSym(">"), alSym("st"), alSym("vlen")},
								[]any{alSym(">"), alSym("cnt"), []any{alSym("-"), alSym("vlen"), alSym("st")}},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("nbytes"), []any{alSym("shl"), alSym("cnt"), alSym("sh")}},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("nbytes"), 67108864},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("$x16"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								"rt_w1d_bytes_from_tvec_slow",
								alSym("v"),
								alSym("st"),
								alSym("cnt"),
								alSym("sh"),
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("nbytes"), 0},
								[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
							},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("sp"),
									[]any{alSym("$x40"), alSym("wv0"), 11, []any{alSym("shl"), alSym("st"), alSym("sh")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("nbytes"), 1},
									[]any{
										alSym("$x9"),
										[]any{alSym("b"), []any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("sp")}, 0}},
										[]any{
											alSym("impl"),
											[]any{
												alSym("wasm32"),
												[]any{
													alSym("ret"),
													[]any{
														alSym("i64->val"),
														[]any{
															alSym("or"),
															[]any{
																alSym("+"),
																[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_byte_strs"}},
																[]any{alSym("*"), alSym("b"), 24},
															},
															2,
														},
													},
												},
											},
											[]any{
												alSym("portable"),
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("tbl"),
															alSym("i64"),
															[]any{
																alSym("load-acq"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_bss_str_cache"}},
																0,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("tbl"), 0},
														[]any{alSym("tailcall"), "rt_w1d_byte_str_init_get", alSym("b")},
													},
													[]any{
														alSym("ret"),
														[]any{
															alSym("i64->val"),
															[]any{
																alSym("or"),
																[]any{alSym("+"), []any{alSym("+"), alSym("tbl"), 2400}, []any{alSym("*"), alSym("b"), 24}},
																2,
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
									[]any{alSym("u<"), alSym("nbytes"), 262144},
									[]any{
										alSym("$x8"),
										[]any{
											alSym("totb"),
											[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 24}, -8},
											alSym("cur"),
											[]any{alSym("hp-get")},
											alSym("nxt"),
											[]any{alSym("+"), alSym("cur"), alSym("totb")},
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
													alSym("let"),
													[]any{
														[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
														[]any{alSym("res"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
													},
													[]any{
														alSym("$x3"),
														alSym("pp"),
														0,
														[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
														8,
														alSym("nbytes"),
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
													[]any{
														alSym("impl"),
														[]any{
															alSym("x86-64"),
															[]any{
																alSym("if"),
																[]any{alSym("u<="), alSym("nbytes"), 64},
																[]any{
																	alSym("tailcall"),
																	"rt_w1f_u8_copy_short",
																	alSym("res"),
																	[]any{alSym("+"), alSym("cur"), 16},
																	alSym("sp"),
																	alSym("nbytes"),
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("u<="), alSym("nbytes"), 2048},
																	[]any{alSym("tailcall"), "rt_w1f_u8_copy_avx_ret", alSym("res"), []any{alSym("+"), alSym("cur"), 16}, alSym("sp"), alSym("nbytes")},
																	[]any{alSym("memcpy"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}, []any{alSym("i64->ptr"), alSym("sp")}, alSym("nbytes")},
																},
															},
														},
														[]any{
															alSym("aarch64"),
															[]any{
																alSym("if"),
																[]any{alSym("u<="), alSym("nbytes"), 64},
																[]any{
																	alSym("tailcall"),
																	"rt_w1f_u8_copy_short",
																	alSym("res"),
																	[]any{alSym("+"), alSym("cur"), 16},
																	alSym("sp"),
																	alSym("nbytes"),
																},
																[]any{
																	alSym("tailcall"),
																	"rt_w1f_u8_copy_avx_ret",
																	alSym("res"),
																	[]any{alSym("+"), alSym("cur"), 16},
																	alSym("sp"),
																	alSym("nbytes"),
																},
															},
														},
														[]any{
															alSym("portable"),
															[]any{
																alSym("memcpy"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}},
																[]any{alSym("i64->ptr"), alSym("sp")},
																alSym("nbytes"),
															},
														},
													},
													[]any{alSym("ret"), alSym("res")},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_bytes_from_tvec_slow",
								alSym("v"),
								alSym("st"),
								alSym("cnt"),
								alSym("sh"),
							},
						},
					},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 16).
// local
func xaAirRtW1dBgrp16() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f64_mul_add1_slow",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("na"), alSym("i64")},
				[]any{alSym("alpha"), alSym("f64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("call-void"),
					"rt_w1d_sb_charge",
					[]any{alSym("+"), 1, []any{alSym("shr"), alSym("na"), 5}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("totb"),
						[]any{alSym("+"), 16, []any{alSym("shl"), alSym("na"), 3}},
						alSym("p"),
						[]any{alSym("call"), "rt_alloc", alSym("totb")},
					},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{
						alSym("pa"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11}},
					},
					[]any{
						alSym("pb"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11}},
					},
					[]any{alSym("pd"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
				},
				[]any{
					alSym("$x3"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
					8,
					alSym("na"),
				},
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
								alSym("call-void"),
								"rt_w1x_f64_mul_add1_avx",
								alSym("pa"),
								alSym("pb"),
								alSym("pd"),
								alSym("na"),
								alSym("alpha"),
								1.0,
							},
							[]any{
								alSym("call-void"),
								"rt_w1x_f64_mul_add1_sse",
								alSym("pa"),
								alSym("pb"),
								alSym("pd"),
								alSym("na"),
								alSym("alpha"),
								1.0,
							},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("call-void"),
							"rt_w1x_f64_mul_add1_sse",
							alSym("pa"),
							alSym("pb"),
							alSym("pd"),
							alSym("na"),
							alSym("alpha"),
							1.0,
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("na")},
								[]any{
									alSym("storex"),
									alSym("f64"),
									alSym("pd"),
									alSym("i"),
									8,
									0,
									[]any{
										alSym("fmul"),
										[]any{alSym("loadx"), alSym("f64"), alSym("pa"), alSym("i"), 8, 0},
										[]any{
											alSym("fadd"),
											1.0,
											[]any{
												alSym("fmul"),
												alSym("alpha"),
												[]any{alSym("loadx"), alSym("f64"), alSym("pb"), alSym("i"), 8, 0},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_mul_add1",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("alpha_v"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wa"),
					[]any{alSym("val->i64"), alSym("a")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("b")},
					alSym("wal"),
					[]any{alSym("val->i64"), alSym("alpha_v")},
				},
				[]any{
					alSym("$x16"),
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
							56,
						},
					},
					"rt_w1d_err_not_f64v_val",
					alSym("wa"),
				},
				[]any{
					alSym("$x16"),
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
							56,
						},
					},
					"rt_w1d_err_not_f64v_val",
					alSym("wb"),
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("alpha"),
							alSym("f64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), []any{alSym("and"), alSym("wal"), 7}, 5},
									[]any{alSym("=="), []any{alSym("and"), []any{alSym("$x6"), alSym("wal"), -5}, 248}, 216},
								},
								[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("wal")}, 3},
								[]any{alSym("call"), "rt_w1d_val_to_f64", alSym("alpha_v")},
							},
						},
						[]any{
							alSym("$x2"),
							alSym("na"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 3},
							alSym("nb"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("totb"),
							[]any{alSym("+"), 16, []any{alSym("shl"), alSym("na"), 3}},
							alSym("cur"),
							[]any{alSym("hp-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("cur"), alSym("totb")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("u<"), alSym("totb"), 262144},
								[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
								[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
									[]any{alSym("pa"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), 11}}},
									[]any{alSym("pb"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wb"), 11}}},
									[]any{alSym("pd"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
								},
								[]any{alSym("hp-set"), alSym("nxt")},
								[]any{
									alSym("$x3"),
									alSym("pp"),
									0,
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
									8,
									alSym("na"),
								},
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
												alSym("call-void"),
												"rt_w1x_f64_mul_add1_avx",
												alSym("pa"),
												alSym("pb"),
												alSym("pd"),
												alSym("na"),
												alSym("alpha"),
												1.0,
											},
											[]any{
												alSym("call-void"),
												"rt_w1x_f64_mul_add1_sse",
												alSym("pa"),
												alSym("pb"),
												alSym("pd"),
												alSym("na"),
												alSym("alpha"),
												1.0,
											},
										},
									},
									[]any{
										alSym("aarch64"),
										[]any{
											alSym("call-void"),
											"rt_w1x_f64_mul_add1_sse",
											alSym("pa"),
											alSym("pb"),
											alSym("pd"),
											alSym("na"),
											alSym("alpha"),
											1.0,
										},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("let"),
											[]any{[]any{alSym("i"), alSym("i64"), 0}},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("i"), alSym("na")},
												[]any{
													alSym("storex"),
													alSym("f64"),
													alSym("pd"),
													alSym("i"),
													8,
													0,
													[]any{
														alSym("fmul"),
														[]any{alSym("loadx"), alSym("f64"), alSym("pa"), alSym("i"), 8, 0},
														[]any{
															alSym("fadd"),
															1.0,
															[]any{
																alSym("fmul"),
																alSym("alpha"),
																[]any{alSym("loadx"), alSym("f64"), alSym("pb"), alSym("i"), 8, 0},
															},
														},
													},
												},
												[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
											},
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_f64_mul_add1_slow",
							alSym("a"),
							alSym("b"),
							alSym("na"),
							alSym("alpha"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_scatter_add2",
			[]any{
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("va"), alSym("val")},
				[]any{alSym("vb"), alSym("val")},
				[]any{alSym("lo_v"), alSym("val")},
				[]any{alSym("hi_v"), alSym("val")},
				[]any{alSym("nb_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("idx")},
					alSym("wa"),
					[]any{alSym("val->i64"), alSym("va")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("vb")},
					alSym("wlo"),
					[]any{alSym("val->i64"), alSym("lo_v")},
					alSym("whi"),
					[]any{alSym("val->i64"), alSym("hi_v")},
					alSym("wnb"),
					[]any{alSym("val->i64"), alSym("nb_v")},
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
					alSym("$x16"),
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
							56,
						},
					},
					"rt_w1d_err_not_f64v_val",
					alSym("wa"),
				},
				[]any{
					alSym("$x16"),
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
							56,
						},
					},
					"rt_w1d_err_not_f64v_val",
					alSym("wb"),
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
					alSym("$x9"),
					[]any{
						alSym("ni"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, 3},
						alSym("na"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 3},
						alSym("nbv"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 3},
						alSym("lo"),
						[]any{alSym("sar"), alSym("wlo"), 3},
						alSym("hi"),
						[]any{alSym("sar"), alSym("whi"), 3},
						alSym("nb"),
						[]any{alSym("sar"), alSym("wnb"), 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("lo"), 0},
							[]any{alSym("<"), alSym("hi"), alSym("lo")},
							[]any{alSym(">"), alSym("hi"), alSym("ni")},
							[]any{alSym(">"), alSym("hi"), alSym("na")},
							[]any{alSym(">"), alSym("hi"), alSym("nbv")},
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
								[]any{alSym("shr"), alSym("nb"), 2},
							},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("totb"),
							[]any{alSym("+"), 16, []any{alSym("shl"), alSym("nb"), 3}},
							alSym("pa"),
							[]any{alSym("call"), "rt_alloc", alSym("totb")},
						},
						[]any{-84, alSym("pa")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("da_v"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("pa"), 5}}},
								[]any{alSym("pb"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							},
							[]any{-84, alSym("pb")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("db_v"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("pb"), 5}}},
									[]any{
										alSym("ip"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("idx")}, 11}},
									},
									[]any{
										alSym("vap"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("va")}, 11}},
									},
									[]any{
										alSym("vbp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("vb")}, 11}},
									},
									[]any{
										alSym("dap"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("da_v")}, 11}},
									},
									[]any{
										alSym("dbp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("db_v")}, 11}},
									},
									[]any{alSym("i"), alSym("i64"), alSym("lo")},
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
											alSym("$x11"),
											[]any{alSym("u<"), alSym("g"), alSym("nb")},
											[]any{-85, alSym("dap"), alSym("vap"), alSym("dbp"), alSym("vbp")},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
								[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("da_v"), alSym("db_v")}},
							},
						},
					},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 17).
// local
func xaAirRtW1dBgrp17() any {
	return []any{[]any{alSym("routine"), "rt_b_i32_vec_filter_sel", []any{
		[]any{alSym("v"), alSym("val")},
		[]any{alSym("sel"), alSym("val")},
		[]any{alSym("mn_v"), alSym("val")},
		[]any{alSym("mx_v"), alSym("val")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("$x9"), []any{
		alSym("wv"),
		[]any{alSym("val->i64"), alSym("v")},
		alSym("ws"),
		[]any{alSym("val->i64"), alSym("sel")},
		alSym("wmn"),
		[]any{alSym("val->i64"), alSym("mn_v")},
		alSym("wmx"),
		[]any{alSym("val->i64"), alSym("mx_v")},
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
				184,
			},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("wv")},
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
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wmn"), 7}, 0},
			[]any{alSym("!="), []any{alSym("and"), alSym("wmx"), 7}, 0},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
	}, []any{
		alSym("$x9"),
		[]any{
			alSym("vn"),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, 3},
			alSym("sn"),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 3},
			alSym("mn"),
			[]any{alSym("sar"), alSym("wmn"), 3},
			alSym("mx"),
			[]any{alSym("sar"), alSym("wmx"), 3},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
			[]any{
				alSym("call-void"),
				"rt_w1d_sb_charge",
				[]any{alSym("+"), 1, []any{alSym("shr"), alSym("sn"), 5}},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("=="), alSym("sn"), 0},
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
				[]any{alSym("<="), alSym("sn"), 4096},
				[]any{
					alSym("let*"),
					[]any{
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
						[]any{alSym("$x2"), alSym("j"), 0, alSym("k"), 0},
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
								alSym("$x9"),
								[]any{
									alSym("x"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("r"), 4, 0},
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
									alSym("$x23"),
									alSym("k"),
									[]any{
										alSym("select"),
										[]any{alSym("u<="), []any{alSym("-"), alSym("x"), alSym("mn")}, alSym("span")},
										1,
										0,
									},
								},
								[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
							},
						},
					},
					[]any{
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
					},
				},
				[]any{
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
						[]any{alSym("$x2"), alSym("j"), 0, alSym("k_tot"), 0},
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
								alSym("$x23"),
								alSym("k_tot"),
								[]any{
									alSym("select"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("vp0"), alSym("r"), 4, 0},
											},
											alSym("mn"),
										},
										alSym("span"),
									},
									1,
									0,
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
								alSym("$x2"),
								alSym("totb"),
								[]any{
									alSym("and"),
									[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("k_tot"), 2}}, 7},
									-8,
								},
								alSym("p"),
								[]any{alSym("call"), "rt_alloc", alSym("totb")},
							},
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
							alSym("$x3"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 184},
							8,
							alSym("k_tot"),
						},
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
								alSym("$x8"),
								[]any{
									alSym("r"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("sp"), alSym("j"), 4, 0},
									},
									alSym("x"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("r"), 4, 0},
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
									alSym("$x23"),
									alSym("k"),
									[]any{
										alSym("select"),
										[]any{alSym("u<="), []any{alSym("-"), alSym("x"), alSym("mn")}, alSym("span")},
										1,
										0,
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("k"), alSym("k_tot")}, []any{alSym("break")}},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
	}}}, []any{
		alSym("routine"),
		"rt_b_f64_vec_dot_sel",
		[]any{
			[]any{alSym("a"), alSym("val")},
			[]any{alSym("b"), alSym("val")},
			[]any{alSym("sel"), alSym("val")},
		},
		alSym("val"),
		[]any{
			alSym("$x9"),
			[]any{
				alSym("wa"),
				[]any{alSym("val->i64"), alSym("a")},
				alSym("wb"),
				[]any{alSym("val->i64"), alSym("b")},
				alSym("ws"),
				[]any{alSym("val->i64"), alSym("sel")},
			},
			[]any{
				alSym("$x16"),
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
						56,
					},
				},
				"rt_w1d_err_not_f64v_val",
				alSym("wa"),
			},
			[]any{
				alSym("$x16"),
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
						56,
					},
				},
				"rt_w1d_err_not_f64v_val",
				alSym("wb"),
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
				alSym("$x9"),
				[]any{
					alSym("na"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 3},
					alSym("nb"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 3},
					alSym("sn"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 3},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("sn"), 5}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), 11}}},
						[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wb"), 11}}},
						[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 11}}},
						[]any{
							alSym("$x2"),
							alSym("lim"),
							[]any{alSym("select"), []any{alSym("<"), alSym("na"), alSym("nb")}, alSym("na"), alSym("nb")},
							alSym("j"),
							0,
						},
						[]any{alSym("acc"), alSym("f64"), 0.0},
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
								[]any{alSym("u>="), alSym("r"), alSym("lim")},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{alSym("set!"), alSym("acc"), []any{83, alSym("acc"), alSym("r")}},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
					},
					[]any{alSym("tailcall"), "rt_f64_box", alSym("acc")},
				},
			},
		},
	}}
}

// Compact Group E bytes, vector, and SIMD routines (part 18).
// local
func xaAirRtW1dBgrp18() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_i32_mask_range_run",
			[]any{
				[]any{alSym("vp"), alSym("ptr")},
				[]any{alSym("dp"), alSym("ptr")},
				[]any{alSym("$x7"), alSym("lo"), alSym("hi"), alSym("mn"), alSym("mx")},
				[]any{alSym("res"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("cnt"),
					[]any{alSym("-"), alSym("hi"), alSym("lo")},
					alSym("nb"),
					[]any{alSym("shr"), []any{alSym("+"), alSym("cnt"), 7}, 3},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("cnt"), 0},
						[]any{alSym(">"), alSym("mn"), alSym("mx")},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nb"), 0},
						[]any{alSym("memset"), alSym("dp"), []any{alSym("trunc"), alSym("i8"), 0}, alSym("nb")},
					},
					[]any{alSym("ret"), alSym("res")},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("$x11"),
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
								alSym("call-void"),
								"rt_w1x_i32_mask_range_avx",
								alSym("vp"),
								alSym("dp"),
								alSym("lo"),
								alSym("hi"),
								alSym("mn"),
								alSym("mx"),
							},
							[]any{alSym("ret"), alSym("res")},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("call-void"),
							"rt_w1x_i32_mask_range_avx",
							alSym("vp"),
							alSym("dp"),
							alSym("lo"),
							alSym("hi"),
							alSym("mn"),
							alSym("mx"),
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("span"),
						[]any{alSym("-"), alSym("mx"), alSym("mn")},
						alSym("bi"),
						0,
						alSym("off"),
						0,
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("off"), alSym("cnt")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("b"),
								0,
								alSym("bit"),
								0,
								alSym("lim"),
								[]any{
									alSym("select"),
									[]any{alSym("<"), []any{alSym("+"), alSym("off"), 8}, alSym("cnt")},
									[]any{alSym("+"), alSym("off"), 8},
									alSym("cnt"),
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), []any{alSym("+"), alSym("off"), alSym("bit")}, alSym("lim")},
								[]any{
									alSym("if"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{
													alSym("loadx"),
													alSym("i32"),
													alSym("vp"),
													[]any{alSym("+"), alSym("lo"), []any{alSym("+"), alSym("off"), alSym("bit")}},
													4,
													0,
												},
											},
											alSym("mn"),
										},
										alSym("span"),
									},
									[]any{
										alSym("set!"),
										alSym("b"),
										[]any{alSym("or"), alSym("b"), []any{alSym("shl"), 1, alSym("bit")}},
									},
								},
								[]any{alSym("set!"), alSym("bit"), []any{alSym("+"), alSym("bit"), 1}},
							},
							[]any{
								alSym("storex"),
								alSym("i8"),
								alSym("dp"),
								alSym("bi"),
								1,
								0,
								[]any{alSym("trunc"), alSym("i8"), alSym("b")},
							},
							[]any{alSym("set!"), alSym("bi"), []any{alSym("+"), alSym("bi"), 1}},
							[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
						},
					},
					[]any{alSym("ret"), alSym("res")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i32_mask_range_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("lo"), alSym("i64")},
				[]any{alSym("hi"), alSym("i64")},
				[]any{alSym("mn"), alSym("i64")},
				[]any{alSym("mx"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("call-void"),
					"rt_w1d_sb_charge",
					[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("-"), alSym("hi"), alSym("lo")}, 5}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("totb"),
						[]any{alSym("and"), []any{alSym("+"), alSym("nb"), 23}, -8},
						alSym("p"),
						[]any{alSym("call"), "rt_alloc", alSym("totb")},
					},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("$x3"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
					8,
					alSym("nb"),
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("nb"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), []any{alSym("-"), alSym("totb"), 8}}},
						0,
						0,
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_i32_mask_range_run",
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11}},
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
					alSym("lo"),
					alSym("hi"),
					alSym("mn"),
					alSym("mx"),
					[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_mask_range",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("lo_v"), alSym("val")},
				[]any{alSym("hi_v"), alSym("val")},
				[]any{alSym("mn_v"), alSym("val")},
				[]any{alSym("mx_v"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wv"),
					[]any{alSym("val->i64"), alSym("v")},
					alSym("wlo"),
					[]any{alSym("val->i64"), alSym("lo_v")},
					alSym("whi"),
					[]any{alSym("val->i64"), alSym("hi_v")},
					alSym("wmn"),
					[]any{alSym("val->i64"), alSym("mn_v")},
					alSym("wmx"),
					[]any{alSym("val->i64"), alSym("mx_v")},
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
							184,
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_i32v_val", alSym("wv")},
				},
				[]any{
					alSym("$x12"),
					[]any{
						alSym("and"),
						[]any{
							alSym("or"),
							[]any{alSym("or"), alSym("wlo"), alSym("whi")},
							[]any{alSym("or"), alSym("wmn"), alSym("wmx")},
						},
						7,
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("n"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, 3},
						alSym("lo"),
						[]any{alSym("sar"), alSym("wlo"), 3},
						alSym("hi"),
						[]any{alSym("sar"), alSym("whi"), 3},
						alSym("mn"),
						[]any{alSym("sar"), alSym("wmn"), 3},
						alSym("mx"),
						[]any{alSym("sar"), alSym("wmx"), 3},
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
						alSym("$x8"),
						[]any{
							alSym("nb"),
							[]any{alSym("shr"), []any{alSym("+"), []any{alSym("-"), alSym("hi"), alSym("lo")}, 7}, 3},
							alSym("totb"),
							[]any{alSym("and"), []any{alSym("+"), alSym("nb"), 23}, -8},
							alSym("cur"),
							[]any{alSym("hp-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("cur"), alSym("totb")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("u<"), alSym("totb"), 262144},
								[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
								[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
								[]any{alSym("hp-set"), alSym("nxt")},
								[]any{
									alSym("$x3"),
									alSym("pp"),
									0,
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
									8,
									alSym("nb"),
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("nb"), 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_i32_mask_range_run",
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wv"), 11}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}},
									alSym("lo"),
									alSym("hi"),
									alSym("mn"),
									alSym("mx"),
									[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
								},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_i32_mask_range_slow",
							alSym("v"),
							alSym("lo"),
							alSym("hi"),
							alSym("mn"),
							alSym("mx"),
							alSym("nb"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_mask_range",
			10,
			[]any{
				[]any{alSym("vp"), alSym("ptr")},
				[]any{alSym("mp"), alSym("ptr")},
				[]any{alSym("dp"), alSym("ptr")},
				[]any{alSym("lo"), alSym("i64")},
				[]any{alSym("vn"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("mn"), alSym("f64")},
				[]any{alSym("mx"), alSym("f64")},
			},
			[]any{
				alSym("tailcall"),
				"rt_w1x_f64_mask_range_avx",
				alSym("vp"),
				alSym("mp"),
				alSym("dp"),
				alSym("lo"),
				alSym("vn"),
				alSym("nb"),
				alSym("mn"),
				alSym("mx"),
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("x"),
						alSym("f64"),
						[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
					},
					[]any{
						alSym("ok"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("select"), []any{alSym("f>="), alSym("x"), alSym("mn")}, 1, 0},
							[]any{alSym("select"), []any{alSym("f<="), alSym("x"), alSym("mx")}, 1, 0},
						},
					},
				},
				[]any{alSym("set!"), alSym("ow"), []any{alSym("$x20"), alSym("ow"), alSym("ok"), alSym("tz")}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("x"),
						alSym("f64"),
						[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
					},
				},
				[]any{
					alSym("set!"),
					alSym("ob"),
					[]any{
						alSym("$x20"),
						alSym("ob"),
						[]any{
							alSym("and"),
							[]any{alSym("select"), []any{alSym("f>="), alSym("x"), alSym("mn")}, 1, 0},
							[]any{alSym("select"), []any{alSym("f<="), alSym("x"), alSym("mx")}, 1, 0},
						},
						alSym("tz"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_mask_lt",
			10,
			[]any{
				[]any{alSym("vp"), alSym("ptr")},
				[]any{alSym("mp"), alSym("ptr")},
				[]any{alSym("dp"), alSym("ptr")},
				[]any{alSym("lo"), alSym("i64")},
				[]any{alSym("vn"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("mx"), alSym("f64")},
			},
			[]any{
				alSym("tailcall"),
				"rt_w1x_f64_mask_lt_avx",
				alSym("vp"),
				alSym("mp"),
				alSym("dp"),
				alSym("lo"),
				alSym("vn"),
				alSym("nb"),
				alSym("mx"),
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ok"),
					[]any{
						alSym("select"),
						[]any{
							alSym("f<"),
							[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
							alSym("mx"),
						},
						1,
						0,
					},
				},
				[]any{alSym("set!"), alSym("ow"), []any{alSym("$x20"), alSym("ow"), alSym("ok"), alSym("tz")}},
			},
			[]any{
				alSym("set!"),
				alSym("ob"),
				[]any{
					alSym("$x20"),
					alSym("ob"),
					[]any{
						alSym("select"),
						[]any{
							alSym("f<"),
							[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
							alSym("mx"),
						},
						1,
						0,
					},
					alSym("tz"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_mask_gt",
			10,
			[]any{
				[]any{alSym("vp"), alSym("ptr")},
				[]any{alSym("mp"), alSym("ptr")},
				[]any{alSym("dp"), alSym("ptr")},
				[]any{alSym("lo"), alSym("i64")},
				[]any{alSym("vn"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("mn"), alSym("f64")},
			},
			[]any{
				alSym("tailcall"),
				"rt_w1x_f64_mask_gt_avx",
				alSym("vp"),
				alSym("mp"),
				alSym("dp"),
				alSym("lo"),
				alSym("vn"),
				alSym("nb"),
				alSym("mn"),
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ok"),
					[]any{
						alSym("select"),
						[]any{
							alSym("f>"),
							[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
							alSym("mn"),
						},
						1,
						0,
					},
				},
				[]any{alSym("set!"), alSym("ow"), []any{alSym("$x20"), alSym("ow"), alSym("ok"), alSym("tz")}},
			},
			[]any{
				alSym("set!"),
				alSym("ob"),
				[]any{
					alSym("$x20"),
					alSym("ob"),
					[]any{
						alSym("select"),
						[]any{
							alSym("f>"),
							[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
							alSym("mn"),
						},
						1,
						0,
					},
					alSym("tz"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_mask_filter_slow",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("mask"), alSym("val")},
				[]any{alSym("lo"), alSym("i64")},
				[]any{alSym("vn"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("mn"), alSym("f64")},
				[]any{alSym("mx"), alSym("f64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), 1, alSym("nb")}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("totb"),
						[]any{alSym("and"), []any{alSym("+"), alSym("nb"), 23}, -8},
						alSym("p"),
						[]any{alSym("call"), "rt_alloc", alSym("totb")},
					},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{
						alSym("vp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11}},
					},
					[]any{
						alSym("mp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("mask")}, 11}},
					},
					[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
				},
				[]any{
					alSym("$x3"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
					8,
					alSym("nb"),
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("nb"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), []any{alSym("-"), alSym("totb"), 8}}},
						0,
						0,
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 0},
					[]any{
						alSym("call-void"),
						"rt_w1d_f64_mask_range",
						alSym("vp"),
						alSym("mp"),
						alSym("dp"),
						alSym("lo"),
						alSym("vn"),
						alSym("nb"),
						alSym("mn"),
						alSym("mx"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 1},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_mask_lt",
							alSym("vp"),
							alSym("mp"),
							alSym("dp"),
							alSym("lo"),
							alSym("vn"),
							alSym("nb"),
							alSym("mx"),
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_mask_gt",
							alSym("vp"),
							alSym("mp"),
							alSym("dp"),
							alSym("lo"),
							alSym("vn"),
							alSym("nb"),
							alSym("mn"),
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 19).
// local
func xaAirRtW1dBgrp19() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_mask_filter",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("mask"), alSym("val")},
				[]any{alSym("lo_v"), alSym("val")},
				[]any{alSym("op_v"), alSym("val")},
				[]any{alSym("mn_v"), alSym("val")},
				[]any{alSym("mx_v"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wv"),
					[]any{alSym("val->i64"), alSym("v")},
					alSym("wm"),
					[]any{alSym("val->i64"), alSym("mask")},
					alSym("wlo"),
					[]any{alSym("val->i64"), alSym("lo_v")},
					alSym("wop"),
					[]any{alSym("val->i64"), alSym("op_v")},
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
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wm")}, -5},
								248,
							},
							248,
						},
					},
					"rt_w1d_err_not_u8v_val",
					alSym("wm"),
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), []any{alSym("or"), alSym("wlo"), alSym("wop")}, 7},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("mn"), alSym("f64"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("mn_v")}},
						[]any{alSym("mx"), alSym("f64"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("mx_v")}},
						[]any{
							alSym("$x2"),
							alSym("vn"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wv")}, 3},
							alSym("nb"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wm")}, 3},
							alSym("lo"),
							[]any{alSym("sar"), alSym("wlo"), 3},
							alSym("op"),
							[]any{alSym("sar"), alSym("wop"), 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("lo"), 0},
							[]any{alSym(">"), alSym("lo"), alSym("vn")},
							[]any{alSym("<"), alSym("op"), 0},
							[]any{alSym(">"), alSym("op"), 2},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("totb"),
							[]any{alSym("and"), []any{alSym("+"), alSym("nb"), 23}, -8},
							alSym("cur"),
							[]any{alSym("hp-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("cur"), alSym("totb")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("u<"), alSym("totb"), 262144},
								[]any{alSym("u>="), alSym("nxt"), alSym("cur")},
								[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
									[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wv"), 11}}},
									[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wm"), 11}}},
									[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}}},
								},
								[]any{alSym("hp-set"), alSym("nxt")},
								[]any{
									alSym("$x3"),
									alSym("pp"),
									0,
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
									8,
									alSym("nb"),
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("nb"), 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("op"), 0},
									[]any{
										alSym("call-void"),
										"rt_w1d_f64_mask_range",
										alSym("vp"),
										alSym("mp"),
										alSym("dp"),
										alSym("lo"),
										alSym("vn"),
										alSym("nb"),
										alSym("mn"),
										alSym("mx"),
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("op"), 1},
										[]any{
											alSym("call-void"),
											"rt_w1d_f64_mask_lt",
											alSym("vp"),
											alSym("mp"),
											alSym("dp"),
											alSym("lo"),
											alSym("vn"),
											alSym("nb"),
											alSym("mx"),
										},
										[]any{
											alSym("call-void"),
											"rt_w1d_f64_mask_gt",
											alSym("vp"),
											alSym("mp"),
											alSym("dp"),
											alSym("lo"),
											alSym("vn"),
											alSym("nb"),
											alSym("mn"),
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_f64_mask_filter_slow",
							alSym("v"),
							alSym("mask"),
							alSym("lo"),
							alSym("vn"),
							alSym("nb"),
							alSym("op"),
							alSym("mn"),
							alSym("mx"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_mask_dot",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("mask"), alSym("val")},
				[]any{alSym("lo_v"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wa"),
					[]any{alSym("val->i64"), alSym("a")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("b")},
					alSym("wm"),
					[]any{alSym("val->i64"), alSym("mask")},
					alSym("wlo"),
					[]any{alSym("val->i64"), alSym("lo_v")},
				},
				[]any{
					alSym("$x16"),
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
							56,
						},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, -5},
								248,
							},
							56,
						},
					},
					"rt_w1d_err_not_f64v_val",
					alSym("wa"),
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wm")}, -5},
								248,
							},
							248,
						},
					},
					"rt_w1d_err_not_u8v_val",
					alSym("wm"),
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wlo"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("na"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 3},
						alSym("nb_v"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 3},
						alSym("nb"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wm")}, 3},
						alSym("lo"),
						[]any{alSym("sar"), alSym("wlo"), 3},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("lo"), 0},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), 1, alSym("nb")}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), 11}}},
							[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wb"), 11}}},
							[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wm"), 11}}},
							[]any{
								alSym("$x2"),
								alSym("lim"),
								[]any{
									alSym("select"),
									[]any{alSym("<"), alSym("na"), alSym("nb_v")},
									alSym("na"),
									alSym("nb_v"),
								},
								alSym("nb8"),
								[]any{alSym("and"), alSym("nb"), -8},
								alSym("bi"),
								0,
							},
							[]any{alSym("acc"), alSym("f64"), 0.0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("<="), alSym("lo"), alSym("lim")},
								[]any{
									alSym("<="),
									[]any{alSym("shl"), alSym("nb8"), 3},
									[]any{alSym("-"), alSym("lim"), alSym("lo")},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("acc0"), alSym("f64"), 0.0}, []any{alSym("acc1"), alSym("f64"), 0.0}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("bi"), alSym("nb8")},
									[]any{
										alSym("$x9"),
										[]any{
											alSym("mw"),
											[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("ptr->i64"), alSym("mp")}, alSym("bi")}, 0},
										},
										[]any{
											alSym("$x12"),
											alSym("mw"),
											[]any{
												alSym("$x9"),
												[]any{alSym("base"), []any{alSym("+"), alSym("lo"), []any{alSym("shl"), alSym("bi"), 3}}},
												[]any{
													alSym("while"),
													[]any{alSym("!="), alSym("mw"), 0},
													[]any{
														alSym("$x8"),
														[]any{
															alSym("tz0"),
															[]any{alSym("ctz"), alSym("mw")},
															alSym("m1"),
															[]any{alSym("and"), alSym("mw"), []any{alSym("-"), alSym("mw"), 1}},
															alSym("i0"),
															[]any{alSym("+"), alSym("base"), alSym("tz0")},
														},
														[]any{alSym("set!"), alSym("acc0"), []any{83, alSym("acc0"), alSym("i0")}},
														[]any{alSym("$x13"), alSym("m1"), []any{alSym("break")}},
														[]any{
															alSym("$x8"),
															[]any{
																alSym("tz1"),
																[]any{alSym("ctz"), alSym("m1")},
																alSym("i1"),
																[]any{alSym("+"), alSym("base"), alSym("tz1")},
															},
															[]any{
																alSym("$x10"),
																alSym("acc1"),
																[]any{83, alSym("acc1"), alSym("i1")},
																alSym("mw"),
																[]any{alSym("and"), alSym("m1"), []any{alSym("-"), alSym("m1"), 1}},
															},
														},
													},
												},
											},
										},
									},
									[]any{alSym("$x23"), alSym("bi"), 8},
								},
								[]any{alSym("set!"), alSym("acc"), []any{alSym("fadd"), alSym("acc0"), alSym("acc1")}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("bi"), alSym("nb8")},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("mw"),
										[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("ptr->i64"), alSym("mp")}, alSym("bi")}, 0},
									},
									[]any{
										alSym("$x12"),
										alSym("mw"),
										[]any{
											alSym("$x9"),
											[]any{alSym("base"), []any{alSym("+"), alSym("lo"), []any{alSym("shl"), alSym("bi"), 3}}},
											[]any{
												alSym("while"),
												[]any{alSym("!="), alSym("mw"), 0},
												[]any{
													alSym("$x8"),
													[]any{
														alSym("tz"),
														[]any{alSym("ctz"), alSym("mw")},
														alSym("idx"),
														[]any{alSym("+"), alSym("base"), alSym("tz")},
													},
													[]any{
														alSym("if"),
														[]any{alSym("u>="), alSym("idx"), alSym("lim")},
														[]any{alSym("tailcall"), "rt_prim_oob_val"},
													},
													[]any{
														alSym("$x10"),
														alSym("acc"),
														[]any{83, alSym("acc"), alSym("idx")},
														alSym("mw"),
														[]any{alSym("and"), alSym("mw"), []any{alSym("-"), alSym("mw"), 1}},
													},
												},
											},
										},
									},
								},
								[]any{alSym("$x23"), alSym("bi"), 8},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("bi"), alSym("nb")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("mb"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i8"), alSym("mp"), alSym("bi"), 1, 0},
										},
									},
								},
								[]any{
									alSym("$x12"),
									alSym("mb"),
									[]any{
										alSym("$x9"),
										[]any{alSym("base"), []any{alSym("+"), alSym("lo"), []any{alSym("shl"), alSym("bi"), 3}}},
										[]any{
											alSym("while"),
											[]any{alSym("!="), alSym("mb"), 0},
											[]any{
												alSym("$x8"),
												[]any{
													alSym("tz"),
													[]any{alSym("ctz"), alSym("mb")},
													alSym("idx"),
													[]any{alSym("+"), alSym("base"), alSym("tz")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("u>="), alSym("idx"), alSym("lim")},
													[]any{alSym("tailcall"), "rt_prim_oob_val"},
												},
												[]any{
													alSym("$x10"),
													alSym("acc"),
													[]any{83, alSym("acc"), alSym("idx")},
													alSym("mb"),
													[]any{alSym("and"), alSym("mb"), []any{alSym("-"), alSym("mb"), 1}},
												},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("bi"), []any{alSym("+"), alSym("bi"), 1}},
						},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("acc")},
					},
				},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 20).
// local
func xaAirRtW1dBgrp20() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f32_dot32_sc",
			[]any{
				[]any{alSym("qp"), alSym("i64")},
				[]any{alSym("rp"), alSym("i64")},
				[]any{alSym("dim"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("acc"), alSym("ptr"), []any{alSym("alloca"), 128}},
					[]any{alSym("pq"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("qp")}},
					[]any{alSym("pr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("rp")}},
					[]any{
						alSym("$x2"),
						alSym("lim16"),
						[]any{alSym("and"), alSym("dim"), -16},
						alSym("j"),
						0,
						alSym("k"),
						0,
					},
					[]any{alSym("d"), alSym("f64"), []any{alSym("f"), 0.0}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), 16},
					[]any{alSym("storex"), alSym("f64"), alSym("acc"), alSym("j"), 8, 0, []any{alSym("f"), 0.0}},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("lim16")},
					[]any{alSym("set!"), alSym("j"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), 16},
						[]any{
							alSym("storex"),
							alSym("f64"),
							alSym("acc"),
							alSym("j"),
							8,
							0,
							[]any{
								alSym("f32->f64"),
								[]any{
									alSym("f64->f32"),
									[]any{
										alSym("fma"),
										[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("pq"), alSym("j"), 4, 0}},
										[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("pr"), alSym("j"), 4, 0}},
										[]any{alSym("loadx"), alSym("f64"), alSym("acc"), alSym("j"), 8, 0},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
					[]any{
						alSym("$x10"),
						alSym("pq"),
						[]any{alSym("ptr+"), alSym("pq"), 64},
						alSym("pr"),
						[]any{alSym("ptr+"), alSym("pr"), 64},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("dim")},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("j"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), 8},
							[]any{
								alSym("storex"),
								alSym("f64"),
								alSym("acc"),
								alSym("j"),
								8,
								0,
								[]any{
									alSym("f32->f64"),
									[]any{
										alSym("f64->f32"),
										[]any{
											alSym("fma"),
											[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("pq"), alSym("j"), 4, 0}},
											[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("pr"), alSym("j"), 4, 0}},
											[]any{alSym("loadx"), alSym("f64"), alSym("acc"), alSym("j"), 8, 0},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
						[]any{
							alSym("$x10"),
							alSym("pq"),
							[]any{alSym("ptr+"), alSym("pq"), 32},
							alSym("pr"),
							[]any{alSym("ptr+"), alSym("pr"), 32},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
					},
				},
				[]any{alSym("set!"), alSym("j"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), 8},
					[]any{
						alSym("storex"),
						alSym("f64"),
						alSym("acc"),
						alSym("j"),
						8,
						0,
						[]any{
							alSym("f32->f64"),
							[]any{
								alSym("f64->f32"),
								[]any{
									alSym("fadd"),
									[]any{alSym("loadx"), alSym("f64"), alSym("acc"), alSym("j"), 8, 0},
									[]any{alSym("loadx"), alSym("f64"), alSym("acc"), alSym("j"), 8, 64},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
				},
				[]any{
					alSym("set!"),
					alSym("d"),
					[]any{
						alSym("fadd"),
						[]any{
							alSym("fadd"),
							[]any{
								alSym("fadd"),
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 0},
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 32},
							},
							[]any{
								alSym("fadd"),
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 16},
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 48},
							},
						},
						[]any{
							alSym("fadd"),
							[]any{
								alSym("fadd"),
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 8},
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 40},
							},
							[]any{
								alSym("fadd"),
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 24},
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 56},
							},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("dim")},
					[]any{
						alSym("set!"),
						alSym("d"),
						[]any{
							alSym("fadd"),
							alSym("d"),
							[]any{
								alSym("fmul"),
								[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pq"), 0}},
								[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pr"), 0}},
							},
						},
					},
					[]any{alSym("set!"), alSym("pq"), []any{alSym("ptr+"), alSym("pq"), 4}},
					[]any{alSym("set!"), alSym("pr"), []any{alSym("ptr+"), alSym("pr"), 4}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{alSym("ret"), alSym("d")},
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 21).
// local
func xaAirRtW1dBgrp21() any {
	return []any{[]any{alSym("routine"), "rt_w1d_f32_dots", []any{
		[]any{alSym("qp"), alSym("i64")},
		[]any{alSym("fp"), alSym("i64")},
		[]any{alSym("dim"), alSym("i64")},
		[]any{alSym("rs"), alSym("i64")},
		[]any{alSym("idp"), alSym("i64")},
		[]any{alSym("start"), alSym("i64")},
		[]any{alSym("cnt"), alSym("i64")},
		[]any{alSym("op"), alSym("i64")},
	}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{alSym("impl"), []any{alSym("x86-64"), []any{
		alSym("$x9"),
		[]any{
			alSym("has"),
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
				0,
			},
			alSym("rb4"),
			[]any{alSym("shl"), alSym("rs"), 2},
			alSym("lim16"),
			[]any{alSym("and"), alSym("dim"), -16},
			alSym("i"),
			0,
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
			alSym("$x16"),
			[]any{alSym("=="), alSym("idp"), 0},
			"rt_w1d_f32_dots_seq_x64",
			alSym("qp"),
			[]any{alSym("+"), alSym("fp"), []any{alSym("*"), alSym("start"), alSym("rb4")}},
			alSym("dim"),
			alSym("rb4"),
			alSym("cnt"),
			alSym("op"),
		},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("i"), alSym("cnt")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("i1"),
						[]any{
							alSym("select"),
							[]any{alSym("<"), []any{alSym("+"), alSym("i"), 1}, alSym("cnt")},
							[]any{alSym("+"), alSym("i"), 1},
							alSym("i"),
						},
						alSym("i2"),
						[]any{
							alSym("select"),
							[]any{alSym("<"), []any{alSym("+"), alSym("i"), 2}, alSym("cnt")},
							[]any{alSym("+"), alSym("i"), 2},
							alSym("i1"),
						},
						alSym("i3"),
						[]any{
							alSym("select"),
							[]any{alSym("<"), []any{alSym("+"), alSym("i"), 3}, alSym("cnt")},
							[]any{alSym("+"), alSym("i"), 3},
							alSym("i2"),
						},
					},
					[]any{
						-72,
						alSym("r0"),
						alSym("i"),
						alSym("r1"),
						alSym("i1"),
						alSym("r2"),
						alSym("i2"),
						alSym("r3"),
						alSym("i3"),
					},
					[]any{
						-73,
						alSym("pa"),
						alSym("r0"),
						alSym("pb"),
						alSym("r1"),
						alSym("pc"),
						alSym("r2"),
						alSym("pd"),
						alSym("r3"),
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
					[]any{
						alSym("b0"),
						[]any{alSym("vec"), alSym("f32"), 8},
						[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 8}},
					},
					[]any{
						alSym("b1"),
						[]any{alSym("vec"), alSym("f32"), 8},
						[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 8}},
					},
					[]any{
						alSym("c0"),
						[]any{alSym("vec"), alSym("f32"), 8},
						[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 8}},
					},
					[]any{
						alSym("c1"),
						[]any{alSym("vec"), alSym("f32"), 8},
						[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 8}},
					},
					[]any{
						alSym("d0"),
						[]any{alSym("vec"), alSym("f32"), 8},
						[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 8}},
					},
					[]any{
						alSym("d1"),
						[]any{alSym("vec"), alSym("f32"), 8},
						[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 8}},
					},
					[]any{alSym("k"), alSym("i64"), 0},
					[]any{alSym("da"), alSym("f64"), []any{alSym("f"), 0.0}},
					[]any{alSym("db"), alSym("f64"), []any{alSym("f"), 0.0}},
					[]any{alSym("dc"), alSym("f64"), []any{alSym("f"), 0.0}},
					[]any{alSym("dd"), alSym("f64"), []any{alSym("f"), 0.0}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("lim16")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("q0"),
								[]any{alSym("vec"), alSym("f32"), 8},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("pq"), 0},
							},
							[]any{
								alSym("q1"),
								[]any{alSym("vec"), alSym("f32"), 8},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("pq"), 32},
							},
						},
						[]any{
							-53,
							alSym("a0"),
							alSym("a1"),
							alSym("pa"),
							alSym("b0"),
							alSym("b1"),
							alSym("pb"),
							alSym("c0"),
							alSym("c1"),
							alSym("pc"),
							alSym("d0"),
							alSym("d1"),
							alSym("pd"),
						},
					},
					[]any{
						alSym("$x10"),
						alSym("pq"),
						[]any{alSym("ptr+"), alSym("pq"), 64},
						alSym("pa"),
						[]any{alSym("ptr+"), alSym("pa"), 64},
						alSym("pb"),
						[]any{alSym("ptr+"), alSym("pb"), 64},
						alSym("pc"),
						[]any{alSym("ptr+"), alSym("pc"), 64},
						alSym("pd"),
						[]any{alSym("ptr+"), alSym("pd"), 64},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("dim")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("q0"),
								[]any{alSym("vec"), alSym("f32"), 8},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 8}, alSym("pq"), 0},
							},
						},
						[]any{
							-76,
							alSym("a0"),
							alSym("pa"),
							alSym("b0"),
							alSym("pb"),
							alSym("c0"),
							alSym("pc"),
							alSym("d0"),
							alSym("pd"),
						},
						[]any{
							alSym("$x10"),
							alSym("pq"),
							[]any{alSym("ptr+"), alSym("pq"), 32},
							alSym("pa"),
							[]any{alSym("ptr+"), alSym("pa"), 32},
							alSym("pb"),
							[]any{alSym("ptr+"), alSym("pb"), 32},
							alSym("pc"),
							[]any{alSym("ptr+"), alSym("pc"), 32},
							alSym("pd"),
							[]any{alSym("ptr+"), alSym("pd"), 32},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							-52,
							alSym("sa"),
							alSym("a0"),
							alSym("a1"),
							alSym("wa"),
							alSym("la"),
							alSym("ha"),
							alSym("sb"),
							alSym("b0"),
							alSym("b1"),
							alSym("wb"),
							alSym("lb"),
							alSym("hb"),
							alSym("sc"),
							alSym("c0"),
							alSym("c1"),
							alSym("wc"),
							alSym("lc"),
							alSym("hc"),
							alSym("sd"),
							alSym("d0"),
							alSym("d1"),
							alSym("wd"),
							alSym("ld"),
							alSym("hd"),
						},
					},
					[]any{alSym("vzeroupper")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hva"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vadd"), alSym("la"), alSym("ha")},
							},
							[]any{
								alSym("hvb"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vadd"), alSym("lb"), alSym("hb")},
							},
							[]any{
								alSym("hvc"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vadd"), alSym("lc"), alSym("hc")},
							},
							[]any{
								alSym("hvd"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vadd"), alSym("ld"), alSym("hd")},
							},
						},
						[]any{
							-74,
							alSym("da"),
							alSym("hva"),
							alSym("db"),
							alSym("hvb"),
							alSym("dc"),
							alSym("hvc"),
							alSym("dd"),
							alSym("hvd"),
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("dim")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("qv"),
								alSym("f64"),
								[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pq"), 0}},
							},
						},
						[]any{
							-67,
							alSym("da"),
							alSym("pa"),
							alSym("db"),
							alSym("pb"),
							alSym("dc"),
							alSym("pc"),
							alSym("dd"),
							alSym("pd"),
						},
					},
					[]any{
						alSym("$x10"),
						alSym("pq"),
						[]any{alSym("ptr+"), alSym("pq"), 4},
						alSym("pa"),
						[]any{alSym("ptr+"), alSym("pa"), 4},
						alSym("pb"),
						[]any{alSym("ptr+"), alSym("pb"), 4},
						alSym("pc"),
						[]any{alSym("ptr+"), alSym("pc"), 4},
						alSym("pd"),
						[]any{alSym("ptr+"), alSym("pd"), 4},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{
					alSym("storex"),
					alSym("f64"),
					[]any{alSym("i64->ptr"), alSym("op")},
					alSym("i3"),
					8,
					0,
					alSym("dd"),
				},
				[]any{
					alSym("storex"),
					alSym("f64"),
					[]any{alSym("i64->ptr"), alSym("op")},
					alSym("i2"),
					8,
					0,
					alSym("dc"),
				},
				[]any{
					alSym("storex"),
					alSym("f64"),
					[]any{alSym("i64->ptr"), alSym("op")},
					alSym("i1"),
					8,
					0,
					alSym("db"),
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
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
			},
		},
		[]any{alSym("ret")},
	}}, []any{104}, []any{
		alSym("aarch64"),
		[]any{
			alSym("$x9"),
			[]any{
				alSym("rb4"),
				[]any{alSym("shl"), alSym("rs"), 2},
				alSym("lim16"),
				[]any{alSym("and"), alSym("dim"), -16},
				alSym("i"),
				0,
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("cnt")},
				[]any{
					alSym("let*"),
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
						[]any{
							alSym("pa"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("fp"), []any{alSym("*"), alSym("r"), alSym("rb4")}},
							},
						},
						[]any{alSym("pq"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("qp")}},
						[]any{
							alSym("n0"),
							[]any{alSym("vec"), alSym("f32"), 4},
							[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 4}},
						},
						[]any{
							alSym("n1"),
							[]any{alSym("vec"), alSym("f32"), 4},
							[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 4}},
						},
						[]any{
							alSym("n2"),
							[]any{alSym("vec"), alSym("f32"), 4},
							[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 4}},
						},
						[]any{
							alSym("n3"),
							[]any{alSym("vec"), alSym("f32"), 4},
							[]any{alSym("vzero"), []any{alSym("vec"), alSym("f32"), 4}},
						},
						[]any{alSym("k"), alSym("i64"), 0},
						[]any{alSym("d"), alSym("f64"), []any{alSym("f"), 0.0}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("lim16")},
						[]any{-62, alSym("n0"), 0, alSym("n1"), 16, alSym("n2"), 32, alSym("n3"), 48},
						[]any{
							alSym("$x10"),
							alSym("pq"),
							[]any{alSym("ptr+"), alSym("pq"), 64},
							alSym("pa"),
							[]any{alSym("ptr+"), alSym("pa"), 64},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("dim")},
						[]any{
							alSym("progn"),
							[]any{-62, alSym("n0"), 0, alSym("n1"), 16},
							[]any{
								alSym("$x10"),
								alSym("pq"),
								[]any{alSym("ptr+"), alSym("pq"), 32},
								alSym("pa"),
								[]any{alSym("ptr+"), alSym("pa"), 32},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("lo"),
								[]any{alSym("vec"), alSym("f32"), 4},
								[]any{alSym("vadd"), alSym("n0"), alSym("n2")},
							},
							[]any{
								alSym("hi"),
								[]any{alSym("vec"), alSym("f32"), 4},
								[]any{alSym("vadd"), alSym("n1"), alSym("n3")},
							},
							[]any{
								alSym("w01"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{
									alSym("vadd"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vget"), []any{alSym("vec"), alSym("f32"), 2}, alSym("lo"), 0},
									},
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vget"), []any{alSym("vec"), alSym("f32"), 2}, alSym("hi"), 0},
									},
								},
							},
							[]any{
								alSym("w23"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{
									alSym("vadd"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vget"), []any{alSym("vec"), alSym("f32"), 2}, alSym("lo"), 1},
									},
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vget"), []any{alSym("vec"), alSym("f32"), 2}, alSym("hi"), 1},
									},
								},
							},
							[]any{
								alSym("h"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vadd"), alSym("w01"), alSym("w23")},
							},
						},
						[]any{-74, alSym("d"), alSym("h")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("dim")},
						[]any{
							alSym("$x10"),
							alSym("d"),
							[]any{
								alSym("fadd"),
								alSym("d"),
								[]any{
									alSym("fmul"),
									[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pq"), 0}},
									[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
								},
							},
							alSym("pq"),
							[]any{alSym("ptr+"), alSym("pq"), 4},
							alSym("pa"),
							[]any{alSym("ptr+"), alSym("pa"), 4},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{
						alSym("storex"),
						alSym("f64"),
						[]any{alSym("i64->ptr"), alSym("op")},
						alSym("i"),
						8,
						0,
						alSym("d"),
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
			[]any{alSym("ret")},
		},
	}, []any{
		alSym("portable"),
		[]any{
			alSym("$x9"),
			[]any{alSym("rb4"), []any{alSym("shl"), alSym("rs"), 2}, alSym("i"), 0},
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
	}}}}
}

// Compact Group E bytes, vector, and SIMD routines (part 22).
// local
func xaAirRtW1dBgrp22() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f32_dots_chk",
			[]any{
				[]any{alSym("q"), alSym("val")},
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("dim_v"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("out"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wq"),
					[]any{alSym("val->i64"), alSym("q")},
					alSym("wf"),
					[]any{alSym("val->i64"), alSym("fl")},
					alSym("wd"),
					[]any{alSym("val->i64"), alSym("dim_v")},
					alSym("wr"),
					[]any{alSym("val->i64"), alSym("rs_v")},
					alSym("wc"),
					[]any{alSym("val->i64"), alSym("cnt_v")},
					alSym("wo"),
					[]any{alSym("val->i64"), alSym("out")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wq"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wq")}, -5},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wq")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wf"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wf")}, -5},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wf")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wo")}, -5},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wo")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("$x12"),
					[]any{
						alSym("and"),
						[]any{alSym("or"), alSym("wd"), []any{alSym("or"), alSym("wr"), alSym("wc")}},
						7,
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("dim"),
						[]any{alSym("sar"), alSym("wd"), 3},
						alSym("rs"),
						[]any{alSym("sar"), alSym("wr"), 3},
						alSym("cnt"),
						[]any{alSym("sar"), alSym("wc"), 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("dim"), 0},
							[]any{
								alSym(">"),
								alSym("dim"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wq")}, 3},
							},
							[]any{alSym("<"), alSym("rs"), 0},
							[]any{
								alSym(">"),
								alSym("rs"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wf")}, 3},
							},
							[]any{alSym("<"), alSym("cnt"), 0},
							[]any{
								alSym(">"),
								alSym("cnt"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wo")}, 3},
							},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("*"), alSym("cnt"), []any{alSym("+"), alSym("dim"), 1}}},
						},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_dot_ids_chk",
			[]any{
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("dim_v"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("ids"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("ids")},
					alSym("wo"),
					[]any{alSym("val->i64"), alSym("off_v")},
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
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("wi")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("dim"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("dim_v")}, 3},
							alSym("rs"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("rs_v")}, 3},
							alSym("cnt"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
							alSym("off"),
							[]any{alSym("sar"), alSym("wo"), 3},
							alSym("flen"),
							[]any{alSym("$x6"), []any{alSym("val->i64"), alSym("fl")}, 3},
						},
						[]any{alSym("ip"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wi"), 11}}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("off"), 0},
							[]any{
								alSym(">"),
								alSym("off"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, 3},
							},
							[]any{
								alSym(">"),
								[]any{alSym("+"), alSym("off"), alSym("cnt")},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, 3},
							},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cnt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("id"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("loadx"),
											alSym("i32"),
											alSym("ip"),
											[]any{alSym("+"), alSym("off"), alSym("i")},
											4,
											0,
										},
									},
								},
							},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("id"), 0},
									[]any{alSym(">"), []any{alSym("$x22"), alSym("id"), alSym("rs"), alSym("dim")}, alSym("flen")},
								},
								[]any{alSym("call-void"), "rt_prim_oob"},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_dot_rows_chk",
			[]any{
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("dim_v"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("start_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("$x9"),
				[]any{alSym("ws"), []any{alSym("val->i64"), alSym("start_v")}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("dim"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("dim_v")}, 3},
						alSym("rs"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("rs_v")}, 3},
						alSym("cnt"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
						alSym("start"),
						[]any{alSym("sar"), alSym("ws"), 3},
						alSym("flen"),
						[]any{alSym("$x6"), []any{alSym("val->i64"), alSym("fl")}, 3},
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("start"), 0},
							[]any{alSym(">"), alSym("start"), alSym("flen")},
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("cnt"), 0},
								[]any{
									alSym(">"),
									[]any{
										alSym("$x22"),
										[]any{alSym("-"), []any{alSym("+"), alSym("start"), alSym("cnt")}, 1},
										alSym("rs"),
										alSym("dim"),
									},
									alSym("flen"),
								},
							},
						},
						[]any{alSym("call-void"), "rt_prim_oob"},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_dot_batch",
			12,
			[]any{
				[]any{alSym("q"), alSym("val")},
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("dim_v"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("ids"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("out"), alSym("val")},
			},
			[]any{
				alSym("call"),
				"rt_w1d_f32_dot_ids_chk",
				alSym("fl"),
				alSym("dim_v"),
				alSym("rs_v"),
				alSym("ids"),
				alSym("off_v"),
				alSym("cnt_v"),
			},
			[]any{
				alSym("+"),
				[]any{alSym("+"), []any{alSym("val->i64"), alSym("ids")}, 11},
				[]any{alSym("shl"), []any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3}, 2},
			},
			0,
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f32_vec_dot_batch",
			13,
			[]any{
				[]any{alSym("q"), alSym("val")},
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("dim_v"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("ids"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("out"), alSym("val")},
			},
			[]any{
				alSym("call"),
				"rt_w1d_f32_dot_ids_chk",
				alSym("fl"),
				alSym("dim_v"),
				alSym("rs_v"),
				alSym("ids"),
				alSym("off_v"),
				alSym("cnt_v"),
			},
			[]any{
				alSym("+"),
				[]any{alSym("+"), []any{alSym("val->i64"), alSym("ids")}, 11},
				[]any{alSym("shl"), []any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3}, 2},
			},
			0,
			[]any{
				alSym("tailcall"),
				"rt_b_f32_vec_dot_batch",
				alSym("q"),
				alSym("fl"),
				alSym("dim_v"),
				alSym("rs_v"),
				alSym("ids"),
				alSym("off_v"),
				alSym("cnt_v"),
				alSym("out"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_dot_rows",
			12,
			[]any{
				[]any{alSym("q"), alSym("val")},
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("dim_v"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("start_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("out"), alSym("val")},
			},
			[]any{
				alSym("call"),
				"rt_w1d_f32_dot_rows_chk",
				alSym("fl"),
				alSym("dim_v"),
				alSym("rs_v"),
				alSym("start_v"),
				alSym("cnt_v"),
			},
			0,
			[]any{alSym("sar"), []any{alSym("val->i64"), alSym("start_v")}, 3},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f32_vec_dot_rows",
			13,
			[]any{
				[]any{alSym("q"), alSym("val")},
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("dim_v"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("start_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("out"), alSym("val")},
			},
			[]any{
				alSym("call"),
				"rt_w1d_f32_dot_rows_chk",
				alSym("fl"),
				alSym("dim_v"),
				alSym("rs_v"),
				alSym("start_v"),
				alSym("cnt_v"),
			},
			0,
			[]any{alSym("sar"), []any{alSym("val->i64"), alSym("start_v")}, 3},
			[]any{
				alSym("tailcall"),
				"rt_b_f32_vec_dot_rows",
				alSym("q"),
				alSym("fl"),
				alSym("dim_v"),
				alSym("rs_v"),
				alSym("start_v"),
				alSym("cnt_v"),
				alSym("out"),
			},
		},
	}
}

// Compact Group E bytes, vector, and SIMD routines (part 23).
// local
func xaAirRtW1dBgrp23() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_dot_at",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("ao_v"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("bo_v"), alSym("val")},
				[]any{alSym("dim_v"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wa"),
					[]any{alSym("val->i64"), alSym("a")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("b")},
					alSym("wao"),
					[]any{alSym("val->i64"), alSym("ao_v")},
					alSym("wbo"),
					[]any{alSym("val->i64"), alSym("bo_v")},
					alSym("wd"),
					[]any{alSym("val->i64"), alSym("dim_v")},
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
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, -5},
								248,
							},
							88,
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f32v_val", alSym("wb")},
				},
				[]any{
					alSym("$x12"),
					[]any{
						alSym("and"),
						[]any{alSym("or"), alSym("wao"), []any{alSym("or"), alSym("wbo"), alSym("wd")}},
						7,
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("ao"),
						[]any{alSym("sar"), alSym("wao"), 3},
						alSym("bo"),
						[]any{alSym("sar"), alSym("wbo"), 3},
						alSym("dim"),
						[]any{alSym("sar"), alSym("wd"), 3},
						alSym("na"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 3},
						alSym("nb"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("ao"), alSym("na")},
							[]any{alSym("u>"), alSym("bo"), alSym("nb")},
							[]any{alSym("u>"), alSym("dim"), []any{alSym("-"), alSym("na"), alSym("ao")}},
							[]any{alSym("u>"), alSym("dim"), []any{alSym("-"), alSym("nb"), alSym("bo")}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("dim"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ys"), alSym("ptr"), []any{alSym("alloca"), 8}}},
						[]any{
							alSym("call-void"),
							"rt_w1d_f32_dots",
							[]any{alSym("+"), []any{alSym("+"), alSym("wa"), 11}, []any{alSym("shl"), alSym("ao"), 2}},
							[]any{alSym("+"), []any{alSym("+"), alSym("wb"), 11}, []any{alSym("shl"), alSym("bo"), 2}},
							alSym("dim"),
							alSym("dim"),
							0,
							0,
							1,
							[]any{alSym("ptr->i64"), alSym("ys")},
						},
						[]any{alSym("$x27"), []any{alSym("load"), alSym("f64"), alSym("ys"), 0}},
					},
				},
			},
		},
	}
}

// Compact SIMD mask-f64 routines (part 1).
// local
func xaAirRtW1dMgrp1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1x_f64_mask_range_avx",
			[]any{
				[]any{alSym("vp"), alSym("ptr")},
				[]any{alSym("mp"), alSym("ptr")},
				[]any{alSym("dp"), alSym("ptr")},
				[]any{alSym("lo"), alSym("i64")},
				[]any{alSym("vn"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("mn"), alSym("f64")},
				[]any{alSym("mx"), alSym("f64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						37,
						[]any{
							[]any{
								alSym("vmn"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 4}, alSym("mn")},
							},
							[]any{
								alSym("vmx"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 4}, alSym("mx")},
							},
						},
						[]any{
							[]any{alSym("m0"), alSym("i64"), []any{39, alSym("x0")}},
							[]any{alSym("m1"), alSym("i64"), []any{39, alSym("x1")}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("x"),
									alSym("f64"),
									[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
								},
							},
							[]any{
								alSym("set!"),
								alSym("ob"),
								[]any{
									alSym("$x20"),
									alSym("ob"),
									[]any{
										alSym("and"),
										[]any{alSym("select"), []any{alSym("f>="), alSym("x"), alSym("mn")}, 1, 0},
										[]any{alSym("select"), []any{alSym("f<="), alSym("x"), alSym("mx")}, 1, 0},
									},
									alSym("tz"),
								},
							},
						},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						36,
						[]any{
							[]any{
								alSym("vmn"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 2}, alSym("mn")},
							},
							[]any{
								alSym("vmx"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 2}, alSym("mx")},
							},
						},
						[]any{
							[]any{alSym("m0"), alSym("i64"), []any{39, alSym("x0")}},
							[]any{alSym("m1"), alSym("i64"), []any{39, alSym("x1")}},
							[]any{alSym("m2"), alSym("i64"), []any{39, alSym("x2")}},
							[]any{alSym("m3"), alSym("i64"), []any{39, alSym("x3")}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("x"),
									alSym("f64"),
									[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
								},
							},
							[]any{
								alSym("set!"),
								alSym("ob"),
								[]any{
									alSym("$x20"),
									alSym("ob"),
									[]any{
										alSym("and"),
										[]any{alSym("select"), []any{alSym("f>="), alSym("x"), alSym("mn")}, 1, 0},
										[]any{alSym("select"), []any{alSym("f<="), alSym("x"), alSym("mx")}, 1, 0},
									},
									alSym("tz"),
								},
							},
						},
					},
				},
				[]any{
					alSym("windows"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("bi"), alSym("i64"), 0}},
						[]any{
							38,
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("x"),
										alSym("f64"),
										[]any{alSym("loadx"), alSym("f64"), alSym("vp"), alSym("idx"), 8, 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("ob"),
									[]any{
										alSym("$x20"),
										alSym("ob"),
										[]any{
											alSym("and"),
											[]any{alSym("select"), []any{alSym("f>="), alSym("x"), alSym("mn")}, 1, 0},
											[]any{alSym("select"), []any{alSym("f<="), alSym("x"), alSym("mx")}, 1, 0},
										},
										alSym("tz"),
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
			"rt_w1x_f64_mask_lt_avx",
			11,
			[]any{alSym("vgt"), alSym("vth"), alSym("x0")},
			[]any{alSym("vgt"), alSym("vth"), alSym("x1")},
			[]any{alSym("vgt"), alSym("vth"), alSym("x2")},
			[]any{alSym("vgt"), alSym("vth"), alSym("x3")},
			alSym("f<"),
		},
		[]any{
			alSym("routine"),
			"rt_w1x_f64_mask_gt_avx",
			11,
			[]any{alSym("vgt"), alSym("x0"), alSym("vth")},
			[]any{alSym("vgt"), alSym("x1"), alSym("vth")},
			[]any{alSym("vgt"), alSym("x2"), alSym("vth")},
			[]any{alSym("vgt"), alSym("x3"), alSym("vth")},
			alSym("f>"),
		},
	}
}

// Combined numeric template table for w1_data_bytes routines (exported for lazy on-demand expansion).
func xaAirRtW1dBytesNtbl() any {
	return append(
		xaAirRtW1dBntmpl1(),
		append(
			xaAirRtW1dBntmpl2(),
			append(xaAirRtW1dBntmpl3(), append(xaAirRtW1dBntmpl4(), xaAirRtW1dBntmpl5())),
		),
	)
}

// Raw compact Group E bytes, typed-vector, and SIMD routine list.
// local
func xaAirRtW1dBgrpAll() any {
	return append(
		xaAirRtW1dBgrp1(),
		append(
			xaAirRtW1dBgrp2(),
			append(
				xaAirRtW1dBgrp3(),
				append(
					xaAirRtW1dBgrp4(),
					append(
						xaAirRtW1dBgrp5(),
						append(
							xaAirRtW1dBgrp6(),
							append(
								xaAirRtW1dBgrp7(),
								append(
									xaAirRtW1dBgrp8(),
									append(
										xaAirRtW1dBgrp9(),
										append(
											xaAirRtW1dBgrp10(),
											append(
												xaAirRtW1dBgrp11(),
												append(
													xaAirRtW1dBgrp12(),
													append(
														xaAirRtW1dBgrp13(),
														append(
															xaAirRtW1dBgrp14(),
															append(
																xaAirRtW1dBgrp15(),
																append(
																	xaAirRtW1dBgrp16(),
																	append(
																		xaAirRtW1dBgrp17(),
																		append(
																			xaAirRtW1dBgrp18(),
																			append(
																				xaAirRtW1dBgrp19(),
																				append(
																					xaAirRtW1dBgrp20(),
																					append(xaAirRtW1dBgrp21(), append(xaAirRtW1dBgrp22(), xaAirRtW1dBgrp23())),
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
			),
		),
	)
}

// Raw compacted SIMD f64 mask routines exported to xa-air-rt-w1d-x64-simd-routines-lazy.
func xaAirRtW1dSimdMaskF64Raw() any {
	return xaAirRtW1dMgrp1()
}

// SIMD f64 mask routines exported to xa-air-rt-w1d-routines.
func xaAirRtW1dSimdMaskF64() any {
	return xaAirRtW1nExpandList(xaAirRtW1dMgrp1(), xaAirRtW1dBytesNtbl(), xaAirRtW1nStmpl(), nil)
}

// Public export returning the Group E bytes, typed-vector, and SIMD routine bundle (eagerly expanded).
func xaAirRtW1dBytesRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW1dBgrpAll(), xaAirRtW1dBytesNtbl(), xaAirRtW1nStmpl(), nil)
}

// Lazy Group E bytes, typed-vector, and SIMD routines expanded on demand only when reachable.
func xaAirRtW1dBytesRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW1dBgrpAll(), alSym("w1d"), xaAirRtW1dBytesNtbl(), nil)
}

