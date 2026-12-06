// [Alien pure view (go) | 10 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Data definitions for AEAD: lazy CPUID flag word, public AES Rcon, and error strings.
func xaAirRtW1dAeadData() any {
	return []any{
		[]any{alSym("data"), "rt_d_aead_hw_flags", "raw", []any{0, 0, 0, 0, 0, 0, 0, 0}},
		[]any{alSym("data"), "rt_d_aead_bad_key", "string", "AEAD: invalid key length\n"},
		[]any{alSym("data"), "rt_d_aead_bad_nonce", "string", "AEAD: invalid nonce length\n"},
		[]any{alSym("data"), "rt_d_aead_bad_blk", "string", "AES-128-ECB: block must be 16 bytes\n"},
		[]any{
			alSym("data"),
			"rt_d_aead_too_long",
			"string",
			"AEAD: plaintext exceeds the per-nonce length limit\n",
		},
		[]any{
			alSym("data"),
			"rt_d_aes_rcon",
			"raw",
			[]any{1, 2, 4, 8, 16, 32, 64, 128, 27, 54, 0, 0, 0, 0, 0, 0},
		},
	}
}

// Portable AES-128/256 key expansion (16 B -> 176 B, 32 B -> 240 B) and single-block encryption with `nr` rounds.
// local
func xaAirRtW1dAeadAesSw() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_aes_gf8_mul",
			[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("a"), alSym("i64"), alSym("x")},
					[]any{alSym("b"), alSym("i64"), alSym("y")},
					[]any{alSym("p"), alSym("i64"), 0},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 8},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("lo"), alSym("i64"), []any{alSym("and"), alSym("b"), 72340172838076673}},
							[]any{
								alSym("hi"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("shr"), alSym("a"), 7}, 72340172838076673},
							},
						},
						[]any{
							alSym("set!"),
							alSym("p"),
							[]any{
								alSym("xor"),
								alSym("p"),
								[]any{alSym("and"), alSym("a"), []any{alSym("*"), alSym("lo"), 255}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("a"),
							[]any{
								alSym("xor"),
								[]any{alSym("and"), []any{alSym("shl"), alSym("a"), 1}, -72340172838076674},
								[]any{alSym("*"), alSym("hi"), 27},
							},
						},
						[]any{alSym("set!"), alSym("b"), []any{alSym("shr"), alSym("b"), 1}},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("p")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_byte_rot",
			[]any{
				[]any{alSym("x"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("mask"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("or"),
					[]any{alSym("and"), []any{alSym("shl"), alSym("x"), alSym("n")}, alSym("mask")},
					[]any{
						alSym("and"),
						[]any{alSym("shr"), alSym("x"), []any{alSym("-"), 8, alSym("n")}},
						[]any{alSym("xor"), alSym("mask"), -1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_sub_bytes",
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("a2"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("x"), alSym("x")},
					},
					[]any{
						alSym("a3"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("a2"), alSym("x")},
					},
					[]any{
						alSym("a6"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("a3"), alSym("a3")},
					},
					[]any{
						alSym("a12"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("a6"), alSym("a6")},
					},
					[]any{
						alSym("a15"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("a12"), alSym("a3")},
					},
					[]any{
						alSym("a30"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("a15"), alSym("a15")},
					},
					[]any{
						alSym("a60"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("a30"), alSym("a30")},
					},
					[]any{
						alSym("a120"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("a60"), alSym("a60")},
					},
					[]any{
						alSym("a240"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("a120"), alSym("a120")},
					},
					[]any{
						alSym("a252"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("a240"), alSym("a12")},
					},
					[]any{
						alSym("a"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_gf8_mul", alSym("a252"), alSym("a2")},
					},
					[]any{
						alSym("r1"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_byte_rot", alSym("a"), 1, -72340172838076674},
					},
					[]any{
						alSym("r2"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_byte_rot", alSym("a"), 2, -217020518514230020},
					},
					[]any{
						alSym("r3"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_byte_rot", alSym("a"), 3, -506381209866536712},
					},
					[]any{
						alSym("r4"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_aes_byte_rot", alSym("a"), 4, -1085102592571150096},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("xor"),
						[]any{
							alSym("xor"),
							[]any{alSym("xor"), alSym("a"), alSym("r1")},
							[]any{alSym("xor"), alSym("r2"), alSym("r3")},
						},
						[]any{alSym("xor"), alSym("r4"), 7161677110969590627},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes128_expand_sw",
			[]any{[]any{alSym("kp"), alSym("i64")}, []any{alSym("rk"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rc"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_aes_rcon"}}},
					},
				},
				[]any{alSym("memcpy"), alSym("rk"), []any{alSym("i64->ptr"), alSym("kp")}, 16},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("r"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("r"), 10},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("po"), alSym("i64"), []any{alSym("*"), alSym("r"), 16}},
								[]any{alSym("no"), alSym("i64"), []any{alSym("+"), alSym("po"), 16}},
								[]any{
									alSym("word"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), alSym("rk"), []any{alSym("+"), alSym("po"), 12}},
									},
								},
								[]any{
									alSym("rot"),
									alSym("i64"),
									[]any{
										alSym("or"),
										[]any{alSym("shr"), alSym("word"), 8},
										[]any{alSym("shl"), alSym("word"), 24},
									},
								},
								[]any{alSym("sb"), alSym("i64"), []any{alSym("call"), "rt_w1d_aes_sub_bytes", alSym("rot")}},
								[]any{
									alSym("first"),
									alSym("i32"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("xor"),
											alSym("sb"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("rc"), alSym("r")}},
										},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("rk"),
								alSym("no"),
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("xor"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("rk"), alSym("po")}},
										[]any{alSym("zext"), alSym("i64"), alSym("first")},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("j"), alSym("i64"), 4}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("j"), 16},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("rk"),
										[]any{alSym("+"), alSym("no"), alSym("j")},
										[]any{
											alSym("trunc"),
											alSym("i8"),
											[]any{
												alSym("xor"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), alSym("rk"), []any{alSym("+"), alSym("po"), alSym("j")}},
												},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i8"),
														alSym("rk"),
														[]any{alSym("+"), alSym("no"), []any{alSym("-"), alSym("j"), 4}},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								},
							},
						},
						[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes256_expand_sw",
			[]any{[]any{alSym("kp"), alSym("i64")}, []any{alSym("rk"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rc"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_aes_rcon"}}},
					},
				},
				[]any{alSym("memcpy"), alSym("rk"), []any{alSym("i64->ptr"), alSym("kp")}, 32},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 8}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 60},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("prev"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											alSym("rk"),
											[]any{alSym("*"), []any{alSym("-"), alSym("i"), 1}, 4},
										},
									},
								},
								[]any{alSym("m"), alSym("i64"), []any{alSym("and"), alSym("i"), 7}},
								[]any{
									alSym("rot"),
									alSym("i64"),
									[]any{
										alSym("or"),
										[]any{alSym("shr"), alSym("prev"), 8},
										[]any{alSym("shl"), alSym("prev"), 24},
									},
								},
								[]any{
									alSym("tw"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("m"), 0},
										[]any{
											alSym("xor"),
											[]any{alSym("call"), "rt_w1d_aes_sub_bytes", alSym("rot")},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i8"),
													alSym("rc"),
													[]any{alSym("-"), []any{alSym("shr"), alSym("i"), 3}, 1},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("m"), 4},
											[]any{alSym("call"), "rt_w1d_aes_sub_bytes", alSym("prev")},
											alSym("prev"),
										},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("rk"),
								[]any{alSym("*"), alSym("i"), 4},
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												alSym("rk"),
												[]any{alSym("*"), []any{alSym("-"), alSym("i"), 8}, 4},
											},
										},
										alSym("tw"),
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_xtime",
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("hi"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("x"), 7}, 1}},
					[]any{alSym("m"), alSym("i64"), []any{alSym("-"), 0, alSym("hi")}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("and"),
						[]any{alSym("xor"), []any{alSym("shl"), alSym("x"), 1}, []any{alSym("and"), alSym("m"), 27}},
						255,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_enc_sw",
			[]any{
				[]any{alSym("rk"), alSym("ptr")},
				[]any{alSym("nr"), alSym("i64")},
				[]any{alSym("inp"), alSym("i64")},
				[]any{alSym("outp"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 32}},
					[]any{alSym("ip"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("inp")}},
					[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("outp")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 16},
					[]any{
						alSym("store"),
						alSym("i8"),
						alSym("st"),
						alSym("i"),
						[]any{
							alSym("trunc"),
							alSym("i8"),
							[]any{
								alSym("xor"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("ip"), alSym("i")}},
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("rk"), alSym("i")}},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("r"), alSym("i64"), 1}},
					[]any{
						alSym("while"),
						[]any{alSym("<="), alSym("r"), alSym("nr")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ro"), alSym("i64"), []any{alSym("*"), alSym("r"), 16}}},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("st"),
								0,
								[]any{alSym("call"), "rt_w1d_aes_sub_bytes", []any{alSym("load"), alSym("i64"), alSym("st"), 0}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("st"),
								8,
								[]any{alSym("call"), "rt_w1d_aes_sub_bytes", []any{alSym("load"), alSym("i64"), alSym("st"), 8}},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								16,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								17,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 5},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								18,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 10},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								19,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 15},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								20,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 4},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								21,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 9},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								22,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 14},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								23,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 3},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								24,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 8},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								25,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 13},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								26,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 2},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								27,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 7},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								28,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 12},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								29,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 1},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								30,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 6},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("st"),
								31,
								[]any{alSym("load"), alSym("i8"), alSym("st"), 11},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("r"), alSym("nr")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("c"), alSym("i64"), 0}},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("c"), 16},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("a0"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), alSym("st"), []any{alSym("+"), 16, alSym("c")}},
													},
												},
												[]any{
													alSym("a1"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), alSym("st"), []any{alSym("+"), 17, alSym("c")}},
													},
												},
												[]any{
													alSym("a2"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), alSym("st"), []any{alSym("+"), 18, alSym("c")}},
													},
												},
												[]any{
													alSym("a3"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), alSym("st"), []any{alSym("+"), 19, alSym("c")}},
													},
												},
												[]any{
													alSym("t0"),
													alSym("i64"),
													[]any{
														alSym("xor"),
														[]any{alSym("xor"), alSym("a0"), alSym("a1")},
														[]any{alSym("xor"), alSym("a2"), alSym("a3")},
													},
												},
												[]any{
													alSym("x0"),
													alSym("i64"),
													[]any{alSym("call"), "rt_w1d_aes_xtime", []any{alSym("xor"), alSym("a0"), alSym("a1")}},
												},
												[]any{
													alSym("x1"),
													alSym("i64"),
													[]any{alSym("call"), "rt_w1d_aes_xtime", []any{alSym("xor"), alSym("a1"), alSym("a2")}},
												},
												[]any{
													alSym("x2"),
													alSym("i64"),
													[]any{alSym("call"), "rt_w1d_aes_xtime", []any{alSym("xor"), alSym("a2"), alSym("a3")}},
												},
												[]any{
													alSym("x3"),
													alSym("i64"),
													[]any{alSym("call"), "rt_w1d_aes_xtime", []any{alSym("xor"), alSym("a3"), alSym("a0")}},
												},
											},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("st"),
												alSym("c"),
												[]any{
													alSym("trunc"),
													alSym("i8"),
													[]any{
														alSym("xor"),
														[]any{alSym("xor"), alSym("a0"), []any{alSym("xor"), alSym("t0"), alSym("x0")}},
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), alSym("rk"), []any{alSym("+"), alSym("ro"), alSym("c")}},
														},
													},
												},
											},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("st"),
												[]any{alSym("+"), alSym("c"), 1},
												[]any{
													alSym("trunc"),
													alSym("i8"),
													[]any{
														alSym("xor"),
														[]any{alSym("xor"), alSym("a1"), []any{alSym("xor"), alSym("t0"), alSym("x1")}},
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i8"),
																alSym("rk"),
																[]any{alSym("+"), alSym("ro"), []any{alSym("+"), alSym("c"), 1}},
															},
														},
													},
												},
											},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("st"),
												[]any{alSym("+"), alSym("c"), 2},
												[]any{
													alSym("trunc"),
													alSym("i8"),
													[]any{
														alSym("xor"),
														[]any{alSym("xor"), alSym("a2"), []any{alSym("xor"), alSym("t0"), alSym("x2")}},
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i8"),
																alSym("rk"),
																[]any{alSym("+"), alSym("ro"), []any{alSym("+"), alSym("c"), 2}},
															},
														},
													},
												},
											},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("st"),
												[]any{alSym("+"), alSym("c"), 3},
												[]any{
													alSym("trunc"),
													alSym("i8"),
													[]any{
														alSym("xor"),
														[]any{alSym("xor"), alSym("a3"), []any{alSym("xor"), alSym("t0"), alSym("x3")}},
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i8"),
																alSym("rk"),
																[]any{alSym("+"), alSym("ro"), []any{alSym("+"), alSym("c"), 3}},
															},
														},
													},
												},
											},
										},
										[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 4}},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), 0}},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("k"), 16},
										[]any{
											alSym("store"),
											alSym("i8"),
											alSym("op"),
											alSym("k"),
											[]any{
												alSym("trunc"),
												alSym("i8"),
												[]any{
													alSym("xor"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), alSym("st"), []any{alSym("+"), 16, alSym("k")}},
													},
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), alSym("rk"), []any{alSym("+"), alSym("ro"), alSym("k")}},
													},
												},
											},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), 1}},
					},
				},
			},
		},
	}
}

// Portable GHASH + AES-128/256-GCM fallback (`rt_w1d_ghash_mul_sw`, `rt_w1d_ghash_update_sw`, `rt_w1d_aes_gcm_sw`).
// local
func xaAirRtW1dAeadGcmSw() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_ghash_mul_sw",
			[]any{[]any{alSym("x"), alSym("ptr")}, []any{alSym("h"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("xh"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("x"), 0}},
					[]any{alSym("xl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("x"), 8}},
					[]any{alSym("vh"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("h"), 0}},
					[]any{alSym("vl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("h"), 8}},
					[]any{alSym("zh"), alSym("i64"), 0},
					[]any{alSym("zl"), alSym("i64"), 0},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 128},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("bit"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("i"), 64},
									[]any{alSym("and"), []any{alSym("shr"), alSym("xh"), []any{alSym("-"), 63, alSym("i")}}, 1},
									[]any{alSym("and"), []any{alSym("shr"), alSym("xl"), []any{alSym("-"), 127, alSym("i")}}, 1},
								},
							},
							[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), 0, alSym("bit")}},
						},
						[]any{
							alSym("set!"),
							alSym("zh"),
							[]any{alSym("xor"), alSym("zh"), []any{alSym("and"), alSym("vh"), alSym("mask")}},
						},
						[]any{
							alSym("set!"),
							alSym("zl"),
							[]any{alSym("xor"), alSym("zl"), []any{alSym("and"), alSym("vl"), alSym("mask")}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("lsb"), alSym("i64"), []any{alSym("and"), alSym("vl"), 1}},
								[]any{alSym("rm"), alSym("i64"), []any{alSym("-"), 0, alSym("lsb")}},
							},
							[]any{
								alSym("set!"),
								alSym("vl"),
								[]any{alSym("or"), []any{alSym("shr"), alSym("vl"), 1}, []any{alSym("shl"), alSym("vh"), 63}},
							},
							[]any{
								alSym("set!"),
								alSym("vh"),
								[]any{
									alSym("xor"),
									[]any{alSym("shr"), alSym("vh"), 1},
									[]any{alSym("and"), alSym("rm"), -2233785415175766016},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("x"), 0, alSym("zh")},
				[]any{alSym("store"), alSym("i64"), alSym("x"), 8, alSym("zl")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_ghash_update_sw",
			[]any{
				[]any{alSym("x"), alSym("ptr")},
				[]any{alSym("h"), alSym("ptr")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("blen"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("pos"), alSym("i64"), 0},
					[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("blen")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("p"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), alSym("pos")}},
							},
							[]any{
								alSym("bh"),
								alSym("i64"),
								[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}},
							},
							[]any{
								alSym("bl"),
								alSym("i64"),
								[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("p"), 8}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("x"),
							0,
							[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("x"), 0}, alSym("bh")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("x"),
							8,
							[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("x"), 8}, alSym("bl")},
						},
						[]any{alSym("call-void"), "rt_w1d_ghash_mul_sw", alSym("x"), alSym("h")},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("pos"), alSym("blen")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("blen"), alSym("pos")}}},
						[]any{alSym("store"), alSym("i64"), alSym("tmp"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("tmp"), 8, 0},
						[]any{
							alSym("memcpy"),
							alSym("tmp"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), alSym("pos")}},
							alSym("rem"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("x"),
							0,
							[]any{
								alSym("xor"),
								[]any{alSym("load"), alSym("i64"), alSym("x"), 0},
								[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("tmp"), 0}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("x"),
							8,
							[]any{
								alSym("xor"),
								[]any{alSym("load"), alSym("i64"), alSym("x"), 8},
								[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("tmp"), 8}},
							},
						},
						[]any{alSym("call-void"), "rt_w1d_ghash_mul_sw", alSym("x"), alSym("h")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_gcm_tag_sw",
			[]any{
				[]any{alSym("x"), alSym("ptr")},
				[]any{alSym("h"), alSym("ptr")},
				[]any{alSym("ej0"), alSym("ptr")},
				[]any{alSym("alen"), alSym("i64")},
				[]any{alSym("ilen"), alSym("i64")},
				[]any{alSym("tp"), alSym("ptr")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("x"),
				0,
				[]any{
					alSym("xor"),
					[]any{alSym("load"), alSym("i64"), alSym("x"), 0},
					[]any{alSym("shl"), alSym("alen"), 3},
				},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("x"),
				8,
				[]any{
					alSym("xor"),
					[]any{alSym("load"), alSym("i64"), alSym("x"), 8},
					[]any{alSym("shl"), alSym("ilen"), 3},
				},
			},
			[]any{alSym("call-void"), "rt_w1d_ghash_mul_sw", alSym("x"), alSym("h")},
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("tp"),
				0,
				[]any{
					alSym("xor"),
					[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("x"), 0}},
					[]any{alSym("load"), alSym("i64"), alSym("ej0"), 0},
				},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("tp"),
				8,
				[]any{
					alSym("xor"),
					[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("x"), 8}},
					[]any{alSym("load"), alSym("i64"), alSym("ej0"), 8},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_gcm_sw",
			[]any{[]any{alSym("ctx"), alSym("ptr")}, []any{alSym("nr"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("kp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 0}},
					[]any{alSym("np"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 8}},
					[]any{alSym("ap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 16}},
					[]any{alSym("alen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 24}},
					[]any{alSym("inp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 32}},
					[]any{alSym("ilen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 40}},
					[]any{alSym("outp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 48}},
					[]any{alSym("tagp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 56}},
					[]any{alSym("isdec"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 64}},
					[]any{alSym("rk"), alSym("ptr"), []any{alSym("alloca"), 240}},
					[]any{alSym("hraw"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("h"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("x"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("j0"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("ej0"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("ks"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("nr"), 14},
					[]any{alSym("call-void"), "rt_w1d_aes256_expand_sw", alSym("kp"), alSym("rk")},
					[]any{alSym("call-void"), "rt_w1d_aes128_expand_sw", alSym("kp"), alSym("rk")},
				},
				[]any{alSym("store"), alSym("i64"), alSym("hraw"), 0, 0},
				[]any{alSym("store"), alSym("i64"), alSym("hraw"), 8, 0},
				[]any{
					alSym("call-void"),
					"rt_w1d_aes_enc_sw",
					alSym("rk"),
					alSym("nr"),
					[]any{alSym("ptr->i64"), alSym("hraw")},
					[]any{alSym("ptr->i64"), alSym("hraw")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("h"),
					0,
					[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("hraw"), 0}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("h"),
					8,
					[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("hraw"), 8}},
				},
				[]any{alSym("memcpy"), alSym("j0"), []any{alSym("i64->ptr"), alSym("np")}, 12},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("j0"),
					12,
					[]any{alSym("bswap32"), []any{alSym("trunc"), alSym("i32"), 1}},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_aes_enc_sw",
					alSym("rk"),
					alSym("nr"),
					[]any{alSym("ptr->i64"), alSym("j0")},
					[]any{alSym("ptr->i64"), alSym("ej0")},
				},
				[]any{alSym("store"), alSym("i64"), alSym("x"), 0, 0},
				[]any{alSym("store"), alSym("i64"), alSym("x"), 8, 0},
				[]any{
					alSym("call-void"),
					"rt_w1d_ghash_update_sw",
					alSym("x"),
					alSym("h"),
					alSym("ap"),
					alSym("alen"),
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("isdec"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tag"), alSym("ptr"), []any{alSym("alloca"), 16}}},
						[]any{
							alSym("call-void"),
							"rt_w1d_ghash_update_sw",
							alSym("x"),
							alSym("h"),
							alSym("inp"),
							alSym("ilen"),
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_gcm_tag_sw",
							alSym("x"),
							alSym("h"),
							alSym("ej0"),
							alSym("alen"),
							alSym("ilen"),
							alSym("tag"),
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("call"),
									"rt_w1d_aead_tag_eq",
									[]any{alSym("ptr->i64"), alSym("tag")},
									alSym("tagp"),
								},
								1,
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ctr"), alSym("i64"), 2}, []any{alSym("pos"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("ilen")},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("j0"),
							12,
							[]any{alSym("bswap32"), []any{alSym("trunc"), alSym("i32"), alSym("ctr")}},
						},
						[]any{
							alSym("set!"),
							alSym("ctr"),
							[]any{alSym("and"), []any{alSym("+"), alSym("ctr"), 1}, 4294967295},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_aes_enc_sw",
							alSym("rk"),
							alSym("nr"),
							[]any{alSym("ptr->i64"), alSym("j0")},
							[]any{alSym("ptr->i64"), alSym("ks")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("ilen"), alSym("pos")}}},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("rem"), 16},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ip"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("inp"), alSym("pos")}},
										},
										[]any{
											alSym("op"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("outp"), alSym("pos")}},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("op"),
										0,
										[]any{
											alSym("xor"),
											[]any{alSym("load"), alSym("i64"), alSym("ip"), 0},
											[]any{alSym("load"), alSym("i64"), alSym("ks"), 0},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("op"),
										8,
										[]any{
											alSym("xor"),
											[]any{alSym("load"), alSym("i64"), alSym("ip"), 8},
											[]any{alSym("load"), alSym("i64"), alSym("ks"), 8},
										},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), 0}},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("k"), alSym("rem")},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), alSym("outp"), []any{alSym("+"), alSym("pos"), alSym("k")}},
											},
											0,
											[]any{
												alSym("trunc"),
												alSym("i8"),
												[]any{
													alSym("xor"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i8"),
															[]any{
																alSym("i64->ptr"),
																[]any{alSym("+"), alSym("inp"), []any{alSym("+"), alSym("pos"), alSym("k")}},
															},
															0,
														},
													},
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("ks"), alSym("k")}},
												},
											},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
									},
									[]any{alSym("set!"), alSym("pos"), alSym("ilen")},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("isdec"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_w1d_ghash_update_sw",
							alSym("x"),
							alSym("h"),
							alSym("outp"),
							alSym("ilen"),
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_gcm_tag_sw",
							alSym("x"),
							alSym("h"),
							alSym("ej0"),
							alSym("alen"),
							alSym("ilen"),
							[]any{alSym("i64->ptr"), alSym("tagp")},
						},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
	}
}

// Portable RFC 8439 ChaCha20 1-block and XOR stream routines (`rt_w1d_chacha20_block_sw`, `rt_w1d_chacha20_xor_sw`).
// local
func xaAirRtW1dAeadChachaSw() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_chacha20_block_sw",
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("np"), alSym("i64")},
				[]any{alSym("ctr"), alSym("i64")},
				[]any{alSym("out64"), alSym("ptr")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("k"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("kp")}},
					[]any{alSym("n"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("np")}},
					[]any{alSym("s0"), alSym("i64"), 1634760805},
					[]any{alSym("s1"), alSym("i64"), 857760878},
					[]any{alSym("s2"), alSym("i64"), 2036477234},
					[]any{alSym("s3"), alSym("i64"), 1797285236},
					[]any{
						alSym("s4"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("k"), 0}},
					},
					[]any{
						alSym("s5"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("k"), 4}},
					},
					[]any{
						alSym("s6"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("k"), 8}},
					},
					[]any{
						alSym("s7"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("k"), 12}},
					},
					[]any{
						alSym("s8"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("k"), 16}},
					},
					[]any{
						alSym("s9"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("k"), 20}},
					},
					[]any{
						alSym("s10"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("k"), 24}},
					},
					[]any{
						alSym("s11"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("k"), 28}},
					},
					[]any{alSym("s12"), alSym("i64"), alSym("ctr")},
					[]any{
						alSym("s13"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("n"), 0}},
					},
					[]any{
						alSym("s14"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("n"), 4}},
					},
					[]any{
						alSym("s15"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("n"), 8}},
					},
					[]any{alSym("x0"), alSym("i64"), alSym("s0")},
					[]any{alSym("x1"), alSym("i64"), alSym("s1")},
					[]any{alSym("x2"), alSym("i64"), alSym("s2")},
					[]any{alSym("x3"), alSym("i64"), alSym("s3")},
					[]any{alSym("x4"), alSym("i64"), alSym("s4")},
					[]any{alSym("x5"), alSym("i64"), alSym("s5")},
					[]any{alSym("x6"), alSym("i64"), alSym("s6")},
					[]any{alSym("x7"), alSym("i64"), alSym("s7")},
					[]any{alSym("x8"), alSym("i64"), alSym("s8")},
					[]any{alSym("x9"), alSym("i64"), alSym("s9")},
					[]any{alSym("x10"), alSym("i64"), alSym("s10")},
					[]any{alSym("x11"), alSym("i64"), alSym("s11")},
					[]any{alSym("x12"), alSym("i64"), alSym("s12")},
					[]any{alSym("x13"), alSym("i64"), alSym("s13")},
					[]any{alSym("x14"), alSym("i64"), alSym("s14")},
					[]any{alSym("x15"), alSym("i64"), alSym("s15")},
					[]any{alSym("r"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("r"), 10},
					[]any{alSym("set!"), alSym("x0"), []any{alSym("+"), alSym("x0"), alSym("x4")}},
					[]any{
						alSym("set!"),
						alSym("x12"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x12"), alSym("x0")}, 16},
					},
					[]any{alSym("set!"), alSym("x8"), []any{alSym("+"), alSym("x8"), alSym("x12")}},
					[]any{
						alSym("set!"),
						alSym("x4"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x4"), alSym("x8")}, 20},
					},
					[]any{alSym("set!"), alSym("x0"), []any{alSym("+"), alSym("x0"), alSym("x4")}},
					[]any{
						alSym("set!"),
						alSym("x12"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x12"), alSym("x0")}, 24},
					},
					[]any{alSym("set!"), alSym("x8"), []any{alSym("+"), alSym("x8"), alSym("x12")}},
					[]any{
						alSym("set!"),
						alSym("x4"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x4"), alSym("x8")}, 25},
					},
					[]any{alSym("set!"), alSym("x1"), []any{alSym("+"), alSym("x1"), alSym("x5")}},
					[]any{
						alSym("set!"),
						alSym("x13"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x13"), alSym("x1")}, 16},
					},
					[]any{alSym("set!"), alSym("x9"), []any{alSym("+"), alSym("x9"), alSym("x13")}},
					[]any{
						alSym("set!"),
						alSym("x5"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x5"), alSym("x9")}, 20},
					},
					[]any{alSym("set!"), alSym("x1"), []any{alSym("+"), alSym("x1"), alSym("x5")}},
					[]any{
						alSym("set!"),
						alSym("x13"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x13"), alSym("x1")}, 24},
					},
					[]any{alSym("set!"), alSym("x9"), []any{alSym("+"), alSym("x9"), alSym("x13")}},
					[]any{
						alSym("set!"),
						alSym("x5"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x5"), alSym("x9")}, 25},
					},
					[]any{alSym("set!"), alSym("x2"), []any{alSym("+"), alSym("x2"), alSym("x6")}},
					[]any{
						alSym("set!"),
						alSym("x14"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x14"), alSym("x2")}, 16},
					},
					[]any{alSym("set!"), alSym("x10"), []any{alSym("+"), alSym("x10"), alSym("x14")}},
					[]any{
						alSym("set!"),
						alSym("x6"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x6"), alSym("x10")}, 20},
					},
					[]any{alSym("set!"), alSym("x2"), []any{alSym("+"), alSym("x2"), alSym("x6")}},
					[]any{
						alSym("set!"),
						alSym("x14"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x14"), alSym("x2")}, 24},
					},
					[]any{alSym("set!"), alSym("x10"), []any{alSym("+"), alSym("x10"), alSym("x14")}},
					[]any{
						alSym("set!"),
						alSym("x6"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x6"), alSym("x10")}, 25},
					},
					[]any{alSym("set!"), alSym("x3"), []any{alSym("+"), alSym("x3"), alSym("x7")}},
					[]any{
						alSym("set!"),
						alSym("x15"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x15"), alSym("x3")}, 16},
					},
					[]any{alSym("set!"), alSym("x11"), []any{alSym("+"), alSym("x11"), alSym("x15")}},
					[]any{
						alSym("set!"),
						alSym("x7"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x7"), alSym("x11")}, 20},
					},
					[]any{alSym("set!"), alSym("x3"), []any{alSym("+"), alSym("x3"), alSym("x7")}},
					[]any{
						alSym("set!"),
						alSym("x15"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x15"), alSym("x3")}, 24},
					},
					[]any{alSym("set!"), alSym("x11"), []any{alSym("+"), alSym("x11"), alSym("x15")}},
					[]any{
						alSym("set!"),
						alSym("x7"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x7"), alSym("x11")}, 25},
					},
					[]any{alSym("set!"), alSym("x0"), []any{alSym("+"), alSym("x0"), alSym("x5")}},
					[]any{
						alSym("set!"),
						alSym("x15"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x15"), alSym("x0")}, 16},
					},
					[]any{alSym("set!"), alSym("x10"), []any{alSym("+"), alSym("x10"), alSym("x15")}},
					[]any{
						alSym("set!"),
						alSym("x5"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x5"), alSym("x10")}, 20},
					},
					[]any{alSym("set!"), alSym("x0"), []any{alSym("+"), alSym("x0"), alSym("x5")}},
					[]any{
						alSym("set!"),
						alSym("x15"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x15"), alSym("x0")}, 24},
					},
					[]any{alSym("set!"), alSym("x10"), []any{alSym("+"), alSym("x10"), alSym("x15")}},
					[]any{
						alSym("set!"),
						alSym("x5"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x5"), alSym("x10")}, 25},
					},
					[]any{alSym("set!"), alSym("x1"), []any{alSym("+"), alSym("x1"), alSym("x6")}},
					[]any{
						alSym("set!"),
						alSym("x12"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x12"), alSym("x1")}, 16},
					},
					[]any{alSym("set!"), alSym("x11"), []any{alSym("+"), alSym("x11"), alSym("x12")}},
					[]any{
						alSym("set!"),
						alSym("x6"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x6"), alSym("x11")}, 20},
					},
					[]any{alSym("set!"), alSym("x1"), []any{alSym("+"), alSym("x1"), alSym("x6")}},
					[]any{
						alSym("set!"),
						alSym("x12"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x12"), alSym("x1")}, 24},
					},
					[]any{alSym("set!"), alSym("x11"), []any{alSym("+"), alSym("x11"), alSym("x12")}},
					[]any{
						alSym("set!"),
						alSym("x6"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x6"), alSym("x11")}, 25},
					},
					[]any{alSym("set!"), alSym("x2"), []any{alSym("+"), alSym("x2"), alSym("x7")}},
					[]any{
						alSym("set!"),
						alSym("x13"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x13"), alSym("x2")}, 16},
					},
					[]any{alSym("set!"), alSym("x8"), []any{alSym("+"), alSym("x8"), alSym("x13")}},
					[]any{
						alSym("set!"),
						alSym("x7"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x7"), alSym("x8")}, 20},
					},
					[]any{alSym("set!"), alSym("x2"), []any{alSym("+"), alSym("x2"), alSym("x7")}},
					[]any{
						alSym("set!"),
						alSym("x13"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x13"), alSym("x2")}, 24},
					},
					[]any{alSym("set!"), alSym("x8"), []any{alSym("+"), alSym("x8"), alSym("x13")}},
					[]any{
						alSym("set!"),
						alSym("x7"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x7"), alSym("x8")}, 25},
					},
					[]any{alSym("set!"), alSym("x3"), []any{alSym("+"), alSym("x3"), alSym("x4")}},
					[]any{
						alSym("set!"),
						alSym("x14"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x14"), alSym("x3")}, 16},
					},
					[]any{alSym("set!"), alSym("x9"), []any{alSym("+"), alSym("x9"), alSym("x14")}},
					[]any{
						alSym("set!"),
						alSym("x4"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x4"), alSym("x9")}, 20},
					},
					[]any{alSym("set!"), alSym("x3"), []any{alSym("+"), alSym("x3"), alSym("x4")}},
					[]any{
						alSym("set!"),
						alSym("x14"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x14"), alSym("x3")}, 24},
					},
					[]any{alSym("set!"), alSym("x9"), []any{alSym("+"), alSym("x9"), alSym("x14")}},
					[]any{
						alSym("set!"),
						alSym("x4"),
						[]any{alSym("rotr32"), []any{alSym("xor"), alSym("x4"), alSym("x9")}, 25},
					},
					[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), 1}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					0,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x0"), alSym("s0")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					4,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x1"), alSym("s1")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					8,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x2"), alSym("s2")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					12,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x3"), alSym("s3")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					16,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x4"), alSym("s4")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					20,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x5"), alSym("s5")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					24,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x6"), alSym("s6")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					28,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x7"), alSym("s7")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					32,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x8"), alSym("s8")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					36,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x9"), alSym("s9")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					40,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x10"), alSym("s10")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					44,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x11"), alSym("s11")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					48,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x12"), alSym("s12")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					52,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x13"), alSym("s13")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					56,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x14"), alSym("s14")}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("out64"),
					60,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("x15"), alSym("s15")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_chacha20_xor_sw",
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("np"), alSym("i64")},
				[]any{alSym("ctr"), alSym("i64")},
				[]any{alSym("inp"), alSym("i64")},
				[]any{alSym("ilen"), alSym("i64")},
				[]any{alSym("outp"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ks"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("pos"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("ilen")},
					[]any{
						alSym("call-void"),
						"rt_w1d_chacha20_block_sw",
						alSym("kp"),
						alSym("np"),
						alSym("ctr"),
						alSym("ks"),
					},
					[]any{
						alSym("set!"),
						alSym("ctr"),
						[]any{alSym("and"), []any{alSym("+"), alSym("ctr"), 1}, 4294967295},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("ilen"), alSym("pos")}}},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("rem"), 64},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("j"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("j"), 64},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("outp"), []any{alSym("+"), alSym("pos"), alSym("j")}},
										},
										0,
										[]any{
											alSym("xor"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), alSym("inp"), []any{alSym("+"), alSym("pos"), alSym("j")}},
												},
												0,
											},
											[]any{alSym("load"), alSym("i64"), alSym("ks"), alSym("j")},
										},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 64}},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("k"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("rem")},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("outp"), []any{alSym("+"), alSym("pos"), alSym("k")}},
										},
										0,
										[]any{
											alSym("trunc"),
											alSym("i8"),
											[]any{
												alSym("xor"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i8"),
														[]any{
															alSym("i64->ptr"),
															[]any{alSym("+"), alSym("inp"), []any{alSym("+"), alSym("pos"), alSym("k")}},
														},
														0,
													},
												},
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("ks"), alSym("k")}},
											},
										},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
								[]any{alSym("set!"), alSym("pos"), alSym("ilen")},
							},
						},
					},
				},
			},
		},
	}
}

// Fast constant-time 5x26-bit Poly1305 (Donna layout) for RFC 8439 AEAD MAC.
// local
func xaAirRtW1dAeadPoly1305() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_poly1305_blk",
			[]any{
				[]any{alSym("st"), alSym("ptr")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("hibit"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("bp")}},
					[]any{
						alSym("t0"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 0}},
					},
					[]any{
						alSym("t1"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 4}},
					},
					[]any{
						alSym("t2"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 8}},
					},
					[]any{
						alSym("t3"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 12}},
					},
					[]any{
						alSym("h0"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), alSym("st"), 0},
							[]any{alSym("and"), alSym("t0"), 67108863},
						},
					},
					[]any{
						alSym("h1"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), alSym("st"), 8},
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("shr"), alSym("t0"), 26}, []any{alSym("shl"), alSym("t1"), 6}},
								67108863,
							},
						},
					},
					[]any{
						alSym("h2"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), alSym("st"), 16},
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("shr"), alSym("t1"), 20}, []any{alSym("shl"), alSym("t2"), 12}},
								67108863,
							},
						},
					},
					[]any{
						alSym("h3"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), alSym("st"), 24},
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("shr"), alSym("t2"), 14}, []any{alSym("shl"), alSym("t3"), 18}},
								67108863,
							},
						},
					},
					[]any{
						alSym("h4"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), alSym("st"), 32},
							[]any{alSym("or"), []any{alSym("shr"), alSym("t3"), 8}, alSym("hibit")},
						},
					},
					[]any{alSym("r0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 40}},
					[]any{alSym("r1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 48}},
					[]any{alSym("r2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 56}},
					[]any{alSym("r3"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 64}},
					[]any{alSym("r4"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 72}},
					[]any{alSym("s1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 80}},
					[]any{alSym("s2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 88}},
					[]any{alSym("s3"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 96}},
					[]any{alSym("s4"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 104}},
					[]any{
						alSym("d0"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								[]any{alSym("*"), alSym("h0"), alSym("r0")},
								[]any{alSym("*"), alSym("h1"), alSym("s4")},
							},
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("*"), alSym("h2"), alSym("s3")},
									[]any{alSym("*"), alSym("h3"), alSym("s2")},
								},
								[]any{alSym("*"), alSym("h4"), alSym("s1")},
							},
						},
					},
					[]any{
						alSym("d1"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								[]any{alSym("*"), alSym("h0"), alSym("r1")},
								[]any{alSym("*"), alSym("h1"), alSym("r0")},
							},
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("*"), alSym("h2"), alSym("s4")},
									[]any{alSym("*"), alSym("h3"), alSym("s3")},
								},
								[]any{alSym("*"), alSym("h4"), alSym("s2")},
							},
						},
					},
					[]any{
						alSym("d2"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								[]any{alSym("*"), alSym("h0"), alSym("r2")},
								[]any{alSym("*"), alSym("h1"), alSym("r1")},
							},
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("*"), alSym("h2"), alSym("r0")},
									[]any{alSym("*"), alSym("h3"), alSym("s4")},
								},
								[]any{alSym("*"), alSym("h4"), alSym("s3")},
							},
						},
					},
					[]any{
						alSym("d3"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								[]any{alSym("*"), alSym("h0"), alSym("r3")},
								[]any{alSym("*"), alSym("h1"), alSym("r2")},
							},
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("*"), alSym("h2"), alSym("r1")},
									[]any{alSym("*"), alSym("h3"), alSym("r0")},
								},
								[]any{alSym("*"), alSym("h4"), alSym("s4")},
							},
						},
					},
					[]any{
						alSym("d4"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								[]any{alSym("*"), alSym("h0"), alSym("r4")},
								[]any{alSym("*"), alSym("h1"), alSym("r3")},
							},
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("*"), alSym("h2"), alSym("r2")},
									[]any{alSym("*"), alSym("h3"), alSym("r1")},
								},
								[]any{alSym("*"), alSym("h4"), alSym("r0")},
							},
						},
					},
					[]any{alSym("c"), alSym("i64"), []any{alSym("shr"), alSym("d0"), 26}},
				},
				[]any{alSym("set!"), alSym("h0"), []any{alSym("and"), alSym("d0"), 67108863}},
				[]any{alSym("set!"), alSym("d1"), []any{alSym("+"), alSym("d1"), alSym("c")}},
				[]any{alSym("set!"), alSym("c"), []any{alSym("shr"), alSym("d1"), 26}},
				[]any{alSym("set!"), alSym("h1"), []any{alSym("and"), alSym("d1"), 67108863}},
				[]any{alSym("set!"), alSym("d2"), []any{alSym("+"), alSym("d2"), alSym("c")}},
				[]any{alSym("set!"), alSym("c"), []any{alSym("shr"), alSym("d2"), 26}},
				[]any{alSym("set!"), alSym("h2"), []any{alSym("and"), alSym("d2"), 67108863}},
				[]any{alSym("set!"), alSym("d3"), []any{alSym("+"), alSym("d3"), alSym("c")}},
				[]any{alSym("set!"), alSym("c"), []any{alSym("shr"), alSym("d3"), 26}},
				[]any{alSym("set!"), alSym("h3"), []any{alSym("and"), alSym("d3"), 67108863}},
				[]any{alSym("set!"), alSym("d4"), []any{alSym("+"), alSym("d4"), alSym("c")}},
				[]any{alSym("set!"), alSym("c"), []any{alSym("shr"), alSym("d4"), 26}},
				[]any{alSym("set!"), alSym("h4"), []any{alSym("and"), alSym("d4"), 67108863}},
				[]any{
					alSym("set!"),
					alSym("h0"),
					[]any{alSym("+"), alSym("h0"), []any{alSym("*"), alSym("c"), 5}},
				},
				[]any{alSym("set!"), alSym("c"), []any{alSym("shr"), alSym("h0"), 26}},
				[]any{alSym("set!"), alSym("h0"), []any{alSym("and"), alSym("h0"), 67108863}},
				[]any{alSym("set!"), alSym("h1"), []any{alSym("+"), alSym("h1"), alSym("c")}},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 0, alSym("h0")},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 8, alSym("h1")},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 16, alSym("h2")},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 24, alSym("h3")},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 32, alSym("h4")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_poly1305_padded",
			[]any{
				[]any{alSym("st"), alSym("ptr")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("blen"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("pos"), alSym("i64"), 0},
					[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("blen")},
					[]any{
						alSym("call-void"),
						"rt_w1d_poly1305_blk",
						alSym("st"),
						[]any{alSym("+"), alSym("bp"), alSym("pos")},
						16777216,
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("pos"), alSym("blen")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("blen"), alSym("pos")}}},
						[]any{alSym("store"), alSym("i64"), alSym("tmp"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("tmp"), 8, 0},
						[]any{
							alSym("memcpy"),
							alSym("tmp"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), alSym("pos")}},
							alSym("rem"),
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_poly1305_blk",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("tmp")},
							16777216,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_poly1305_aead",
			[]any{
				[]any{alSym("otk"), alSym("ptr")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("alen"), alSym("i64")},
				[]any{alSym("cp"), alSym("i64")},
				[]any{alSym("clen"), alSym("i64")},
				[]any{alSym("tagp"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 128}},
					[]any{alSym("lb"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{
						alSym("t0"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("otk"), 0}},
							268435455,
						},
					},
					[]any{
						alSym("t1"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("otk"), 4}},
							268435452,
						},
					},
					[]any{
						alSym("t2"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("otk"), 8}},
							268435452,
						},
					},
					[]any{
						alSym("t3"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("otk"), 12}},
							268435452,
						},
					},
					[]any{alSym("r0"), alSym("i64"), []any{alSym("and"), alSym("t0"), 67108863}},
					[]any{
						alSym("r1"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("or"), []any{alSym("shr"), alSym("t0"), 26}, []any{alSym("shl"), alSym("t1"), 6}},
							67108863,
						},
					},
					[]any{
						alSym("r2"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("or"), []any{alSym("shr"), alSym("t1"), 20}, []any{alSym("shl"), alSym("t2"), 12}},
							67108863,
						},
					},
					[]any{
						alSym("r3"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("or"), []any{alSym("shr"), alSym("t2"), 14}, []any{alSym("shl"), alSym("t3"), 18}},
							67108863,
						},
					},
					[]any{alSym("r4"), alSym("i64"), []any{alSym("shr"), alSym("t3"), 8}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 0, 0},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 8, 0},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 16, 0},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 24, 0},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 32, 0},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 40, alSym("r0")},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 48, alSym("r1")},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 56, alSym("r2")},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 64, alSym("r3")},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 72, alSym("r4")},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 80, []any{alSym("*"), alSym("r1"), 5}},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 88, []any{alSym("*"), alSym("r2"), 5}},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 96, []any{alSym("*"), alSym("r3"), 5}},
				[]any{alSym("store"), alSym("i64"), alSym("st"), 104, []any{alSym("*"), alSym("r4"), 5}},
				[]any{alSym("call-void"), "rt_w1d_poly1305_padded", alSym("st"), alSym("ap"), alSym("alen")},
				[]any{alSym("call-void"), "rt_w1d_poly1305_padded", alSym("st"), alSym("cp"), alSym("clen")},
				[]any{alSym("store"), alSym("i64"), alSym("lb"), 0, alSym("alen")},
				[]any{alSym("store"), alSym("i64"), alSym("lb"), 8, alSym("clen")},
				[]any{
					alSym("call-void"),
					"rt_w1d_poly1305_blk",
					alSym("st"),
					[]any{alSym("ptr->i64"), alSym("lb")},
					16777216,
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("h0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 0}},
						[]any{alSym("h1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 8}},
						[]any{alSym("h2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 16}},
						[]any{alSym("h3"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 24}},
						[]any{alSym("h4"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}},
						[]any{alSym("c"), alSym("i64"), []any{alSym("shr"), alSym("h1"), 26}},
					},
					[]any{alSym("set!"), alSym("h1"), []any{alSym("and"), alSym("h1"), 67108863}},
					[]any{alSym("set!"), alSym("h2"), []any{alSym("+"), alSym("h2"), alSym("c")}},
					[]any{alSym("set!"), alSym("c"), []any{alSym("shr"), alSym("h2"), 26}},
					[]any{alSym("set!"), alSym("h2"), []any{alSym("and"), alSym("h2"), 67108863}},
					[]any{alSym("set!"), alSym("h3"), []any{alSym("+"), alSym("h3"), alSym("c")}},
					[]any{alSym("set!"), alSym("c"), []any{alSym("shr"), alSym("h3"), 26}},
					[]any{alSym("set!"), alSym("h3"), []any{alSym("and"), alSym("h3"), 67108863}},
					[]any{alSym("set!"), alSym("h4"), []any{alSym("+"), alSym("h4"), alSym("c")}},
					[]any{alSym("set!"), alSym("c"), []any{alSym("shr"), alSym("h4"), 26}},
					[]any{alSym("set!"), alSym("h4"), []any{alSym("and"), alSym("h4"), 67108863}},
					[]any{
						alSym("set!"),
						alSym("h0"),
						[]any{alSym("+"), alSym("h0"), []any{alSym("*"), alSym("c"), 5}},
					},
					[]any{alSym("set!"), alSym("c"), []any{alSym("shr"), alSym("h0"), 26}},
					[]any{alSym("set!"), alSym("h0"), []any{alSym("and"), alSym("h0"), 67108863}},
					[]any{alSym("set!"), alSym("h1"), []any{alSym("+"), alSym("h1"), alSym("c")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("g0"), alSym("i64"), []any{alSym("+"), alSym("h0"), 5}},
							[]any{alSym("gc"), alSym("i64"), []any{alSym("shr"), alSym("g0"), 26}},
							[]any{alSym("g1"), alSym("i64"), []any{alSym("+"), alSym("h1"), alSym("gc")}},
							[]any{alSym("gc1"), alSym("i64"), []any{alSym("shr"), alSym("g1"), 26}},
							[]any{alSym("g2"), alSym("i64"), []any{alSym("+"), alSym("h2"), alSym("gc1")}},
							[]any{alSym("gc2"), alSym("i64"), []any{alSym("shr"), alSym("g2"), 26}},
							[]any{alSym("g3"), alSym("i64"), []any{alSym("+"), alSym("h3"), alSym("gc2")}},
							[]any{alSym("gc3"), alSym("i64"), []any{alSym("shr"), alSym("g3"), 26}},
							[]any{
								alSym("g4"),
								alSym("i64"),
								[]any{alSym("-"), []any{alSym("+"), alSym("h4"), alSym("gc3")}, 67108864},
							},
							[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), []any{alSym("shr"), alSym("g4"), 63}, 1}},
							[]any{alSym("nmask"), alSym("i64"), []any{alSym("xor"), alSym("mask"), -1}},
						},
						[]any{
							alSym("set!"),
							alSym("h0"),
							[]any{
								alSym("or"),
								[]any{alSym("and"), alSym("h0"), alSym("nmask")},
								[]any{alSym("and"), alSym("g0"), []any{alSym("and"), alSym("mask"), 67108863}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("h1"),
							[]any{
								alSym("or"),
								[]any{alSym("and"), alSym("h1"), alSym("nmask")},
								[]any{alSym("and"), alSym("g1"), []any{alSym("and"), alSym("mask"), 67108863}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("h2"),
							[]any{
								alSym("or"),
								[]any{alSym("and"), alSym("h2"), alSym("nmask")},
								[]any{alSym("and"), alSym("g2"), []any{alSym("and"), alSym("mask"), 67108863}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("h3"),
							[]any{
								alSym("or"),
								[]any{alSym("and"), alSym("h3"), alSym("nmask")},
								[]any{alSym("and"), alSym("g3"), []any{alSym("and"), alSym("mask"), 67108863}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("h4"),
							[]any{
								alSym("or"),
								[]any{alSym("and"), alSym("h4"), alSym("nmask")},
								[]any{alSym("and"), alSym("g4"), alSym("mask")},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("f0"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("and"),
											[]any{alSym("or"), alSym("h0"), []any{alSym("shl"), alSym("h1"), 26}},
											4294967295,
										},
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("otk"), 16}},
									},
								},
								[]any{
									alSym("f1"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{
												alSym("and"),
												[]any{alSym("or"), []any{alSym("shr"), alSym("h1"), 6}, []any{alSym("shl"), alSym("h2"), 20}},
												4294967295,
											},
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("otk"), 20}},
										},
										[]any{alSym("shr"), alSym("f0"), 32},
									},
								},
								[]any{
									alSym("f2"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{
												alSym("and"),
												[]any{alSym("or"), []any{alSym("shr"), alSym("h2"), 12}, []any{alSym("shl"), alSym("h3"), 14}},
												4294967295,
											},
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("otk"), 24}},
										},
										[]any{alSym("shr"), alSym("f1"), 32},
									},
								},
								[]any{
									alSym("f3"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{
												alSym("and"),
												[]any{alSym("or"), []any{alSym("shr"), alSym("h3"), 18}, []any{alSym("shl"), alSym("h4"), 8}},
												4294967295,
											},
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("otk"), 28}},
										},
										[]any{alSym("shr"), alSym("f2"), 32},
									},
								},
								[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tagp")}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("tp"),
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("f0")},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("tp"),
								4,
								[]any{alSym("trunc"), alSym("i32"), alSym("f1")},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("tp"),
								8,
								[]any{alSym("trunc"), alSym("i32"), alSym("f2")},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("tp"),
								12,
								[]any{alSym("trunc"), alSym("i32"), alSym("f3")},
							},
						},
					},
				},
			},
		},
	}
}

// Lazy HW capability fetch, CT tag compare, and AES-128 ECB plus AES-128/256 GCM builtin entrypoints.
// local
func xaAirRtW1dAeadAesBuiltins() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_aead_hw_flags",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_aead_hw_flags"}}},
					},
					[]any{alSym("f"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("f"), 0}, []any{alSym("ret"), alSym("f")}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("v"), alSym("i64"), []any{alSym("call"), "rt_aead_hw_probe", 0}}},
					[]any{alSym("store"), alSym("i64"), alSym("p"), 0, alSym("v")},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aead_tag_eq",
			[]any{[]any{alSym("a"), alSym("i64")}, []any{alSym("b"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("pa"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("a")}},
					[]any{alSym("pb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("b")}},
					[]any{
						alSym("d"),
						alSym("i64"),
						[]any{
							alSym("or"),
							[]any{
								alSym("xor"),
								[]any{alSym("load"), alSym("i64"), alSym("pa"), 0},
								[]any{alSym("load"), alSym("i64"), alSym("pb"), 0},
							},
							[]any{
								alSym("xor"),
								[]any{alSym("load"), alSym("i64"), alSym("pa"), 8},
								[]any{alSym("load"), alSym("i64"), alSym("pb"), 8},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("=="), alSym("d"), 0}, 1, 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_gcm_dispatch",
			[]any{[]any{alSym("ctx"), alSym("ptr")}, []any{alSym("nr"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}, 2}, 0},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("nr"), 14},
					[]any{
						alSym("ret"),
						[]any{alSym("call"), "rt_aead_aes256_gcm_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("call"), "rt_aead_aes128_gcm_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("call"), "rt_w1d_aes_gcm_sw", alSym("ctx"), alSym("nr")}},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes128_ecb_block",
			[]any{[]any{alSym("key"), alSym("val")}, []any{alSym("blk"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("blk")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wk"), 2}},
							8,
						},
						16,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_key"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
							8,
						},
						16,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_blk"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 16}},
						[]any{
							alSym("kp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
						},
						[]any{
							alSym("bp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("blk")}, 2}, 16},
						},
						[]any{
							alSym("op"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
						},
						[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 24}}},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("bp")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("op")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{alSym("call"), "rt_aead_aes128_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
									},
								},
								[]any{alSym("set!"), alSym("rc"), alSym("rc")},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rk"), alSym("ptr"), []any{alSym("alloca"), 176}}},
							[]any{alSym("call-void"), "rt_w1d_aes128_expand_sw", alSym("kp"), alSym("rk")},
							[]any{alSym("call-void"), "rt_w1d_aes_enc_sw", alSym("rk"), 10, alSym("bp"), alSym("op")},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_gcm_seal_k",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("pt"), alSym("val")},
				[]any{alSym("klen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nonce")}},
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("aad")}},
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pt")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 2},
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 2},
								[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 2},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wk"), 2}},
							8,
						},
						alSym("klen"),
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_key"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wn"), 2}},
							8,
						},
						12,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_nonce"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("alen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
								8,
							},
						},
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
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("plen"), 68719476704},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_too_long"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("+"), alSym("alen"), alSym("plen")}, 4}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_alloc", []any{alSym("+"), alSym("plen"), 16}},
							},
							[]any{
								alSym("op"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
							},
							[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 72}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ctx"),
							0,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ctx"),
							8,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nonce")}, 2}, 16},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ctx"),
							16,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("aad")}, 2}, 16},
						},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("alen")},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ctx"),
							32,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pt")}, 2}, 16},
						},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 40, alSym("plen")},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 48, alSym("op")},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ctx"),
							56,
							[]any{alSym("+"), alSym("op"), alSym("plen")},
						},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 64, 0},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("call"),
									"rt_w1d_aes_gcm_dispatch",
									alSym("ctx"),
									[]any{alSym("if"), []any{alSym("=="), alSym("klen"), 32}, 14, 10},
								},
								1,
							},
							[]any{alSym("ret"), alSym("out")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_gcm_open_k",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("ct"), alSym("val")},
				[]any{alSym("klen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nonce")}},
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("aad")}},
					[]any{alSym("wc"), alSym("i64"), []any{alSym("val->i64"), alSym("ct")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 2},
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 2},
								[]any{alSym("!="), []any{alSym("and"), alSym("wc"), 7}, 2},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wk"), 2}},
							8,
						},
						alSym("klen"),
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_key"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wn"), 2}},
							8,
						},
						12,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_nonce"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("alen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
								8,
							},
						},
						[]any{
							alSym("clen0"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wc"), 2}},
								8,
							},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("clen0"), 16}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("clen0"), 68719476720},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("clen"), alSym("i64"), []any{alSym("-"), alSym("clen0"), 16}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("+"), alSym("alen"), alSym("clen")}, 4}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("clen")}},
								[]any{
									alSym("cp"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ct")}, 2}, 16},
								},
								[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 72}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("ctx"),
								0,
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("ctx"),
								8,
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nonce")}, 2}, 16},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("ctx"),
								16,
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("aad")}, 2}, 16},
							},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("alen")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("cp")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 40, alSym("clen")},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("ctx"),
								48,
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("ctx"),
								56,
								[]any{alSym("+"), alSym("cp"), alSym("clen")},
							},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 64, 1},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("call"),
										"rt_w1d_aes_gcm_dispatch",
										alSym("ctx"),
										[]any{alSym("if"), []any{alSym("=="), alSym("klen"), 32}, 14, 10},
									},
									1,
								},
								[]any{alSym("ret"), alSym("out")},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes128_gcm_seal",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("pt"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("tailcall"),
				"rt_w1d_aes_gcm_seal_k",
				alSym("key"),
				alSym("nonce"),
				alSym("aad"),
				alSym("pt"),
				16,
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes128_gcm_open",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("ct"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("tailcall"),
				"rt_w1d_aes_gcm_open_k",
				alSym("key"),
				alSym("nonce"),
				alSym("aad"),
				alSym("ct"),
				16,
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes256_gcm_seal",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("pt"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("tailcall"),
				"rt_w1d_aes_gcm_seal_k",
				alSym("key"),
				alSym("nonce"),
				alSym("aad"),
				alSym("pt"),
				32,
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes256_gcm_open",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("ct"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("tailcall"),
				"rt_w1d_aes_gcm_open_k",
				alSym("key"),
				alSym("nonce"),
				alSym("aad"),
				alSym("ct"),
				32,
			},
		},
	}
}

// ChaCha20-Poly1305 XOR dispatcher and seal/open builtin entrypoints.
// local
func xaAirRtW1dAeadCcBuiltins() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_chacha20_xor_dispatch",
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("np"), alSym("i64")},
				[]any{alSym("inp"), alSym("i64")},
				[]any{alSym("ilen"), alSym("i64")},
				[]any{alSym("outp"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("done"), alSym("i64"), 0}, []any{alSym("ctr"), alSym("i64"), 1}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("ilen"), 256},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}, 4}, 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 48}}},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("np")},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, 1},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("inp")},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("ilen")},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 40, alSym("outp")},
						[]any{
							alSym("set!"),
							alSym("done"),
							[]any{alSym("call"), "rt_aead_chacha20_avx2", []any{alSym("ptr->i64"), alSym("ctx")}},
						},
						[]any{alSym("set!"), alSym("ctr"), []any{alSym("+"), 1, []any{alSym("shr"), alSym("done"), 6}}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("done"), alSym("ilen")},
					[]any{
						alSym("call-void"),
						"rt_w1d_chacha20_xor_sw",
						alSym("kp"),
						alSym("np"),
						alSym("ctr"),
						[]any{alSym("+"), alSym("inp"), alSym("done")},
						[]any{alSym("-"), alSym("ilen"), alSym("done")},
						[]any{alSym("+"), alSym("outp"), alSym("done")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_chacha20_poly1305_seal",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("pt"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nonce")}},
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("aad")}},
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pt")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 2},
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 2},
								[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 2},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wk"), 2}},
							8,
						},
						32,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_key"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wn"), 2}},
							8,
						},
						12,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_nonce"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("alen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
								8,
							},
						},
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
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("plen"), 274877906880},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_too_long"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("+"), alSym("alen"), alSym("plen")}, 5}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_alloc", []any{alSym("+"), alSym("plen"), 16}},
							},
							[]any{
								alSym("kp"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
							},
							[]any{
								alSym("np"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nonce")}, 2}, 16},
							},
							[]any{
								alSym("ap"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("aad")}, 2}, 16},
							},
							[]any{
								alSym("pp"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pt")}, 2}, 16},
							},
							[]any{
								alSym("op"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
							},
							[]any{alSym("otk"), alSym("ptr"), []any{alSym("alloca"), 64}},
						},
						[]any{alSym("call-void"), "rt_w1d_chacha20_block_sw", alSym("kp"), alSym("np"), 0, alSym("otk")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("plen"), 0},
							[]any{
								alSym("call-void"),
								"rt_w1d_chacha20_xor_dispatch",
								alSym("kp"),
								alSym("np"),
								alSym("pp"),
								alSym("plen"),
								alSym("op"),
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_poly1305_aead",
							alSym("otk"),
							alSym("ap"),
							alSym("alen"),
							alSym("op"),
							alSym("plen"),
							[]any{alSym("+"), alSym("op"), alSym("plen")},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_chacha20_poly1305_open",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("ct"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nonce")}},
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("aad")}},
					[]any{alSym("wc"), alSym("i64"), []any{alSym("val->i64"), alSym("ct")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 2},
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 2},
								[]any{alSym("!="), []any{alSym("and"), alSym("wc"), 7}, 2},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wk"), 2}},
							8,
						},
						32,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_key"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wn"), 2}},
							8,
						},
						12,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_nonce"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("alen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
								8,
							},
						},
						[]any{
							alSym("clen0"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wc"), 2}},
								8,
							},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("clen0"), 16}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("clen0"), 274877906896},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("clen"), alSym("i64"), []any{alSym("-"), alSym("clen0"), 16}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("+"), alSym("alen"), alSym("clen")}, 5}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("clen")}},
								[]any{
									alSym("kp"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
								},
								[]any{
									alSym("np"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nonce")}, 2}, 16},
								},
								[]any{
									alSym("ap"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("aad")}, 2}, 16},
								},
								[]any{
									alSym("cp"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ct")}, 2}, 16},
								},
								[]any{
									alSym("op"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
								},
								[]any{alSym("otk"), alSym("ptr"), []any{alSym("alloca"), 64}},
								[]any{alSym("tag"), alSym("ptr"), []any{alSym("alloca"), 16}},
							},
							[]any{alSym("call-void"), "rt_w1d_chacha20_block_sw", alSym("kp"), alSym("np"), 0, alSym("otk")},
							[]any{
								alSym("call-void"),
								"rt_w1d_poly1305_aead",
								alSym("otk"),
								alSym("ap"),
								alSym("alen"),
								alSym("cp"),
								alSym("clen"),
								[]any{alSym("ptr->i64"), alSym("tag")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("call"),
										"rt_w1d_aead_tag_eq",
										[]any{alSym("ptr->i64"), alSym("tag")},
										[]any{alSym("+"), alSym("cp"), alSym("clen")},
									},
									1,
								},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("clen"), 0},
								[]any{
									alSym("call-void"),
									"rt_w1d_chacha20_xor_dispatch",
									alSym("kp"),
									alSym("np"),
									alSym("cp"),
									alSym("clen"),
									alSym("op"),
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

// Portable stubs for the 5 x86-64 HW leaf labels on targets without hand-written leaves (Apple, WASM, Windows).
func xaAirRtW1dAeadNonx64Stubs() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_aead_hw_probe",
			[]any{[]any{alSym("dummy"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 1},
		},
		[]any{
			alSym("routine"),
			"rt_aead_aes128_ecb_hw",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_aead_aes128_gcm_hw",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_aead_aes256_gcm_hw",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_aead_chacha20_avx2",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
	}
}

// Linux AArch64 HW leaf stubs: the `a64-aead-hw` attribute makes the AArch64 backend replace each body with the
// hand-written AESE/AESMC + PMULL/PMULL2 leaf from `xa_comp_aead_a64.aln` (tree-shaken with the AEAD builtins).
func xaAirRtW1dAeadA64Stubs() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_aead_hw_probe",
			[]any{[]any{alSym("dummy"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline"), alSym("a64-aead-hw")},
			[]any{alSym("ret"), 1},
		},
		[]any{
			alSym("routine"),
			"rt_aead_aes128_ecb_hw",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline"), alSym("a64-aead-hw")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_aead_aes128_gcm_hw",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline"), alSym("a64-aead-hw")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_aead_aes256_gcm_hw",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline"), alSym("a64-aead-hw")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_aead_chacha20_avx2",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
	}
}

// Complete AEAD routine list merged into `xa-air-rt-w1d-routines`.
func xaAirRtW1dAeadRoutines() any {
	return xaAppendFast(
		xaAirRtW1dAeadAesSw(),
		xaAppendFast(
			xaAirRtW1dAeadGcmSw(),
			xaAppendFast(
				xaAirRtW1dAeadChachaSw(),
				xaAppendFast(
					xaAirRtW1dAeadPoly1305(),
					xaAppendFast(xaAirRtW1dAeadAesBuiltins(), xaAirRtW1dAeadCcBuiltins()),
				),
			),
		),
	)
}

