// [Alien pure view (go) | 10 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Static error strings for invalid midstate/block arguments passed to HMAC-SHA256 and SHA-256 midstate builtins.
func xaAirRtW1dHmacData() any {
	return []any{
		[]any{
			alSym("data"),
			"rt_d_hmac_sha256_bad_st",
			"string",
			"bytes-hmac-sha256-mac: state must be 64 bytes\n",
		},
		[]any{
			alSym("data"),
			"rt_d_sha256_mid_bad_blk",
			"string",
			"bytes-sha256-midstate: input length must be a positive multiple of 64\n",
		},
		[]any{
			alSym("data"),
			"rt_d_sha256_mid_bad_arg",
			"string",
			"bytes-sha256-from-midstate: invalid state, prefix, or output length\n",
		},
		[]any{
			alSym("data"),
			"rt_d_sha256_slice_bad_arg",
			"string",
			"bytes-sha256-slice: invalid offset, length, or total size\n",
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
								"rt_w1d_sha256_blocks_scalar",
								alSym("op"),
								[]any{alSym("ptr->i64"), alSym("scratch")},
								1,
							},
							[]any{
								alSym("call-void"),
								"rt_w1d_sha256_blocks_scalar",
								[]any{alSym("ptr+"), alSym("op"), 32},
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 64},
								1,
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
								alSym("call-void"),
								"rt_sha256_blocks_shani",
								alSym("scratch"),
								alSym("mp"),
								alSym("nblks"),
							},
							[]any{
								alSym("call-void"),
								"rt_w1d_sha256_blocks_scalar",
								alSym("scratch"),
								alSym("mp"),
								alSym("nblks"),
							},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("shl"), alSym("nblks"), 6}},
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
									alSym("call-void"),
									"rt_w1d_sha256_blocks_scalar",
									alSym("scratch"),
									[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
									2,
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
									"rt_w1d_sha256_blocks_scalar",
									alSym("scratch"),
									[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
									1,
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
						"rt_w1d_sha256_blocks_scalar",
						alSym("scratch"),
						[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
						1,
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

// Compress `nblks` 64-byte blocks starting from SHA-256 IV into raw 32-byte midstate `out_obj + 16`.
// local
func xaAirRtW1dSha256MidstateRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_mid_bad_blk",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sha256_mid_bad_blk"}},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_midstate_raw",
			[]any{
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("nblks"), alSym("i64")},
				[]any{alSym("out_obj"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("h0p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}}},
					},
					[]any{
						alSym("op"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("out_obj"), 16}},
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
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("op"),
					0,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 0},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("op"),
					16,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 16},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("shani"), 0},
					[]any{alSym("call-void"), "rt_sha256_blocks_shani", alSym("op"), alSym("bp"), alSym("nblks")},
					[]any{
						alSym("call-void"),
						"rt_w1d_sha256_blocks_scalar",
						alSym("op"),
						alSym("bp"),
						alSym("nblks"),
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("out_obj"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_midstate_slow",
			[]any{[]any{alSym("blk"), alSym("val")}},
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
						alSym("shr"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("blk")}, 2}},
							8,
						},
						6,
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 32}},
					[]any{alSym("ob"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("blk")}, 2}},
					[]any{
						alSym("nblks"),
						alSym("i64"),
						[]any{
							alSym("shr"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob")}, 8},
							6,
						},
					},
					[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_sha256_midstate_raw",
					[]any{alSym("+"), alSym("ob"), 16},
					alSym("nblks"),
					alSym("oo"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_sha256_midstate",
			[]any{[]any{alSym("blk"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("blk")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 2},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ob"), alSym("i64"), []any{alSym("-"), alSym("wb"), 2}},
						[]any{
							alSym("blen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<="), alSym("blen"), 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("blen"), 63}, 0},
						},
						[]any{alSym("tailcall"), "rt_w1d_sha256_mid_bad_blk"},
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
							[]any{alSym("tailcall"), "rt_w1d_sha256_midstate_slow", alSym("blk")},
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}}},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 0, 14352},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 8, 32},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 48, 0},
							[]any{
								alSym("tailcall"),
								"rt_w1d_sha256_midstate_raw",
								[]any{alSym("+"), alSym("ob"), 16},
								[]any{alSym("shr"), alSym("blen"), 6},
								alSym("hp0"),
							},
						},
					},
				},
			},
		},
	}
}

// Finalize SHA-256 from precomputed 32-byte midstate over `hdr || span[mp_i64..mp_i64+mlen)` with total byte length
// `pfx + len(hdr) + mlen`, writing `out_len` (`1..32`) bytes into `out_obj + 16` and scrubbing stack scratch.
// local
func xaAirRtW1dSha256FromMidRawRoutine() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_from_mid_raw",
			[]any{
				[]any{alSym("st_p"), alSym("i64")},
				[]any{alSym("hdr_obj"), alSym("i64")},
				[]any{alSym("mp_i64"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("pfx"), alSym("i64")},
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
					[]any{alSym("sptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st_p")}},
					[]any{
						alSym("hp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("hdr_obj"), 16}},
					},
					[]any{
						alSym("hlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hdr_obj")}, 8},
					},
					[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("mp_i64")}},
					[]any{
						alSym("olen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out_obj")}, 8},
					},
					[]any{alSym("tot_tail"), alSym("i64"), []any{alSym("+"), alSym("hlen"), alSym("mlen")}},
					[]any{
						alSym("tot_bits_be"),
						alSym("i64"),
						[]any{
							alSym("bswap64"),
							[]any{alSym("shl"), []any{alSym("+"), alSym("pfx"), alSym("tot_tail")}, 3},
						},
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
					[]any{alSym("wipe_n"), alSym("i64"), 96},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sptr"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					8,
					[]any{alSym("load"), alSym("i64"), alSym("sptr"), 8},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					16,
					[]any{alSym("load"), alSym("i64"), alSym("sptr"), 16},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scratch"),
					24,
					[]any{alSym("load"), alSym("i64"), alSym("sptr"), 24},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("tot_tail"), 56},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), 8, 0},
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), 16, 0},
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), 24, 0},
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), 32, 0},
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), 40, 0},
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), 48, 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("hlen")},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("mblk"),
									alSym("i"),
									[]any{alSym("load"), alSym("i64"), alSym("hp"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("hlen")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("mblk"),
									alSym("i"),
									[]any{alSym("load"), alSym("i8"), alSym("hp"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("j"), alSym("i64"), 0},
								[]any{alSym("dst"), alSym("ptr"), []any{alSym("ptr+"), alSym("mblk"), alSym("hlen")}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("j"), 8}, alSym("mlen")},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("dst"),
									alSym("j"),
									[]any{alSym("load"), alSym("i64"), alSym("mp"), alSym("j")},
								},
								[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("j"), alSym("mlen")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("dst"),
									alSym("j"),
									[]any{alSym("load"), alSym("i8"), alSym("mp"), alSym("j")},
								},
								[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("mblk"),
							alSym("tot_tail"),
							[]any{alSym("trunc"), alSym("i8"), 128},
						},
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), 56, alSym("tot_bits_be")},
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
								"rt_w1d_sha256_blocks_scalar",
								alSym("scratch"),
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
								1,
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("fill"), alSym("i64"), 0},
							[]any{alSym("hpos"), alSym("i64"), 0},
							[]any{alSym("mpos"), alSym("i64"), 0},
						},
						[]any{alSym("set!"), alSym("wipe_n"), 160},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("hlen"), 64},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("nb"), alSym("i64"), []any{alSym("shr"), alSym("hlen"), 6}}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("shani"), 0},
									[]any{
										alSym("call-void"),
										"rt_sha256_blocks_shani",
										alSym("scratch"),
										[]any{alSym("+"), alSym("hdr_obj"), 16},
										alSym("nb"),
									},
									[]any{
										alSym("call-void"),
										"rt_w1d_sha256_blocks_scalar",
										alSym("scratch"),
										[]any{alSym("+"), alSym("hdr_obj"), 16},
										alSym("nb"),
									},
								},
								[]any{alSym("set!"), alSym("hpos"), []any{alSym("shl"), alSym("nb"), 6}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("hrem"), alSym("i64"), []any{alSym("-"), alSym("hlen"), alSym("hpos")}},
								[]any{alSym("hsrc"), alSym("ptr"), []any{alSym("ptr+"), alSym("hp"), alSym("hpos")}},
								[]any{alSym("hi"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("hi"), alSym("hrem")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("mblk"),
									alSym("hi"),
									[]any{alSym("load"), alSym("i8"), alSym("hsrc"), alSym("hi")},
								},
								[]any{alSym("set!"), alSym("hi"), []any{alSym("+"), alSym("hi"), 1}},
							},
							[]any{alSym("set!"), alSym("fill"), alSym("hrem")},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("fill"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("need"), alSym("i64"), []any{alSym("-"), 64, alSym("fill")}}},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("mlen"), alSym("need")},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("k"), alSym("i64"), 0},
											[]any{alSym("dst"), alSym("ptr"), []any{alSym("ptr+"), alSym("mblk"), alSym("fill")}},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("need")},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("dst"),
												alSym("k"),
												[]any{alSym("load"), alSym("i8"), alSym("mp"), alSym("k")},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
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
												"rt_w1d_sha256_blocks_scalar",
												alSym("scratch"),
												[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
												1,
											},
										},
										[]any{alSym("set!"), alSym("fill"), 0},
										[]any{alSym("set!"), alSym("mpos"), alSym("need")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("k"), alSym("i64"), 0},
											[]any{alSym("dst"), alSym("ptr"), []any{alSym("ptr+"), alSym("mblk"), alSym("fill")}},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("mlen")},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("dst"),
												alSym("k"),
												[]any{alSym("load"), alSym("i8"), alSym("mp"), alSym("k")},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
										[]any{alSym("set!"), alSym("fill"), []any{alSym("+"), alSym("fill"), alSym("mlen")}},
										[]any{alSym("set!"), alSym("mpos"), alSym("mlen")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), []any{alSym("-"), alSym("mlen"), alSym("mpos")}, 64},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nb"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("-"), alSym("mlen"), alSym("mpos")}, 6},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("shani"), 0},
									[]any{
										alSym("call-void"),
										"rt_sha256_blocks_shani",
										alSym("scratch"),
										[]any{alSym("+"), alSym("mp_i64"), alSym("mpos")},
										alSym("nb"),
									},
									[]any{
										alSym("call-void"),
										"rt_w1d_sha256_blocks_scalar",
										alSym("scratch"),
										[]any{alSym("+"), alSym("mp_i64"), alSym("mpos")},
										alSym("nb"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("mpos"),
									[]any{alSym("+"), alSym("mpos"), []any{alSym("shl"), alSym("nb"), 6}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("mrem"), alSym("i64"), []any{alSym("-"), alSym("mlen"), alSym("mpos")}},
								[]any{alSym("msrc"), alSym("ptr"), []any{alSym("ptr+"), alSym("mp"), alSym("mpos")}},
								[]any{alSym("mi"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("mi"), alSym("mrem")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("mblk"),
									[]any{alSym("+"), alSym("fill"), alSym("mi")},
									[]any{alSym("load"), alSym("i8"), alSym("msrc"), alSym("mi")},
								},
								[]any{alSym("set!"), alSym("mi"), []any{alSym("+"), alSym("mi"), 1}},
							},
							[]any{alSym("set!"), alSym("fill"), []any{alSym("+"), alSym("fill"), alSym("mrem")}},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("mblk"),
							alSym("fill"),
							[]any{alSym("trunc"), alSym("i8"), 128},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("zi"), alSym("i64"), []any{alSym("+"), alSym("fill"), 1}}},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("fill"), 56},
								[]any{
									alSym("progn"),
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("zi"), 120},
										[]any{
											alSym("store"),
											alSym("i8"),
											alSym("mblk"),
											alSym("zi"),
											[]any{alSym("trunc"), alSym("i8"), 0},
										},
										[]any{alSym("set!"), alSym("zi"), []any{alSym("+"), alSym("zi"), 1}},
									},
									[]any{alSym("store"), alSym("i64"), alSym("mblk"), 120, alSym("tot_bits_be")},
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
											alSym("call-void"),
											"rt_w1d_sha256_blocks_scalar",
											alSym("scratch"),
											[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
											2,
										},
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("zi"), 56},
										[]any{
											alSym("store"),
											alSym("i8"),
											alSym("mblk"),
											alSym("zi"),
											[]any{alSym("trunc"), alSym("i8"), 0},
										},
										[]any{alSym("set!"), alSym("zi"), []any{alSym("+"), alSym("zi"), 1}},
									},
									[]any{alSym("store"), alSym("i64"), alSym("mblk"), 56, alSym("tot_bits_be")},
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
											"rt_w1d_sha256_blocks_scalar",
											alSym("scratch"),
											[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 32},
											1,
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
							alSym("op"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("out_obj"), 16}},
						},
						[]any{alSym("wi"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("wi"), 4}, alSym("olen")},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("op"),
							alSym("wi"),
							[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), alSym("wi")}},
						},
						[]any{alSym("set!"), alSym("wi"), []any{alSym("+"), alSym("wi"), 4}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("wi"), alSym("olen")},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("mblk"),
								0,
								[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), alSym("wi")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("bi"), alSym("i64"), 0},
									[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("olen"), alSym("wi")}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("bi"), alSym("rem")},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("op"),
										[]any{alSym("+"), alSym("wi"), alSym("bi")},
										[]any{alSym("load"), alSym("i8"), alSym("mblk"), alSym("bi")},
									},
									[]any{alSym("set!"), alSym("bi"), []any{alSym("+"), alSym("bi"), 1}},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("base"), alSym("i64"), []any{alSym("ptr->i64"), alSym("scratch")}},
						[]any{alSym("zi"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("zi"), alSym("wipe_n")},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), alSym("zi")}},
							0,
							0,
						},
						[]any{alSym("set!"), alSym("zi"), []any{alSym("+"), alSym("zi"), 8}},
					},
				},
				[]any{alSym("fence")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("out_obj"), 2}}},
			},
		},
	}
}

// Frameless tailcall entrypoint `bytes-sha256-from-midstate(st32, hdr, msg, prefix_bytes, out_len)` plus slow/error helpers.
// local
func xaAirRtW1dSha256FromMidBuiltin() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_mid_bad_arg",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sha256_mid_bad_arg"}},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_from_mid_slow",
			[]any{
				[]any{alSym("st32"), alSym("val")},
				[]any{alSym("hdr"), alSym("val")},
				[]any{alSym("msg"), alSym("val")},
				[]any{alSym("pfx_v"), alSym("val")},
				[]any{alSym("olen_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("pfx"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("pfx_v")}, 3},
					},
					[]any{
						alSym("olen"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("olen_v")}, 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hl"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hdr")}, 2}},
									8,
								},
							},
							[]any{
								alSym("ml"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2}},
									8,
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{
								alSym("+"),
								1,
								[]any{alSym("shr"), []any{alSym("+"), []any{alSym("+"), alSym("hl"), alSym("ml")}, 8}, 6},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("olen")}},
						[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("st32")}, 2}},
						[]any{alSym("oh"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hdr")}, 2}},
						[]any{alSym("om"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2}},
						[]any{
							alSym("ml"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("om")}, 8},
						},
						[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_sha256_from_mid_raw",
						[]any{alSym("+"), alSym("os"), 16},
						alSym("oh"),
						[]any{alSym("+"), alSym("om"), 16},
						alSym("ml"),
						alSym("pfx"),
						alSym("oo"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_sha256_from_midstate",
			[]any{
				[]any{alSym("st32"), alSym("val")},
				[]any{alSym("hdr"), alSym("val")},
				[]any{alSym("msg"), alSym("val")},
				[]any{alSym("pfx_v"), alSym("val")},
				[]any{alSym("olen_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("st32")}},
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hdr")}},
					[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("msg")}},
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pfx_v")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("olen_v")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("os0"), alSym("i64"), []any{alSym("-"), alSym("ws"), 2}},
						[]any{alSym("oh0"), alSym("i64"), []any{alSym("-"), alSym("wh"), 2}},
						[]any{alSym("om0"), alSym("i64"), []any{alSym("-"), alSym("wm"), 2}},
						[]any{alSym("pfx"), alSym("i64"), []any{alSym("sar"), alSym("wp"), 3}},
						[]any{alSym("olen"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("hlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oh0")}, 8},
						},
						[]any{
							alSym("mlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("om0")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os0")}, 8},
								32,
							},
							[]any{alSym("<"), alSym("pfx"), 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("pfx"), 63}, 0},
							[]any{alSym(">"), alSym("pfx"), 72057594037927936},
							[]any{alSym("<"), alSym("olen"), 1},
							[]any{alSym(">"), alSym("olen"), 32},
							[]any{alSym(">"), []any{alSym("+"), alSym("hlen"), alSym("mlen")}, 536870912},
						},
						[]any{alSym("tailcall"), "rt_w1d_sha256_mid_bad_arg"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), alSym("olen"), 24}, -8},
							},
							[]any{alSym("hp0"), alSym("i64"), []any{alSym("hp-get")}},
							[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
							[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("hp0"), alSym("totb")}},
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
							[]any{
								alSym("tailcall"),
								"rt_w1d_sha256_from_mid_slow",
								alSym("st32"),
								alSym("hdr"),
								alSym("msg"),
								alSym("pfx_v"),
								alSym("olen_v"),
							},
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}}},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("op"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
							},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 8, alSym("olen")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
							[]any{
								alSym("tailcall"),
								"rt_w1d_sha256_from_mid_raw",
								[]any{alSym("+"), alSym("os0"), 16},
								alSym("oh0"),
								[]any{alSym("+"), alSym("om0"), 16},
								alSym("mlen"),
								alSym("pfx"),
								alSym("hp0"),
							},
						},
					},
				},
			},
		},
	}
}

// Frameless tailcall entrypoint `bytes-sha256-slice(hdr, data, off, slen) -> str(32)` computing zero-copy
// SHA-256(hdr || data[off..off+slen)) via the shared SHA-NI / scalar streaming core.
// local
func xaAirRtW1dSha256SliceBuiltin() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_slice_bad_arg",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sha256_slice_bad_arg"}},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_slice_slow",
			[]any{
				[]any{alSym("hdr"), alSym("val")},
				[]any{alSym("data"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("slen_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("off"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3},
					},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("slen_v")}, 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hl"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hdr")}, 2}},
									8,
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{
								alSym("+"),
								1,
								[]any{alSym("shr"), []any{alSym("+"), []any{alSym("+"), alSym("hl"), alSym("slen")}, 8}, 6},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 32}},
						[]any{alSym("oh"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hdr")}, 2}},
						[]any{alSym("od"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("data")}, 2}},
						[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_sha256_from_mid_raw",
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}},
						alSym("oh"),
						[]any{alSym("+"), []any{alSym("+"), alSym("od"), 16}, alSym("off")},
						alSym("slen"),
						0,
						alSym("oo"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_sha256_slice",
			[]any{
				[]any{alSym("hdr"), alSym("val")},
				[]any{alSym("data"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("slen_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hdr")}},
					[]any{alSym("wd"), alSym("i64"), []any{alSym("val->i64"), alSym("data")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off_v")}},
					[]any{alSym("wl"), alSym("i64"), []any{alSym("val->i64"), alSym("slen_v")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_str_val"},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wl"), 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("oh0"), alSym("i64"), []any{alSym("-"), alSym("wh"), 2}},
						[]any{alSym("od0"), alSym("i64"), []any{alSym("-"), alSym("wd"), 2}},
						[]any{alSym("off"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{alSym("slen"), alSym("i64"), []any{alSym("sar"), alSym("wl"), 3}},
						[]any{
							alSym("hlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oh0")}, 8},
						},
						[]any{
							alSym("dlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("od0")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("off"), 0},
							[]any{alSym("<"), alSym("slen"), 0},
							[]any{alSym(">"), alSym("off"), alSym("dlen")},
							[]any{alSym(">"), alSym("slen"), []any{alSym("-"), alSym("dlen"), alSym("off")}},
							[]any{alSym(">"), []any{alSym("+"), alSym("hlen"), alSym("slen")}, 536870912},
						},
						[]any{alSym("tailcall"), "rt_w1d_sha256_slice_bad_arg"},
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
							[]any{
								alSym("tailcall"),
								"rt_w1d_sha256_slice_slow",
								alSym("hdr"),
								alSym("data"),
								alSym("off_v"),
								alSym("slen_v"),
							},
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}}},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 0, 14352},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 8, 32},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 48, 0},
							[]any{
								alSym("tailcall"),
								"rt_w1d_sha256_from_mid_raw",
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}},
								alSym("oh0"),
								[]any{alSym("+"), []any{alSym("+"), alSym("od0"), 16}, alSym("off")},
								alSym("slen"),
								0,
								alSym("hp0"),
							},
						},
					},
				},
			},
		},
	}
}

// Complete keyed HMAC-SHA256 & SHA-256 midstate routine list merged into `xa-air-rt-w1d-routines`.
func xaAirRtW1dHmacRoutines() any {
	return xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dHmacInitRawRoutine(),
			xaAirRtW1dHmacInitBuiltin(),
			xaAirRtW1dHmacMacRawRoutine(),
			xaAirRtW1dHmacMacBuiltin(),
			xaAirRtW1dSha256MidstateRoutines(),
			xaAirRtW1dSha256FromMidRawRoutine(),
			xaAirRtW1dSha256FromMidBuiltin(),
			xaAirRtW1dSha256SliceBuiltin(),
		},
	)
}

