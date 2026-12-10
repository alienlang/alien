// [Alien pure view (go) | 6 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Static error string for invalid midstate lengths passed to `bytes-hmac-sha256-mac`.
func xaAirRtW1dHmacData() any {
	return []any{
		[]any{
			alSym("data"),
			"rt_d_hmac_sha256_bad_st",
			"string",
			"bytes-hmac-sha256-mac: state must be 64 bytes\n",
		},
	}
}

// Precompute 64-byte opaque HMAC-SHA256 midstate `ipad_st[32] || opad_st[32]` into `out_obj + 16`, wiping scratch.
// local
func xaAirRtW1dHmacInitRawRoutine() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_hmac_sha256_init_raw",
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("klen"), alSym("i64")},
				[]any{alSym("out_obj"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("scratch"), alSym("ptr"), []any{alSym("alloca"), 128}},
					[]any{alSym("opad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 64}},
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
							0,
							[]any{alSym("xor"), alSym("k0"), 3906369333256140342},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							8,
							[]any{alSym("xor"), alSym("k1"), 3906369333256140342},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							16,
							[]any{alSym("xor"), alSym("k2"), 3906369333256140342},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							24,
							[]any{alSym("xor"), alSym("k3"), 3906369333256140342},
						},
						[]any{
							alSym("vstore"),
							[]any{alSym("vec"), alSym("i8"), 16},
							alSym("scratch"),
							32,
							alSym("ip16"),
						},
						[]any{
							alSym("vstore"),
							[]any{alSym("vec"), alSym("i8"), 16},
							alSym("scratch"),
							48,
							alSym("ip16"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							64,
							[]any{alSym("xor"), alSym("k0"), 6655295901103053916},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							72,
							[]any{alSym("xor"), alSym("k1"), 6655295901103053916},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							80,
							[]any{alSym("xor"), alSym("k2"), 6655295901103053916},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("scratch"),
							88,
							[]any{alSym("xor"), alSym("k3"), 6655295901103053916},
						},
						[]any{
							alSym("vstore"),
							[]any{alSym("vec"), alSym("i8"), 16},
							alSym("scratch"),
							96,
							alSym("op16"),
						},
						[]any{
							alSym("vstore"),
							[]any{alSym("vec"), alSym("i8"), 16},
							alSym("scratch"),
							112,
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
								[]any{alSym("ptr->i64"), alSym("scratch")},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("k0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("scratch"), 0}},
									[]any{alSym("k1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("scratch"), 8}},
									[]any{alSym("k2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("scratch"), 16}},
									[]any{alSym("k3"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("scratch"), 24}},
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
									0,
									[]any{alSym("xor"), alSym("k0"), 3906369333256140342},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("scratch"),
									8,
									[]any{alSym("xor"), alSym("k1"), 3906369333256140342},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("scratch"),
									16,
									[]any{alSym("xor"), alSym("k2"), 3906369333256140342},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("scratch"),
									24,
									[]any{alSym("xor"), alSym("k3"), 3906369333256140342},
								},
								[]any{
									alSym("vstore"),
									[]any{alSym("vec"), alSym("i8"), 16},
									alSym("scratch"),
									32,
									alSym("ip16"),
								},
								[]any{
									alSym("vstore"),
									[]any{alSym("vec"), alSym("i8"), 16},
									alSym("scratch"),
									48,
									alSym("ip16"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("scratch"),
									64,
									[]any{alSym("xor"), alSym("k0"), 6655295901103053916},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("scratch"),
									72,
									[]any{alSym("xor"), alSym("k1"), 6655295901103053916},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("scratch"),
									80,
									[]any{alSym("xor"), alSym("k2"), 6655295901103053916},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("scratch"),
									88,
									[]any{alSym("xor"), alSym("k3"), 6655295901103053916},
								},
								[]any{
									alSym("vstore"),
									[]any{alSym("vec"), alSym("i8"), 16},
									alSym("scratch"),
									96,
									alSym("op16"),
								},
								[]any{
									alSym("vstore"),
									[]any{alSym("vec"), alSym("i8"), 16},
									alSym("scratch"),
									112,
									alSym("op16"),
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("kptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("kp")}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{alSym("store"), alSym("i64"), alSym("scratch"), 0, 0},
							[]any{alSym("store"), alSym("i64"), alSym("scratch"), 8, 0},
							[]any{alSym("store"), alSym("i64"), alSym("scratch"), 16, 0},
							[]any{alSym("store"), alSym("i64"), alSym("scratch"), 24, 0},
							[]any{alSym("store"), alSym("i64"), alSym("scratch"), 32, 0},
							[]any{alSym("store"), alSym("i64"), alSym("scratch"), 40, 0},
							[]any{alSym("store"), alSym("i64"), alSym("scratch"), 48, 0},
							[]any{alSym("store"), alSym("i64"), alSym("scratch"), 56, 0},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("klen")},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("scratch"),
									alSym("i"),
									[]any{alSym("load"), alSym("i64"), alSym("kptr"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("klen")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("scratch"),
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
												[]any{alSym("loadx"), alSym("i64"), alSym("scratch"), alSym("j"), 8, 0},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i64"),
											alSym("scratch"),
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
					alSym("let*"),
					[]any{
						[]any{
							alSym("h0p"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}}},
						},
						[]any{
							alSym("h0a"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 0},
						},
						[]any{
							alSym("h0b"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 16},
						},
						[]any{
							alSym("op"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("out_obj"), 16}},
						},
					},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 0, alSym("h0a")},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 16, alSym("h0b")},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 32, alSym("h0a")},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 48, alSym("h0b")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("shani"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_sha256_blocks_shani",
								alSym("op"),
								[]any{alSym("ptr->i64"), alSym("scratch")},
								1,
							},
							[]any{
								alSym("call-void"),
								"rt_sha256_blocks_shani",
								[]any{alSym("ptr+"), alSym("op"), 32},
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 64},
								1,
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_w1d_sha256_block_scalar",
								alSym("op"),
								[]any{alSym("ptr->i64"), alSym("scratch")},
							},
							[]any{
								alSym("call-void"),
								"rt_w1d_sha256_block_scalar",
								[]any{alSym("ptr+"), alSym("op"), 32},
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 64},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("base"), alSym("i64"), []any{alSym("ptr->i64"), alSym("scratch")}},
						[]any{alSym("wi"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("wi"), 128},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), alSym("wi")}},
							0,
							0,
						},
						[]any{alSym("set!"), alSym("wi"), []any{alSym("+"), alSym("wi"), 8}},
					},
				},
				[]any{alSym("fence")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("out_obj"), 2}}},
			},
		},
	}
}

// Frameless tailcall entrypoint `bytes-hmac-sha256-init(key) -> str(64)` plus GC-safe slow/sandbox helper.
// local
func xaAirRtW1dHmacInitBuiltin() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_hmac_sha256_init_slow",
			[]any{[]any{alSym("key"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}},
								8,
							},
						},
						[]any{
							alSym("kcost"),
							alSym("i64"),
							[]any{alSym("select"), []any{alSym(">"), alSym("klen0"), 64}, alSym("klen0"), 0},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 2, []any{alSym("shr"), alSym("kcost"), 6}},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 64}},
					[]any{alSym("ok"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}},
					[]any{
						alSym("klen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ok")}, 8},
					},
					[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_hmac_sha256_init_raw",
					[]any{alSym("+"), alSym("ok"), 16},
					alSym("klen"),
					alSym("oo"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_hmac_sha256_init",
			[]any{[]any{alSym("key"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("hp0"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
						[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("hp0"), 88}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
							[]any{alSym("u<"), alSym("nxt"), alSym("hp0")},
							[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
						},
						[]any{alSym("tailcall"), "rt_w1d_hmac_sha256_init_slow", alSym("key")},
					},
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
						},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 0, 22544},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 8, 64},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 80, 0},
						[]any{
							alSym("tailcall"),
							"rt_w1d_hmac_sha256_init_raw",
							[]any{alSym("+"), alSym("ok"), 16},
							alSym("klen"),
							alSym("hp0"),
						},
					},
				},
			},
		},
	}
}

// Compute 32-byte HMAC-SHA256 tag from precomputed 64-byte midstate `stp` into `out_obj + 16`, wiping scratch.
// local
func xaAirRtW1dHmacMacRawRoutine() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_hmac_sha256_mac_raw",
			[]any{
				[]any{alSym("stp"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("out_obj"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("scratch"), alSym("ptr"), []any{alSym("alloca"), 160}},
					[]any{alSym("mblk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 32}},
					[]any{alSym("sptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("stp")}},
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
					alSym("scratch"),
					0,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sptr"), 0},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("scratch"),
					16,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sptr"), 16},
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
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("rem"), 56},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("mblk"),
								0,
								[]any{alSym("load"), alSym("i64"), alSym("mptr"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("mblk"),
								8,
								[]any{alSym("load"), alSym("i64"), alSym("mptr"), 8},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("mblk"),
								16,
								[]any{alSym("load"), alSym("i64"), alSym("mptr"), 16},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("mblk"),
								24,
								[]any{alSym("load"), alSym("i64"), alSym("mptr"), 24},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("mblk"),
								32,
								[]any{alSym("load"), alSym("i64"), alSym("mptr"), 32},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("mblk"),
								40,
								[]any{alSym("load"), alSym("i64"), alSym("mptr"), 40},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("mblk"),
								48,
								[]any{alSym("load"), alSym("i64"), alSym("mptr"), 48},
							},
							[]any{alSym("store"), alSym("i64"), alSym("mblk"), 56, 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("i"), alSym("i64"), 56}},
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
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("mblk"),
								alSym("rem"),
								[]any{alSym("trunc"), alSym("i8"), 128},
							},
							[]any{alSym("store"), alSym("i64"), alSym("mblk"), 64, 0},
							[]any{alSym("store"), alSym("i64"), alSym("mblk"), 72, 0},
							[]any{alSym("store"), alSym("i64"), alSym("mblk"), 80, 0},
							[]any{alSym("store"), alSym("i64"), alSym("mblk"), 88, 0},
							[]any{alSym("store"), alSym("i64"), alSym("mblk"), 96, 0},
							[]any{alSym("store"), alSym("i64"), alSym("mblk"), 104, 0},
							[]any{alSym("store"), alSym("i64"), alSym("mblk"), 112, 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("mblk"),
								120,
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
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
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
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("scratch"),
					32,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 0}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("scratch"),
					36,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 4}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("scratch"),
					40,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 8}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("scratch"),
					44,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 12}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("scratch"),
					48,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 16}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("scratch"),
					52,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 20}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("scratch"),
					56,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), 24}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("scratch"),
					60,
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
					},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("scratch"),
						64,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 32},
					},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("scratch"),
						80,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 48},
					},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("scratch"),
					0,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sptr"), 32},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("scratch"),
					16,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sptr"), 48},
				},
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
					[]any{
						[]any{
							alSym("op"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("out_obj"), 16}},
						},
					},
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
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("base"), alSym("i64"), []any{alSym("ptr->i64"), alSym("scratch")}},
						[]any{alSym("wi"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("wi"), 160},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), alSym("wi")}},
							0,
							0,
						},
						[]any{alSym("set!"), alSym("wi"), []any{alSym("+"), alSym("wi"), 8}},
					},
				},
				[]any{alSym("fence")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("out_obj"), 2}}},
			},
		},
	}
}

// Frameless tailcall entrypoint `bytes-hmac-sha256-mac(state64, msg) -> str(32)` plus error and GC-safe slow helpers.
// local
func xaAirRtW1dHmacMacBuiltin() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_hmac_sha256_bad_st",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_hmac_sha256_bad_st"}},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_hmac_sha256_mac_slow",
			[]any{[]any{alSym("state64"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("call-void"),
					"rt_w1d_sb_charge",
					[]any{
						alSym("+"),
						2,
						[]any{
							alSym("shr"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2}},
								8,
							},
							6,
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 32}},
					[]any{
						alSym("os"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("state64")}, 2},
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
					alSym("tailcall"),
					"rt_w1d_hmac_sha256_mac_raw",
					[]any{alSym("+"), alSym("os"), 16},
					[]any{alSym("+"), alSym("om"), 16},
					alSym("mlen"),
					alSym("oo"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_hmac_sha256_mac",
			[]any{[]any{alSym("state64"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("state64")}},
					[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("msg")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("os0"), alSym("i64"), []any{alSym("-"), alSym("ws"), 2}},
						[]any{alSym("om0"), alSym("i64"), []any{alSym("-"), alSym("wm"), 2}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os0")}, 8},
							64,
						},
						[]any{alSym("tailcall"), "rt_w1d_hmac_sha256_bad_st"},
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
								alSym("or"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("u<"), alSym("nxt"), alSym("hp0")},
								[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
							},
							[]any{alSym("tailcall"), "rt_w1d_hmac_sha256_mac_slow", alSym("state64"), alSym("msg")},
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}},
								[]any{
									alSym("mlen0"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("om0")}, 8},
								},
							},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 0, 14352},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 8, 32},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 48, 0},
							[]any{
								alSym("tailcall"),
								"rt_w1d_hmac_sha256_mac_raw",
								[]any{alSym("+"), alSym("os0"), 16},
								[]any{alSym("+"), alSym("om0"), 16},
								alSym("mlen0"),
								alSym("hp0"),
							},
						},
					},
				},
			},
		},
	}
}

// Complete keyed HMAC-SHA256 midstate routine list merged into `xa-air-rt-w1d-routines`.
func xaAirRtW1dHmacRoutines() any {
	return xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dHmacInitRawRoutine(),
			xaAirRtW1dHmacInitBuiltin(),
			xaAirRtW1dHmacMacRawRoutine(),
			xaAirRtW1dHmacMacBuiltin(),
		},
	)
}

