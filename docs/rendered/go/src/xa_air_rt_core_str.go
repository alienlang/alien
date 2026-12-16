// [Alien pure view (go) | 20 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Core string and symbol routines rt_str_alloc_slow through rt_b_char_code_at (part 1 of 9 of xa-air-rt-core-str-routines).
// local
func xaAirRtCoreStrPart1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_str_alloc_slow",
			[]any{[]any{alSym("$x7"), alSym("nbytes"), alSym("totb")}},
			alSym("val"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("$x3"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
					8,
					alSym("nbytes"),
					[]any{alSym("-"), alSym("totb"), 8},
					0,
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_alloc",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("val"),
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("-"), alSym("nbytes"), 1}, 67108863},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("nbytes"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("nbytes"), 0},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
						[]any{alSym("tailcall"), "rt_err_str_big_val"},
					},
				},
			},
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
					alSym("$x16"),
					[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
					"rt_str_alloc_slow",
					alSym("nbytes"),
					alSym("totb"),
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
						alSym("nbytes"),
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_alloc_any",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("val"),
			[]any{
				alSym("$x16"),
				[]any{alSym("u<="), alSym("nbytes"), 67108864},
				"rt_str_alloc",
				alSym("nbytes"),
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("nbytes"), 536870888},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("tailcall"),
				"rt_str_alloc_slow",
				alSym("nbytes"),
				[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 24}, -8},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_length",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{alSym("tailcall"), "rt_err_not_str_val"},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("fix-word"),
						[]any{
							alSym("shl"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 6},
							3,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_char_code_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("s")},
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("idx")},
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
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("slen"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
							8,
						},
						alSym("i"),
						[]any{alSym("sar"), alSym("wi"), 3},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("slen")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("i"), 0},
							[]any{alSym(">="), alSym("i"), alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b"),
								alSym("i8"),
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
									[]any{alSym("+"), 16, alSym("i")},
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
	}
}

// Core string and symbol routines rt_str_append2 through rt_str_fill2 (part 2 of 9 of xa-air-rt-core-str-routines).
// local
func xaAirRtCoreStrPart2() any {
	return []any{[]any{alSym("routine"), "rt_str_append2", []any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}}, alSym("val"), []any{
		alSym("$x16"),
		[]any{
			alSym("or"),
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{
						alSym("or"),
						[]any{alSym("xor"), []any{alSym("val->i64"), alSym("a")}, 2},
						[]any{alSym("xor"), []any{alSym("val->i64"), alSym("b")}, 2},
					},
					7,
				},
				0,
			},
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		},
		"rt_str_append2_slow",
		alSym("a"),
		alSym("b"),
	}, []any{alSym("$x9"), []any{
		alSym("la"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("a")}},
			6,
		},
		alSym("lb"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
			6,
		},
	}, []any{alSym("if"), []any{alSym("=="), alSym("la"), 0}, []any{alSym("ret"), alSym("b")}}, []any{alSym("if"), []any{alSym("=="), alSym("lb"), 0}, []any{alSym("ret"), alSym("a")}}, []any{
		alSym("$x8"),
		[]any{
			alSym("n"),
			[]any{alSym("+"), alSym("la"), alSym("lb")},
			alSym("cur"),
			[]any{alSym("hp-get")},
			alSym("nxt"),
			[]any{alSym("+"), alSym("cur"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 24}, -8}},
		},
		[]any{
			alSym("$x16"),
			[]any{
				alSym("or"),
				[]any{alSym("u>"), alSym("n"), 67108864},
				[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
			},
			"rt_str_append2_slow",
			alSym("a"),
			alSym("b"),
		},
		[]any{alSym("hp-set"), alSym("nxt")},
		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
		[]any{
			alSym("$x3"),
			[]any{alSym("i64->ptr"), alSym("cur")},
			0,
			[]any{alSym("$x28"), []any{alSym("-"), alSym("nxt"), alSym("cur")}, 8, 16},
			8,
			alSym("n"),
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("u<="), alSym("la"), 16},
			[]any{
				alSym("if"),
				[]any{alSym("u<"), alSym("la"), 8},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("la"), 4},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("la"), 2},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("cur")},
							16,
							[]any{
								alSym("load"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("a")}},
								14,
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("cur")},
								16,
								[]any{
									alSym("load"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("a")}},
									14,
								},
							},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("la")}},
								14,
								[]any{
									alSym("load"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, alSym("la")}},
									12,
								},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("cur")},
							16,
							[]any{
								alSym("load"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("a")}},
								14,
							},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("la")}},
							12,
							[]any{
								alSym("load"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, alSym("la")}},
								10,
							},
						},
					},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("cur")},
						16,
						[]any{alSym("$x6"), []any{alSym("val->i64"), alSym("a")}, 14},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("la")}},
						8,
						[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, alSym("la")}, 6},
					},
				},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("db"), []any{alSym("+"), alSym("cur"), alSym("la")}},
				[]any{
					alSym("$x11"),
					[]any{alSym("u<="), alSym("lb"), 16},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("lb"), 8},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("lb"), 4},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("lb"), 2},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("db")},
									16,
									[]any{
										alSym("load"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
										14,
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), alSym("db")},
										16,
										[]any{
											alSym("load"),
											alSym("i16"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
											14,
										},
									},
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
										14,
										[]any{
											alSym("load"),
											alSym("i16"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}},
											12,
										},
									},
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("db")},
									16,
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
										14,
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
									12,
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}},
										10,
									},
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("db")},
								16,
								[]any{alSym("$x6"), []any{alSym("val->i64"), alSym("b")}, 14},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
								8,
								[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}, 6},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
				},
				[]any{
					alSym("tailcall"),
					"rt_str_fill_at",
					alSym("cur"),
					alSym("db"),
					[]any{alSym("val->i64"), alSym("b")},
					alSym("lb"),
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("u<="), alSym("lb"), 16},
			[]any{
				alSym("$x9"),
				[]any{alSym("db"), []any{alSym("+"), alSym("cur"), alSym("la")}},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("lb"), 8},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("lb"), 4},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("lb"), 2},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("db")},
								16,
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
									14,
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), alSym("db")},
									16,
									[]any{
										alSym("load"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
										14,
									},
								},
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
									14,
									[]any{
										alSym("load"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}},
										12,
									},
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("db")},
								16,
								[]any{
									alSym("load"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
									14,
								},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
								12,
								[]any{
									alSym("load"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}},
									10,
								},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("db")},
							16,
							[]any{alSym("$x6"), []any{alSym("val->i64"), alSym("b")}, 14},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
							8,
							[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}, 6},
						},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_str_fill_at",
					alSym("cur"),
					alSym("cur"),
					[]any{alSym("val->i64"), alSym("a")},
					alSym("la"),
				},
			},
		},
		[]any{
			alSym("tailcall"),
			"rt_str_fill2",
			alSym("cur"),
			[]any{alSym("val->i64"), alSym("a")},
			alSym("la"),
			[]any{alSym("val->i64"), alSym("b")},
			alSym("lb"),
		},
	}}}, []any{
		alSym("routine"),
		"rt_str_fill2",
		[]any{[]any{alSym("$x7"), alSym("dst"), alSym("wa"), alSym("la"), alSym("wb"), alSym("lb")}},
		alSym("val"),
		[]any{
			alSym("if"),
			[]any{alSym("u>="), alSym("la"), 64},
			[]any{
				alSym("memcpy"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), 16}},
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), 14}},
				alSym("la"),
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("off"), 8, alSym("lim"), []any{alSym("-"), alSym("la"), 8}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("dst")},
					16,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 14},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("la")}},
					8,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), alSym("la")}},
						6,
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("off"), alSym("lim")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("off")}},
						16,
						[]any{alSym("$x6"), []any{alSym("+"), alSym("wa"), alSym("off")}, 14},
					},
					[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
				},
			},
		},
		[]any{
			alSym("tailcall"),
			"rt_str_fill_at",
			alSym("dst"),
			[]any{alSym("+"), alSym("dst"), alSym("la")},
			alSym("wb"),
			alSym("lb"),
		},
	}}
}

// Core string and symbol routines rt_str_append2_slow through rt_str_append_fill (part 3 of 9 of xa-air-rt-core-str-routines).
// local
func xaAirRtCoreStrPart3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_str_append2_slow",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wa"),
					[]any{alSym("val->i64"), alSym("a")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("b")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("la"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
							8,
						},
						alSym("lb"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
							8,
						},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("=="), alSym("la"), 0},
						[]any{alSym("call-void"), "rt_sb_charge", 1},
						[]any{alSym("ret"), alSym("b")},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("=="), alSym("lb"), 0},
						[]any{alSym("call-void"), "rt_sb_charge", 1},
						[]any{alSym("ret"), alSym("a")},
					},
					[]any{
						alSym("call-void"),
						"rt_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("+"), alSym("la"), alSym("lb")}, 6}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_alloc", []any{alSym("+"), alSym("la"), alSym("lb")}},
							},
							[]any{
								alSym("$x2"),
								alSym("oo"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
								alSym("oa"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 2},
								alSym("ob"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 2},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("la"), 64},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("da"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}}},
									[]any{alSym("sa"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("oa"), 16}}},
									[]any{alSym("k"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("la")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("da"),
										alSym("k"),
										[]any{alSym("load"), alSym("i64"), alSym("sa"), alSym("k")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("la")},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("da"),
										alSym("k"),
										[]any{alSym("load"), alSym("i8"), alSym("sa"), alSym("k")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oa"), 16}},
								alSym("la"),
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("lb"), 64},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("db"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("la")}},
									},
									[]any{alSym("sb"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ob"), 16}}},
									[]any{alSym("k"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("lb")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("db"),
										alSym("k"),
										[]any{alSym("load"), alSym("i64"), alSym("sb"), alSym("k")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("lb")},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("db"),
										alSym("k"),
										[]any{alSym("load"), alSym("i8"), alSym("sb"), alSym("k")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("la")}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ob"), 16}},
								alSym("lb"),
							},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_append",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("val"),
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("tailcall"),
					"rt_variadic_string_append",
					[]any{nil},
					alSym("argc"),
					[]any{alSym("ptr->i64"), alSym("argv")},
				},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("tot"), 0, alSym("i"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ws"),
								alSym("i64"),
								[]any{alSym("val->i64"), []any{alSym("loadx"), alSym("val"), alSym("argv"), alSym("i"), 8, 0}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
							[]any{
								alSym("tailcall"),
								"rt_variadic_string_append",
								[]any{nil},
								alSym("argc"),
								[]any{alSym("ptr->i64"), alSym("argv")},
							},
						},
						[]any{
							alSym("$x23"),
							alSym("tot"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tot"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("cur"),
						[]any{alSym("hp-get")},
						alSym("nxt"),
						[]any{alSym("+"), alSym("cur"), []any{alSym("and"), []any{alSym("+"), alSym("tot"), 24}, -8}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("tot"), 67108864},
							[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
						},
						[]any{
							alSym("tailcall"),
							"rt_variadic_string_append",
							[]any{nil},
							alSym("argc"),
							[]any{alSym("ptr->i64"), alSym("argv")},
						},
					},
					[]any{alSym("hp-set"), alSym("nxt")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
					[]any{
						alSym("$x3"),
						[]any{alSym("i64->ptr"), alSym("cur")},
						0,
						[]any{alSym("$x28"), []any{alSym("-"), alSym("nxt"), alSym("cur")}, 8, 16},
						8,
						alSym("tot"),
					},
					[]any{
						alSym("tailcall"),
						"rt_str_append_fill",
						alSym("cur"),
						alSym("argc"),
						[]any{alSym("ptr->i64"), alSym("argv")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_append_fill",
			[]any{[]any{alSym("$x7"), alSym("dst"), alSym("argc"), alSym("argv")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("dw"), alSym("dst"), alSym("i"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ws"),
							[]any{
								alSym("val->i64"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
							},
							alSym("n"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
						[]any{
							alSym("$x12"),
							alSym("n"),
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("n"), 16},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("n"), 8},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("n"), 4},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("n"), 2},
												[]any{
													alSym("store"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), alSym("dw")},
													16,
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ws")}, 14},
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), alSym("dw")},
														16,
														[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("ws")}, 14},
													},
													[]any{
														alSym("store"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
														14,
														[]any{
															alSym("load"),
															alSym("i16"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("n")}},
															12,
														},
													},
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("dw")},
													16,
													[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ws")}, 14},
												},
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
													12,
													[]any{
														alSym("load"),
														alSym("i32"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("n")}},
														10,
													},
												},
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("dw")},
												16,
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 14},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
												8,
												[]any{alSym("$x6"), []any{alSym("+"), alSym("ws"), alSym("n")}, 6},
											},
										},
									},
									[]any{alSym("$x23"), alSym("dw"), alSym("n")},
								},
								[]any{
									alSym("$x9"),
									[]any{alSym("off"), 8, alSym("lim"), []any{alSym("-"), alSym("n"), 8}},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("dw")},
										16,
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 14},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
										8,
										[]any{alSym("$x6"), []any{alSym("+"), alSym("ws"), alSym("n")}, 6},
									},
									[]any{
										alSym("while"),
										[]any{alSym("u<"), alSym("off"), alSym("lim")},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("off")}},
											16,
											[]any{alSym("$x6"), []any{alSym("+"), alSym("ws"), alSym("off")}, 14},
										},
										[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
									},
									[]any{alSym("$x23"), alSym("dw"), []any{alSym("+"), alSym("lim"), 8}},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 2}}},
			},
		},
	}
}

// Core string and symbol routines rt_variadic_string_append through rt_str_join_fill0 (part 4 of 9 of xa-air-rt-core-str-routines).
// local
func xaAirRtCoreStrPart4() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_variadic_string_append",
			[]any{[]any{alSym("args"), alSym("val")}, []any{alSym("$x7"), alSym("argc"), alSym("argv")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_sb_charge", []any{alSym("+"), 1, alSym("argc")}},
			[]any{
				alSym("$x9"),
				[]any{alSym("av"), alSym("argv"), alSym("tot"), 0, alSym("i"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("s"),
								alSym("val"),
								[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("i")},
							},
							[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("argc"), 1030},
								[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_efs_sapp"}, alSym("ws")},
								[]any{alSym("call-void"), "rt_err_not_str"},
							},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("$x23"),
							alSym("tot"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tot"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("call-void"),
					"rt_sb_charge",
					[]any{
						alSym("shr"),
						[]any{alSym("if"), []any{alSym("u>"), alSym("tot"), 67108864}, 67108864, alSym("tot")},
						6,
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot")}},
						[]any{alSym("$x2"), alSym("dst_off"), 0, alSym("j"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("argc")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("s"),
									alSym("val"),
									[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("j")},
								},
								[]any{
									alSym("$x2"),
									alSym("os"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
									alSym("slen"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
									alSym("oo"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("slen"), 0},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("slen"), 64},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("da"),
												alSym("ptr"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("dst_off")},
												},
											},
											[]any{alSym("sa"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}},
											[]any{alSym("k"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("slen")},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("da"),
												alSym("k"),
												[]any{alSym("load"), alSym("i64"), alSym("sa"), alSym("k")},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("slen")},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("da"),
												alSym("k"),
												[]any{alSym("load"), alSym("i8"), alSym("sa"), alSym("k")},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
									},
									[]any{
										alSym("memcpy"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("dst_off")},
										},
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
										alSym("slen"),
									},
								},
							},
							[]any{alSym("$x23"), alSym("dst_off"), alSym("slen")},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_join",
			[]any{[]any{alSym("lst"), alSym("val")}, []any{alSym("sep"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x16"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("sep")}, 7}, 2},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				},
				"rt_string_join_slow",
				alSym("lst"),
				alSym("sep"),
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("c"), []any{alSym("val->i64"), alSym("lst")}, alSym("cnt"), 0, alSym("sum"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), alSym("c"), 7}, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("we"),
								alSym("i64"),
								[]any{
									alSym("val->i64"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 7},
								},
							},
						},
						[]any{
							alSym("$x16"),
							[]any{alSym("!="), []any{alSym("and"), alSym("we"), 7}, 2},
							"rt_string_join_slow",
							alSym("lst"),
							alSym("sep"),
						},
						[]any{
							alSym("$x23"),
							alSym("sum"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("we")}, 6},
						},
						[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
						[]any{
							alSym("set!"),
							alSym("c"),
							[]any{
								alSym("val->i64"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 15},
							},
						},
					},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), alSym("c"), 7},
					"rt_string_join_slow",
					alSym("lst"),
					alSym("sep"),
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cnt"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("=="), alSym("cnt"), 1},
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("lst")}},
						7,
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("tot"),
						[]any{
							alSym("+"),
							alSym("sum"),
							[]any{
								alSym("*"),
								[]any{alSym("-"), alSym("cnt"), 1},
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("sep")}},
									6,
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tot"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("cur"),
							[]any{alSym("hp-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("cur"), []any{alSym("and"), []any{alSym("+"), alSym("tot"), 24}, -8}},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("tot"), 67108864},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							},
							"rt_string_join_slow",
							alSym("lst"),
							alSym("sep"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("cur")},
							0,
							[]any{alSym("$x28"), []any{alSym("-"), alSym("nxt"), alSym("cur")}, 8, 16},
							8,
							alSym("tot"),
						},
						[]any{
							alSym("$x13"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("sep")}},
								6,
							},
							[]any{
								alSym("tailcall"),
								"rt_str_join_fill0",
								alSym("cur"),
								[]any{alSym("val->i64"), alSym("lst")},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_str_join_fill",
							alSym("cur"),
							[]any{alSym("val->i64"), alSym("lst")},
							[]any{alSym("val->i64"), alSym("sep")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_join_fill0",
			[]any{[]any{alSym("$x7"), alSym("dst"), alSym("c")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
					[]any{alSym("cv"), alSym("val"), []any{alSym("i64->val"), alSym("c")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cv")}, 7},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wv"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cv"), 7}}},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), []any{alSym("load"), alSym("i64"), alSym("wv"), 6}, 16},
							[]any{
								alSym("$x9"),
								[]any{alSym("n"), []any{alSym("load"), alSym("i64"), alSym("wv"), 6}},
								[]any{
									alSym("$x12"),
									alSym("n"),
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("n"), 8},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("n"), 4},
												[]any{
													alSym("if"),
													[]any{alSym("u<"), alSym("n"), 2},
													[]any{
														alSym("store"),
														alSym("i8"),
														alSym("dp"),
														16,
														[]any{alSym("load"), alSym("i8"), alSym("wv"), 14},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("store"),
															alSym("i16"),
															alSym("dp"),
															16,
															[]any{alSym("load"), alSym("i16"), alSym("wv"), 14},
														},
														[]any{
															alSym("store"),
															alSym("i16"),
															[]any{alSym("ptr+"), alSym("dp"), alSym("n")},
															14,
															[]any{
																alSym("load"),
																alSym("i16"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("wv")}, alSym("n")}},
																12,
															},
														},
													},
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i32"),
														alSym("dp"),
														16,
														[]any{alSym("load"), alSym("i32"), alSym("wv"), 14},
													},
													[]any{
														alSym("store"),
														alSym("i32"),
														[]any{alSym("ptr+"), alSym("dp"), alSym("n")},
														12,
														[]any{
															alSym("load"),
															alSym("i32"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("wv")}, alSym("n")}},
															10,
														},
													},
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													16,
													[]any{alSym("load"), alSym("i64"), alSym("wv"), 14},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("ptr+"), alSym("dp"), alSym("n")},
													8,
													[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("val->i64"), alSym("wv")}, alSym("n")}, 6},
												},
											},
										},
										[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), alSym("n")}},
									},
								},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("n"),
									[]any{alSym("load"), alSym("i64"), alSym("wv"), 6},
									alSym("off"),
									8,
									alSym("lim"),
									[]any{alSym("-"), alSym("n"), 8},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("dp"),
									16,
									[]any{alSym("load"), alSym("i64"), alSym("wv"), 14},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("ptr+"), alSym("dp"), alSym("n")},
									8,
									[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("val->i64"), alSym("wv")}, alSym("n")}, 6},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("off"), alSym("lim")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("ptr+"), alSym("dp"), alSym("off")},
										16,
										[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("val->i64"), alSym("wv")}, alSym("off")}, 14},
									},
									[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
								},
								[]any{
									alSym("set!"),
									alSym("dp"),
									[]any{alSym("ptr+"), alSym("dp"), []any{alSym("+"), alSym("lim"), 8}},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("cv"), []any{alSym("load"), alSym("val"), alSym("cv"), 15}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 2}}},
			},
		},
	}
}

// Core string and symbol routines rt_str_join_fill through rt_string_join_slow (part 5 of 9 of xa-air-rt-core-str-routines).
// local
func xaAirRtCoreStrPart5() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_str_join_fill",
			[]any{[]any{alSym("$x7"), alSym("dst"), alSym("c"), alSym("wsep")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("dw"), alSym("dst")},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("we"),
							[]any{
								alSym("val->i64"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 7},
							},
							alSym("n"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("we")}, 6},
						},
						[]any{
							alSym("$x12"),
							alSym("n"),
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("n"), 16},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("n"), 8},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("n"), 4},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("n"), 2},
												[]any{
													alSym("store"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), alSym("dw")},
													16,
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("we")}, 14},
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), alSym("dw")},
														16,
														[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("we")}, 14},
													},
													[]any{
														alSym("store"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
														14,
														[]any{
															alSym("load"),
															alSym("i16"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("we"), alSym("n")}},
															12,
														},
													},
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("dw")},
													16,
													[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("we")}, 14},
												},
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
													12,
													[]any{
														alSym("load"),
														alSym("i32"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("we"), alSym("n")}},
														10,
													},
												},
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("dw")},
												16,
												[]any{alSym("$x6"), alSym("we"), 14},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
												8,
												[]any{alSym("$x6"), []any{alSym("+"), alSym("we"), alSym("n")}, 6},
											},
										},
									},
									[]any{alSym("$x23"), alSym("dw"), alSym("n")},
								},
								[]any{
									alSym("$x9"),
									[]any{alSym("off"), 8, alSym("lim"), []any{alSym("-"), alSym("n"), 8}},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("dw")},
										16,
										[]any{alSym("$x6"), alSym("we"), 14},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
										8,
										[]any{alSym("$x6"), []any{alSym("+"), alSym("we"), alSym("n")}, 6},
									},
									[]any{
										alSym("while"),
										[]any{alSym("u<"), alSym("off"), alSym("lim")},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("off")}},
											16,
											[]any{alSym("$x6"), []any{alSym("+"), alSym("we"), alSym("off")}, 14},
										},
										[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
									},
									[]any{alSym("$x23"), alSym("dw"), []any{alSym("+"), alSym("lim"), 8}},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("c"),
						[]any{
							alSym("val->i64"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 15},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("c"), 7}, []any{alSym("break")}},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("sl"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wsep")}, 6},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("sl"), 16},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("sl"), 8},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("sl"), 4},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("sl"), 2},
											[]any{
												alSym("store"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), alSym("dw")},
												16,
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("wsep")}, 14},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), alSym("dw")},
													16,
													[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("wsep")}, 14},
												},
												[]any{
													alSym("store"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("sl")}},
													14,
													[]any{
														alSym("load"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wsep"), alSym("sl")}},
														12,
													},
												},
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("dw")},
												16,
												[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("wsep")}, 14},
											},
											[]any{
												alSym("store"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("sl")}},
												12,
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wsep"), alSym("sl")}},
													10,
												},
											},
										},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("dw")},
											16,
											[]any{alSym("$x6"), alSym("wsep"), 14},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("sl")}},
											8,
											[]any{alSym("$x6"), []any{alSym("+"), alSym("wsep"), alSym("sl")}, 6},
										},
									},
								},
								[]any{alSym("$x23"), alSym("dw"), alSym("sl")},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("off"), 8, alSym("lim"), []any{alSym("-"), alSym("sl"), 8}},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("dw")},
									16,
									[]any{alSym("$x6"), alSym("wsep"), 14},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("sl")}},
									8,
									[]any{alSym("$x6"), []any{alSym("+"), alSym("wsep"), alSym("sl")}, 6},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("off"), alSym("lim")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("off")}},
										16,
										[]any{alSym("$x6"), []any{alSym("+"), alSym("wsep"), alSym("off")}, 14},
									},
									[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
								},
								[]any{alSym("$x23"), alSym("dw"), []any{alSym("+"), alSym("lim"), 8}},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_string_join_slow",
			[]any{[]any{alSym("lst"), alSym("val")}, []any{alSym("sep"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wsep"), alSym("i64"), []any{alSym("val->i64"), alSym("sep")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wsep"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("call-void"), "rt_sb_charge", 1},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("cur"), alSym("val"), alSym("lst")},
						[]any{
							alSym("$x2"),
							alSym("sb"),
							[]any{alSym("tc-load"), alSym("sandbox")},
							alSym("cnt"),
							0,
							alSym("sum"),
							0,
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{alSym("call-void"), "rt_sb_charge", 1},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("we"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("we"), 7}, 2},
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
										alSym("elen"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("we"), 2}},
											8,
										},
									},
								},
								[]any{alSym("set!"), alSym("sum"), []any{alSym("+"), alSym("sum"), alSym("elen")}},
								[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("cnt"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("cnt"), 1},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("lst")}, 1}},
								8,
							},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("seplen"),
							[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sep")}, 2}, 8},
							alSym("tot"),
							[]any{
								alSym("+"),
								alSym("sum"),
								[]any{alSym("*"), []any{alSym("-"), alSym("cnt"), 1}, alSym("seplen")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tot"), 0},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{
								alSym("call-void"),
								"rt_sb_charge",
								[]any{
									alSym("shr"),
									[]any{alSym("if"), []any{alSym("u>"), alSym("tot"), 67108864}, 67108864, alSym("tot")},
									6,
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot")}},
								[]any{alSym("dst_off"), alSym("i64"), 0},
								[]any{alSym("c2"), alSym("val"), alSym("lst")},
								[]any{alSym("fst"), alSym("i64"), 1},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("c2")}, 7}, 1},
								[]any{
									alSym("$x13"),
									alSym("fst"),
									[]any{
										alSym("$x8"),
										[]any{
											alSym("os"),
											[]any{alSym("-"), []any{alSym("val->i64"), alSym("sep")}, 2},
											alSym("sl"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
											alSym("oo"),
											[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("sl"), 0},
											[]any{
												alSym("memcpy"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("dst_off")},
												},
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
												alSym("sl"),
											},
										},
										[]any{alSym("$x23"), alSym("dst_off"), alSym("sl")},
									},
								},
								[]any{alSym("set!"), alSym("fst"), 0},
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
											alSym("$x2"),
											alSym("oe"),
											[]any{alSym("-"), []any{alSym("val->i64"), alSym("el")}, 2},
											alSym("el_len"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oe")}, 8},
											alSym("oo"),
											[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("el_len"), 0},
										[]any{
											alSym("memcpy"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("dst_off")},
											},
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oe"), 16}},
											alSym("el_len"),
										},
									},
									[]any{alSym("$x23"), alSym("dst_off"), alSym("el_len")},
									[]any{alSym("set!"), alSym("c2"), alSym("tl")},
								},
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
	}
}

// Core string and symbol routines rt_b_substring through rt_str_fill_at (part 6 of 9 of xa-air-rt-core-str-routines).
// local
func xaAirRtCoreStrPart6() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_substring",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
			},
			alSym("val"),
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
								[]any{alSym("xor"), []any{alSym("val->i64"), alSym("s")}, 2},
								[]any{
									alSym("or"),
									[]any{alSym("val->i64"), alSym("start")},
									[]any{alSym("val->i64"), alSym("end")},
								},
							},
							7,
						},
						0,
					},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				},
				"rt_substring_slow",
				alSym("s"),
				alSym("start"),
				alSym("end"),
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("slen"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("s")}},
						6,
					},
					alSym("si"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("start")}, 3},
					alSym("ei"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("end")}, 3},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("si"), alSym("slen")},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("si"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), alSym("slen")}},
							[]any{alSym("if"), []any{alSym("<"), alSym("si"), 0}, []any{alSym("set!"), alSym("si"), 0}},
						},
						[]any{alSym("set!"), alSym("si"), alSym("slen")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("ei"), alSym("slen")},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("ei"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("ei"), []any{alSym("+"), alSym("ei"), alSym("slen")}},
							[]any{alSym("if"), []any{alSym("<"), alSym("ei"), 0}, []any{alSym("set!"), alSym("ei"), 0}},
						},
						[]any{alSym("set!"), alSym("ei"), alSym("slen")},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("n"), []any{alSym("-"), alSym("ei"), alSym("si")}},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("n"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("n"), alSym("slen")},
						[]any{alSym("ret"), alSym("s")},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("cur"),
							[]any{alSym("hp-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("cur"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 24}, -8}},
							alSym("w"),
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, alSym("si")},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("n"), 67108864},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							},
							"rt_substring_slow",
							alSym("s"),
							alSym("start"),
							alSym("end"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("cur")},
							0,
							[]any{alSym("$x28"), []any{alSym("-"), alSym("nxt"), alSym("cur")}, 8, 16},
							8,
							alSym("n"),
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("n"), 16},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("n"), 8},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("n"), 4},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("n"), 2},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), alSym("cur")},
												16,
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("w")}, 14},
											},
											[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), alSym("cur")},
												16,
												[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("w")}, 14},
											},
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("n")}},
												14,
												[]any{
													alSym("load"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
													12,
												},
											},
											[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
										},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("cur")},
											16,
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("w")}, 14},
										},
										[]any{
											alSym("store"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("n")}},
											12,
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
												10,
											},
										},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("cur")},
										16,
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 14},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("n")}},
										8,
										[]any{alSym("$x6"), []any{alSym("+"), alSym("w"), alSym("n")}, 6},
									},
									[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_str_fill_long", alSym("cur"), alSym("w"), alSym("n")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_fill_long",
			[]any{[]any{alSym("$x7"), alSym("dst"), alSym("w"), alSym("n")}},
			alSym("val"),
			[]any{
				alSym("if"),
				[]any{alSym("u>="), alSym("n"), 64},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), 16}},
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), 14}},
					alSym("n"),
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("off"), 8, alSym("lim"), []any{alSym("-"), alSym("n"), 8}},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("dst")},
						16,
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 14},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("n")}},
						8,
						[]any{alSym("$x6"), []any{alSym("+"), alSym("w"), alSym("n")}, 6},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("off"), alSym("lim")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("off")}},
							16,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("w"), alSym("off")}, 14},
						},
						[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 2}}},
		},
		[]any{
			alSym("routine"),
			"rt_str_fill_at",
			[]any{[]any{alSym("$x7"), alSym("dst"), alSym("d"), alSym("w"), alSym("n")}},
			alSym("val"),
			[]any{
				alSym("if"),
				[]any{alSym("u<="), alSym("n"), 16},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("n"), 8},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("n"), 4},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("n"), 2},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("d")},
								16,
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("w")}, 14},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), alSym("d")},
									16,
									[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("w")}, 14},
								},
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("n")}},
									14,
									[]any{
										alSym("load"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
										12,
									},
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("d")},
								16,
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("w")}, 14},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("n")}},
								12,
								[]any{
									alSym("load"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
									10,
								},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("d")},
							16,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 14},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("n")}},
							8,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("w"), alSym("n")}, 6},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("n"), 64},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), 16}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), 14}},
						alSym("n"),
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("off"), 8, alSym("lim"), []any{alSym("-"), alSym("n"), 8}},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("d")},
							16,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 14},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("n")}},
							8,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("w"), alSym("n")}, 6},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("off"), alSym("lim")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("off")}},
								16,
								[]any{alSym("$x6"), []any{alSym("+"), alSym("w"), alSym("off")}, 14},
							},
							[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
						},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 2}}},
		},
	}
}

// Core string and symbol routines rt_substring_slow through rt_b_string_downcase (part 7 of 9 of xa-air-rt-core-str-routines).
// local
func xaAirRtCoreStrPart7() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_substring_slow",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("s")},
					alSym("w1"),
					[]any{alSym("val->i64"), alSym("start")},
					alSym("w2"),
					[]any{alSym("val->i64"), alSym("end")},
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
						[]any{alSym("!="), []any{alSym("and"), alSym("w1"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("slen"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
							8,
						},
						alSym("si"),
						[]any{alSym("sar"), alSym("w1"), 3},
						alSym("ei"),
						[]any{alSym("sar"), alSym("w2"), 3},
					},
					[]any{
						alSym("$x15"),
						[]any{alSym("<"), alSym("si"), 0},
						alSym("si"),
						[]any{alSym("+"), alSym("si"), alSym("slen")},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("si"), 0}, []any{alSym("set!"), alSym("si"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("si"), alSym("slen")},
						[]any{alSym("set!"), alSym("si"), alSym("slen")},
					},
					[]any{
						alSym("$x15"),
						[]any{alSym("<"), alSym("ei"), 0},
						alSym("ei"),
						[]any{alSym("+"), alSym("ei"), alSym("slen")},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("ei"), 0}, []any{alSym("set!"), alSym("ei"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("ei"), alSym("slen")},
						[]any{alSym("set!"), alSym("ei"), alSym("slen")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sub_len"), alSym("i64"), []any{alSym("-"), alSym("ei"), alSym("si")}}},
						[]any{
							alSym("$x11"),
							[]any{alSym("<="), alSym("sub_len"), 0},
							[]any{alSym("call-void"), "rt_sb_charge", 1},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
						},
						[]any{
							alSym("call-void"),
							"rt_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("sub_len"), 6}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub_len"), alSym("slen")},
							[]any{alSym("ret"), alSym("s")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("sub_len")}},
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
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("os"), 16}, alSym("si")}},
								alSym("sub_len"),
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_string_downcase_slow",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("s")},
					alSym("slen"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
						8,
					},
				},
				[]any{
					alSym("call-void"),
					"rt_sb_charge",
					[]any{alSym("+"), 1, []any{alSym("shr"), alSym("slen"), 6}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("slen"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}},
						},
						[]any{
							alSym("$x2"),
							alSym("m80"),
							-9187201950435737472,
							alSym("c3f"),
							4557430888798830399,
							alSym("c25"),
							2676586395008836901,
							alSym("has_up"),
							0,
							alSym("si"),
							0,
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("si"), 8}, alSym("slen")},
						[]any{
							alSym("$x9"),
							[]any{alSym("w"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("si")}},
							[]any{
								alSym("$x13"),
								[]any{alSym("and"), alSym("w"), alSym("m80")},
								[]any{
									alSym("$x12"),
									[]any{
										alSym("and"),
										[]any{
											alSym("xor"),
											[]any{alSym("+"), alSym("w"), alSym("c3f")},
											[]any{alSym("+"), alSym("w"), alSym("c25")},
										},
										alSym("m80"),
									},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("has_up"), 1}, []any{alSym("break")}},
								},
								[]any{
									alSym("$x9"),
									[]any{alSym("e8"), []any{alSym("+"), alSym("si"), 8}, alSym("j"), alSym("si")},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("j"), alSym("e8")},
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
												alSym("$x11"),
												[]any{alSym("u<"), []any{alSym("-"), alSym("c"), 65}, 26},
												[]any{alSym("set!"), alSym("has_up"), 1},
												[]any{alSym("break")},
											},
										},
										[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
									},
									[]any{alSym("$x12"), alSym("has_up"), []any{alSym("break")}},
								},
							},
						},
						[]any{alSym("$x23"), alSym("si"), 8},
					},
					[]any{
						alSym("$x13"),
						alSym("has_up"),
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("si"), alSym("slen")},
							[]any{
								alSym("$x9"),
								[]any{alSym("c"), []any{alSym("$x5"), alSym("sp"), alSym("si")}},
								[]any{
									alSym("$x11"),
									[]any{alSym("u<"), []any{alSym("-"), alSym("c"), 65}, 26},
									[]any{alSym("set!"), alSym("has_up"), 1},
									[]any{alSym("break")},
								},
							},
							[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
						},
					},
					[]any{alSym("$x13"), alSym("has_up"), []any{alSym("ret"), alSym("s")}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("slen")}},
						[]any{
							alSym("$x2"),
							alSym("oo"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
							alSym("os"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
							alSym("m80"),
							-9187201950435737472,
							alSym("c3f"),
							4557430888798830399,
							alSym("c25"),
							2676586395008836901,
							alSym("i"),
							0,
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("slen")},
						[]any{
							alSym("$x9"),
							[]any{alSym("w"), []any{alSym("$x6"), []any{alSym("+"), alSym("os"), alSym("i")}, 0}},
							[]any{
								alSym("$x13"),
								[]any{alSym("and"), alSym("w"), alSym("m80")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("up"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{
													alSym("xor"),
													[]any{alSym("+"), alSym("w"), alSym("c3f")},
													[]any{alSym("+"), alSym("w"), alSym("c25")},
												},
												alSym("m80"),
											},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), alSym("i")}},
										0,
										[]any{alSym("or"), alSym("w"), []any{alSym("shr"), alSym("up"), 2}},
									},
								},
								[]any{
									alSym("$x9"),
									[]any{alSym("e8"), []any{alSym("+"), alSym("i"), 8}, alSym("j"), alSym("i")},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("j"), alSym("e8")},
										[]any{
											alSym("$x9"),
											[]any{alSym("c"), []any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("os")}, alSym("j")}},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), []any{alSym("-"), alSym("c"), 65}, 26},
												[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 32}},
											},
											[]any{alSym("$x4"), []any{alSym("i64->ptr"), alSym("oo")}, alSym("j"), alSym("c")},
											[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("$x9"),
							[]any{alSym("c"), []any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("os")}, alSym("i")}},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("c"), 65}, 26},
								[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 32}},
							},
							[]any{alSym("$x4"), []any{alSym("i64->ptr"), alSym("oo")}, alSym("i"), alSym("c")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_downcase",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{alSym("tailcall"), "rt_err_not_str_val"},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					"rt_string_downcase_slow",
					alSym("s"),
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("slen"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}},
							[]any{alSym("w"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("slen"), 8},
							[]any{
								alSym("set!"),
								alSym("w"),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), alSym("sp"), 0},
									[]any{alSym("shr"), -1, []any{alSym("shl"), []any{alSym("-"), 8, alSym("slen")}, 3}},
								},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("si"), 0, alSym("lim"), []any{alSym("-"), alSym("slen"), 8}},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("si"), alSym("lim")},
									[]any{
										alSym("$x8"),
										[]any{
											alSym("cw"),
											[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("si")},
											alSym("lo"),
											[]any{alSym("and"), alSym("cw"), 9187201950435737471},
										},
										[]any{
											alSym("$x12"),
											[]any{
												alSym("and"),
												[]any{
													alSym("and"),
													[]any{
														alSym("xor"),
														[]any{alSym("+"), alSym("lo"), 4557430888798830399},
														[]any{alSym("+"), alSym("lo"), 2676586395008836901},
													},
													[]any{alSym("xor"), alSym("cw"), -1},
												},
												-9187201950435737472,
											},
											[]any{alSym("tailcall"), "rt_string_downcase_slow", alSym("s")},
										},
									},
									[]any{alSym("$x23"), alSym("si"), 8},
								},
								[]any{alSym("set!"), alSym("w"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("lim")}},
							},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("lo"), []any{alSym("and"), alSym("w"), 9187201950435737471}},
							[]any{
								alSym("$x12"),
								[]any{
									alSym("and"),
									[]any{
										alSym("and"),
										[]any{
											alSym("xor"),
											[]any{alSym("+"), alSym("lo"), 4557430888798830399},
											[]any{alSym("+"), alSym("lo"), 2676586395008836901},
										},
										[]any{alSym("xor"), alSym("w"), -1},
									},
									-9187201950435737472,
								},
								[]any{alSym("tailcall"), "rt_string_downcase_slow", alSym("s")},
							},
						},
						[]any{alSym("ret"), alSym("s")},
					},
				},
			},
		},
	}
}

// Core string and symbol routines rt_b_string_ref through rt_b_str (part 8 of 9 of xa-air-rt-core-str-routines).
// local
func xaAirRtCoreStrPart8() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_string_ref",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("s")},
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("idx")},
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
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("slen"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
							8,
						},
						alSym("i"),
						[]any{alSym("sar"), alSym("wi"), 3},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("slen")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("i"), 0},
							[]any{alSym(">="), alSym("i"), alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 1}},
							[]any{
								alSym("$x2"),
								alSym("os"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
								alSym("oo"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
							},
							[]any{
								alSym("b"),
								alSym("i8"),
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
									alSym("i"),
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
							0,
							alSym("b"),
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_char_code",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{alSym("tailcall"), "rt_err_not_str_val"},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("slen"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 6},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("slen"), 0},
						[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b"),
								alSym("i8"),
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("w")}, 14},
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
		[]any{
			alSym("routine"),
			"rt_b_symbol_to_string",
			[]any{[]any{alSym("sym"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("w"), []any{alSym("val->i64"), alSym("sym")}},
				[]any{
					alSym("$x13"),
					[]any{alSym("and"), []any{alSym("-"), alSym("w"), 3}, 7},
					[]any{alSym("ret"), []any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("w")}, 5}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), 7},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_nil"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), []any{alSym("val->i64"), []any{alSym("true")}}},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_t"}},
				},
				[]any{alSym("tailcall"), "rt_err_type_val"},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_to_symbol",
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
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("os"),
							[]any{alSym("-"), alSym("ws"), 2},
							alSym("slen"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("slen"), 1},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("c0"),
								[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}, 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("c0"), 116}, []any{alSym("=="), alSym("c0"), 84}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tv"), alSym("i64"), []any{alSym("val->i64"), []any{alSym("true")}}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("tv"), 7},
										[]any{alSym("ret"), []any{alSym("i64->val"), alSym("tv")}},
									},
								},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("h"), -3750763034362895579, alSym("i"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("c"),
									[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}, alSym("i")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("c"), 65}, []any{alSym("<="), alSym("c"), 90}},
									[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 32}},
								},
								[]any{
									alSym("set!"),
									alSym("h"),
									[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("c")}, 1099511628211},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-head")}}},
							[]any{
								alSym("while"),
								[]any{alSym("!="), alSym("cur"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
										alSym("h"),
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("nv"),
												alSym("val"),
												[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
											},
											[]any{
												alSym("$x2"),
												alSym("no"),
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("nv")}, 2},
												alSym("nl"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("no")}, 8},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("nl"), alSym("slen")},
											[]any{
												alSym("$x9"),
												[]any{alSym("eq_p"), 1, alSym("k"), 0},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("slen")},
													[]any{
														alSym("$x9"),
														[]any{
															alSym("c1"),
															[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}, alSym("k")},
															alSym("c2"),
															[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("no"), 16}}, alSym("k")},
														},
														[]any{
															alSym("$x15"),
															[]any{alSym("and"), []any{alSym(">="), alSym("c1"), 65}, []any{alSym("<="), alSym("c1"), 90}},
															alSym("c1"),
															[]any{alSym("+"), alSym("c1"), 32},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("c1"), alSym("c2")},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("eq_p"), 0}, []any{alSym("break")}},
														},
														[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("eq_p"), 0},
													[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 3}}},
												},
											},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("cur"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_b_string_downcase", alSym("s")}},
								[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
								[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
								[]any{alSym("head"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-head")}},
							},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8216},
							[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("nm")},
							[]any{alSym("$x3"), alSym("pp"), 16, alSym("h"), 24, alSym("head")},
							[]any{alSym("tc-store"), alSym("weak-sym-head"), alSym("p")},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 3}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_intern_buf",
			[]any{[]any{alSym("$x7"), alSym("buf"), alSym("n")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("n")}}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}}},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
							[]any{alSym("i64->ptr"), alSym("buf")},
							alSym("n"),
						},
					},
				},
				[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("s")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sym",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 3}, []any{alSym("ret"), alSym("x")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("x")},
				},
				[]any{alSym("call-void"), "rt_err_user"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_str",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("ret"), alSym("x")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 3}, []any{alSym("=="), alSym("w"), 7}},
					[]any{alSym("tailcall"), "rt_b_symbol_to_string", alSym("x")},
				},
				[]any{alSym("tailcall"), "rt_b_format_sexp", alSym("x")},
			},
		},
	}
}

// Core string and symbol routines rt_b_number_to_string through rt_b_int (part 9 of 9 of xa-air-rt-core-str-routines).
// local
func xaAirRtCoreStrPart9() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_number_to_string",
			[]any{[]any{alSym("n"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("n")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("x"),
						[]any{alSym("sar"), alSym("w"), 3},
						alSym("neg"),
						[]any{alSym("if"), []any{alSym("<"), alSym("x"), 0}, 1, 0},
						alSym("u"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("x"), 0},
							[]any{alSym("-"), 0, alSym("x")},
							alSym("x"),
						},
						alSym("tmp"),
						alSym("u"),
						alSym("nd"),
						1,
					},
					[]any{
						alSym("while"),
						[]any{alSym("u>="), alSym("tmp"), 10},
						[]any{alSym("set!"), alSym("nd"), []any{alSym("+"), alSym("nd"), 1}},
						[]any{alSym("set!"), alSym("tmp"), []any{alSym("udiv"), alSym("tmp"), 10}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("tot"), alSym("i64"), []any{alSym("+"), alSym("nd"), alSym("neg")}},
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot")}},
							[]any{
								alSym("$x2"),
								alSym("oo"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
								alSym("idx"),
								[]any{alSym("-"), alSym("tot"), 1},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u>="), alSym("u"), 10},
							[]any{
								alSym("$x9"),
								[]any{alSym("d"), []any{alSym("+"), []any{alSym("urem"), alSym("u"), 10}, 48}},
								[]any{
									alSym("$x4"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
									alSym("idx"),
									alSym("d"),
								},
								[]any{alSym("set!"), alSym("u"), []any{alSym("udiv"), alSym("u"), 10}},
								[]any{alSym("set!"), alSym("idx"), []any{alSym("-"), alSym("idx"), 1}},
							},
						},
						[]any{
							alSym("$x4"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
							alSym("idx"),
							[]any{alSym("+"), alSym("u"), 48},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("neg"), 0},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								0,
								[]any{alSym("trunc"), alSym("i8"), 45},
							},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_to_number",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("val"),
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
					alSym("$x8"),
					[]any{
						alSym("os"),
						[]any{alSym("-"), alSym("ws"), 2},
						alSym("slen"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
						alSym("i"),
						0,
						alSym("sign"),
						1,
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("c"),
								[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}, alSym("i")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("c"), 32},
									[]any{alSym("=="), alSym("c"), 10},
									[]any{alSym("=="), alSym("c"), 9},
									[]any{alSym("=="), alSym("c"), 13},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{alSym("break")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("c"),
								[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}, alSym("i")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("c"), 45},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("sign"), -1},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("c"), 43},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("acc"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("d"),
									[]any{
										alSym("-"),
										[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}, alSym("i")},
										48,
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
									[]any{alSym("break")},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("+"), []any{alSym("*"), alSym("acc"), 10}, alSym("d")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("*"), alSym("acc"), alSym("sign")}, 3}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_int",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("ret"), alSym("x")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_string_to_number", alSym("x")},
				},
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
	}
}

// Returns M4a core string allocation, indexing, concatenation, downcasing, symbol interning, and number/string conversions.
// Raw compacted core string/symbol routines.
// local
func xaAirRtCoreStrRaw() any {
	__th_1 := xaAirRtCoreStrPart9()
	__th_2 := xaAppendFast(xaAirRtCoreStrPart8(), __th_1)
	__th_3 := xaAppendFast(xaAirRtCoreStrPart7(), __th_2)
	__th_4 := xaAppendFast(xaAirRtCoreStrPart6(), __th_3)
	__th_5 := xaAppendFast(xaAirRtCoreStrPart5(), __th_4)
	__th_6 := xaAppendFast(xaAirRtCoreStrPart4(), __th_5)
	__th_7 := xaAppendFast(xaAirRtCoreStrPart3(), __th_6)
	__th_8 := xaAppendFast(xaAirRtCoreStrPart2(), __th_7)
	return xaAppendFast(xaAirRtCoreStrPart1(), __th_8)
}

// Public export assembling core string/symbol routines (eagerly expanded).
func xaAirRtCoreStrRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtCoreStrRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy core string/symbol routines keeping compacted bodies unexpanded until reachable.
func xaAirRtCoreStrRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtCoreStrRaw(), alSym("w2p"), nil, nil)
}

// Core vector, formatting and printing routines rt_vec_slow through rt_vec_ref_raw (part 1 of 5 of xa-air-rt-core-vec-io-routines).
// local
func xaAirRtCoreVecIoPart1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_vec_slow",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("val"),
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("argc"), 33554432},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("av"),
						[]any{alSym("ptr->i64"), alSym("argv")},
						alSym("totb"),
						[]any{alSym("+"), 16, []any{alSym("shl"), alSym("argc"), 3}},
						alSym("p"),
						[]any{alSym("call"), "rt_alloc", alSym("totb")},
					},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("$x3"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
					8,
					alSym("argc"),
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("argc"), 0},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
						[]any{alSym("i64->ptr"), alSym("av")},
						[]any{alSym("shl"), alSym("argc"), 3},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vec",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("val"),
			[]any{
				alSym("$x16"),
				[]any{alSym("u>"), alSym("argc"), 33554432},
				"rt_vec_slow",
				alSym("argc"),
				alSym("argv"),
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("bytes"),
					[]any{alSym("shl"), alSym("argc"), 3},
					alSym("totb"),
					[]any{alSym("+"), 16, alSym("bytes")},
					alSym("cur"),
					[]any{alSym("hp-get")},
					alSym("nxt"),
					[]any{alSym("+"), alSym("cur"), alSym("totb")},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
					"rt_vec_slow",
					alSym("argc"),
					alSym("argv"),
				},
				[]any{alSym("hp-set"), alSym("nxt")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
					[]any{
						alSym("$x3"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
						8,
						alSym("argc"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("bytes"), 32},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("ptr+"), alSym("pp"), 16}},
								[]any{alSym("sp"), alSym("ptr"), alSym("argv")},
								[]any{alSym("end32"), alSym("i64"), []any{alSym("-"), alSym("nxt"), 32}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), []any{alSym("ptr->i64"), alSym("dp")}, alSym("end32")},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("dp"),
									0,
									[]any{alSym("load"), alSym("val"), alSym("sp"), 0},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("dp"),
									8,
									[]any{alSym("load"), alSym("val"), alSym("sp"), 8},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("dp"),
									16,
									[]any{alSym("load"), alSym("val"), alSym("sp"), 16},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("dp"),
									24,
									[]any{alSym("load"), alSym("val"), alSym("sp"), 24},
								},
								[]any{
									alSym("$x10"),
									alSym("dp"),
									[]any{alSym("ptr+"), alSym("dp"), 32},
									alSym("sp"),
									[]any{alSym("ptr+"), alSym("sp"), 32},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ts"),
										alSym("ptr"),
										[]any{alSym("ptr+"), alSym("argv"), []any{alSym("-"), alSym("bytes"), 32}},
									},
									[]any{alSym("td"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("end32")}},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("td"),
									0,
									[]any{alSym("load"), alSym("val"), alSym("ts"), 0},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("td"),
									8,
									[]any{alSym("load"), alSym("val"), alSym("ts"), 8},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("td"),
									16,
									[]any{alSym("load"), alSym("val"), alSym("ts"), 16},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("td"),
									24,
									[]any{alSym("load"), alSym("val"), alSym("ts"), 24},
								},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym(">"), alSym("bytes"), 0},
							[]any{
								alSym("store"),
								alSym("val"),
								alSym("pp"),
								16,
								[]any{alSym("load"), alSym("val"), alSym("argv"), 0},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("u>="), alSym("bytes"), 16},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("pp"),
									24,
									[]any{alSym("load"), alSym("val"), alSym("argv"), 8},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("bytes"), 24},
									[]any{
										alSym("store"),
										alSym("val"),
										alSym("pp"),
										32,
										[]any{alSym("load"), alSym("val"), alSym("argv"), 16},
									},
								},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_vec2_slow",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("$x3"), alSym("pp"), 0, 8296, 8, 2},
				[]any{alSym("store"), alSym("val"), alSym("pp"), 16, alSym("a")},
				[]any{alSym("store"), alSym("val"), alSym("pp"), 24, alSym("b")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vec2",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{alSym("cur"), []any{alSym("hp-get")}, alSym("nxt"), []any{alSym("+"), alSym("cur"), 32}},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
					[]any{
						alSym("progn"),
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
							[]any{alSym("$x3"), alSym("pp"), 0, 8296, 8, 2},
							[]any{alSym("store"), alSym("val"), alSym("pp"), 16, alSym("a")},
							[]any{alSym("store"), alSym("val"), alSym("pp"), 24, alSym("b")},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
						},
					},
					[]any{alSym("tailcall"), "rt_vec2_slow", alSym("a"), alSym("b")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("hdr"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							0,
						},
						alSym("sub"),
						[]any{alSym("and"), alSym("hdr"), 248},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
						[]any{
							alSym("ret"),
							[]any{alSym("fix-word"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("sub"), 104},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									8,
								},
								3,
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f64_box",
			[]any{[]any{alSym("x"), alSym("f64")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{alSym("cur"), []any{alSym("hp-get")}, alSym("nxt"), []any{alSym("+"), alSym("cur"), 16}},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
					[]any{
						alSym("progn"),
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 4312},
							[]any{alSym("store"), alSym("f64"), alSym("pp"), 8, alSym("x")},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
						},
					},
					[]any{alSym("tailcall"), "rt_f64_box_slow", alSym("x")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f64_box_slow",
			[]any{[]any{alSym("x"), alSym("f64")}},
			alSym("val"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("bits"),
						[]any{alSym("f64->bits"), alSym("x")},
						alSym("p"),
						[]any{alSym("call"), "rt_alloc", 16},
					},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("$x3"), alSym("pp"), 0, 4312, 8, alSym("bits")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wv"),
					[]any{alSym("val->i64"), alSym("v")},
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("idx")},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
					[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_vref"}, alSym("wv")},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sub"),
							alSym("i64"),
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
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 120},
						[]any{alSym("tailcall"), "rt_vec_ref_raw", alSym("v"), alSym("idx"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 152},
						[]any{alSym("tailcall"), "rt_vec_ref_raw", alSym("v"), alSym("idx"), 1},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), alSym("sub"), 104},
						[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_vref"}, alSym("wv")},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("n"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
								8,
							},
							alSym("i"),
							[]any{alSym("sar"), alSym("wi"), 3},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("i"), 0},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
							[]any{alSym("call-void"), "rt_prim_oob"},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("loadx"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
								alSym("i"),
								8,
								16,
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_vec_ref_raw",
			[]any{
				[]any{alSym("col"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("is_i64"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("oc"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("col")}, 5},
					alSym("hdr"),
					[]any{alSym("$x6"), alSym("oc"), 0},
					alSym("n"),
					[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("idx")},
					alSym("i"),
					[]any{alSym("sar"), alSym("wi"), 3},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("i"), 0},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
					[]any{alSym("call-void"), "rt_prim_oob"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("i"), 0},
					[]any{
						alSym("ret"),
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("oc")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("is_i64"), 0},
					[]any{
						alSym("tailcall"),
						"rt_i64_to_val",
						[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
					},
					[]any{
						alSym("tailcall"),
						"rt_f64_box",
						[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
					},
				},
			},
		},
	}
}

// Core vector, formatting and printing routines rt_try_unbox_i64 through rt_b_at (part 2 of 5 of xa-air-rt-core-vec-io-routines).
// local
func xaAirRtCoreVecIoPart2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_try_unbox_i64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tag"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tag"), 0},
					[]any{alSym("ret"), []any{alSym("sar"), alSym("w"), 3}, 1},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("tag"), 6}, []any{alSym("ret"), 0, 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 6}}},
						[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 16}},
					},
					[]any{alSym("if"), []any{alSym("u>"), alSym("n"), 2}, []any{alSym("ret"), 0, 0}},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("mag"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("n"), 0},
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 24}},
								0,
							},
						},
						[]any{
							alSym("$x15"),
							[]any{alSym("=="), alSym("n"), 2},
							alSym("mag"),
							[]any{
								alSym("$x20"),
								alSym("mag"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 28}},
								32,
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("<"), []any{alSym("load"), alSym("i64"), alSym("p"), 8}, 0},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("mag"), -9223372036854775808},
								[]any{alSym("ret"), 0, 0},
							},
							[]any{alSym("ret"), []any{alSym("-"), 0, alSym("mag")}, 1},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("mag"), 0}, []any{alSym("ret"), 0, 0}},
						[]any{alSym("ret"), alSym("mag"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_vec_set_raw",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("replacement"), alSym("val")},
				[]any{alSym("sub"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("totb"),
					[]any{
						alSym("shr"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							0,
						},
						8,
					},
					alSym("n"),
					[]any{alSym("shr"), []any{alSym("-"), alSym("totb"), 8}, 3},
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("idx")},
					alSym("i"),
					[]any{alSym("sar"), alSym("wi"), 3},
					alSym("raw_bits"),
					0,
					alSym("raw_ok"),
					0,
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("i"), 0},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
					[]any{alSym("call-void"), "rt_prim_oob"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("i"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 152},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("bits"), alSym("i64")}, []any{alSym("ok"), alSym("i64")}},
							[]any{alSym("call"), "rt_try_unbox_i64", alSym("replacement")},
							[]any{alSym("$x10"), alSym("raw_bits"), alSym("bits"), alSym("raw_ok"), alSym("ok")},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("w"), []any{alSym("val->i64"), alSym("replacement")}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 5},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
									[]any{
										alSym("$x11"),
										[]any{
											alSym("=="),
											[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}, 248},
											216,
										},
										[]any{
											alSym("$x10"),
											alSym("raw_bits"),
											[]any{alSym("load"), alSym("i64"), alSym("p"), 8},
											alSym("raw_ok"),
											1,
										},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("$x12"),
					alSym("raw_ok"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{
								alSym("src"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							},
						},
						[]any{alSym("memcpy"), []any{alSym("i64->ptr"), alSym("p")}, alSym("src"), alSym("totb")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("p")},
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("sub")},
						},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("i"),
							8,
							8,
							alSym("raw_bits"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rev"), alSym("val"), []any{nil}}, []any{alSym("j"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("j"), alSym("i")},
										alSym("replacement"),
										[]any{
											alSym("call"),
											"rt_vec_ref_raw",
											alSym("v"),
											[]any{alSym("fix-word"), []any{alSym("shl"), alSym("j"), 3}},
											[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 152}, 1, 0},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("rev"), []any{alSym("call"), "rt_b_cons", alSym("el"), alSym("rev")}},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("size"),
								[]any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}},
								alSym("p"),
								[]any{alSym("call"), "rt_alloc", alSym("size")},
							},
							[]any{alSym("cur"), alSym("val"), alSym("rev")},
							[]any{alSym("j2"), alSym("i64"), []any{alSym("-"), alSym("n"), 1}},
						},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("p")},
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("size"), 8}, 104},
							8,
							alSym("n"),
						},
						[]any{
							alSym("while"),
							[]any{alSym(">="), alSym("j2"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									},
								},
								[]any{
									alSym("storex"),
									alSym("val"),
									[]any{alSym("i64->ptr"), alSym("p")},
									alSym("j2"),
									8,
									16,
									[]any{alSym("load"), alSym("val"), alSym("cp"), 8},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
							},
							[]any{alSym("$x24"), alSym("j2"), 1},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wv"),
					[]any{alSym("val->i64"), alSym("v")},
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("idx")},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
					[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_vset"}, alSym("wv")},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sub"),
							alSym("i64"),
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
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
						[]any{
							alSym("tailcall"),
							"rt_vec_set_raw",
							alSym("v"),
							alSym("idx"),
							alSym("val_v"),
							alSym("sub"),
						},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), alSym("sub"), 104},
						[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_vset"}, alSym("wv")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("n"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
							8,
						},
						alSym("i"),
						[]any{alSym("sar"), alSym("wi"), 3},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
						[]any{alSym("call-void"), "rt_prim_oob"},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("totb"),
							[]any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}},
							alSym("p"),
							[]any{alSym("call"), "rt_alloc", alSym("totb")},
							alSym("ov"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("i64->ptr"), alSym("ov")},
							alSym("totb"),
						},
						[]any{
							alSym("storex"),
							alSym("val"),
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("i"),
							8,
							16,
							alSym("val_v"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("v")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), 7},
					[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_string_length", alSym("v")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 1},
					[]any{alSym("tailcall"), "rt_b_length", alSym("v")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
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
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{alSym("=="), alSym("sub"), 120},
								[]any{alSym("=="), alSym("sub"), 152},
							},
							"rt_b_vec_len",
							alSym("v"),
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_len_type", alSym("v")},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_at",
			[]any{[]any{alSym("col"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("col")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_char_code_at", alSym("col"), alSym("idx")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("=="), alSym("w"), 7}},
					[]any{alSym("tailcall"), "rt_b_nth", alSym("idx"), alSym("col")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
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
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{alSym("=="), alSym("sub"), 120},
								[]any{alSym("=="), alSym("sub"), 152},
							},
							[]any{alSym("tailcall"), "rt_b_vec_ref", alSym("col"), alSym("idx")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_user"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
	}
}

// Core vector, formatting and printing routines rt_b_put through rt_b_print_err (part 3 of 5 of xa-air-rt-core-vec-io-routines).
// local
func xaAirRtCoreVecIoPart3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_put",
			[]any{
				[]any{alSym("col"), alSym("val")},
				[]any{alSym("k"), alSym("val")},
				[]any{alSym("v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("col")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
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
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{alSym("=="), alSym("sub"), 120},
								[]any{alSym("=="), alSym("sub"), 152},
							},
							[]any{alSym("tailcall"), "rt_b_vec_set", alSym("col"), alSym("k"), alSym("v")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_not_vec"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_quote_str",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("os0"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
					alSym("slen"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os0")}, 8},
					alSym("extra"),
					2,
					alSym("i"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("slen")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("c"),
							[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os0"), 16}}, alSym("i")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("c"), 34}, []any{alSym("=="), alSym("c"), 92}},
							[]any{alSym("set!"), alSym("extra"), []any{alSym("+"), alSym("extra"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{alSym("call"), "rt_str_alloc", []any{alSym("+"), alSym("slen"), alSym("extra")}},
						},
						[]any{
							alSym("$x2"),
							alSym("oo"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
							alSym("os"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
							alSym("wp"),
							1,
							alSym("j"),
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i8"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
						0,
						[]any{alSym("trunc"), alSym("i8"), 34},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("slen")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("c"),
								[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}, alSym("j")},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("or"), []any{alSym("=="), alSym("c"), 34}, []any{alSym("=="), alSym("c"), 92}},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
									alSym("wp"),
									[]any{alSym("trunc"), alSym("i8"), 92},
								},
								[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								alSym("wp"),
								[]any{alSym("trunc"), alSym("i8"), alSym("c")},
							},
							[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
					},
					[]any{
						alSym("store"),
						alSym("i8"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
						alSym("wp"),
						[]any{alSym("trunc"), alSym("i8"), 34},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_format_sexp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), 7},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_nil"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), []any{alSym("val->i64"), []any{alSym("true")}}},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_t"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
				},
				[]any{alSym("$x16"), []any{alSym("=="), alSym("tg"), 2}, "rt_quote_str", alSym("x")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 3},
					[]any{alSym("tailcall"), "rt_b_symbol_to_string", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 4},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_clo_str"}},
				},
				[]any{alSym("$x14"), []any{alSym("=="), alSym("tg"), 6}, []any{alSym("data"), "rt_d_big_str"}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 1},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("hd"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("x")}},
							[]any{alSym("hs"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("hd")}},
							[]any{
								alSym("acc"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_append2", []any{alSym("data"), "rt_d_lparen"}, alSym("hs")},
							},
							[]any{alSym("cur"), alSym("val"), []any{alSym("call"), "rt_b_cdr", alSym("x")}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("eh"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("cur")}},
									[]any{alSym("es"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("eh")}},
									[]any{
										alSym("sp"),
										alSym("val"),
										[]any{alSym("call"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_sp"}},
									},
								},
								[]any{
									alSym("$x10"),
									alSym("acc"),
									[]any{alSym("call"), "rt_str_append2", alSym("sp"), alSym("es")},
									alSym("cur"),
									[]any{alSym("call"), "rt_b_cdr", alSym("cur")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("ds"),
										alSym("val"),
										[]any{alSym("call"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_dot"}},
									},
									[]any{alSym("ts"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("cur")}},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("call"), "rt_str_append2", alSym("ds"), alSym("ts")},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_rparen"}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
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
						},
						[]any{
							alSym("$x14"),
							[]any{alSym("=="), alSym("sub"), 216},
							[]any{alSym("data"), "rt_d_f64_str"},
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
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
									},
									[]any{alSym("acc"), alSym("val"), []any{alSym("data"), "rt_d_vec_open"}},
									[]any{alSym("i"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("n")},
									[]any{
										alSym("$x15"),
										[]any{alSym(">"), alSym("i"), 0},
										alSym("acc"),
										[]any{alSym("call"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_sp"}},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{
													alSym("loadx"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
													alSym("i"),
													8,
													16,
												},
											},
											[]any{alSym("es"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("el")}},
										},
										[]any{
											alSym("set!"),
											alSym("acc"),
											[]any{alSym("call"), "rt_str_append2", alSym("acc"), alSym("es")},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
								[]any{alSym("tailcall"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_rparen"}},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_obj_str"}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_print_fd",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("argc")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}},
					[]any{alSym("last"), alSym("val"), []any{nil}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 1}, 0},
					},
					[]any{alSym("call-void"), "rt_sb_cap_err"},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("i"), 0},
						[]any{alSym("call-void"), "rt_write_cstr", alSym("fd"), []any{alSym("data"), "rt_d_sp"}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("arg"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i"), 8, 0},
							},
						},
						[]any{alSym("set!"), alSym("last"), alSym("arg")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("arg")}, 7}, 2},
							[]any{alSym("call-void"), "rt_write_cstr", alSym("fd"), alSym("arg")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("arg")}}},
								[]any{alSym("call-void"), "rt_write_cstr", alSym("fd"), alSym("s")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("call-void"), "rt_write_cstr", alSym("fd"), []any{alSym("data"), "rt_d_nl"}},
				[]any{alSym("ret"), alSym("last")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_print",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_print_fd", 1, alSym("argc"), alSym("argv")},
		},
		[]any{
			alSym("routine"),
			"rt_b_print_err",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_print_fd", 2, alSym("argc"), alSym("argv")},
		},
		[]any{
			alSym("routine"),
			"rt_b_print_str",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 1}, 0},
				},
				[]any{alSym("call-void"), "rt_sb_cap_err"},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("s")}, 7}, 2},
				[]any{alSym("call-void"), "rt_err_type"},
			},
			[]any{alSym("call-void"), "rt_write_cstr", 1, alSym("s")},
			[]any{alSym("call-void"), "rt_write_cstr", 1, []any{alSym("data"), "rt_d_nl"}},
			[]any{alSym("ret"), alSym("s")},
		},
		[]any{
			alSym("routine"),
			"rt_b_print_err_str",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 1}, 0},
				},
				[]any{alSym("call-void"), "rt_sb_cap_err"},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("s")}, 7}, 2},
				[]any{alSym("call-void"), "rt_err_type"},
			},
			[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("s")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
			[]any{alSym("ret"), alSym("s")},
		},
	}
}

// Core vector, formatting and printing routines rt_b_error_str through rt_prof_write_u00xx (part 4 of 5 of xa-air-rt-core-vec-io-routines).
// local
func xaAirRtCoreVecIoPart4() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_error_str",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("msg")}, 7}, 2},
				[]any{alSym("set!"), alSym("msg"), []any{alSym("data"), "rt_d_msg_error"}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 63392}},
							0,
						},
						0,
					},
				},
				[]any{alSym("tailcall"), "rt_fatal_str", alSym("msg")},
			},
			[]any{alSym("tailcall"), "rt_fatal_str_ex", alSym("msg"), 1},
		},
		[]any{
			alSym("routine"),
			"rt_b_error",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("$x9"),
				[]any{alSym("av"), []any{alSym("ptr->i64"), alSym("argv")}, alSym("i"), 0},
				[]any{alSym("call-void"), "rt_restore_heap_regs"},
				[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_err_pfx"}},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("argc"), 0},
					[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_msg_error"}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("i"), 0},
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_sp"}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("arg"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i"), 8, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("arg")}, 7}, 2},
							[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("arg")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("arg")}}},
								[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("s")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
				[]any{alSym("call-void"), "rt_print_backtrace"},
				[]any{alSym("sys-void"), alSym("exit_group"), 1},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_err_val",
			[]any{[]any{alSym("arg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("arg")}, 7}, 2},
				[]any{alSym("tailcall"), "rt_fatal_str_ex", alSym("arg"), 1},
			},
			[]any{alSym("call-void"), "rt_restore_heap_regs"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("arg")}}},
				[]any{alSym("tailcall"), "rt_fatal_str_ex", alSym("s"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_time_ns",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}}},
				[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, 0},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("_rc"),
						[]any{alSym("sys"), alSym("clock_gettime"), 1, []any{alSym("ptr->i64"), alSym("ts")}},
						alSym("sec"),
						[]any{alSym("load"), alSym("i64"), alSym("ts"), 0},
						alSym("nsec"),
						[]any{alSym("load"), alSym("i64"), alSym("ts"), 8},
						alSym("tot"),
						[]any{alSym("+"), []any{alSym("*"), alSym("sec"), 1000000000}, alSym("nsec")},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("tot"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_wall_seconds",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}}},
				[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
				[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("rc"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("clock_gettime"), 0, []any{alSym("ptr->i64"), alSym("ts")}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("rc"), 0},
						[]any{alSym("ret"), []any{alSym("fix-word"), -8}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sec"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ts"), 0}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("sec"), 0},
								[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("sec"), 3}, 3}, alSym("sec")},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("sec"), 3}}},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), -8}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_prof_write_u64",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("v")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 24}},
					[]any{alSym("$x2"), alSym("pos"), 24, alSym("u"), alSym("v")},
				},
				[]any{
					alSym("$x13"),
					alSym("u"),
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("pos"), 23},
						[]any{alSym("store"), alSym("i8"), alSym("buf"), 23, []any{alSym("trunc"), alSym("i8"), 48}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("u"), 0},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("-"), alSym("pos"), 1}},
						[]any{
							alSym("$x4"),
							alSym("buf"),
							alSym("pos"),
							[]any{alSym("+"), []any{alSym("urem"), alSym("u"), 10}, 48},
						},
						[]any{alSym("set!"), alSym("u"), []any{alSym("udiv"), alSym("u"), 10}},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_write_all",
					alSym("fd"),
					[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("buf")}, alSym("pos")},
					[]any{alSym("-"), 24, alSym("pos")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_prof_write_cstr_raw",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("cstr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("cstr"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cstr")}},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("!="),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("n")}},
						0,
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{alSym("call-void"), "rt_write_all", alSym("fd"), alSym("cstr"), alSym("n")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_prof_utf8_len",
			[]any{[]any{alSym("p"), alSym("ptr")}, []any{alSym("$x7"), alSym("i"), alSym("b")}},
			alSym("i64"),
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym(">="), alSym("b"), 194}, []any{alSym("<="), alSym("b"), 223}},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("b1"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), alSym("p"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 128}, []any{alSym("<="), alSym("b1"), 191}},
						[]any{alSym("ret"), 2},
						[]any{alSym("ret"), 0},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym(">="), alSym("b"), 224}, []any{alSym("<="), alSym("b"), 239}},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("b1"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), alSym("p"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("$x13"), alSym("b1"), []any{alSym("ret"), 0}},
					[]any{
						alSym("$x9"),
						[]any{alSym("b2"), []any{alSym("$x5"), alSym("p"), []any{alSym("+"), alSym("i"), 2}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("b2"), 128}, []any{alSym(">"), alSym("b2"), 191}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("b"), 224},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 160}, []any{alSym("<="), alSym("b1"), 191}},
								[]any{alSym("ret"), 3},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("b"), 237},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 128}, []any{alSym("<="), alSym("b1"), 159}},
									[]any{alSym("ret"), 3},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 128}, []any{alSym("<="), alSym("b1"), 191}},
									[]any{alSym("ret"), 3},
									[]any{alSym("ret"), 0},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym(">="), alSym("b"), 240}, []any{alSym("<="), alSym("b"), 244}},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("b1"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), alSym("p"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("$x13"), alSym("b1"), []any{alSym("ret"), 0}},
					[]any{
						alSym("$x9"),
						[]any{alSym("b2"), []any{alSym("$x5"), alSym("p"), []any{alSym("+"), alSym("i"), 2}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("b2"), 128}, []any{alSym(">"), alSym("b2"), 191}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("b3"), []any{alSym("$x5"), alSym("p"), []any{alSym("+"), alSym("i"), 3}}},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("b3"), 128}, []any{alSym(">"), alSym("b3"), 191}},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("b"), 240},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 144}, []any{alSym("<="), alSym("b1"), 191}},
									[]any{alSym("ret"), 4},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("b"), 244},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 128}, []any{alSym("<="), alSym("b1"), 143}},
										[]any{alSym("ret"), 4},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 128}, []any{alSym("<="), alSym("b1"), 191}},
										[]any{alSym("ret"), 4},
										[]any{alSym("ret"), 0},
									},
								},
							},
						},
					},
				},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_prof_write_u00xx",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("b")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{
						alSym("$x2"),
						alSym("hi"),
						[]any{alSym("and"), []any{alSym("shr"), alSym("b"), 4}, 15},
						alSym("lo"),
						[]any{alSym("and"), alSym("b"), 15},
						alSym("hc"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("hi"), 10},
							[]any{alSym("+"), alSym("hi"), 48},
							[]any{alSym("+"), alSym("hi"), 87},
						},
						alSym("lc"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("lo"), 10},
							[]any{alSym("+"), alSym("lo"), 48},
							[]any{alSym("+"), alSym("lo"), 87},
						},
					},
				},
				[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 92}},
				[]any{alSym("$x4"), alSym("buf"), 1, 117},
				[]any{alSym("$x4"), alSym("buf"), 2, 48},
				[]any{alSym("$x4"), alSym("buf"), 3, 48},
				[]any{alSym("$x4"), alSym("buf"), 4, alSym("hc")},
				[]any{alSym("$x4"), alSym("buf"), 5, alSym("lc")},
				[]any{
					alSym("call-void"),
					"rt_write_all",
					alSym("fd"),
					[]any{alSym("ptr->i64"), alSym("buf")},
					6,
				},
			},
		},
	}
}

// Core vector, formatting and printing routines rt_prof_write_json_cstr through rt_cli_env_telemetry (part 5 of 5 of xa-air-rt-core-vec-io-routines).
// local
func xaAirRtCoreVecIoPart5() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_prof_write_json_cstr",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("cstr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("cstr"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cstr")}},
					[]any{alSym("$x2"), alSym("start"), 0, alSym("i"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("b"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("b"), 0}, []any{alSym("break")}},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("b"), 128},
							[]any{
								alSym("$x9"),
								[]any{alSym("k"), []any{alSym("call"), "rt_prof_utf8_len", alSym("p"), alSym("i"), alSym("b")}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("k"), 0},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("k")}},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("i"), alSym("start")},
											[]any{
												alSym("call-void"),
												"rt_write_all",
												alSym("fd"),
												[]any{alSym("+"), alSym("cstr"), alSym("start")},
												[]any{alSym("-"), alSym("i"), alSym("start")},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_write_cstr",
											alSym("fd"),
											[]any{alSym("data"), "rt_d_profj_ufffd"},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										[]any{alSym("set!"), alSym("start"), alSym("i")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("b"), 34},
									[]any{alSym("=="), alSym("b"), 92},
									[]any{alSym("<"), alSym("b"), 32},
									[]any{alSym("=="), alSym("b"), 127},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("i"), alSym("start")},
										[]any{
											alSym("call-void"),
											"rt_write_all",
											alSym("fd"),
											[]any{alSym("+"), alSym("cstr"), alSym("start")},
											[]any{alSym("-"), alSym("i"), alSym("start")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("b"), 34},
										[]any{
											alSym("call-void"),
											"rt_write_cstr",
											alSym("fd"),
											[]any{alSym("data"), "rt_d_profj_esc_q"},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("b"), 92},
											[]any{
												alSym("call-void"),
												"rt_write_cstr",
												alSym("fd"),
												[]any{alSym("data"), "rt_d_profj_esc_bs"},
											},
											[]any{alSym("call-void"), "rt_prof_write_u00xx", alSym("fd"), alSym("b")},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									[]any{alSym("set!"), alSym("start"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("i"), alSym("start")},
					[]any{
						alSym("call-void"),
						"rt_write_all",
						alSym("fd"),
						[]any{alSym("+"), alSym("cstr"), alSym("start")},
						[]any{alSym("-"), alSym("i"), alSym("start")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_print_profile",
			[]any{[]any{alSym("json_flag"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("tab"),
					[]any{alSym("sym-addr"), "xa_prof_table"},
					alSym("emitted"),
					0,
					alSym("top"),
					0,
				},
				[]any{
					alSym("$x13"),
					alSym("json_flag"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x13"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0},
							[]any{alSym("ret")},
						},
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_prof_hdr"}},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_hdr"}},
						[]any{
							alSym("$x13"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_end"}},
								[]any{alSym("ret")},
							},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("top"), 25},
					[]any{
						alSym("$x9"),
						[]any{alSym("cur"), alSym("tab"), alSym("best_p"), 0, alSym("best_cyc"), 0},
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
									alSym("calls"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									alSym("cyc"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
								},
								[]any{
									alSym("$x11"),
									[]any{
										alSym("and"),
										[]any{alSym("u>"), alSym("calls"), 0},
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("best_p"), 0},
											[]any{alSym("u>"), alSym("cyc"), alSym("best_cyc")},
										},
									},
									[]any{alSym("$x10"), alSym("best_p"), alSym("cur"), alSym("best_cyc"), alSym("cyc")},
								},
							},
							[]any{alSym("$x23"), alSym("cur"), 24},
						},
						[]any{alSym("$x13"), alSym("best_p"), []any{alSym("break")}},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("nm"),
								[]any{alSym("$x6"), alSym("best_p"), 0},
								alSym("calls"),
								[]any{alSym("$x6"), alSym("best_p"), 8},
								alSym("cyc"),
								[]any{alSym("$x6"), alSym("best_p"), 16},
							},
							[]any{
								alSym("$x13"),
								alSym("json_flag"),
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_prof_at"}},
									[]any{alSym("call-void"), "rt_prof_write_cstr_raw", 2, alSym("nm")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_prof_calls"}},
									[]any{alSym("call-void"), "rt_prof_write_u64", 2, alSym("calls")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_prof_cyc"}},
									[]any{alSym("call-void"), "rt_prof_write_u64", 2, alSym("cyc")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("emitted"), 0},
										[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_comma"}},
									},
									[]any{alSym("$x23"), alSym("emitted"), 1},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_fn"}},
									[]any{alSym("call-void"), "rt_prof_write_json_cstr", 2, alSym("nm")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_calls"}},
									[]any{alSym("call-void"), "rt_prof_write_u64", 2, alSym("calls")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_cyc"}},
									[]any{alSym("call-void"), "rt_prof_write_u64", 2, alSym("cyc")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_rbrace"}},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("best_p")}, 8, 0},
							[]any{alSym("$x23"), alSym("top"), 1},
						},
					},
				},
				[]any{
					alSym("$x12"),
					alSym("json_flag"),
					[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_end"}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_print_profile_empty",
			[]any{[]any{alSym("json_flag"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x12"),
				alSym("json_flag"),
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_hdr"}},
					[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_end"}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_env_prefix_eq1",
			[]any{
				[]any{alSym("ent"), alSym("i64")},
				[]any{alSym("pfx_s"), alSym("val")},
				[]any{alSym("plen"), alSym("i64")},
			},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ent")}},
					[]any{
						alSym("pp"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pfx_s")}, 2}, 16},
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("plen")},
					[]any{
						alSym("$x14"),
						[]any{
							alSym("!="),
							[]any{alSym("$x5"), alSym("ep"), alSym("i")},
							[]any{alSym("$x5"), alSym("pp"), alSym("i")},
						},
						0,
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("$x5"), alSym("ep"), alSym("plen")}, 49},
						[]any{alSym("=="), []any{alSym("$x5"), alSym("ep"), []any{alSym("+"), alSym("plen"), 1}}, 0},
					},
					[]any{alSym("ret"), 1},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_env_telemetry",
			nil,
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
					alSym("flags"),
					0,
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
							alSym("$x11"),
							[]any{alSym("=="), []any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("ent")}, 0}, 65},
							[]any{
								alSym("$x12"),
								[]any{
									alSym("call"),
									"rt_cli_env_prefix_eq1",
									alSym("ent"),
									[]any{alSym("data"), "rt_d_env_gcstats"},
									15,
								},
								[]any{alSym("set!"), alSym("flags"), []any{alSym("or"), alSym("flags"), 1}},
							},
							[]any{
								alSym("$x12"),
								[]any{
									alSym("call"),
									"rt_cli_env_prefix_eq1",
									alSym("ent"),
									[]any{alSym("data"), "rt_d_env_profjson"},
									19,
								},
								[]any{alSym("set!"), alSym("flags"), []any{alSym("or"), alSym("flags"), 2}},
							},
							[]any{
								alSym("$x12"),
								[]any{
									alSym("call"),
									"rt_cli_env_prefix_eq1",
									alSym("ent"),
									[]any{alSym("data"), "rt_d_env_noavx2"},
									14,
								},
								[]any{alSym("set!"), alSym("flags"), []any{alSym("or"), alSym("flags"), 4}},
							},
						},
						[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("flags")},
			},
		},
	}
}

// Returns M4a core vector ops, f64 boxing, polymorphic len/at/put stubs, S-exp formatter, print, and error routines.
// Raw compacted core vector/formatting/printing routines.
// local
func xaAirRtCoreVecIoRaw() any {
	__th_1 := xaAirRtCoreVecIoPart5()
	__th_2 := xaAppendFast(xaAirRtCoreVecIoPart4(), __th_1)
	__th_3 := xaAppendFast(xaAirRtCoreVecIoPart3(), __th_2)
	__th_4 := xaAppendFast(xaAirRtCoreVecIoPart2(), __th_3)
	return xaAppendFast(xaAirRtCoreVecIoPart1(), __th_4)
}

// Public export assembling core vector/formatting/printing routines (eagerly expanded).
func xaAirRtCoreVecIoRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtCoreVecIoRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy core vector/formatting/printing routines keeping compacted bodies unexpanded until reachable.
func xaAirRtCoreVecIoRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtCoreVecIoRaw(), alSym("w2p"), nil, nil)
}

