// [Alien pure view (go) | 16 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Part 1 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_w1d_bytes_byte_slow` .. `rt_b_bytes_u32_at` (9 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart01() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_byte_slow",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
							[]any{alSym("sar"), alSym("w"), 3},
							[]any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")},
						},
					},
					[]any{alSym("b"), alSym("i64"), []any{alSym("and"), alSym("n"), 255}},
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
			alSym("routine"),
			"rt_b_bytes_byte",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_bytes_byte_slow", alSym("x")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("b"), alSym("i64"), []any{alSym("and"), []any{alSym("sar"), alSym("w"), 3}, 255}},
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
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_u32_slow",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{
						alSym("v"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
							[]any{alSym("sar"), alSym("w"), 3},
							[]any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")},
						},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 6160},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, 4},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					16,
					[]any{alSym("and"), alSym("v"), 4294967295},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u32",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_bytes_u32_slow", alSym("x")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
						[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), 24}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
							[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
						},
						[]any{alSym("tailcall"), "rt_w1d_bytes_u32_slow", alSym("x")},
					},
					[]any{alSym("hp-set"), alSym("nxt")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 6160},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, 4},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							16,
							[]any{alSym("and"), []any{alSym("sar"), alSym("w"), 3}, 4294967295},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_u64_slow",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{
						alSym("v"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
							[]any{alSym("sar"), alSym("w"), 3},
							[]any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")},
						},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8208},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, 8},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("v")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, 0},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_bytes_u64_slow", alSym("x")},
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
							alSym("or"),
							[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
							[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
						},
						[]any{alSym("tailcall"), "rt_w1d_bytes_u64_slow", alSym("x")},
					},
					[]any{alSym("hp-set"), alSym("nxt")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8208},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, 8},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, []any{alSym("sar"), alSym("w"), 3}},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, 0},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_concat",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("tailcall"),
					"rt_w1d_string_join_sb",
					alSym("lst"),
					[]any{alSym("data"), "rt_d_empty"},
				},
			},
			[]any{alSym("tailcall"), "rt_w1d_join_nosep", alSym("lst")},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_find_non_ascii",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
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
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
						[]any{alSym("mask"), alSym("i64"), -9187201950435737472},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("pos"), 0},
							[]any{alSym(">"), alSym("pos"), alSym("n")},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("end"), alSym("i64"), alSym("n")}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sb"), 2},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
									[]any{
										alSym("if"),
										[]any{alSym("u>"), []any{alSym("-"), alSym("n"), alSym("pos")}, 64},
										[]any{alSym("set!"), alSym("end"), []any{alSym("+"), alSym("pos"), 64}},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("p"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u>="), []any{alSym("-"), alSym("end"), alSym("pos")}, 32},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("q"), alSym("ptr"), []any{alSym("ptr+"), alSym("p"), alSym("pos")}},
											[]any{
												alSym("a"),
												alSym("i64"),
												[]any{
													alSym("or"),
													[]any{alSym("load"), alSym("i64"), alSym("q"), 0},
													[]any{alSym("load"), alSym("i64"), alSym("q"), 8},
												},
											},
											[]any{
												alSym("b"),
												alSym("i64"),
												[]any{
													alSym("or"),
													[]any{alSym("load"), alSym("i64"), alSym("q"), 16},
													[]any{alSym("load"), alSym("i64"), alSym("q"), 24},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{alSym("and"), []any{alSym("or"), alSym("a"), alSym("b")}, alSym("mask")},
												0,
											},
											[]any{alSym("break")},
										},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 32}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u>="), []any{alSym("-"), alSym("end"), alSym("pos")}, 8},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("and"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("p"), alSym("pos")}, 0},
												alSym("mask"),
											},
											0,
										},
										[]any{alSym("break")},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("end")},
									[]any{
										alSym("if"),
										[]any{
											alSym("u>="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("pos")}},
											128,
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u32_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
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
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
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
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
										14,
									},
								},
								3,
							},
						},
					},
				},
			},
		},
	}
}

// Part 2 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_b_bytes_u64_at` .. `rt_b_bytes_patch_u32` (6 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart02() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_bytes_u64_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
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
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("o"), 0},
							[]any{alSym(">"), alSym("o"), []any{alSym("-"), alSym("slen"), 8}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("u"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
									14,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("shr"), alSym("u"), 60}, 0},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("u"), 3}}},
						},
						[]any{alSym("tailcall"), "rt_w1d_alloc_big2", 1, alSym("u")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_i64_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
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
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("o"), 0},
							[]any{alSym(">"), alSym("o"), []any{alSym("-"), alSym("slen"), 8}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("v"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
									14,
								},
							},
							[]any{alSym("sv"), alSym("i64"), []any{alSym("shl"), alSym("v"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("sar"), alSym("sv"), 3}, alSym("v")},
							[]any{alSym("ret"), []any{alSym("fix-word"), alSym("sv")}},
						},
						[]any{alSym("tailcall"), "rt_w1d_i64_to_val", alSym("v")},
					},
				},
			},
		},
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
						[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}},
						[]any{
							alSym("uv"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 0},
								[]any{alSym("sar"), alSym("wv"), 3},
								[]any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("val_v")},
							},
						},
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("slen")}},
						[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
						[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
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
			[]any{
				[]any{alSym("cur"), alSym("i64")},
				[]any{alSym("ws"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("o"), alSym("i64")},
				[]any{alSym("uv"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
			[]any{
				[]any{alSym("cur"), alSym("i64")},
				[]any{alSym("ws"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("o"), alSym("i64")},
				[]any{alSym("uv"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
							[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 8}},
							[]any{alSym("set!"), alSym("sp"), []any{alSym("ptr+"), alSym("sp"), 8}},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
					[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}},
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
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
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
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 0},
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_bytes_patch_u32_slow",
							[]any{alSym("i64->val"), alSym("ws")},
							alSym("o"),
							[]any{alSym("i64->val"), alSym("wv")},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), alSym("slen"), 24}, -8},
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
							[]any{
								alSym("tailcall"),
								"rt_w1d_bytes_patch_u32_slow",
								[]any{alSym("i64->val"), alSym("ws")},
								alSym("o"),
								[]any{alSym("i64->val"), alSym("wv")},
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
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
							},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("slen")},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("pp"),
								[]any{alSym("+"), 16, alSym("slen")},
								[]any{alSym("trunc"), alSym("i8"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("slen"), 64},
							[]any{
								alSym("tailcall"),
								"rt_w1d_bytes_patch_copy_long",
								alSym("cur"),
								alSym("ws"),
								alSym("slen"),
								alSym("o"),
								[]any{alSym("sar"), alSym("wv"), 3},
							},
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
	}
}

// Fixnum word loads and integer appends: little-endian u16/u56 and big-endian u16/u32 string loads, and the
// low 2, 4, 7 or 8 bytes of an exact integer appended to a strbuf with strbuf-push-byte! ownership semantics.
// local
func xaAirRtW1dBytesWord() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_bytes_u16_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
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
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("o"), 0},
							[]any{alSym(">"), alSym("o"), []any{alSym("-"), alSym("slen"), 2}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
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
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u56_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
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
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("o"), 0},
							[]any{alSym(">"), alSym("o"), []any{alSym("-"), alSym("slen"), 7}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{
									alSym("shr"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("o")}},
										13,
									},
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
			"rt_b_bytes_u16be_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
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
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("o"), 0},
							[]any{alSym(">"), alSym("o"), []any{alSym("-"), alSym("slen"), 2}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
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
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u32be_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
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
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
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
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_word_commit",
			[]any{
				[]any{alSym("out"), alSym("val")},
				[]any{alSym("v"), alSym("i64")},
				[]any{alSym("k"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
				[]any{alSym("k"), alSym("i64")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("v"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")}}},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wx"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wx"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word", alSym("sb"), alSym("x"), alSym("k"), 1},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ws")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
							208,
						},
						[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word", alSym("sb"), alSym("x"), alSym("k"), 1},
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
									[]any{alSym("+"), alSym("n"), alSym("k")},
									[]any{alSym("load"), alSym("i64"), alSym("p"), 11},
								},
								[]any{alSym("=="), []any{alSym("call"), "rt_w1d_strbuf_writable", alSym("sb")}, 0},
							},
							[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word", alSym("sb"), alSym("x"), alSym("k"), 1},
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
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_u16",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word", alSym("sb"), alSym("x"), 2, 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_u16",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word_fbip", alSym("sb"), alSym("x"), 2},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_u32",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word", alSym("sb"), alSym("x"), 4, 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_u32",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word_fbip", alSym("sb"), alSym("x"), 4},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_u56",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word", alSym("sb"), alSym("x"), 7, 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_u56",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word_fbip", alSym("sb"), alSym("x"), 7},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_u64",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word", alSym("sb"), alSym("x"), 8, 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_u64",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_word_fbip", alSym("sb"), alSym("x"), 8},
		},
	}
}

// Part 3 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_w1d_find_byte_words` .. `rt_w1d_find_byte_short` (2 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart03() any {
	return []any{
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
						alSym("if"),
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
						[]any{
							alSym("tailcall"),
							"rt_w1x_find_byte_avx",
							alSym("sp"),
							alSym("start"),
							alSym("slen"),
							alSym("target"),
						},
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
						alSym("if"),
						[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("start")}, 16},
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
						alSym("let*"),
						[]any{
							[]any{alSym("pos"), alSym("i64"), alSym("start")},
							[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("slen"), 8}},
							[]any{alSym("ones"), alSym("i64"), 72340172838076673},
							[]any{alSym("highs"), alSym("i64"), -9187201950435737472},
							[]any{alSym("pat"), alSym("i64"), []any{alSym("*"), alSym("target"), alSym("ones")}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), alSym("pos"), alSym("lim")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("x"),
										alSym("i64"),
										[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")}, alSym("pat")},
									},
									[]any{
										alSym("hz"),
										alSym("i64"),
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
						alSym("let*"),
						[]any{
							[]any{alSym("pos"), alSym("i64"), alSym("start")},
							[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("slen"), 8}},
							[]any{alSym("ones"), alSym("i64"), 72340172838076673},
							[]any{alSym("highs"), alSym("i64"), -9187201950435737472},
							[]any{alSym("pat"), alSym("i64"), []any{alSym("*"), alSym("target"), alSym("ones")}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), alSym("pos"), alSym("lim")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("x"),
										alSym("i64"),
										[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")}, alSym("pat")},
									},
									[]any{
										alSym("hz"),
										alSym("i64"),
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
		[]any{
			alSym("routine"),
			"rt_w1d_find_byte_short",
			[]any{
				[]any{alSym("sp"), alSym("ptr")},
				[]any{alSym("p1"), alSym("i64")},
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
								alSym("if"),
								[]any{alSym("!="), alSym("m0"), 0},
								[]any{
									alSym("ret"),
									[]any{
										alSym("fix-word"),
										[]any{alSym("shl"), []any{alSym("+"), alSym("p1"), []any{alSym("ctz"), alSym("m0")}}, 3},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("pos"), alSym("i64"), []any{alSym("+"), alSym("p1"), 16}},
									[]any{alSym("cap"), alSym("i64"), []any{alSym("+"), alSym("p1"), 144}},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("cap"), alSym("slen")},
									[]any{alSym("set!"), alSym("cap"), alSym("slen")},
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
								alSym("if"),
								[]any{alSym("!="), []any{alSym("vred"), alSym("min"), alSym("e0")}, 0},
								[]any{
									alSym("ret"),
									[]any{
										alSym("fix-word"),
										[]any{
											alSym("shl"),
											[]any{alSym("+"), alSym("p1"), []any{alSym("ctz"), []any{alSym("vmask"), alSym("e0")}}},
											3,
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("p2"), alSym("i64"), []any{alSym("+"), alSym("p1"), 16}}},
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
											alSym("if"),
											[]any{alSym("!="), []any{alSym("vred"), alSym("min"), alSym("e1")}, 0},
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
						alSym("if"),
						[]any{alSym(">"), []any{alSym("+"), alSym("p1"), 8}, alSym("slen")},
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
						alSym("let*"),
						[]any{
							[]any{alSym("ones"), alSym("i64"), 72340172838076673},
							[]any{alSym("pat"), alSym("i64"), []any{alSym("*"), alSym("target"), alSym("ones")}},
							[]any{
								alSym("x0"),
								alSym("i64"),
								[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("p1")}, alSym("pat")},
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
									-9187201950435737472,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("hz0"), 0},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{
										alSym("shl"),
										[]any{alSym("+"), alSym("p1"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hz0")}, 3}},
										3,
									},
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
			},
		},
	}
}

// Part 4 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_b_bytes_find_byte` .. `rt_b_bytes_skip_ws` (2 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart04() any {
	return []any{
		[]any{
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
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("byte_v")}},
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
									[]any{alSym("+"), alSym("ws"), 6},
									[]any{alSym("or"), alSym("wstart"), alSym("wb")},
								},
								7,
							},
							0,
						},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_bytes_find_byte_full",
						[]any{alSym("i64->val"), alSym("ws")},
						[]any{alSym("i64->val"), alSym("wstart")},
						[]any{alSym("i64->val"), alSym("wb")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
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
						alSym("let"),
						[]any{
							[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}},
							[]any{
								alSym("target"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("sar"), alSym("wb"), 3}, 255},
							},
						},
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
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
														alSym("vt"),
													},
												},
											},
										},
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
											alSym("let"),
											[]any{
												[]any{alSym("p"), alSym("i64"), []any{alSym("+"), alSym("pos"), 16}},
												[]any{alSym("cap"), alSym("i64"), []any{alSym("+"), alSym("pos"), 144}},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("cap"), alSym("slen")},
												[]any{alSym("set!"), alSym("cap"), alSym("slen")},
											},
											[]any{
												alSym("while"),
												[]any{alSym("<="), []any{alSym("+"), alSym("p"), 32}, alSym("cap")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("v0"),
															[]any{alSym("vec"), alSym("i8"), 16},
															[]any{
																alSym("veq"),
																[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("p")},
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
																	[]any{alSym("+"), alSym("p"), 16},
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
																		[]any{alSym("shl"), []any{alSym("+"), alSym("p"), []any{alSym("ctz"), alSym("ma")}}, 3},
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
																				[]any{alSym("+"), alSym("p"), 16},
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
												[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 32}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("<="), []any{alSym("+"), alSym("p"), 16}, alSym("cap")},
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
																	[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("p")},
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
																[]any{alSym("shl"), []any{alSym("+"), alSym("p"), []any{alSym("ctz"), alSym("m1")}}, 3},
															},
														},
													},
													[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 16}},
												},
											},
											[]any{
												alSym("tailcall"),
												"rt_w1d_find_byte_words",
												alSym("sp"),
												alSym("p"),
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
									alSym("pos"),
									alSym("slen"),
									alSym("target"),
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("tailcall"),
									"rt_w1d_find_byte_short",
									alSym("sp"),
									alSym("pos"),
									alSym("slen"),
									alSym("target"),
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_skip_ws",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("or"), []any{alSym("+"), alSym("ws"), 6}, alSym("wstart")}, 7},
							0,
						},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_bytes_skip_ws_full",
						[]any{alSym("i64->val"), alSym("ws")},
						[]any{alSym("i64->val"), alSym("wstart")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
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
						alSym("let"),
						[]any{
							[]any{
								alSym("b0"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("ws")},
										[]any{alSym("+"), alSym("pos"), 14},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("b0"), 32},
							[]any{alSym("ret"), []any{alSym("i64->val"), alSym("wstart")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("b0"), 32},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("b0"), 10},
									[]any{alSym("and"), []any{alSym("!="), alSym("b0"), 9}, []any{alSym("!="), alSym("b0"), 13}},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), alSym("wstart")}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("pos1"), alSym("i64"), []any{alSym("+"), alSym("pos"), 1}}},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("pos1"), alSym("slen")},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("b1"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("ws")},
											[]any{alSym("+"), alSym("pos"), 15},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("b1"), 32},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), 8}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("b1"), 32},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("b1"), 10},
										[]any{alSym("and"), []any{alSym("!="), alSym("b1"), 9}, []any{alSym("!="), alSym("b1"), 13}},
									},
									[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), 8}}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pos2"), alSym("i64"), []any{alSym("+"), alSym("pos"), 2}}},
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
													alSym("if"),
													[]any{alSym("!="), alSym("m"), 0},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("p0"),
																alSym("i64"),
																[]any{alSym("+"), alSym("pos2"), []any{alSym("ctz"), alSym("m")}},
															},
															[]any{
																alSym("b"),
																alSym("i64"),
																[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("p0")}},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("u>"), alSym("b"), 32},
															[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("p0"), 3}}},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("!="), alSym("b"), 10},
																[]any{alSym("and"), []any{alSym("!="), alSym("b"), 9}, []any{alSym("!="), alSym("b"), 13}},
															},
															[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("p0"), 3}}},
														},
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
		},
	}
}

// Part 5 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_w1d_skip_ws_rest` .. `rt_b_bytes_scan_atom` (2 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart05() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_skip_ws_rest",
			[]any{
				[]any{alSym("sp_i"), alSym("i64")},
				[]any{alSym("pos"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
									alSym("if"),
									[]any{alSym("!="), alSym("m0"), 0},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("p0"),
												alSym("i64"),
												[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m0")}},
											},
											[]any{
												alSym("b0"),
												alSym("i64"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("p0")}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("u>"), alSym("b0"), 32},
											[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("p0"), 3}}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("b0"), 10},
												[]any{alSym("and"), []any{alSym("!="), alSym("b0"), 9}, []any{alSym("!="), alSym("b0"), 13}},
											},
											[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("p0"), 3}}},
										},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("p0"), 1}},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("nonsp"), alSym("i64"), 0}},
										[]any{
											alSym("while"),
											[]any{alSym("=="), 1, 1},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("m"),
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
													alSym("if"),
													[]any{alSym("=="), alSym("m"), 0},
													[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
													[]any{
														alSym("progn"),
														[]any{
															alSym("set!"),
															alSym("pos"),
															[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}},
														},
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
																[]any{alSym("u>"), alSym("b"), 32},
																[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym("!="), alSym("b"), 10},
																	[]any{alSym("and"), []any{alSym("!="), alSym("b"), 9}, []any{alSym("!="), alSym("b"), 13}},
																},
																[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
															},
															[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
															[]any{alSym("set!"), alSym("nonsp"), []any{alSym("+"), alSym("nonsp"), 1}},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym(">="), alSym("nonsp"), 2},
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
																[]any{alSym("tailcall"), "rt_w1x_skip_ws_avx", alSym("sp"), alSym("pos"), alSym("slen")},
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
									alSym("if"),
									[]any{alSym("u>"), alSym("b"), 32},
									[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("b"), 32},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("b"), 10},
											[]any{alSym("and"), []any{alSym("!="), alSym("b"), 9}, []any{alSym("!="), alSym("b"), 13}},
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
									},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("if"),
							[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("pos")}, 16},
							[]any{alSym("tailcall"), "rt_w1x_skip_ws_avx", alSym("sp"), alSym("pos"), alSym("slen")},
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
						[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("slen"), 7}},
						[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("slen"), 3}},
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
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("lim4")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c0"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c0")}},
									0,
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c1"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 1}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c1")}},
									0,
								},
								[]any{
									alSym("ret"),
									[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 1}, 3}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c2"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 2}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c2")}},
									0,
								},
								[]any{
									alSym("ret"),
									[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 2}, 3}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c3"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 3}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c3")}},
									0,
								},
								[]any{
									alSym("ret"),
									[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 3}, 3}},
								},
							},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("slen")},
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
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
									0,
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
							},
						},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("or"), []any{alSym("+"), alSym("ws"), 6}, alSym("wstart")}, 7},
							0,
						},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_bytes_scan_atom_full",
						[]any{alSym("i64->val"), alSym("ws")},
						[]any{alSym("i64->val"), alSym("wstart")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("pos"), alSym("slen")},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("pos"), 0},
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
						alSym("let"),
						[]any{
							[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ws")}},
							[]any{
								alSym("lut"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
							},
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
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 14}},
										},
									},
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), alSym("wstart")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), []any{alSym("+"), alSym("pos"), 8}, alSym("slen")},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("slen")},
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
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 14}},
													},
												},
											},
											0,
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
							},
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
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 15}},
										},
									},
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), 8}}},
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
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 16}},
										},
									},
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), 16}}},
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
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 17}},
										},
									},
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), 24}}},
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
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 18}},
										},
									},
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), 32}}},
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
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 19}},
										},
									},
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), 40}}},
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
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 20}},
										},
									},
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), 48}}},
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
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 21}},
										},
									},
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wstart"), 56}}},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_scan_atom_rest",
							[]any{alSym("ptr+"), alSym("sp"), 14},
							[]any{alSym("+"), alSym("pos"), 8},
							alSym("slen"),
						},
					},
				},
			},
		},
	}
}

// Part 6 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_w1d_scan_atom_rest` .. `rt_w1d_json_special` (2 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart06() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_scan_atom_rest",
			[]any{
				[]any{alSym("sp"), alSym("ptr")},
				[]any{alSym("pos"), alSym("i64")},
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
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m0"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("lut"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
										},
										[]any{
											alSym("idx0"),
											alSym("i64"),
											[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m0")}},
										},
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
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), alSym("sp"), alSym("idx0")},
													},
												},
											},
											0,
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx0"), 3}}},
									},
									[]any{
										alSym("set!"),
										alSym("m0"),
										[]any{alSym("and"), alSym("m0"), []any{alSym("-"), alSym("m0"), 1}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("!="), alSym("m0"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("idx"),
													alSym("i64"),
													[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m0")}},
												},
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
											[]any{
												alSym("set!"),
												alSym("m0"),
												[]any{alSym("and"), alSym("m0"), []any{alSym("-"), alSym("m0"), 1}},
											},
										},
									},
								},
							},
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
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("m1"), 0},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("lut"),
													alSym("ptr"),
													[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
												},
												[]any{
													alSym("idx1"),
													alSym("i64"),
													[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m1")}},
												},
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
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i8"), alSym("sp"), alSym("idx1")},
															},
														},
													},
													0,
												},
												[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx1"), 3}}},
											},
											[]any{
												alSym("set!"),
												alSym("m1"),
												[]any{alSym("and"), alSym("m1"), []any{alSym("-"), alSym("m1"), 1}},
											},
											[]any{
												alSym("while"),
												[]any{alSym("!="), alSym("m1"), 0},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("idx"),
															alSym("i64"),
															[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m1")}},
														},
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
													[]any{
														alSym("set!"),
														alSym("m1"),
														[]any{alSym("and"), alSym("m1"), []any{alSym("-"), alSym("m1"), 1}},
													},
												},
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
								[]any{alSym("tailcall"), "rt_w1x_scan_atom_avx", alSym("sp"), alSym("pos"), alSym("slen")},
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
										alSym("if"),
										[]any{alSym("!="), alSym("m"), 0},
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
													alSym("let"),
													[]any{
														[]any{
															alSym("idx"),
															alSym("i64"),
															[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}},
														},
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
						alSym("if"),
						[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
						[]any{alSym("tailcall"), "rt_w1x_scan_atom_avx", alSym("sp"), alSym("pos"), alSym("slen")},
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
								alSym("let*"),
								[]any{
									[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")}},
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{alSym("or"), alSym("w"), []any{alSym("-"), alSym("w"), 3255307777713450285}},
									},
									[]any{alSym("x"), alSym("i64"), []any{alSym("xor"), alSym("w"), 4268070197446523707}},
								},
								[]any{
									alSym("set!"),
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
								},
								[]any{alSym("set!"), alSym("x"), []any{alSym("xor"), alSym("w"), 6944656592455360608}},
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
												[]any{alSym("-"), alSym("x"), alSym("c01")},
												[]any{alSym("xor"), alSym("x"), -1},
											},
										},
										-9187201950435737472,
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("m"), 0},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("idx"),
												alSym("i64"),
												[]any{alSym("+"), alSym("pos"), []any{alSym("shr"), []any{alSym("ctz"), alSym("m")}, 3}},
											},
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
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
								},
							},
							0,
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_json_special",
			[]any{
				[]any{alSym("sp_i"), alSym("i64")},
				[]any{alSym("pos"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sp_i")}}},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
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
										alSym("quote_v"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, 34},
									},
									[]any{
										alSym("slash_v"),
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
											[]any{
												alSym("hit"),
												alSym("i64"),
												[]any{
													alSym("vmask"),
													[]any{
														alSym("vor"),
														[]any{alSym("vgt"), alSym("v32"), alSym("w")},
														[]any{
															alSym("vor"),
															[]any{alSym("veq"), alSym("w"), alSym("quote_v")},
															[]any{alSym("veq"), alSym("w"), alSym("slash_v")},
														},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("hit"), 0},
											[]any{
												alSym("ret"),
												[]any{
													alSym("fix-word"),
													[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("hit")}}, 3},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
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
								alSym("let*"),
								[]any{
									[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")}},
									[]any{alSym("q"), alSym("i64"), []any{alSym("xor"), alSym("w"), 2459565876494606882}},
									[]any{alSym("b"), alSym("i64"), []any{alSym("xor"), alSym("w"), 6655295901103053916}},
									[]any{
										alSym("low"),
										alSym("i64"),
										[]any{alSym("or"), alSym("w"), []any{alSym("-"), alSym("w"), 2314885530818453536}},
									},
									[]any{
										alSym("m"),
										alSym("i64"),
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
									},
									[]any{alSym("hit"), alSym("i64"), []any{alSym("and"), alSym("m"), -9187201950435737472}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hit"), 0},
									[]any{
										alSym("ret"),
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
	}
}

// Part 7 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_w1d_bounded_scan` .. `rt_w1d_strbuf_err` (7 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart07() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_bounded_scan",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
				[]any{alSym("mode"), alSym("i64")},
				[]any{alSym("target"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("a"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("b"), alSym("i64"), []any{alSym("val->i64"), alSym("end")}},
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
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
						[]any{alSym("lo"), alSym("i64"), []any{alSym("sar"), alSym("a"), 3}},
						[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("b"), 3}},
					},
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
						[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("mode"), 0},
							[]any{
								alSym("tailcall"),
								"rt_w1d_find_byte_words",
								alSym("sp"),
								alSym("lo"),
								alSym("hi"),
								alSym("target"),
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("mode"), 1},
							[]any{
								alSym("tailcall"),
								"rt_w1d_json_special",
								[]any{alSym("+"), alSym("ws"), 14},
								alSym("lo"),
								alSym("hi"),
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_skip_ws_rest",
							[]any{alSym("+"), alSym("ws"), 14},
							alSym("lo"),
							alSym("hi"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_find_byte_in",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
				[]any{alSym("ch"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("a"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("b"), alSym("i64"), []any{alSym("val->i64"), alSym("end")}},
					[]any{alSym("wch"), alSym("i64"), []any{alSym("val->i64"), alSym("ch")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{alSym("or"), []any{alSym("xor"), alSym("ws"), 2}, alSym("a")},
								[]any{alSym("or"), alSym("b"), alSym("wch")},
							},
							7,
						},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wch"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
							[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
						[]any{alSym("lo"), alSym("i64"), []any{alSym("sar"), alSym("a"), 3}},
						[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("b"), 3}},
						[]any{
							alSym("target"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("sar"), alSym("wch"), 3}, 255},
						},
					},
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
						alSym("if"),
						[]any{alSym("=="), alSym("lo"), alSym("hi")},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("-"), alSym("hi"), alSym("lo")}, 16},
							[]any{
								alSym("progn"),
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("lo"), alSym("hi")},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("lo")}},
											alSym("target"),
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("lo"), 3}}},
									},
									[]any{alSym("set!"), alSym("lo"), []any{alSym("+"), alSym("lo"), 1}},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
							},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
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
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("lo")},
													alSym("vt"),
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("m0"), 0},
										[]any{
											alSym("ret"),
											[]any{
												alSym("fix-word"),
												[]any{alSym("shl"), []any{alSym("+"), alSym("lo"), []any{alSym("ctz"), alSym("m0")}}, 3},
											},
										},
									},
									[]any{alSym("set!"), alSym("lo"), []any{alSym("+"), alSym("lo"), 16}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("lo"), alSym("hi")},
										[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), []any{alSym("-"), alSym("hi"), alSym("lo")}, 16},
										[]any{
											alSym("progn"),
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("lo"), alSym("hi")},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("lo")}},
														alSym("target"),
													},
													[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("lo"), 3}}},
												},
												[]any{alSym("set!"), alSym("lo"), []any{alSym("+"), alSym("lo"), 1}},
											},
											[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
										},
									},
									[]any{
										alSym("tailcall"),
										"rt_w1d_find_byte_words",
										alSym("sp"),
										alSym("lo"),
										alSym("hi"),
										alSym("target"),
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("tailcall"),
									"rt_w1d_find_byte_words",
									alSym("sp"),
									alSym("lo"),
									alSym("hi"),
									alSym("target"),
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_find_json_special",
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
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("a"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("b"), alSym("i64"), []any{alSym("val->i64"), alSym("end")}},
				},
				[]any{
					alSym("if"),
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
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
							[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
						[]any{alSym("lo"), alSym("i64"), []any{alSym("sar"), alSym("a"), 3}},
						[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("b"), 3}},
					},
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
						alSym("if"),
						[]any{alSym("=="), alSym("lo"), alSym("hi")},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("-"), alSym("hi"), alSym("lo")}, 16},
							[]any{
								alSym("progn"),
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
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("w"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("lo")},
										},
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
										[]any{
											alSym("hit"),
											alSym("i64"),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("vor"),
													[]any{alSym("vgt"), alSym("v32"), alSym("w")},
													[]any{
														alSym("vor"),
														[]any{alSym("veq"), alSym("w"), alSym("qv")},
														[]any{alSym("veq"), alSym("w"), alSym("sv")},
													},
												},
											},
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
									[]any{alSym("set!"), alSym("lo"), []any{alSym("+"), alSym("lo"), 16}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("lo"), alSym("hi")},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), []any{alSym("-"), alSym("hi"), alSym("lo")}, 16},
										[]any{
											alSym("progn"),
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
									[]any{
										alSym("tailcall"),
										"rt_w1d_json_special",
										[]any{alSym("+"), alSym("ws"), 14},
										alSym("lo"),
										alSym("hi"),
									},
								},
							},
							[]any{
								alSym("portable"),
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
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_skip_json_ws",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_bounded_scan", alSym("s"), alSym("start"), alSym("end"), 2, 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_alloc",
			[]any{[]any{alSym("cap"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("size"), alSym("i64"), []any{alSym("and"), []any{alSym("+"), alSym("cap"), 31}, -8}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("size")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("size"), 8}, 208},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("cap")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("memset"),
						[]any{alSym("ptr+"), alSym("pp"), 24},
						[]any{alSym("trunc"), alSym("i8"), 0},
						[]any{alSym("-"), alSym("size"), 24},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbufp",
			[]any{[]any{alSym("sb"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
	}
}

// Part 8 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_b_strbuf_new` .. `rt_w1d_strbuf_copy_commit` (9 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart08() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_strbuf_new",
			[]any{[]any{alSym("cap"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("cap")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}},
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
					alSym("let"),
					[]any{
						[]any{
							alSym("size"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("<"), alSym("n"), 32}, 32, alSym("n")},
						},
					},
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
			[]any{[]any{alSym("sb"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_err", alSym("sb")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
							248,
						},
						208,
					},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_err", alSym("sb")},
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
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sb")}, 5}},
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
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
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ab"), 0},
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("or"), []any{alSym("=="), alSym("mode"), 0}, []any{alSym("=="), alSym("mode"), 3}},
								[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
								[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
							},
							1,
							0,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_room",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("extra"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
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
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{alSym("val->i64"), []any{alSym("call"), "rt_b_strbufp", alSym("sb")}},
					[]any{alSym("val->i64"), []any{nil}},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call"), "rt_w1d_strbuf_err", alSym("sb")},
					[]any{alSym("ret"), []any{nil}, 0},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("sb")}}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 3}},
					[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 11}},
					[]any{alSym("need"), alSym("i64"), []any{alSym("+"), alSym("n"), alSym("extra")}},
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
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 19}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("sb")}, 19}},
							alSym("n"),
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
							alSym("store"),
							alSym("i8"),
							alSym("p"),
							[]any{alSym("+"), alSym("n"), 19},
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("sar"), alSym("w"), 3}},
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
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_byte", alSym("sb"), alSym("b"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_byte",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}},
						[]any{alSym("mode"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
							[]any{alSym("=="), alSym("mode"), 2},
						},
						[]any{alSym("tailcall"), "rt_w1d_strbuf_push_byte", alSym("sb"), alSym("b"), 1},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ws")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
								208,
							},
							[]any{alSym("tailcall"), "rt_w1d_strbuf_push_byte", alSym("sb"), alSym("b"), 1},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 3}},
								[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 11}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>="), alSym("n"), alSym("cap")},
								[]any{alSym("tailcall"), "rt_w1d_strbuf_push_byte", alSym("sb"), alSym("b"), 1},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("ws"), 5}},
									[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
									[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
									[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{
											alSym("and"),
											[]any{alSym("u>="), alSym("obj"), alSym("ns")},
											[]any{alSym("u>="), alSym("obj"), alSym("ab")},
											[]any{alSym("u<"), alSym("obj"), alSym("ne")},
										},
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("ab"), 0},
											[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
											[]any{alSym("or"), []any{alSym("=="), alSym("mode"), 0}, []any{alSym("=="), alSym("mode"), 3}},
											[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
											[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
										},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i8"),
											alSym("p"),
											[]any{alSym("+"), alSym("n"), 19},
											[]any{alSym("trunc"), alSym("i8"), []any{alSym("sar"), alSym("wb"), 3}},
										},
										[]any{alSym("store"), alSym("i64"), alSym("p"), 3, []any{alSym("+"), alSym("n"), 1}},
										[]any{alSym("ret"), alSym("sb")},
									},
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
				[]any{alSym("lo"), alSym("i64")},
				[]any{alSym("count"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("count"), 0}, []any{alSym("ret"), alSym("out")}},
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
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("count"), 16},
					[]any{alSym("memcpy"), alSym("dst"), alSym("src"), alSym("count")},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("count"), 8},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("dst"),
								0,
								[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("dst"),
								[]any{alSym("-"), alSym("count"), 8},
								[]any{alSym("load"), alSym("i64"), alSym("src"), []any{alSym("-"), alSym("count"), 8}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("count"), 4},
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
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("count"), 2},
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
										[]any{alSym("-"), alSym("count"), 1},
										[]any{alSym("load"), alSym("i8"), alSym("src"), []any{alSym("-"), alSym("count"), 1}},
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
					alSym("store"),
					alSym("i64"),
					alSym("p"),
					3,
					[]any{alSym("+"), alSym("n"), alSym("count")},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
	}
}

// Part 9 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_w1d_strbuf_copy_span` .. `rt_fbip_strbuf_push_slice` (7 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart09() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_copy_span",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("lo"), alSym("i64")},
				[]any{alSym("count"), alSym("i64")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("unique"), 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_strbuf_room", alSym("sb"), alSym("count")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("n"), 0},
						[]any{
							alSym("tailcall"),
							"rt_w1d_strbuf_copy_commit",
							alSym("sb"),
							alSym("s"),
							alSym("lo"),
							alSym("count"),
							alSym("n"),
						},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_str", alSym("sb"), alSym("s"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_str",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("count"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}},
						[]any{alSym("mode"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
							[]any{alSym("=="), alSym("mode"), 2},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_strbuf_copy_span",
							alSym("sb"),
							alSym("s"),
							0,
							alSym("count"),
							1,
						},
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
							[]any{
								alSym("tailcall"),
								"rt_w1d_strbuf_copy_span",
								alSym("sb"),
								alSym("s"),
								0,
								alSym("count"),
								1,
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("count"), 0}, []any{alSym("ret"), alSym("sb")}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 3}},
								[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 11}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("n"), alSym("count")}, alSym("cap")},
								[]any{
									alSym("tailcall"),
									"rt_w1d_strbuf_copy_span",
									alSym("sb"),
									alSym("s"),
									0,
									alSym("count"),
									1,
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("wb"), 5}},
									[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
									[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
									[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{
											alSym("and"),
											[]any{alSym("u>="), alSym("obj"), alSym("ns")},
											[]any{alSym("u>="), alSym("obj"), alSym("ab")},
											[]any{alSym("u<"), alSym("obj"), alSym("ne")},
										},
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("ab"), 0},
											[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
											[]any{alSym("or"), []any{alSym("=="), alSym("mode"), 0}, []any{alSym("=="), alSym("mode"), 3}},
											[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
											[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("src"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}},
											[]any{
												alSym("dst"),
												alSym("ptr"),
												[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("n"), 19}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("count"), 16},
											[]any{alSym("memcpy"), alSym("dst"), alSym("src"), alSym("count")},
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("count"), 8},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dst"),
														0,
														[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dst"),
														[]any{alSym("-"), alSym("count"), 8},
														[]any{alSym("load"), alSym("i64"), alSym("src"), []any{alSym("-"), alSym("count"), 8}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("count"), 4},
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
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("count"), 2},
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
																[]any{alSym("-"), alSym("count"), 1},
																[]any{alSym("load"), alSym("i8"), alSym("src"), []any{alSym("-"), alSym("count"), 1}},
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
							[]any{
								alSym("tailcall"),
								"rt_w1d_strbuf_copy_span",
								alSym("sb"),
								alSym("s"),
								0,
								alSym("count"),
								1,
							},
						},
					},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("a"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("b"), alSym("i64"), []any{alSym("val->i64"), alSym("end")}},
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
					alSym("let"),
					[]any{
						[]any{alSym("lo"), alSym("i64"), []any{alSym("sar"), alSym("a"), 3}},
						[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("b"), 3}},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("a"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("b"), alSym("i64"), []any{alSym("val->i64"), alSym("end")}},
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
					alSym("let"),
					[]any{
						[]any{alSym("lo"), alSym("i64"), []any{alSym("sar"), alSym("a"), 3}},
						[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("b"), 3}},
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
						alSym("let*"),
						[]any{
							[]any{alSym("count"), alSym("i64"), []any{alSym("-"), alSym("hi"), alSym("lo")}},
							[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}},
							[]any{alSym("mode"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
								[]any{alSym("=="), alSym("mode"), 2},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_strbuf_copy_span",
								alSym("sb"),
								alSym("s"),
								alSym("lo"),
								alSym("count"),
								1,
							},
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
								[]any{
									alSym("tailcall"),
									"rt_w1d_strbuf_copy_span",
									alSym("sb"),
									alSym("s"),
									alSym("lo"),
									alSym("count"),
									1,
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("count"), 0}, []any{alSym("ret"), alSym("sb")}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 3}},
									[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 11}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), []any{alSym("+"), alSym("n"), alSym("count")}, alSym("cap")},
									[]any{
										alSym("tailcall"),
										"rt_w1d_strbuf_copy_span",
										alSym("sb"),
										alSym("s"),
										alSym("lo"),
										alSym("count"),
										1,
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("wb"), 5}},
										[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
										[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
										[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{
												alSym("and"),
												[]any{alSym("u>="), alSym("obj"), alSym("ns")},
												[]any{alSym("u>="), alSym("obj"), alSym("ab")},
												[]any{alSym("u<"), alSym("obj"), alSym("ne")},
											},
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("ab"), 0},
												[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
												[]any{alSym("or"), []any{alSym("=="), alSym("mode"), 0}, []any{alSym("=="), alSym("mode"), 3}},
												[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
												[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("src"),
													alSym("ptr"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("ws"), 14}, alSym("lo")}},
												},
												[]any{
													alSym("dst"),
													alSym("ptr"),
													[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("n"), 19}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("count"), 16},
												[]any{alSym("memcpy"), alSym("dst"), alSym("src"), alSym("count")},
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("count"), 8},
													[]any{
														alSym("progn"),
														[]any{
															alSym("store"),
															alSym("i64"),
															alSym("dst"),
															0,
															[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															alSym("dst"),
															[]any{alSym("-"), alSym("count"), 8},
															[]any{alSym("load"), alSym("i64"), alSym("src"), []any{alSym("-"), alSym("count"), 8}},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("count"), 4},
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
														[]any{
															alSym("if"),
															[]any{alSym(">="), alSym("count"), 2},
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
																	[]any{alSym("-"), alSym("count"), 1},
																	[]any{alSym("load"), alSym("i8"), alSym("src"), []any{alSym("-"), alSym("count"), 1}},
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
								[]any{
									alSym("tailcall"),
									"rt_w1d_strbuf_copy_span",
									alSym("sb"),
									alSym("s"),
									alSym("lo"),
									alSym("count"),
									1,
								},
							},
						},
					},
				},
			},
		},
	}
}

// Part 10 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_w1d_strbuf_push_i64` .. `rt_b_strbuf_to_str` (4 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart10() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_i64",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("value"), alSym("val")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("x"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("value")}},
					[]any{alSym("neg"), alSym("i64"), []any{alSym("if"), []any{alSym("<"), alSym("x"), 0}, 1, 0}},
					[]any{
						alSym("m"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("x"), 0},
							[]any{alSym("-"), 0, alSym("x")},
							alSym("x"),
						},
					},
					[]any{
						alSym("digits"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("m"), 10},
							1,
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("m"), 100},
								2,
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("m"), 1000},
									3,
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("m"), 10000},
										4,
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("m"), 100000},
											5,
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("m"), 1000000},
												6,
												[]any{
													alSym("if"),
													[]any{alSym("u<"), alSym("m"), 10000000},
													7,
													[]any{
														alSym("if"),
														[]any{alSym("u<"), alSym("m"), 100000000},
														8,
														[]any{alSym("if"), []any{alSym("u<"), alSym("m"), 1000000000}, 9, 10},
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
					alSym("if"),
					[]any{alSym("=="), alSym("digits"), 10},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("u"), alSym("i64"), []any{alSym("udiv"), alSym("m"), 1000000000}}},
						[]any{
							alSym("while"),
							[]any{alSym("u>="), alSym("u"), 10},
							[]any{alSym("set!"), alSym("u"), []any{alSym("udiv"), alSym("u"), 10}},
							[]any{alSym("set!"), alSym("digits"), []any{alSym("+"), alSym("digits"), 1}},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("count"), alSym("i64"), []any{alSym("+"), alSym("digits"), alSym("neg")}}},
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
								[]any{alSym("i"), alSym("i64"), []any{alSym("+"), alSym("n"), alSym("count"), 18}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u>="), alSym("m"), 10},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("q"), alSym("i64"), []any{alSym("udiv"), alSym("m"), 10}}},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("p"),
										alSym("i"),
										[]any{
											alSym("trunc"),
											alSym("i8"),
											[]any{alSym("+"), []any{alSym("-"), alSym("m"), []any{alSym("*"), alSym("q"), 10}}, 48},
										},
									},
									[]any{alSym("set!"), alSym("m"), alSym("q")},
									[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
								},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("p"),
								alSym("i"),
								[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("m"), 48}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("neg"), 0},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("p"),
									[]any{alSym("+"), alSym("n"), 19},
									[]any{alSym("trunc"), alSym("i8"), 45},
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
		[]any{
			alSym("routine"),
			"rt_b_strbuf_push_i64",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_i64",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("wx"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}},
					[]any{alSym("mode"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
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
						alSym("let*"),
						[]any{
							[]any{alSym("v"), alSym("i64"), []any{alSym("sar"), alSym("wx"), 3}},
							[]any{alSym("neg"), alSym("i64"), []any{alSym("if"), []any{alSym("<"), alSym("v"), 0}, 1, 0}},
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("v"), 0},
									[]any{alSym("-"), 0, alSym("v")},
									alSym("v"),
								},
							},
							[]any{
								alSym("digits"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("m"), 10},
									1,
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("m"), 100},
										2,
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("m"), 1000},
											3,
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("m"), 10000},
												4,
												[]any{
													alSym("if"),
													[]any{alSym("u<"), alSym("m"), 100000},
													5,
													[]any{
														alSym("if"),
														[]any{alSym("u<"), alSym("m"), 1000000},
														6,
														[]any{
															alSym("if"),
															[]any{alSym("u<"), alSym("m"), 10000000},
															7,
															[]any{
																alSym("if"),
																[]any{alSym("u<"), alSym("m"), 100000000},
																8,
																[]any{alSym("if"), []any{alSym("u<"), alSym("m"), 1000000000}, 9, 10},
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
							alSym("if"),
							[]any{alSym("=="), alSym("digits"), 10},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("u"), alSym("i64"), []any{alSym("udiv"), alSym("m"), 1000000000}}},
								[]any{
									alSym("while"),
									[]any{alSym("u>="), alSym("u"), 10},
									[]any{alSym("set!"), alSym("u"), []any{alSym("udiv"), alSym("u"), 10}},
									[]any{alSym("set!"), alSym("digits"), []any{alSym("+"), alSym("digits"), 1}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("count"), alSym("i64"), []any{alSym("+"), alSym("digits"), alSym("neg")}},
								[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 3}},
								[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 11}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("n"), alSym("count")}, alSym("cap")},
								[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 1},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("wb"), 5}},
									[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
									[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
									[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{
											alSym("and"),
											[]any{alSym("u>="), alSym("obj"), alSym("ns")},
											[]any{alSym("u>="), alSym("obj"), alSym("ab")},
											[]any{alSym("u<"), alSym("obj"), alSym("ne")},
										},
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("ab"), 0},
											[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
											[]any{alSym("or"), []any{alSym("=="), alSym("mode"), 0}, []any{alSym("=="), alSym("mode"), 3}},
											[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
											[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("i"), alSym("i64"), []any{alSym("+"), alSym("n"), alSym("count"), 18}}},
										[]any{
											alSym("while"),
											[]any{alSym("u>="), alSym("m"), 10},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("q"), alSym("i64"), []any{alSym("udiv"), alSym("m"), 10}}},
												[]any{
													alSym("store"),
													alSym("i8"),
													alSym("p"),
													alSym("i"),
													[]any{
														alSym("trunc"),
														alSym("i8"),
														[]any{alSym("+"), []any{alSym("-"), alSym("m"), []any{alSym("*"), alSym("q"), 10}}, 48},
													},
												},
												[]any{alSym("set!"), alSym("m"), alSym("q")},
												[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
											},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											alSym("p"),
											alSym("i"),
											[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("m"), 48}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("neg"), 0},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("p"),
												[]any{alSym("+"), alSym("n"), 19},
												[]any{alSym("trunc"), alSym("i8"), 45},
											},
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
							},
							[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_strbuf_to_str",
			[]any{[]any{alSym("sb"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_err", alSym("sb")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
							248,
						},
						208,
					},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_err", alSym("sb")},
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
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("n"), 6}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("n"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("n")}},
							[]any{
								alSym("dst"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 14}},
							},
							[]any{
								alSym("src"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("sb")}, 19}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 64},
							[]any{alSym("memcpy"), alSym("dst"), alSym("src"), alSym("n")},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("n"), 16},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("i"), alSym("i64"), 0},
										[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("n"), 8}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("lim")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dst"),
											alSym("i"),
											[]any{alSym("load"), alSym("i64"), alSym("src"), alSym("i")},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dst"),
										alSym("lim"),
										[]any{alSym("load"), alSym("i64"), alSym("src"), alSym("lim")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("n"), 8},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dst"),
											0,
											[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dst"),
											[]any{alSym("-"), alSym("n"), 8},
											[]any{alSym("load"), alSym("i64"), alSym("src"), []any{alSym("-"), alSym("n"), 8}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("n"), 4},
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
												[]any{alSym("-"), alSym("n"), 4},
												[]any{alSym("load"), alSym("i32"), alSym("src"), []any{alSym("-"), alSym("n"), 4}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("n"), 2},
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
													[]any{alSym("-"), alSym("n"), 1},
													[]any{alSym("load"), alSym("i8"), alSym("src"), []any{alSym("-"), alSym("n"), 1}},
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
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
	}
}

// Part 11 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_b_strbuf_clear` .. `rt_w1d_bytes_find_byte_full` (3 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart11() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_strbuf_clear",
			[]any{[]any{alSym("sb"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_err", alSym("sb")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
							248,
						},
						208,
					},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_err", alSym("sb")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cap"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 11},
						},
					},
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
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_clear",
			[]any{[]any{alSym("sb"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_err", alSym("sb")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
							208,
						},
						[]any{alSym("tailcall"), "rt_w1d_strbuf_err", alSym("sb")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
							[]any{alSym("mode"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("obj"), alSym("ns")},
									[]any{alSym("u>="), alSym("obj"), alSym("ab")},
									[]any{alSym("u<"), alSym("obj"), alSym("ne")},
								},
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("ab"), 0},
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{alSym("or"), []any{alSym("=="), alSym("mode"), 0}, []any{alSym("=="), alSym("mode"), 3}},
									[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), alSym("p"), 3, 0},
								[]any{alSym("ret"), alSym("sb")},
							},
						},
						[]any{alSym("tailcall"), "rt_b_strbuf_clear", alSym("sb")},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("byte_v")}},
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
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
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
							alSym("target"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("sar"), alSym("wb"), 3}, 255},
						},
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
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("f"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
											0,
										},
									},
									[]any{alSym("start_pos"), alSym("i64"), alSym("pos")},
									[]any{alSym("lim"), alSym("i64"), alSym("slen")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("f"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
										[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<="), alSym("f"), 1048576},
										[]any{
											alSym("<"),
											[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
											alSym("slen"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("lim"),
										[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("lim")},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
											alSym("target"),
										},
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
								[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
							},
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
	}
}

// Part 12 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_w1d_bytes_skip_ws_full` .. `rt_w1d_bytes_scan_atom_full` (2 routines), verbatim in template order.
// local
func xaAirRtW1dBytesPart12() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_skip_ws_full",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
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
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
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
					[]any{alSym("if"), []any{alSym("<"), alSym("pos"), 0}, []any{alSym("set!"), alSym("pos"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pos"), alSym("slen")},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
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
							[]any{
								alSym("lut"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_ws"}}},
							},
							[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("slen"), 7}},
							[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("slen"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("f"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
											0,
										},
									},
									[]any{alSym("start_pos"), alSym("i64"), alSym("pos")},
									[]any{alSym("lim"), alSym("i64"), alSym("slen")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("f"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<="), alSym("f"), 1048576},
										[]any{
											alSym("<"),
											[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
											alSym("slen"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("lim"),
										[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("lim")},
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
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
												0,
											},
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
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										alSym("lut"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									},
								},
								0,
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
										alSym("load"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, []any{alSym("+"), 16, alSym("pos")}},
										},
										0,
									},
									2314885530818453536,
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("pos"), alSym("lim4")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c0"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c0")}},
										0,
									},
									[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c1"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 1}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c1")}},
										0,
									},
									[]any{
										alSym("ret"),
										[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 1}, 3}},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c2"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 2}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c2")}},
										0,
									},
									[]any{
										alSym("ret"),
										[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 2}, 3}},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c3"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 3}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c3")}},
										0,
									},
									[]any{
										alSym("ret"),
										[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 3}, 3}},
									},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("pos"), alSym("slen")},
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
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
										0,
									},
									[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_scan_atom_full",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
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
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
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
					[]any{alSym("if"), []any{alSym("<"), alSym("pos"), 0}, []any{alSym("set!"), alSym("pos"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pos"), alSym("slen")},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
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
							[]any{
								alSym("lut"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("f"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
											0,
										},
									},
									[]any{alSym("start_pos"), alSym("i64"), alSym("pos")},
									[]any{alSym("lim"), alSym("i64"), alSym("slen")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("f"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<="), alSym("f"), 1048576},
										[]any{
											alSym("<"),
											[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
											alSym("slen"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("lim"),
										[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("lim")},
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
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
												0,
											},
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
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("slen"), 3}}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("pos"), alSym("lim4")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c0"),
											alSym("i64"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c0")}},
											0,
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c1"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 1}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c1")}},
											0,
										},
										[]any{
											alSym("ret"),
											[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 1}, 3}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c2"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 2}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c2")}},
											0,
										},
										[]any{
											alSym("ret"),
											[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 2}, 3}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c3"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 3}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c3")}},
											0,
										},
										[]any{
											alSym("ret"),
											[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 3}, 3}},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("pos"), alSym("slen")},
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
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
											0,
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
					},
				},
			},
		},
	}
}

// Part 13 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
// `rt_b_bytes_write_file`, verbatim in template order.
// local
func xaAirRtW1dBytesPart13() any {
	return []any{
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
					alSym("let"),
					[]any{
						[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("path")}},
						[]any{alSym("wd"), alSym("i64"), []any{alSym("val->i64"), alSym("data_v")}},
						[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("mode")}},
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
						alSym("let*"),
						[]any{
							[]any{
								alSym("plen"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wp"), 2}},
									8,
								},
							},
							[]any{alSym("pbuf"), alSym("i64"), []any{alSym("+"), []any{alSym("-"), alSym("wp"), 2}, 16}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("plen")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("pbuf")}, alSym("i")},
									},
									0,
								},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_nul"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("m"), alSym("i64"), []any{alSym("and"), []any{alSym("sar"), alSym("wm"), 3}, 4095}},
								[]any{
									alSym("oflags"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("=="), alSym("sb"), 2}, 526913, 524865},
								},
								[]any{
									alSym("fd"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("openat"), -100, alSym("pbuf"), alSym("oflags"), alSym("m")},
								},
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
												alSym("src"),
												alSym("i64"),
												[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
											},
											[]any{
												alSym("st_mode"),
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
												[]any{alSym("!="), []any{alSym("and"), alSym("st_mode"), 61440}, 32768},
											},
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
												[]any{alSym("call-void"), "rt_err_io"},
												[]any{alSym("ret"), []any{nil}},
											},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("dlen"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wd"), 2}},
												8,
											},
										},
										[]any{alSym("dbuf"), alSym("i64"), []any{alSym("+"), []any{alSym("-"), alSym("wd"), 2}, 16}},
										[]any{alSym("off"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("off"), alSym("dlen")},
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
														[]any{alSym("+"), alSym("dbuf"), alSym("off")},
														[]any{alSym("-"), alSym("dlen"), alSym("off")},
													},
												},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
											[]any{
												alSym("if"),
												[]any{alSym("<="), alSym("rc"), 0},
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
													[]any{alSym("call-void"), "rt_err_io"},
													[]any{alSym("ret"), []any{nil}},
												},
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

// Checked overlapping byte-buffer append. Geometric copies always use disjoint initialized ranges.
// local
func xaAirRtW1dBytesBackref() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_backref_commit",
			[]any{
				[]any{alSym("out"), alSym("val")},
				[]any{alSym("dist"), alSym("i64")},
				[]any{alSym("count"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
						alSym("let"),
						[]any{
							[]any{
								alSym("made"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("count"), alSym("dist")},
									alSym("count"),
									alSym("dist"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("made"), 16},
							[]any{alSym("memcpy"), alSym("dst"), alSym("src"), alSym("made")},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("made"), 8},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dst"),
										0,
										[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dst"),
										[]any{alSym("-"), alSym("made"), 8},
										[]any{alSym("load"), alSym("i64"), alSym("src"), []any{alSym("-"), alSym("made"), 8}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("made"), 4},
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
											[]any{alSym("-"), alSym("made"), 4},
											[]any{alSym("load"), alSym("i32"), alSym("src"), []any{alSym("-"), alSym("made"), 4}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("made"), 2},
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
												[]any{alSym("-"), alSym("made"), 1},
												[]any{alSym("load"), alSym("i8"), alSym("src"), []any{alSym("-"), alSym("made"), 1}},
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
							alSym("while"),
							[]any{alSym("<"), alSym("made"), alSym("count")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("left"), alSym("i64"), []any{alSym("-"), alSym("count"), alSym("made")}},
									[]any{
										alSym("take"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("left"), alSym("made")},
											alSym("left"),
											alSym("made"),
										},
									},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("ptr+"), alSym("dst"), alSym("made")},
									alSym("dst"),
									alSym("take"),
								},
								[]any{alSym("set!"), alSym("made"), []any{alSym("+"), alSym("made"), alSym("take")}},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}},
					[]any{alSym("d"), alSym("i64"), []any{alSym("val->i64"), alSym("distance")}},
					[]any{alSym("k"), alSym("i64"), []any{alSym("val->i64"), alSym("length")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_strbuf_err", alSym("sb")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), -5}, 248},
							208,
						},
						[]any{alSym("tailcall"), "rt_w1d_strbuf_err", alSym("sb")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("dist"), alSym("i64"), []any{alSym("sar"), alSym("d"), 3}},
							[]any{alSym("count"), alSym("i64"), []any{alSym("sar"), alSym("k"), 3}},
							[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 3}},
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
						[]any{alSym("if"), []any{alSym("=="), alSym("count"), 0}, []any{alSym("ret"), alSym("sb")}},
						[]any{
							alSym("if"),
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
							[]any{
								alSym("tailcall"),
								"rt_w1d_strbuf_backref_commit",
								alSym("sb"),
								alSym("dist"),
								alSym("count"),
								alSym("n"),
							},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
							alSym("store"),
							alSym("i64"),
							alSym("dst"),
							0,
							[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("dst"),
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
					alSym("store"),
					alSym("i64"),
					alSym("dst"),
					0,
					[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("dst"),
					8,
					[]any{alSym("load"), alSym("i64"), alSym("src"), 8},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("count"), 16},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("dst"),
							16,
							[]any{alSym("load"), alSym("i64"), alSym("src"), 16},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("dst"),
							24,
							[]any{alSym("load"), alSym("i64"), alSym("src"), 24},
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
			"rt_fbip_strbuf_push_backref",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("distance"), alSym("val")},
				[]any{alSym("length"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sb")}},
					[]any{alSym("d"), alSym("i64"), []any{alSym("val->i64"), alSym("distance")}},
					[]any{alSym("k"), alSym("i64"), []any{alSym("val->i64"), alSym("length")}},
					[]any{alSym("dist"), alSym("i64"), []any{alSym("sar"), alSym("d"), 3}},
					[]any{alSym("count"), alSym("i64"), []any{alSym("sar"), alSym("k"), 3}},
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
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
								alSym("and"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-base")}, 0},
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{
									alSym("or"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
								},
								[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
								[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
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
								alSym("let*"),
								[]any{
									[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 3}},
									[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 11}},
									[]any{
										alSym("wide"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("<="), alSym("count"), 16}, 16, 32},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("dist"), alSym("n")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym(">="), alSym("dist"), 16},
												[]any{alSym("u<="), []any{alSym("+"), alSym("n"), alSym("wide")}, alSym("cap")},
											},
											[]any{
												alSym("progn"),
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
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("<="), alSym("count"), 16},
												[]any{alSym("or"), []any{alSym(">="), alSym("dist"), 8}, []any{alSym("<="), alSym("count"), 8}},
												[]any{alSym("u<="), []any{alSym("+"), alSym("n"), alSym("count")}, alSym("cap")},
											},
											[]any{
												alSym("progn"),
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
	}
}

// Returns Wave 1 Data raw byte-buffer routines for little-endian integer packing/patching,
// word-at-a-time byte scanning, whitespace/atom skipping, and binary file output.
func xaAirRtW1dBytesRoutines() any {
	return xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dBytesPart01(),
			xaAirRtW1dBytesPart02(),
			xaAirRtW1dBytesWord(),
			xaAirRtW1dBytesPart03(),
			xaAirRtW1dBytesPart04(),
			xaAirRtW1dBytesPart05(),
			xaAirRtW1dBytesPart06(),
			xaAirRtW1dBytesPart07(),
			xaAirRtW1dBytesPart08(),
			xaAirRtW1dBytesPart09(),
			xaAirRtW1dBytesPart10(),
			xaAirRtW1dBytesPart11(),
			xaAirRtW1dBytesPart12(),
			xaAirRtW1dBytesPart13(),
			xaAirRtW1dBytesBackref(),
		},
	)
}

