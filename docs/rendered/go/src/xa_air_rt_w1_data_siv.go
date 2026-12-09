// [Alien pure view (go) | 9 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Static data for AES-256-GCM-SIV and the lazily mapped non-moving SecretSlot table.
func xaAirRtW1dSivData() any {
	return []any{
		[]any{
			alSym("data"),
			"rt_d_sslot_hdr",
			"raw",
			[]any{
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
			},
		},
		[]any{
			alSym("data"),
			"rt_d_sslot_bad",
			"string",
			"secret-slot: invalid handle, length, algorithm, or table full\n",
		},
	}
}

// local
func xaAirRtW1dSivCore() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_siv_rev16",
			[]any{[]any{alSym("src"), alSym("i64")}, []any{alSym("dst"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("src")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 16},
					[]any{
						alSym("store"),
						alSym("i8"),
						alSym("dst"),
						alSym("i"),
						[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("-"), 15, alSym("i")}},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_siv_mulx_ghash",
			[]any{[]any{alSym("h"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("lsb"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("h"), 15}},
							1,
						},
					},
					[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), 0, alSym("lsb")}},
					[]any{alSym("i"), alSym("i64"), 15},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("i"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("h"), alSym("i")}},
							},
							[]any{
								alSym("prev"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), alSym("h"), []any{alSym("-"), alSym("i"), 1}},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("h"),
							alSym("i"),
							[]any{
								alSym("trunc"),
								alSym("i8"),
								[]any{
									alSym("or"),
									[]any{alSym("shr"), alSym("cur"), 1},
									[]any{alSym("shl"), []any{alSym("and"), alSym("prev"), 1}, 7},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("b0"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("h"), 0}},
								1,
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i8"),
						alSym("h"),
						0,
						[]any{
							alSym("trunc"),
							alSym("i8"),
							[]any{alSym("xor"), alSym("b0"), []any{alSym("and"), 225, alSym("mask")}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_siv_pv_buf",
			[]any{
				[]any{alSym("acc"), alSym("ptr")},
				[]any{alSym("h"), alSym("ptr")},
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("blk"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("rev"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("off"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), []any{alSym("+"), alSym("off"), 16}, alSym("n")},
					[]any{
						alSym("call-void"),
						"rt_w1d_siv_rev16",
						[]any{alSym("+"), alSym("p"), alSym("off")},
						alSym("rev"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("acc"),
						0,
						[]any{
							alSym("xor"),
							[]any{alSym("load"), alSym("i64"), alSym("acc"), 0},
							[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("rev"), 0}},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("acc"),
						8,
						[]any{
							alSym("xor"),
							[]any{alSym("load"), alSym("i64"), alSym("acc"), 8},
							[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("rev"), 8}},
						},
					},
					[]any{alSym("call-void"), "rt_w1d_ghash_mul_sw", alSym("acc"), alSym("h")},
					[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 16}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("off"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("n"), alSym("off")}}},
						[]any{alSym("store"), alSym("i64"), alSym("blk"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("blk"), 8, 0},
						[]any{
							alSym("memcpy"),
							alSym("blk"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("off")}},
							alSym("rem"),
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_siv_rev16",
							[]any{alSym("ptr->i64"), alSym("blk")},
							alSym("rev"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("acc"),
							0,
							[]any{
								alSym("xor"),
								[]any{alSym("load"), alSym("i64"), alSym("acc"), 0},
								[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("rev"), 0}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("acc"),
							8,
							[]any{
								alSym("xor"),
								[]any{alSym("load"), alSym("i64"), alSym("acc"), 8},
								[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("rev"), 8}},
							},
						},
						[]any{alSym("call-void"), "rt_w1d_ghash_mul_sw", alSym("acc"), alSym("h")},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("blk"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rev"), 16},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_siv_ctr_sw",
			[]any{
				[]any{alSym("rk"), alSym("ptr")},
				[]any{alSym("ctr"), alSym("ptr")},
				[]any{alSym("ip"), alSym("i64")},
				[]any{alSym("ilen"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ks"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("off"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), alSym("ilen")},
					[]any{
						alSym("call-void"),
						"rt_w1d_aes_enc_sw",
						alSym("rk"),
						14,
						[]any{alSym("ptr->i64"), alSym("ctr")},
						[]any{alSym("ptr->i64"), alSym("ks")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c32"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("ctr"), 0}},
									1,
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("ctr"),
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("c32")},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("ilen"), alSym("off")}},
							[]any{alSym("k"), alSym("i64"), 0},
						},
						[]any{alSym("if"), []any{alSym(">"), alSym("rem"), 16}, []any{alSym("set!"), alSym("rem"), 16}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("rem")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("b"),
										alSym("i64"),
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
														[]any{alSym("+"), alSym("ip"), []any{alSym("+"), alSym("off"), alSym("k")}},
													},
													0,
												},
											},
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("ks"), alSym("k")}},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), alSym("op"), []any{alSym("+"), alSym("off"), alSym("k")}},
									},
									0,
									[]any{alSym("trunc"), alSym("i8"), alSym("b")},
								},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
					},
					[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 16}},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("ks"), 16},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_siv_tag_sw",
			[]any{
				[]any{alSym("h"), alSym("ptr")},
				[]any{alSym("rk"), alSym("ptr")},
				[]any{alSym("np"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("alen"), alSym("i64")},
				[]any{alSym("pp"), alSym("i64")},
				[]any{alSym("plen"), alSym("i64")},
				[]any{alSym("out_tag"), alSym("ptr")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("acc"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("accb"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("lblk"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("s"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("acc"), 0, 0},
				[]any{alSym("store"), alSym("i64"), alSym("acc"), 8, 0},
				[]any{
					alSym("call-void"),
					"rt_w1d_siv_pv_buf",
					alSym("acc"),
					alSym("h"),
					alSym("ap"),
					alSym("alen"),
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_siv_pv_buf",
					alSym("acc"),
					alSym("h"),
					alSym("pp"),
					alSym("plen"),
				},
				[]any{alSym("store"), alSym("i64"), alSym("lblk"), 0, []any{alSym("shl"), alSym("alen"), 3}},
				[]any{alSym("store"), alSym("i64"), alSym("lblk"), 8, []any{alSym("shl"), alSym("plen"), 3}},
				[]any{
					alSym("call-void"),
					"rt_w1d_siv_pv_buf",
					alSym("acc"),
					alSym("h"),
					[]any{alSym("ptr->i64"), alSym("lblk")},
					16,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("accb"),
					0,
					[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("acc"), 0}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("accb"),
					8,
					[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("acc"), 8}},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_siv_rev16",
					[]any{alSym("ptr->i64"), alSym("accb")},
					alSym("s"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("s"),
					0,
					[]any{
						alSym("xor"),
						[]any{alSym("load"), alSym("i64"), alSym("s"), 0},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("np")}, 0},
					},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("s"),
					8,
					[]any{
						alSym("trunc"),
						alSym("i32"),
						[]any{
							alSym("xor"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("s"), 8}},
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("np")}, 8},
							},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("s"),
					15,
					[]any{
						alSym("trunc"),
						alSym("i8"),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("s"), 15}},
							127,
						},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_aes_enc_sw",
					alSym("rk"),
					14,
					[]any{alSym("ptr->i64"), alSym("s")},
					[]any{alSym("ptr->i64"), alSym("out_tag")},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("acc"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("accb"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("lblk"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("s"), 16},
			},
		},
	}
}

// local
func xaAirRtW1dSivDrivers() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_aes256_gcm_siv_sw",
			[]any{[]any{alSym("ctx"), alSym("ptr")}},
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
					[]any{alSym("ip"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 32}},
					[]any{alSym("ilen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 40}},
					[]any{alSym("op"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 48}},
					[]any{alSym("tagp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 56}},
					[]any{alSym("isdec"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 64}},
					[]any{alSym("rk"), alSym("ptr"), []any{alSym("alloca"), 240}},
					[]any{alSym("blk"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("akey"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("ekey"), alSym("ptr"), []any{alSym("alloca"), 32}},
					[]any{alSym("h"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("ctr"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("etag"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("bi"), alSym("i64"), 0},
					[]any{alSym("ok"), alSym("i64"), 1},
				},
				[]any{alSym("call-void"), "rt_w1d_aes256_expand_sw", alSym("kp"), alSym("rk")},
				[]any{
					alSym("memcpy"),
					[]any{alSym("ptr+"), alSym("blk"), 4},
					[]any{alSym("i64->ptr"), alSym("np")},
					12,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("bi"), 6},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("blk"),
						0,
						[]any{alSym("trunc"), alSym("i32"), alSym("bi")},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_aes_enc_sw",
						alSym("rk"),
						14,
						[]any{alSym("ptr->i64"), alSym("blk")},
						[]any{alSym("ptr->i64"), alSym("tmp")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("bi"), 2},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("akey"),
							[]any{alSym("shl"), alSym("bi"), 3},
							[]any{alSym("load"), alSym("i64"), alSym("tmp"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ekey"),
							[]any{alSym("shl"), []any{alSym("-"), alSym("bi"), 2}, 3},
							[]any{alSym("load"), alSym("i64"), alSym("tmp"), 0},
						},
					},
					[]any{alSym("set!"), alSym("bi"), []any{alSym("+"), alSym("bi"), 1}},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_aes256_expand_sw",
					[]any{alSym("ptr->i64"), alSym("ekey")},
					alSym("rk"),
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_siv_rev16",
					[]any{alSym("ptr->i64"), alSym("akey")},
					alSym("h"),
				},
				[]any{alSym("call-void"), "rt_w1d_siv_mulx_ghash", alSym("h")},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("h"),
					0,
					[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("h"), 0}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("h"),
					8,
					[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("h"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("isdec"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_w1d_siv_tag_sw",
							alSym("h"),
							alSym("rk"),
							alSym("np"),
							alSym("ap"),
							alSym("alen"),
							alSym("ip"),
							alSym("ilen"),
							alSym("etag"),
						},
						[]any{alSym("memcpy"), []any{alSym("i64->ptr"), alSym("tagp")}, alSym("etag"), 16},
						[]any{alSym("memcpy"), alSym("ctr"), alSym("etag"), 16},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("ctr"),
							15,
							[]any{
								alSym("trunc"),
								alSym("i8"),
								[]any{
									alSym("or"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("ctr"), 15}},
									128,
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_siv_ctr_sw",
							alSym("rk"),
							alSym("ctr"),
							alSym("ip"),
							alSym("ilen"),
							alSym("op"),
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("memcpy"), alSym("ctr"), []any{alSym("i64->ptr"), alSym("tagp")}, 16},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("ctr"),
							15,
							[]any{
								alSym("trunc"),
								alSym("i8"),
								[]any{
									alSym("or"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("ctr"), 15}},
									128,
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_siv_ctr_sw",
							alSym("rk"),
							alSym("ctr"),
							alSym("ip"),
							alSym("ilen"),
							alSym("op"),
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_siv_tag_sw",
							alSym("h"),
							alSym("rk"),
							alSym("np"),
							alSym("ap"),
							alSym("alen"),
							alSym("op"),
							alSym("ilen"),
							alSym("etag"),
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("call"),
									"rt_w1d_aead_tag_eq",
									[]any{alSym("ptr->i64"), alSym("etag")},
									alSym("tagp"),
								},
								1,
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("ilen"), 0},
									[]any{
										alSym("memset"),
										[]any{alSym("i64->ptr"), alSym("op")},
										[]any{alSym("trunc"), alSym("i8"), 0},
										alSym("ilen"),
									},
								},
								[]any{alSym("set!"), alSym("ok"), 0},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rk"), 240},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("blk"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("tmp"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("akey"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("ekey"), 32},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("h"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("ctr"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("etag"), 16},
				[]any{alSym("ret"), alSym("ok")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes256_gcm_siv_run",
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("np"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("alen"), alSym("i64")},
				[]any{alSym("ip"), alSym("i64")},
				[]any{alSym("ilen"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("tagp"), alSym("i64")},
				[]any{alSym("isdec"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("flags"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
					[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 80}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("np")},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("ap")},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("alen")},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("ip")},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 40, alSym("ilen")},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 48, alSym("op")},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 56, alSym("tagp")},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 64, alSym("isdec")},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 72, alSym("flags")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 2}, 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("r"),
								alSym("i64"),
								[]any{alSym("call"), "rt_aead_aes256_gcm_siv_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
							},
						},
						[]any{alSym("if"), []any{alSym(">="), alSym("r"), 0}, []any{alSym("ret"), alSym("r")}},
					},
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_w1d_aes256_gcm_siv_sw", alSym("ctx")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes256_gcm_siv_seal",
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
						[]any{
							alSym("or"),
							[]any{alSym(">"), alSym("plen"), 68719476736},
							[]any{alSym(">"), alSym("alen"), 68719476736},
						},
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
						},
						[]any{
							alSym("call"),
							"rt_w1d_aes256_gcm_siv_run",
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nonce")}, 2}, 16},
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("aad")}, 2}, 16},
							alSym("alen"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pt")}, 2}, 16},
							alSym("plen"),
							alSym("op"),
							[]any{alSym("+"), alSym("op"), alSym("plen")},
							0,
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes256_gcm_siv_open",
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
						alSym("let"),
						[]any{[]any{alSym("clen"), alSym("i64"), []any{alSym("-"), alSym("clen0"), 16}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym(">"), alSym("clen"), 68719476736},
								[]any{alSym(">"), alSym("alen"), 68719476736},
							},
							[]any{alSym("ret"), []any{nil}},
						},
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
								[]any{
									alSym("op"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
								},
								[]any{
									alSym("ok"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1d_aes256_gcm_siv_run",
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nonce")}, 2}, 16},
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("aad")}, 2}, 16},
										alSym("alen"),
										alSym("cp"),
										alSym("clen"),
										alSym("op"),
										[]any{alSym("+"), alSym("cp"), alSym("clen")},
										1,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ok"), 1},
								[]any{alSym("ret"), alSym("out")},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
				},
			},
		},
	}
}

// local
func xaAirRtW1dSslotCore() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_hdr",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{alSym("ret"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sslot_hdr"}}},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_lock",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("wasm32"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("call"), "rt_w1d_sslot_hdr"}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
								[]any{alSym("cas"), alSym("i64"), alSym("lp"), 0, 0, 1},
								[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
							},
							[]any{alSym("spin-hint")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_unlock",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("wasm32"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("call"), "rt_w1d_sslot_hdr"}},
						0,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_table",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("hdr"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("call"), "rt_w1d_sslot_hdr"}},
					},
					[]any{alSym("tbl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hdr"), 8}},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("tbl"), 0}, []any{alSym("ret"), alSym("tbl")}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon", 524288}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("call"), "rt_pal_madvise", alSym("m"), 524288, 16},
					[]any{alSym("call"), "rt_pal_madvise", alSym("m"), 524288, 18},
					[]any{alSym("store"), alSym("i64"), alSym("hdr"), 8, alSym("m")},
					[]any{alSym("store"), alSym("i64"), alSym("hdr"), 16, 1},
					[]any{alSym("store"), alSym("i64"), alSym("hdr"), 24, 0},
					[]any{alSym("ret"), alSym("m")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_alloc_copy",
			[]any{[]any{alSym("src"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_w1d_sslot_lock"},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("hdr"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("call"), "rt_w1d_sslot_hdr"}},
					},
					[]any{alSym("tbl"), alSym("i64"), []any{alSym("call"), "rt_w1d_sslot_table"}},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hdr"), 24}},
					[]any{alSym("k"), alSym("i64"), 0},
					[]any{alSym("h"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("tbl"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), 4096},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("idx"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("cur"), alSym("k")}, 4095},
								},
								[]any{
									alSym("sp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("idx"), 7}}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("g"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hdr"), 16}}},
									[]any{alSym("store"), alSym("i64"), alSym("hdr"), 16, []any{alSym("+"), alSym("g"), 1}},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("hdr"),
										24,
										[]any{alSym("and"), []any{alSym("+"), alSym("idx"), 1}, 4095},
									},
									[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, alSym("g")},
									[]any{alSym("store"), alSym("i64"), alSym("sp"), 8, alSym("n")},
									[]any{
										alSym("memcpy"),
										[]any{alSym("ptr+"), alSym("sp"), 16},
										[]any{alSym("i64->ptr"), alSym("src")},
										alSym("n"),
									},
									[]any{
										alSym("set!"),
										alSym("h"),
										[]any{alSym("or"), []any{alSym("shl"), alSym("g"), 12}, alSym("idx")},
									},
									[]any{alSym("set!"), alSym("k"), 4096},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_sslot_unlock"},
				[]any{alSym("ret"), alSym("h")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_read",
			[]any{[]any{alSym("h"), alSym("i64")}, []any{alSym("dst"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<="), alSym("h"), 0}, []any{alSym("ret"), -1}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("idx"), alSym("i64"), []any{alSym("and"), alSym("h"), 4095}},
					[]any{alSym("gen"), alSym("i64"), []any{alSym("shr"), alSym("h"), 12}},
					[]any{alSym("n"), alSym("i64"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym(">="), alSym("idx"), 4096}, []any{alSym("<="), alSym("gen"), 0}},
					[]any{alSym("ret"), -1},
				},
				[]any{alSym("call-void"), "rt_w1d_sslot_lock"},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("tbl"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("call"), "rt_w1d_sslot_hdr"}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("tbl"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("idx"), 7}}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("gen")},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("n"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">="), alSym("n"), 1}, []any{alSym("<="), alSym("n"), 96}},
										[]any{alSym("memcpy"), alSym("dst"), []any{alSym("ptr+"), alSym("sp"), 16}, alSym("n")},
										[]any{alSym("set!"), alSym("n"), -1},
									},
								},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_sslot_unlock"},
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_hmac_raw",
			[]any{
				[]any{alSym("alg"), alSym("i64")},
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("klen"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("alg"), 1},
				[]any{
					alSym("progn"),
					[]any{
						alSym("call-void"),
						"rt_hmac_sha256_raw",
						alSym("kp"),
						alSym("klen"),
						alSym("mp"),
						alSym("mlen"),
						alSym("op"),
					},
					[]any{alSym("ret"), 32},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("olen"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), alSym("alg"), 2}, 48, 64},
					},
					[]any{alSym("kblk"), alSym("ptr"), []any{alSym("alloca"), 128}},
					[]any{alSym("ipad"), alSym("ptr"), []any{alSym("alloca"), 128}},
					[]any{alSym("opad"), alSym("ptr"), []any{alSym("alloca"), 128}},
					[]any{alSym("inner"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("obuf"), alSym("ptr"), []any{alSym("alloca"), 192}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{alSym("memset"), alSym("kblk"), []any{alSym("trunc"), alSym("i8"), 0}, 128},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("klen"), 128},
					[]any{
						alSym("call-void"),
						"rt_w1d_sha512_raw",
						alSym("kp"),
						alSym("klen"),
						[]any{alSym("ptr->i64"), alSym("kblk")},
						alSym("olen"),
					},
					[]any{alSym("memcpy"), alSym("kblk"), []any{alSym("i64->ptr"), alSym("kp")}, alSym("klen")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 128},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("kblk"), alSym("i")}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("ipad"),
							alSym("i"),
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("xor"), alSym("b"), 54}},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("opad"),
							alSym("i"),
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("xor"), alSym("b"), 92}},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ilen"), alSym("i64"), []any{alSym("+"), 128, alSym("mlen")}},
						[]any{
							alSym("ibuf"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("ilen"), 512},
								[]any{alSym("ptr->i64"), []any{alSym("alloca"), 512}},
								[]any{
									alSym("call"),
									"rt_pal_mmap_anon",
									[]any{alSym("and"), []any{alSym("+"), alSym("ilen"), 4095}, -4096},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<="), alSym("ibuf"), 0},
							[]any{alSym("u>"), alSym("ibuf"), -4096},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kblk"), 128},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("ipad"), 128},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("opad"), 128},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{alSym("memcpy"), []any{alSym("i64->ptr"), alSym("ibuf")}, alSym("ipad"), 128},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("mlen"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ibuf"), 128}},
							[]any{alSym("i64->ptr"), alSym("mp")},
							alSym("mlen"),
						},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sha512_raw",
						alSym("ibuf"),
						alSym("ilen"),
						[]any{alSym("ptr->i64"), alSym("inner")},
						alSym("olen"),
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_aead_zero_buf",
						[]any{alSym("i64->ptr"), alSym("ibuf")},
						[]any{alSym("and"), []any{alSym("+"), alSym("ilen"), 7}, -8},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("ilen"), 512},
						[]any{
							alSym("call"),
							"rt_pal_munmap",
							alSym("ibuf"),
							[]any{alSym("and"), []any{alSym("+"), alSym("ilen"), 4095}, -4096},
						},
					},
				},
				[]any{alSym("memcpy"), alSym("obuf"), alSym("opad"), 128},
				[]any{alSym("memcpy"), []any{alSym("ptr+"), alSym("obuf"), 128}, alSym("inner"), alSym("olen")},
				[]any{
					alSym("call-void"),
					"rt_w1d_sha512_raw",
					[]any{alSym("ptr->i64"), alSym("obuf")},
					[]any{alSym("+"), 128, alSym("olen")},
					alSym("op"),
					alSym("olen"),
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kblk"), 128},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("ipad"), 128},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("opad"), 128},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("inner"), 64},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("obuf"), 192},
				[]any{alSym("ret"), alSym("olen")},
			},
		},
	}
}

// local
func xaAirRtW1dSslotBuiltins() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_from_bytes",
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
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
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
						[]any{alSym("or"), []any{alSym("<"), alSym("n"), 1}, []any{alSym(">"), alSym("n"), 96}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("h"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_w1d_sslot_alloc_copy",
									[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16},
									alSym("n"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("h"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("h"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_random",
			[]any{[]any{alSym("nv"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nv")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("n"), 1}, []any{alSym(">"), alSym("n"), 96}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 96}},
							[]any{alSym("off"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("off"), alSym("n")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("got"),
										alSym("i64"),
										[]any{
											alSym("sys"),
											alSym("getrandom"),
											[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("buf")}, alSym("off")},
											[]any{alSym("-"), alSym("n"), alSym("off")},
											0,
										},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("got"), -4}, []any{alSym("continue")}},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("got"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("buf"), 96},
										[]any{alSym("call-void"), "rt_w1s_io_err"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("got")}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("h"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1d_sslot_alloc_copy",
										[]any{alSym("ptr->i64"), alSym("buf")},
										alSym("n"),
									},
								},
							},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("buf"), 96},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("h"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("h"), 3}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_len",
			[]any{[]any{alSym("hv"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hv")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 96}},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_sslot_read", []any{alSym("sar"), alSym("wh"), 3}, alSym("tmp")},
						},
					},
					[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("tmp"), 96},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("n"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_wipe",
			[]any{[]any{alSym("hv"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hv")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("h"), alSym("i64"), []any{alSym("sar"), alSym("wh"), 3}},
						[]any{alSym("idx"), alSym("i64"), []any{alSym("and"), alSym("h"), 4095}},
						[]any{alSym("gen"), alSym("i64"), []any{alSym("shr"), alSym("h"), 12}},
						[]any{alSym("wiped"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">"), alSym("h"), 0},
							[]any{alSym("<"), alSym("idx"), 4096},
							[]any{alSym(">"), alSym("gen"), 0},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1d_sslot_lock"},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("tbl"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("call"), "rt_w1d_sslot_hdr"}},
											8,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("tbl"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("sp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("idx"), 7}}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("gen")},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", []any{alSym("ptr+"), alSym("sp"), 16}, 96},
												[]any{alSym("store-rel"), alSym("i64"), alSym("sp"), 8, 0},
												[]any{alSym("store-rel"), alSym("i64"), alSym("sp"), 0, 0},
												[]any{alSym("fence")},
												[]any{alSym("set!"), alSym("wiped"), 1},
											},
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_w1d_sslot_unlock"},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("wiped"), 1},
						[]any{alSym("ret"), []any{alSym("true")}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
			},
		},
	}
}

// local
func xaAirRtW1dSslotAead() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_aead_seal",
			[]any{
				[]any{alSym("algv"), alSym("val")},
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("pt"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa0"), alSym("i64"), []any{alSym("val->i64"), alSym("algv")}},
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hv")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nonce")}},
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("aad")}},
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pt")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa0"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 2},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 2},
							[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 2},
						},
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
						[]any{alSym("alg"), alSym("i64"), []any{alSym("sar"), alSym("wa0"), 3}},
						[]any{alSym("h"), alSym("i64"), []any{alSym("sar"), alSym("wh"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("alg"), 1}, []any{alSym(">"), alSym("alg"), 4}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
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
							[]any{
								alSym("or"),
								[]any{alSym(">"), alSym("plen"), 68719476704},
								[]any{alSym(">"), alSym("alen"), 68719476736},
							},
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
									alSym("wantk"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("=="), alSym("alg"), 1}, 16, 32},
								},
								[]any{alSym("kbuf"), alSym("ptr"), []any{alSym("alloca"), 96}},
								[]any{
									alSym("klen"),
									alSym("i64"),
									[]any{alSym("call"), "rt_w1d_sslot_read", alSym("h"), alSym("kbuf")},
								},
								[]any{alSym("kp"), alSym("i64"), []any{alSym("ptr->i64"), alSym("kbuf")}},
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
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("klen"), alSym("wantk")},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("alg"), 1}, []any{alSym("=="), alSym("alg"), 2}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 96}}},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("np")},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("ap")},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("alen")},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("pp")},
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
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 80, 12},
									[]any{
										alSym("call"),
										"rt_w1d_aes_gcm_dispatch",
										alSym("ctx"),
										[]any{alSym("if"), []any{alSym("=="), alSym("alg"), 1}, 10, 14},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("alg"), 3},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("otk"), alSym("ptr"), []any{alSym("alloca"), 64}},
											[]any{alSym("done"), alSym("i64"), 0},
										},
										[]any{alSym("call-void"), "rt_w1d_chacha20_block_sw", alSym("kp"), alSym("np"), 0, alSym("otk")},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}, 68}, 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 88}}},
												[]any{
													alSym("call-void"),
													"rt_w1d_cc_ctx_init",
													alSym("ctx"),
													alSym("kp"),
													alSym("np"),
													alSym("ap"),
													alSym("alen"),
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{
															alSym("call"),
															"rt_w1d_cc_aead_hw",
															alSym("ctx"),
															alSym("pp"),
															alSym("plen"),
															alSym("op"),
															0,
															alSym("otk"),
														},
														1,
													},
													[]any{alSym("set!"), alSym("done"), 1},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("done"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("plen"), 0},
													[]any{
														alSym("call-void"),
														"rt_w1d_chacha20_xor_sw",
														alSym("kp"),
														alSym("np"),
														1,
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
												[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("otk"), 64},
											},
										},
									},
									[]any{
										alSym("call"),
										"rt_w1d_aes256_gcm_siv_run",
										alSym("kp"),
										alSym("np"),
										alSym("ap"),
										alSym("alen"),
										alSym("pp"),
										alSym("plen"),
										alSym("op"),
										[]any{alSym("+"), alSym("op"), alSym("plen")},
										0,
									},
								},
							},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_aead_open",
			[]any{
				[]any{alSym("algv"), alSym("val")},
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("ct"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa0"), alSym("i64"), []any{alSym("val->i64"), alSym("algv")}},
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hv")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nonce")}},
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("aad")}},
					[]any{alSym("wc"), alSym("i64"), []any{alSym("val->i64"), alSym("ct")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa0"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 2},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 2},
							[]any{alSym("!="), []any{alSym("and"), alSym("wc"), 7}, 2},
						},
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
						[]any{alSym("alg"), alSym("i64"), []any{alSym("sar"), alSym("wa0"), 3}},
						[]any{alSym("h"), alSym("i64"), []any{alSym("sar"), alSym("wh"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("alg"), 1}, []any{alSym(">"), alSym("alg"), 4}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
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
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("clen0"), 16},
								[]any{alSym(">"), alSym("alen"), 68719476736},
								[]any{alSym(">"), []any{alSym("-"), alSym("clen0"), 16}, 68719476704},
							},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{
									alSym("+"),
									1,
									[]any{alSym("shr"), []any{alSym("+"), alSym("alen"), []any{alSym("-"), alSym("clen0"), 16}}, 4},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("clen"), alSym("i64"), []any{alSym("-"), alSym("clen0"), 16}},
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("clen")}},
								[]any{
									alSym("wantk"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("=="), alSym("alg"), 1}, 16, 32},
								},
								[]any{alSym("kbuf"), alSym("ptr"), []any{alSym("alloca"), 96}},
								[]any{
									alSym("klen"),
									alSym("i64"),
									[]any{alSym("call"), "rt_w1d_sslot_read", alSym("h"), alSym("kbuf")},
								},
								[]any{alSym("kp"), alSym("i64"), []any{alSym("ptr->i64"), alSym("kbuf")}},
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
								[]any{alSym("ok"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("klen"), alSym("wantk")},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("alg"), 1}, []any{alSym("=="), alSym("alg"), 2}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 96}}},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("np")},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("ap")},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("alen")},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("cp")},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 40, alSym("clen")},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 48, alSym("op")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("ctx"),
										56,
										[]any{alSym("+"), alSym("cp"), alSym("clen")},
									},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 64, 1},
									[]any{alSym("store"), alSym("i64"), alSym("ctx"), 80, 12},
									[]any{
										alSym("set!"),
										alSym("ok"),
										[]any{
											alSym("call"),
											"rt_w1d_aes_gcm_dispatch",
											alSym("ctx"),
											[]any{alSym("if"), []any{alSym("=="), alSym("alg"), 1}, 10, 14},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("alg"), 3},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("otk"), alSym("ptr"), []any{alSym("alloca"), 64}},
											[]any{alSym("tag"), alSym("ptr"), []any{alSym("alloca"), 16}},
											[]any{alSym("tried"), alSym("i64"), 0},
										},
										[]any{alSym("call-void"), "rt_w1d_chacha20_block_sw", alSym("kp"), alSym("np"), 0, alSym("otk")},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}, 68}, 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 88}}},
												[]any{
													alSym("call-void"),
													"rt_w1d_cc_ctx_init",
													alSym("ctx"),
													alSym("kp"),
													alSym("np"),
													alSym("ap"),
													alSym("alen"),
												},
												[]any{
													alSym("set!"),
													alSym("ok"),
													[]any{
														alSym("call"),
														"rt_w1d_cc_aead_hw",
														alSym("ctx"),
														alSym("cp"),
														alSym("clen"),
														alSym("op"),
														1,
														alSym("otk"),
													},
												},
												[]any{alSym("set!"), alSym("tried"), 1},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("tried"), 0},
											[]any{
												alSym("progn"),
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
												[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("otk"), 64},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{
															alSym("call"),
															"rt_w1d_aead_tag_eq",
															[]any{alSym("ptr->i64"), alSym("tag")},
															[]any{alSym("+"), alSym("cp"), alSym("clen")},
														},
														1,
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{alSym(">"), alSym("clen"), 0},
															[]any{
																alSym("call-void"),
																"rt_w1d_chacha20_xor_sw",
																alSym("kp"),
																alSym("np"),
																1,
																alSym("cp"),
																alSym("clen"),
																alSym("op"),
															},
														},
														[]any{alSym("set!"), alSym("ok"), 1},
													},
												},
												[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("tag"), 16},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("ok"),
										[]any{
											alSym("call"),
											"rt_w1d_aes256_gcm_siv_run",
											alSym("kp"),
											alSym("np"),
											alSym("ap"),
											alSym("alen"),
											alSym("cp"),
											alSym("clen"),
											alSym("op"),
											[]any{alSym("+"), alSym("cp"), alSym("clen")},
											1,
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ok"), 1},
								[]any{alSym("ret"), alSym("out")},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
				},
			},
		},
	}
}

// local
func xaAirRtW1dSslotKdf() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_hmac_into",
			[]any{
				[]any{alSym("algv"), alSym("val")},
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("msg"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa0"), alSym("i64"), []any{alSym("val->i64"), alSym("algv")}},
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hv")}},
					[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("msg")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa0"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("alg"), alSym("i64"), []any{alSym("sar"), alSym("wa0"), 3}},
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
						[]any{alSym("or"), []any{alSym("<"), alSym("alg"), 1}, []any{alSym(">"), alSym("alg"), 3}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("mlen"), 6}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("kbuf"), alSym("ptr"), []any{alSym("alloca"), 96}},
							[]any{alSym("obuf"), alSym("ptr"), []any{alSym("alloca"), 64}},
							[]any{
								alSym("klen"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1d_sslot_read", []any{alSym("sar"), alSym("wh"), 3}, alSym("kbuf")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("klen"), 1},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("olen"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1d_sslot_hmac_raw",
										alSym("alg"),
										[]any{alSym("ptr->i64"), alSym("kbuf")},
										alSym("klen"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2}, 16},
										alSym("mlen"),
										[]any{alSym("ptr->i64"), alSym("obuf")},
									},
								},
								[]any{
									alSym("nh"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("olen"), 0},
										[]any{
											alSym("call"),
											"rt_w1d_sslot_alloc_copy",
											[]any{alSym("ptr->i64"), alSym("obuf")},
											alSym("olen"),
										},
										0,
									},
								},
							},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("obuf"), 64},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("nh"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("nh"), 3}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_hkdf_expand",
			[]any{
				[]any{alSym("algv"), alSym("val")},
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("info"), alSym("val")},
				[]any{alSym("olenv"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa0"), alSym("i64"), []any{alSym("val->i64"), alSym("algv")}},
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hv")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("info")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("olenv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa0"), 7}, 0},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("alg"), alSym("i64"), []any{alSym("sar"), alSym("wa0"), 3}},
						[]any{alSym("olen"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("ilen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wi"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("alg"), 1},
							[]any{alSym(">"), alSym("alg"), 3},
							[]any{alSym("<"), alSym("olen"), 1},
							[]any{alSym(">"), alSym("olen"), 96},
							[]any{alSym(">"), alSym("ilen"), 400},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 16},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("kbuf"), alSym("ptr"), []any{alSym("alloca"), 96}},
							[]any{
								alSym("klen"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1d_sslot_read", []any{alSym("sar"), alSym("wh"), 3}, alSym("kbuf")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("klen"), 1},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("hlen"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("alg"), 1},
										32,
										[]any{alSym("if"), []any{alSym("=="), alSym("alg"), 2}, 48, 64},
									},
								},
								[]any{alSym("tprev"), alSym("ptr"), []any{alSym("alloca"), 64}},
								[]any{alSym("mbuf"), alSym("ptr"), []any{alSym("alloca"), 512}},
								[]any{alSym("okm"), alSym("ptr"), []any{alSym("alloca"), 128}},
								[]any{alSym("pos"), alSym("i64"), 0},
								[]any{alSym("ctr"), alSym("i64"), 1},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("pos"), alSym("olen")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("ml"), alSym("i64"), 0}},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("ctr"), 1},
										[]any{
											alSym("progn"),
											[]any{alSym("memcpy"), alSym("mbuf"), alSym("tprev"), alSym("hlen")},
											[]any{alSym("set!"), alSym("ml"), alSym("hlen")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("ilen"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("memcpy"),
												[]any{alSym("ptr+"), alSym("mbuf"), alSym("ml")},
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("info")}, 2}, 16},
												},
												alSym("ilen"),
											},
											[]any{alSym("set!"), alSym("ml"), []any{alSym("+"), alSym("ml"), alSym("ilen")}},
										},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("mbuf"),
										alSym("ml"),
										[]any{alSym("trunc"), alSym("i8"), alSym("ctr")},
									},
									[]any{alSym("set!"), alSym("ml"), []any{alSym("+"), alSym("ml"), 1}},
									[]any{
										alSym("call"),
										"rt_w1d_sslot_hmac_raw",
										alSym("alg"),
										[]any{alSym("ptr->i64"), alSym("kbuf")},
										alSym("klen"),
										[]any{alSym("ptr->i64"), alSym("mbuf")},
										alSym("ml"),
										[]any{alSym("ptr->i64"), alSym("tprev")},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("take"), alSym("i64"), []any{alSym("-"), alSym("olen"), alSym("pos")}}},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("take"), alSym("hlen")},
											[]any{alSym("set!"), alSym("take"), alSym("hlen")},
										},
										[]any{
											alSym("memcpy"),
											[]any{alSym("ptr+"), alSym("okm"), alSym("pos")},
											alSym("tprev"),
											alSym("take"),
										},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), alSym("take")}},
									},
									[]any{alSym("set!"), alSym("ctr"), []any{alSym("+"), alSym("ctr"), 1}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nh"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_w1d_sslot_alloc_copy",
											[]any{alSym("ptr->i64"), alSym("okm")},
											alSym("olen"),
										},
									},
								},
								[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
								[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("tprev"), 64},
								[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("mbuf"), 512},
								[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("okm"), 128},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("nh"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("nh"), 3}}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_hkdf_iv12",
			[]any{
				[]any{alSym("algv"), alSym("val")},
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("info"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa0"), alSym("i64"), []any{alSym("val->i64"), alSym("algv")}},
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hv")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("info")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa0"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("alg"), alSym("i64"), []any{alSym("sar"), alSym("wa0"), 3}},
						[]any{alSym("h"), alSym("i64"), []any{alSym("sar"), alSym("wh"), 3}},
						[]any{
							alSym("ilen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wi"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("alg"), 1},
							[]any{alSym(">"), alSym("alg"), 3},
							[]any{alSym(">"), alSym("ilen"), 400},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 8},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 12}},
							[]any{alSym("kbuf"), alSym("ptr"), []any{alSym("alloca"), 96}},
							[]any{alSym("mbuf"), alSym("ptr"), []any{alSym("alloca"), 448}},
							[]any{alSym("obuf"), alSym("ptr"), []any{alSym("alloca"), 64}},
							[]any{
								alSym("klen"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1d_sslot_read", alSym("h"), alSym("kbuf")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("klen"), 1},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("ilen"), 0},
							[]any{
								alSym("memcpy"),
								alSym("mbuf"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("info")}, 2}, 16},
								},
								alSym("ilen"),
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("mbuf"),
							alSym("ilen"),
							[]any{alSym("trunc"), alSym("i8"), 1},
						},
						[]any{
							alSym("call"),
							"rt_w1d_sslot_hmac_raw",
							alSym("alg"),
							[]any{alSym("ptr->i64"), alSym("kbuf")},
							alSym("klen"),
							[]any{alSym("ptr->i64"), alSym("mbuf")},
							[]any{alSym("+"), alSym("ilen"), 1},
							[]any{alSym("ptr->i64"), alSym("obuf")},
						},
						[]any{
							alSym("memcpy"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
							},
							alSym("obuf"),
							12,
						},
						[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
						[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("mbuf"), 448},
						[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("obuf"), 64},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_aes128_ecb",
			[]any{[]any{alSym("hv"), alSym("val")}, []any{alSym("blk"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hv")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("blk")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 2},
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
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
							8,
						},
						16,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("call-void"), "rt_w1d_sb_charge", 4},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("h"), alSym("i64"), []any{alSym("sar"), alSym("wh"), 3}},
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 16}},
						[]any{alSym("kbuf"), alSym("ptr"), []any{alSym("alloca"), 96}},
						[]any{
							alSym("klen"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_sslot_read", alSym("h"), alSym("kbuf")},
						},
						[]any{
							alSym("op"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
						},
						[]any{
							alSym("bp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("blk")}, 2}, 16},
						},
						[]any{alSym("done"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("klen"), 16},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}, 2}, 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 24}}},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, []any{alSym("ptr->i64"), alSym("kbuf")}},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("bp")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("op")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("call"), "rt_aead_aes128_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
									1,
								},
								[]any{alSym("set!"), alSym("done"), 1},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("done"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rk"), alSym("ptr"), []any{alSym("alloca"), 176}}},
							[]any{
								alSym("call-void"),
								"rt_w1d_aes128_expand_sw",
								[]any{alSym("ptr->i64"), alSym("kbuf")},
								alSym("rk"),
							},
							[]any{alSym("call-void"), "rt_w1d_aes_enc_sw", alSym("rk"), 10, alSym("bp"), alSym("op")},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rk"), 176},
						},
					},
					[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_ct_eq",
			[]any{[]any{alSym("h1v"), alSym("val")}, []any{alSym("h2v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("w1"), alSym("i64"), []any{alSym("val->i64"), alSym("h1v")}},
					[]any{alSym("w2"), alSym("i64"), []any{alSym("val->i64"), alSym("h2v")}},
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
					alSym("let*"),
					[]any{
						[]any{alSym("b1"), alSym("ptr"), []any{alSym("alloca"), 96}},
						[]any{alSym("b2"), alSym("ptr"), []any{alSym("alloca"), 96}},
						[]any{
							alSym("n1"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_sslot_read", []any{alSym("sar"), alSym("w1"), 3}, alSym("b1")},
						},
						[]any{
							alSym("n2"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_sslot_read", []any{alSym("sar"), alSym("w2"), 3}, alSym("b2")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("n1"), 0}, []any{alSym("<"), alSym("n2"), 0}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("b1"), 96},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("b2"), 96},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("diff"), alSym("i64"), []any{alSym("xor"), alSym("n1"), alSym("n2")}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n1"), alSym("n2")},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("n1")},
								[]any{
									alSym("set!"),
									alSym("diff"),
									[]any{
										alSym("or"),
										alSym("diff"),
										[]any{
											alSym("xor"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("b1"), alSym("i")}},
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("b2"), alSym("i")}},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("b1"), 96},
						[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("b2"), 96},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("diff"), 0},
							[]any{alSym("ret"), []any{alSym("true")}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
			},
		},
	}
}

// Portable fallback stubs for the three x86-64 SIMD leaves (return -1 / 0 -> callers take AVX2/A64/SW paths).
func xaAirRtW1dSimdX64Stubs() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_aead_chacha20_avx512",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -1},
		},
		[]any{
			alSym("routine"),
			"rt_sha512_blocks_avx512",
			[]any{
				[]any{alSym("st"), alSym("i64")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("kp"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_aead_aes256_gcm_siv_hw",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -1},
		},
	}
}

// Complete routine list merged into `xa-air-rt-w1d-routines`.
func xaAirRtW1dSivRoutines() any {
	return xaAppendFast(
		xaAirRtW1dSivCore(),
		xaAppendFast(
			xaAirRtW1dSivDrivers(),
			xaAppendFast(
				xaAirRtW1dSslotCore(),
				xaAppendFast(
					xaAirRtW1dSslotBuiltins(),
					xaAppendFast(xaAirRtW1dSslotAead(), xaAirRtW1dSslotKdf()),
				),
			),
		),
	)
}

