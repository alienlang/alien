// [Alien pure view (go) | 25 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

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
			"rt_d_hmac_sha384_bad_st",
			"string",
			"bytes-hmac-sha384-mac: state must be 128 bytes\n",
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
		[]any{alSym("data"), "rt_d_cc_bad_key", "string", "bytes-chacha20: key must be 32 bytes\n"},
		[]any{alSym("data"), "rt_d_cc_bad_nonce", "string", "bytes-chacha20: nonce must be 12 bytes\n"},
		[]any{alSym("data"), "rt_d_cc_bad_ctr", "string", "bytes-chacha20: counter out of u32 range\n"},
		[]any{alSym("data"), "rt_d_cc_ctr_ovf", "string", "bytes-chacha20: counter overflow\n"},
		[]any{
			alSym("data"),
			"rt_d_hkdf_bad_arg",
			"string",
			"bytes-hkdf-sha256: invalid label, context, or output length\n",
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
			[]any{[]any{alSym("$x7"), alSym("kp"), alSym("klen"), alSym("out_obj")}},
			alSym("val"),
			[]any{
				alSym("call-void"),
				"rt_w1d_hmac_sha256_midstate_raw",
				alSym("kp"),
				alSym("klen"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("out_obj"), 16}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("call"), "rt_w1d_sha256_hw_flag"}, 0},
				[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
			},
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("out_obj"), 2}}},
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
			alSym("val"),
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("klen0"),
						[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 8},
						alSym("kcost"),
						[]any{alSym("select"), []any{alSym(">"), alSym("klen0"), 64}, alSym("klen0"), 0},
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
					[]any{
						alSym("$x2"),
						alSym("ok"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2},
						alSym("klen"),
						[]any{alSym("$x6"), alSym("ok"), 8},
						alSym("oo"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
					},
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
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("wk"), []any{alSym("val->i64"), alSym("key")}},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
					"rt_w1d_err_not_str_val",
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("hp0"),
						[]any{alSym("hp-get")},
						alSym("lim"),
						[]any{alSym("hl-get")},
						alSym("nxt"),
						[]any{alSym("+"), alSym("hp0"), 88},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
							[]any{alSym("u<"), alSym("nxt"), alSym("hp0")},
							[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
						},
						"rt_w1d_hmac_sha256_init_slow",
						alSym("key"),
					},
					[]any{alSym("hp-set"), alSym("nxt")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}},
							[]any{
								alSym("$x2"),
								alSym("ok"),
								[]any{alSym("-"), alSym("wk"), 2},
								alSym("klen"),
								[]any{alSym("$x6"), alSym("ok"), 8},
							},
						},
						[]any{alSym("$x3"), alSym("op"), 0, 22544, 8, 64, 80, 0},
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
	return []any{[]any{alSym("routine"), "rt_w1d_hmac_sha256_mac_raw", []any{[]any{alSym("$x7"), alSym("stp"), alSym("mp"), alSym("mlen"), alSym("out_obj")}}, alSym("val"), []any{
		alSym("let*"),
		[]any{
			[]any{alSym("scratch"), alSym("ptr"), []any{alSym("alloca"), 160}},
			[]any{alSym("mblk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 32}},
			[]any{alSym("sptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("stp")}},
			[]any{
				alSym("$x2"),
				alSym("shani"),
				[]any{alSym("call"), "rt_w1d_sha256_hw_flag"},
				alSym("pos"),
				0,
			},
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
				alSym("$x9"),
				[]any{alSym("nblks"), []any{alSym("shr"), alSym("mlen"), 6}},
				[]any{
					alSym("$x12"),
					alSym("shani"),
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
						alSym("$x3"),
						alSym("mblk"),
						0,
						[]any{alSym("load"), alSym("i64"), alSym("mptr"), 0},
						8,
						[]any{alSym("load"), alSym("i64"), alSym("mptr"), 8},
						16,
						[]any{alSym("load"), alSym("i64"), alSym("mptr"), 16},
						24,
						[]any{alSym("load"), alSym("i64"), alSym("mptr"), 24},
						32,
						[]any{alSym("load"), alSym("i64"), alSym("mptr"), 32},
						40,
						[]any{alSym("load"), alSym("i64"), alSym("mptr"), 40},
						48,
						[]any{alSym("load"), alSym("i64"), alSym("mptr"), 48},
						56,
						0,
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("i"), 56},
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
							[]any{alSym("$x23"), alSym("i"), 1},
						},
					},
					[]any{alSym("$x4"), alSym("mblk"), alSym("rem"), 128},
					[]any{
						alSym("$x3"),
						alSym("mblk"),
						64,
						0,
						72,
						0,
						80,
						0,
						88,
						0,
						96,
						0,
						104,
						0,
						112,
						0,
						120,
						[]any{alSym("bswap64"), []any{alSym("shl"), []any{alSym("+"), 64, alSym("mlen")}, 3}},
					},
					[]any{
						alSym("$x12"),
						alSym("shani"),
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
					alSym("$x9"),
					[]any{alSym("i"), 0},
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
						[]any{alSym("$x23"), alSym("i"), 8},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("z"), alSym("i")},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("z"), 56},
							[]any{alSym("store"), alSym("i64"), alSym("mblk"), alSym("z"), 0},
							[]any{alSym("$x23"), alSym("z"), 8},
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
						[]any{alSym("$x23"), alSym("i"), 1},
					},
					[]any{alSym("$x4"), alSym("mblk"), alSym("rem"), 128},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("mblk"),
						56,
						[]any{alSym("bswap64"), []any{alSym("shl"), []any{alSym("+"), 64, alSym("mlen")}, 3}},
					},
					[]any{
						alSym("$x12"),
						alSym("shani"),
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
			alSym("$x12"),
			alSym("shani"),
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
			alSym("$x9"),
			[]any{alSym("base"), []any{alSym("ptr->i64"), alSym("scratch")}, alSym("wi"), 0},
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
				[]any{alSym("$x23"), alSym("wi"), 8},
			},
		},
		[]any{alSym("fence")},
		[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("out_obj"), 2}}},
	}}}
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
			alSym("val"),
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
							[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2}, 8},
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
						alSym("$x2"),
						alSym("os"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("state64")}, 2},
						alSym("om"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2},
						alSym("mlen"),
						[]any{alSym("$x6"), alSym("om"), 8},
						alSym("oo"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
					},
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
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("state64")},
					alSym("wm"),
					[]any{alSym("val->i64"), alSym("msg")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 2},
					},
					"rt_w1d_err_not_str_val",
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("os0"),
						[]any{alSym("-"), alSym("ws"), 2},
						alSym("om0"),
						[]any{alSym("-"), alSym("wm"), 2},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("!="), []any{alSym("$x6"), alSym("os0"), 8}, 64},
						"rt_w1d_hmac_sha256_bad_st",
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("hp0"),
							[]any{alSym("hp-get")},
							alSym("lim"),
							[]any{alSym("hl-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("hp0"), 56},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("u<"), alSym("nxt"), alSym("hp0")},
								[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
							},
							"rt_w1d_hmac_sha256_mac_slow",
							alSym("state64"),
							alSym("msg"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}},
								[]any{alSym("mlen0"), alSym("i64"), []any{alSym("$x6"), alSym("om0"), 8}},
							},
							[]any{alSym("$x3"), alSym("op"), 0, 14352, 8, 32, 48, 0},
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
			[]any{[]any{alSym("$x7"), alSym("bp"), alSym("nblks"), alSym("out_obj")}},
			alSym("val"),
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
					[]any{alSym("shani"), alSym("i64"), []any{alSym("call"), "rt_w1d_sha256_hw_flag"}},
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
					alSym("$x12"),
					alSym("shani"),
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
			alSym("val"),
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("call-void"),
					"rt_w1d_sb_charge",
					[]any{
						alSym("shr"),
						[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("blk")}, 2}, 8},
						6,
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 32}},
					[]any{
						alSym("$x2"),
						alSym("ob"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("blk")}, 2},
						alSym("nblks"),
						[]any{alSym("shr"), []any{alSym("$x6"), alSym("ob"), 8}, 6},
						alSym("oo"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
					},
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
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("wb"), []any{alSym("val->i64"), alSym("blk")}},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 2},
					"rt_w1d_err_not_str_val",
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("ob"),
						[]any{alSym("-"), alSym("wb"), 2},
						alSym("blen"),
						[]any{alSym("$x6"), alSym("ob"), 8},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("<="), alSym("blen"), 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("blen"), 63}, 0},
						},
						"rt_w1d_sha256_mid_bad_blk",
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("hp0"),
							[]any{alSym("hp-get")},
							alSym("lim"),
							[]any{alSym("hl-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("hp0"), 56},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("u<"), alSym("nxt"), alSym("hp0")},
								[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
							},
							"rt_w1d_sha256_midstate_slow",
							alSym("blk"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}}},
							[]any{alSym("$x3"), alSym("op"), 0, 14352, 8, 32, 48, 0},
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
	return []any{[]any{alSym("routine"), "rt_w1d_sha256_from_mid_raw", []any{
		[]any{
			alSym("$x7"),
			alSym("st_p"),
			alSym("hdr_obj"),
			alSym("mp_i64"),
			alSym("mlen"),
			alSym("pfx"),
			alSym("out_obj"),
		},
	}, alSym("val"), []any{alSym("let*"), []any{
		[]any{alSym("scratch"), alSym("ptr"), []any{alSym("alloca"), 160}},
		[]any{alSym("mblk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 32}},
		[]any{alSym("sptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st_p")}},
		[]any{
			alSym("hp"),
			alSym("ptr"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("hdr_obj"), 16}},
		},
		[]any{alSym("hlen"), alSym("i64"), []any{alSym("$x6"), alSym("hdr_obj"), 8}},
		[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("mp_i64")}},
		[]any{
			alSym("$x2"),
			alSym("olen"),
			[]any{alSym("$x6"), alSym("out_obj"), 8},
			alSym("tot_tail"),
			[]any{alSym("+"), alSym("hlen"), alSym("mlen")},
			alSym("tot_bits_be"),
			[]any{
				alSym("bswap64"),
				[]any{alSym("shl"), []any{alSym("+"), alSym("pfx"), alSym("tot_tail")}, 3},
			},
			alSym("shani"),
			[]any{alSym("call"), "rt_w1d_sha256_hw_flag"},
			alSym("wipe_n"),
			96,
		},
	}, []any{
		alSym("$x3"),
		alSym("scratch"),
		0,
		[]any{alSym("load"), alSym("i64"), alSym("sptr"), 0},
		8,
		[]any{alSym("load"), alSym("i64"), alSym("sptr"), 8},
		16,
		[]any{alSym("load"), alSym("i64"), alSym("sptr"), 16},
		24,
		[]any{alSym("load"), alSym("i64"), alSym("sptr"), 24},
	}, []any{
		alSym("if"),
		[]any{alSym("<"), alSym("tot_tail"), 56},
		[]any{
			alSym("progn"),
			[]any{alSym("$x3"), alSym("mblk"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0},
			[]any{
				alSym("$x9"),
				[]any{alSym("i"), 0},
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
					[]any{alSym("$x23"), alSym("i"), 8},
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
					[]any{alSym("$x23"), alSym("i"), 1},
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
					[]any{alSym("$x23"), alSym("j"), 8},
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
					[]any{alSym("$x23"), alSym("j"), 1},
				},
			},
			[]any{alSym("$x4"), alSym("mblk"), alSym("tot_tail"), 128},
			[]any{alSym("store"), alSym("i64"), alSym("mblk"), 56, alSym("tot_bits_be")},
			[]any{
				alSym("$x12"),
				alSym("shani"),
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
			alSym("$x9"),
			[]any{alSym("fill"), 0, alSym("hpos"), 0, alSym("mpos"), 0},
			[]any{alSym("set!"), alSym("wipe_n"), 160},
			[]any{
				alSym("if"),
				[]any{alSym(">="), alSym("hlen"), 64},
				[]any{
					alSym("$x9"),
					[]any{alSym("nb"), []any{alSym("shr"), alSym("hlen"), 6}},
					[]any{
						alSym("$x12"),
						alSym("shani"),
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
					[]any{alSym("$x23"), alSym("hi"), 1},
				},
				[]any{alSym("set!"), alSym("fill"), alSym("hrem")},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("fill"), 0},
				[]any{
					alSym("$x9"),
					[]any{alSym("need"), []any{alSym("-"), 64, alSym("fill")}},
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
								[]any{alSym("$x23"), alSym("k"), 1},
							},
							[]any{
								alSym("$x12"),
								alSym("shani"),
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
							[]any{alSym("$x10"), alSym("fill"), 0, alSym("mpos"), alSym("need")},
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
								[]any{alSym("$x23"), alSym("k"), 1},
							},
							[]any{alSym("$x23"), alSym("fill"), alSym("mlen")},
							[]any{alSym("set!"), alSym("mpos"), alSym("mlen")},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">="), []any{alSym("-"), alSym("mlen"), alSym("mpos")}, 64},
				[]any{
					alSym("$x9"),
					[]any{alSym("nb"), []any{alSym("shr"), []any{alSym("-"), alSym("mlen"), alSym("mpos")}, 6}},
					[]any{
						alSym("$x12"),
						alSym("shani"),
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
					[]any{alSym("$x23"), alSym("mpos"), []any{alSym("shl"), alSym("nb"), 6}},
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
					[]any{alSym("$x23"), alSym("mi"), 1},
				},
				[]any{alSym("$x23"), alSym("fill"), alSym("mrem")},
			},
			[]any{alSym("$x4"), alSym("mblk"), alSym("fill"), 128},
			[]any{
				alSym("$x9"),
				[]any{alSym("zi"), []any{alSym("+"), alSym("fill"), 1}},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("fill"), 56},
					[]any{
						alSym("progn"),
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("zi"), 120},
							[]any{alSym("$x4"), alSym("mblk"), alSym("zi"), 0},
							[]any{alSym("$x23"), alSym("zi"), 1},
						},
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), 120, alSym("tot_bits_be")},
						[]any{
							alSym("$x12"),
							alSym("shani"),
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
							[]any{alSym("$x4"), alSym("mblk"), alSym("zi"), 0},
							[]any{alSym("$x23"), alSym("zi"), 1},
						},
						[]any{alSym("store"), alSym("i64"), alSym("mblk"), 56, alSym("tot_bits_be")},
						[]any{
							alSym("$x12"),
							alSym("shani"),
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
	}, []any{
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
			[]any{alSym("$x23"), alSym("wi"), 4},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("<"), alSym("wi"), alSym("olen")},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("mblk"),
				0,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("scratch"), alSym("wi")}},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("bi"), 0, alSym("rem"), []any{alSym("-"), alSym("olen"), alSym("wi")}},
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
					[]any{alSym("$x23"), alSym("bi"), 1},
				},
			},
		},
	}, []any{
		alSym("$x9"),
		[]any{alSym("base"), []any{alSym("ptr->i64"), alSym("scratch")}, alSym("zi"), 0},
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
			[]any{alSym("$x23"), alSym("zi"), 8},
		},
	}, []any{alSym("fence")}, []any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("out_obj"), 2}}}}}}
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
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("pfx"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("pfx_v")}, 3},
					alSym("olen"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("olen_v")}, 3},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("hl"),
							[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hdr")}, 2}, 8},
							alSym("ml"),
							[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2}, 8},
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
						[]any{
							alSym("$x2"),
							alSym("os"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("st32")}, 2},
							alSym("oh"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("hdr")}, 2},
							alSym("om"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2},
							alSym("ml"),
							[]any{alSym("$x6"), alSym("om"), 8},
							alSym("oo"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
						},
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
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("st32")},
					alSym("wh"),
					[]any{alSym("val->i64"), alSym("hdr")},
					alSym("wm"),
					[]any{alSym("val->i64"), alSym("msg")},
					alSym("wp"),
					[]any{alSym("val->i64"), alSym("pfx_v")},
					alSym("wo"),
					[]any{alSym("val->i64"), alSym("olen_v")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 2},
					},
					"rt_w1d_err_not_str_val",
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					},
					"rt_w1d_err_not_num_val",
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("os0"),
						[]any{alSym("-"), alSym("ws"), 2},
						alSym("oh0"),
						[]any{alSym("-"), alSym("wh"), 2},
						alSym("om0"),
						[]any{alSym("-"), alSym("wm"), 2},
						alSym("pfx"),
						[]any{alSym("sar"), alSym("wp"), 3},
						alSym("olen"),
						[]any{alSym("sar"), alSym("wo"), 3},
						alSym("hlen"),
						[]any{alSym("$x6"), alSym("oh0"), 8},
						alSym("mlen"),
						[]any{alSym("$x6"), alSym("om0"), 8},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("$x6"), alSym("os0"), 8}, 32},
							[]any{alSym("<"), alSym("pfx"), 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("pfx"), 63}, 0},
							[]any{alSym(">"), alSym("pfx"), 72057594037927936},
							[]any{alSym("<"), alSym("olen"), 1},
							[]any{alSym(">"), alSym("olen"), 32},
							[]any{alSym(">"), []any{alSym("+"), alSym("hlen"), alSym("mlen")}, 536870912},
						},
						"rt_w1d_sha256_mid_bad_arg",
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("totb"),
							[]any{alSym("and"), []any{alSym("+"), alSym("olen"), 24}, -8},
							alSym("hp0"),
							[]any{alSym("hp-get")},
							alSym("lim"),
							[]any{alSym("hl-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("hp0"), alSym("totb")},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("u<"), alSym("nxt"), alSym("hp0")},
								[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
							},
							"rt_w1d_sha256_from_mid_slow",
							alSym("st32"),
							alSym("hdr"),
							alSym("msg"),
							alSym("pfx_v"),
							alSym("olen_v"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}}},
							[]any{
								alSym("$x3"),
								alSym("op"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
								8,
								alSym("olen"),
							},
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
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("off"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3},
					alSym("slen"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("slen_v")}, 3},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("hl"),
							[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hdr")}, 2}, 8},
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
						[]any{
							alSym("$x2"),
							alSym("oh"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("hdr")}, 2},
							alSym("od"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("data")}, 2},
							alSym("oo"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
						},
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
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wh"),
					[]any{alSym("val->i64"), alSym("hdr")},
					alSym("wd"),
					[]any{alSym("val->i64"), alSym("data")},
					alSym("wo"),
					[]any{alSym("val->i64"), alSym("off_v")},
					alSym("wl"),
					[]any{alSym("val->i64"), alSym("slen_v")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 2},
					},
					"rt_w1d_err_not_str_val",
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wl"), 7}, 0},
					},
					"rt_w1d_err_not_num_val",
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("oh0"),
						[]any{alSym("-"), alSym("wh"), 2},
						alSym("od0"),
						[]any{alSym("-"), alSym("wd"), 2},
						alSym("off"),
						[]any{alSym("sar"), alSym("wo"), 3},
						alSym("slen"),
						[]any{alSym("sar"), alSym("wl"), 3},
						alSym("hlen"),
						[]any{alSym("$x6"), alSym("oh0"), 8},
						alSym("dlen"),
						[]any{alSym("$x6"), alSym("od0"), 8},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("off"), 0},
							[]any{alSym("<"), alSym("slen"), 0},
							[]any{alSym(">"), alSym("off"), alSym("dlen")},
							[]any{alSym(">"), alSym("slen"), []any{alSym("-"), alSym("dlen"), alSym("off")}},
							[]any{alSym(">"), []any{alSym("+"), alSym("hlen"), alSym("slen")}, 536870912},
						},
						"rt_w1d_sha256_slice_bad_arg",
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("hp0"),
							[]any{alSym("hp-get")},
							alSym("lim"),
							[]any{alSym("hl-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("hp0"), 56},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("u<"), alSym("nxt"), alSym("hp0")},
								[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
							},
							"rt_w1d_sha256_slice_slow",
							alSym("hdr"),
							alSym("data"),
							alSym("off_v"),
							alSym("slen_v"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}}},
							[]any{alSym("$x3"), alSym("op"), 0, 14352, 8, 32, 48, 0},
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

// Sharded MADV_DONTDUMP cache acquisition and rollback helpers for QUIC v1 packet protection SecretSlots.
// Bundle layout in SecretSlot `h`: `aead_key(16/32) || iv(12) || hp_key(16/32)` (44 B suite 1, 76 B suites 2..3).
// local
func xaAirRtW1dSslotQuicCache() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1d_sslot_gcm_abort",
		[]any{[]any{alSym("ep"), alSym("i64")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("$x13"), alSym("ep"), []any{alSym("ret")}},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("e"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ep")}}},
			[]any{alSym("call-void"), "rt_w1d_sslot_ent_lock", alSym("e")},
			[]any{alSym("store-rel"), alSym("i64"), alSym("e"), 0, 0},
			[]any{alSym("store-rel"), alSym("i64"), alSym("e"), 16, 0},
			[]any{
				alSym("$x9"),
				[]any{alSym("u"), []any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("e"), 32}, 1}},
				[]any{alSym("store"), alSym("i64"), alSym("e"), 32, alSym("u")},
				[]any{alSym("$x13"), alSym("u"), []any{alSym("call-void"), "rt_w1d_sslot_ent_zero", alSym("e")}},
			},
			[]any{alSym("call-void"), "rt_w1d_sslot_ent_unlock", alSym("e")},
		},
	}, []any{alSym("routine"), "rt_w1d_sslot_quic_acquire", []any{
		[]any{alSym("$x7"), alSym("h"), alSym("suite"), alSym("fl")},
		[]any{alSym("rawbuf"), alSym("ptr")},
		[]any{alSym("info"), alSym("ptr")},
	}, alSym("i64"), []any{alSym("$x3"), alSym("info"), 0, 0, 8, 0, 16, 0}, []any{alSym("$x14"), []any{alSym("<="), alSym("h"), 0}, -1}, []any{alSym("let*"), []any{
		[]any{
			alSym("$x2"),
			alSym("kl"),
			[]any{alSym("if"), []any{alSym("=="), alSym("suite"), 1}, 16, 32},
			alSym("want"),
			[]any{alSym("+"), []any{alSym("+"), alSym("kl"), 12}, alSym("kl")},
			alSym("calg"),
			[]any{alSym("+"), 30, alSym("suite")},
			alSym("idx"),
			[]any{alSym("and"), alSym("h"), 4095},
			alSym("gen"),
			[]any{alSym("shr"), alSym("h"), 12},
		},
		[]any{
			alSym("hdr"),
			alSym("ptr"),
			[]any{alSym("i64->ptr"), []any{alSym("call"), "rt_w1d_sslot_hdr"}},
		},
		[]any{
			alSym("$x2"),
			alSym("tbl"),
			[]any{alSym("load-acq"), alSym("i64"), alSym("hdr"), 8},
			alSym("hasc"),
			0,
			alSym("x64p"),
			0,
		},
	}, []any{
		alSym("impl"),
		[]any{
			alSym("x86-64"),
			[]any{alSym("progn"), []any{alSym("$x10"), alSym("hasc"), 1, alSym("x64p"), 1}},
		},
		[]any{alSym("aarch64"), []any{alSym("set!"), alSym("hasc"), 1}},
		[]any{alSym("portable"), []any{alSym("set!"), alSym("hasc"), 0}},
	}, []any{
		alSym("$x14"),
		[]any{alSym("or"), []any{alSym("<="), alSym("gen"), 0}, []any{alSym("=="), alSym("tbl"), 0}},
		-1,
	}, []any{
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
			[]any{
				alSym("and"),
				[]any{alSym("or"), []any{alSym("=="), alSym("suite"), 1}, []any{alSym("=="), alSym("suite"), 2}},
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("hasc"), 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
				},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("c0"),
					[]any{alSym("load-acq"), alSym("i64"), alSym("hdr"), 32},
					alSym("ctbl"),
					[]any{alSym("$x12"), alSym("c0"), alSym("c0"), []any{alSym("call"), "rt_w1d_sslot_gcm_table"}},
				},
				[]any{
					alSym("$x12"),
					alSym("ctbl"),
					[]any{
						alSym("$x9"),
						[]any{alSym("sh"), 0, alSym("st_p"), 1, alSym("k"), 0},
						[]any{
							alSym("impl"),
							[]any{alSym("wasm32"), []any{alSym("progn")}},
							[]any{
								alSym("portable"),
								[]any{
									alSym("$x9"),
									[]any{alSym("b"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("set!"),
										alSym("sh"),
										[]any{
											alSym("and"),
											[]any{alSym("+"), []any{alSym("shr"), alSym("b"), 14}, []any{alSym("shr"), alSym("b"), 18}},
											15,
										},
									},
								},
								[]any{
									alSym("$x15"),
									[]any{alSym("!="), []any{alSym("$x6"), []any{alSym("sym-addr"), "rt_multicore_active"}, 0}, 0},
									alSym("st_p"),
									0,
								},
							},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("sbase"), []any{alSym("+"), alSym("ctbl"), []any{alSym("shl"), alSym("sh"), 15}}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), 4},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("ep"),
											alSym("i64"),
											[]any{
												alSym("+"),
												alSym("sbase"),
												[]any{
													alSym("shl"),
													[]any{
														alSym("and"),
														[]any{alSym("+"), []any{alSym("+"), alSym("h"), alSym("calg")}, alSym("k")},
														15,
													},
													11,
												},
											},
										},
										[]any{alSym("e"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ep")}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("e"), 0}, alSym("h")},
											[]any{
												alSym("and"),
												[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("e"), 8}, alSym("calg")},
												[]any{
													alSym("and"),
													[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("e"), 24}, alSym("fl")},
													[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("e"), 16}, 2},
												},
											},
										},
										[]any{
											alSym("$x12"),
											alSym("st_p"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("gen")},
												[]any{
													alSym("progn"),
													[]any{alSym("$x3"), alSym("info"), 0, alSym("ep"), 8, 2},
													[]any{alSym("ret"), 1},
												},
												[]any{alSym("ret"), -1},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_w1d_sslot_ent_lock", alSym("e")},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("e"), 0}, alSym("h")},
														[]any{alSym("and"), []any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("e"), 8}, alSym("calg")}, []any{alSym("and"), []any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("e"), 24}, alSym("fl")}, []any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("e"), 16}, 2}}},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}, alSym("gen")},
														[]any{alSym("progn"), []any{alSym("store"), alSym("i64"), alSym("e"), 32, []any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("e"), 32}, 1}}, []any{alSym("call-void"), "rt_w1d_sslot_ent_unlock", alSym("e")}, []any{alSym("$x3"), alSym("info"), 0, alSym("ep"), 8, 2}, []any{alSym("ret"), 1}},
														[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1d_sslot_ent_unlock", alSym("e")}, []any{alSym("ret"), -1}},
													},
												},
												[]any{alSym("call-void"), "rt_w1d_sslot_ent_unlock", alSym("e")},
											},
										},
									},
								},
								[]any{alSym("$x23"), alSym("k"), 1},
							},
							[]any{
								alSym("$x14"),
								[]any{alSym("!="), []any{alSym("call"), "rt_w1d_sslot_meta_len", alSym("h")}, alSym("want")},
								-1,
							},
							[]any{alSym("call-void"), "rt_w1d_sslot_mark_shard", alSym("sh")},
							[]any{alSym("set!"), alSym("k"), 0},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), 4},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("ep"),
											alSym("i64"),
											[]any{
												alSym("+"),
												alSym("sbase"),
												[]any{
													alSym("shl"),
													[]any{
														alSym("and"),
														[]any{alSym("+"), []any{alSym("+"), alSym("h"), alSym("calg")}, alSym("k")},
														15,
													},
													11,
												},
											},
										},
										[]any{alSym("e"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ep")}},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("e"), 32}, 0},
										[]any{alSym("call-void"), "rt_w1d_sslot_ent_lock", alSym("e")},
										[]any{
											alSym("$x13"),
											[]any{alSym("load"), alSym("i64"), alSym("e"), 32},
											[]any{
												alSym("$x9"),
												[]any{alSym("got"), []any{alSym("call"), "rt_w1d_sslot_read", alSym("h"), alSym("rawbuf")}},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("got"), alSym("want")},
														[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}, alSym("gen")},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("$x12"), []any{alSym("load"), alSym("i64"), alSym("e"), 16}, []any{alSym("call-void"), "rt_w1d_sslot_ent_zero", alSym("e")}},
														[]any{alSym("$x3"), alSym("e"), 8, alSym("calg"), 24, alSym("fl"), 32, 1},
														[]any{alSym("memcpy"), []any{alSym("ptr+"), alSym("e"), 40}, []any{alSym("ptr+"), alSym("rawbuf"), alSym("kl")}, 12},
														[]any{alSym("if"), []any{alSym("or"), []any{alSym("=="), alSym("suite"), 2}, []any{alSym("=="), alSym("x64p"), 0}}, []any{alSym("memcpy"), []any{alSym("ptr+"), alSym("e"), 1600}, []any{alSym("ptr+"), alSym("rawbuf"), []any{alSym("+"), alSym("kl"), 12}}, alSym("kl")}},
														[]any{alSym("store-rel"), alSym("i64"), alSym("e"), 16, 1},
														[]any{alSym("store-rel"), alSym("i64"), alSym("e"), 0, alSym("h")},
														[]any{alSym("call-void"), "rt_w1d_sslot_ent_unlock", alSym("e")},
														[]any{alSym("$x3"), alSym("info"), 0, alSym("ep"), 8, 1, 16, []any{alSym("ptr->i64"), alSym("rawbuf")}},
														[]any{alSym("ret"), 1},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rawbuf"), 96},
														[]any{alSym("call-void"), "rt_w1d_sslot_ent_unlock", alSym("e")},
														[]any{alSym("ret"), -1},
													},
												},
											},
										},
										[]any{alSym("call-void"), "rt_w1d_sslot_ent_unlock", alSym("e")},
									},
								},
								[]any{alSym("$x23"), alSym("k"), 1},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("bp"),
				[]any{alSym("call"), "rt_w1d_sslot_borrow", alSym("h"), alSym("want"), alSym("rawbuf")},
			},
			[]any{alSym("$x14"), []any{alSym("=="), alSym("bp"), 0}, -1},
			[]any{alSym("store"), alSym("i64"), alSym("info"), 16, alSym("bp")},
			[]any{alSym("ret"), 1},
		},
	}}}}
}

// RFC 9001 Section 5 header protection (AES-128/256-ECB & ChaCha20), AEAD slow dispatch, and RFC 9000 App A.3 PN.
// local
func xaAirRtW1dSslotQuicOps() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_quic_decode_pn",
			[]any{[]any{alSym("$x7"), alSym("largest"), alSym("trunc_pn"), alSym("pn_len")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("exp_pn"),
					[]any{alSym("+"), alSym("largest"), 1},
					alSym("pn_win"),
					[]any{alSym("shl"), 1, []any{alSym("shl"), alSym("pn_len"), 3}},
					alSym("pn_hwin"),
					[]any{alSym("shr"), alSym("pn_win"), 1},
					alSym("pn_mask"),
					[]any{alSym("-"), alSym("pn_win"), 1},
					alSym("lim"),
					[]any{alSym("shl"), 1, 62},
					alSym("cand"),
					[]any{
						alSym("or"),
						[]any{alSym("and"), alSym("exp_pn"), []any{alSym("xor"), alSym("pn_mask"), -1}},
						[]any{alSym("and"), alSym("trunc_pn"), alSym("pn_mask")},
					},
				},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("and"),
						[]any{alSym("<="), alSym("cand"), []any{alSym("-"), alSym("exp_pn"), alSym("pn_hwin")}},
						[]any{alSym("<"), alSym("cand"), []any{alSym("-"), alSym("lim"), alSym("pn_win")}},
					},
					[]any{alSym("+"), alSym("cand"), alSym("pn_win")},
				},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("cand"), []any{alSym("+"), alSym("exp_pn"), alSym("pn_hwin")}},
						[]any{alSym(">="), alSym("cand"), alSym("pn_win")},
					},
					[]any{alSym("-"), alSym("cand"), alSym("pn_win")},
				},
				[]any{alSym("ret"), alSym("cand")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_quic_hp",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("suite"),
					alSym("fl"),
					alSym("hpp"),
					alSym("cep"),
					alSym("cmode"),
					alSym("samplep"),
					alSym("maskp"),
				},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("suite"), 1}, []any{alSym("=="), alSym("suite"), 2}},
				[]any{
					alSym("$x9"),
					[]any{alSym("c5"), 0},
					[]any{
						alSym("impl"),
						[]any{alSym("x86-64"), []any{alSym("set!"), alSym("c5"), 1}},
						[]any{alSym("aarch64"), []any{alSym("set!"), alSym("c5"), 1}},
						[]any{alSym("portable"), []any{alSym("set!"), alSym("c5"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
							[]any{alSym("!="), alSym("c5"), 0},
							[]any{alSym("!="), alSym("cep"), 0},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
							[]any{
								alSym("$x3"),
								alSym("ctx"),
								0,
								alSym("hpp"),
								8,
								alSym("samplep"),
								16,
								alSym("maskp"),
								24,
								[]any{alSym("+"), alSym("cep"), 1536},
								32,
								alSym("cmode"),
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("suite"), 1},
								[]any{alSym("call"), "rt_aead_aes128_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
								[]any{alSym("call"), "rt_aead_aes256_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
							},
							[]any{alSym("ret")},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("kp_use"),
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym("!="), alSym("cep"), 0}, []any{alSym("=="), alSym("cmode"), 2}},
								[]any{alSym("+"), alSym("cep"), 1600},
								alSym("hpp"),
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), alSym("fl"), 2},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
								[]any{
									alSym("$x3"),
									alSym("ctx"),
									0,
									alSym("kp_use"),
									8,
									alSym("samplep"),
									16,
									alSym("maskp"),
									24,
									0,
									32,
									0,
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("suite"), 1},
									[]any{alSym("call"), "rt_aead_aes128_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
									[]any{alSym("call"), "rt_aead_aes256_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_w1d_aes_ecb_enc_sw_run",
									alSym("kp_use"),
									[]any{alSym("if"), []any{alSym("=="), alSym("suite"), 1}, 10, 14},
									alSym("samplep"),
									alSym("maskp"),
								},
								[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
							},
						},
					},
					[]any{alSym("ret")},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ctr"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("samplep")}, 0},
						},
					},
					[]any{alSym("blk"), alSym("ptr"), []any{alSym("alloca"), 64}},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_chacha20_block_hw",
					alSym("hpp"),
					[]any{alSym("+"), alSym("samplep"), 4},
					alSym("ctr"),
					[]any{alSym("ptr->i64"), alSym("blk")},
					alSym("fl"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("maskp")},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("blk"), 0},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("blk"), 64},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_quic_aead",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("suite"),
					alSym("fl"),
					alSym("kp"),
					alSym("cep"),
					alSym("cmode"),
					alSym("np"),
					alSym("ap"),
					alSym("alen"),
					alSym("ip"),
					alSym("plen"),
					alSym("op"),
					alSym("tagp"),
					alSym("isdec"),
				},
			},
			alSym("i64"),
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("suite"), 1}, []any{alSym("=="), alSym("suite"), 2}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 112}}},
					[]any{
						alSym("$x3"),
						alSym("ctx"),
						0,
						alSym("kp"),
						8,
						alSym("np"),
						16,
						alSym("ap"),
						24,
						alSym("alen"),
						32,
						alSym("ip"),
						40,
						alSym("plen"),
						48,
						alSym("op"),
						56,
						alSym("tagp"),
						64,
						alSym("isdec"),
						72,
						alSym("fl"),
						80,
						12,
						88,
						alSym("cep"),
						96,
						alSym("cmode"),
						104,
						0,
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("and"), alSym("fl"), 2},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("suite"), 1},
							[]any{
								alSym("ret"),
								[]any{alSym("call"), "rt_aead_aes128_gcm_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("call"), "rt_aead_aes256_gcm_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("call"),
								"rt_w1d_aes_gcm_sw",
								alSym("ctx"),
								[]any{alSym("if"), []any{alSym("=="), alSym("suite"), 1}, 10, 14},
							},
						},
					},
				},
			},
			[]any{
				alSym("$x12"),
				[]any{alSym("and"), alSym("fl"), 68},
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
						alSym("ret"),
						[]any{
							alSym("call"),
							"rt_w1d_cc_aead_hw",
							alSym("ctx"),
							alSym("ip"),
							alSym("plen"),
							alSym("op"),
							alSym("isdec"),
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("otk"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("ok"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_w1d_chacha20_block_sw", alSym("kp"), alSym("np"), 0, alSym("otk")},
				[]any{
					alSym("$x13"),
					alSym("isdec"),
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
								alSym("ip"),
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
							alSym("tagp"),
						},
						[]any{alSym("set!"), alSym("ok"), 1},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tag"), alSym("ptr"), []any{alSym("alloca"), 16}}},
						[]any{
							alSym("call-void"),
							"rt_w1d_poly1305_aead",
							alSym("otk"),
							alSym("ap"),
							alSym("alen"),
							alSym("ip"),
							alSym("plen"),
							[]any{alSym("ptr->i64"), alSym("tag")},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("=="),
								[]any{
									alSym("call"),
									"rt_w1d_aead_tag_eq",
									[]any{alSym("ptr->i64"), alSym("tag")},
									alSym("tagp"),
								},
								1,
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("plen"), 0},
								[]any{
									alSym("call-void"),
									"rt_w1d_chacha20_xor_sw",
									alSym("kp"),
									alSym("np"),
									1,
									alSym("ip"),
									alSym("plen"),
									alSym("op"),
								},
							},
							[]any{alSym("set!"), alSym("ok"), 1},
						},
						[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("tag"), 16},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("otk"), 64},
				[]any{alSym("ret"), alSym("ok")},
			},
		},
	}
}

// Raw-pointer QUIC v1 packet seal executor (`rt_w1d_sslot_quic_seal_exec`).
// local
func xaAirRtW1dSslotQuicSealExec() any {
	return []any{[]any{alSym("routine"), "rt_w1d_sslot_quic_seal_exec", []any{
		[]any{
			alSym("$x7"),
			alSym("suite"),
			alSym("h"),
			alSym("pn"),
			alSym("pn_off"),
			alSym("pn_len"),
			alSym("ip"),
			alSym("pt_len"),
			alSym("op"),
		},
	}, alSym("->"), []any{alSym("i64")}, []any{alSym("attrs"), alSym("noguard"), alSym("noinline")}, []any{alSym("let*"), []any{
		[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
		[]any{alSym("rawbuf"), alSym("ptr"), []any{alSym("alloca"), 96}},
		[]any{alSym("info"), alSym("ptr"), []any{alSym("alloca"), 24}},
		[]any{
			alSym("acq"),
			alSym("i64"),
			[]any{
				alSym("call"),
				"rt_w1d_sslot_quic_acquire",
				alSym("h"),
				alSym("suite"),
				alSym("fl"),
				alSym("rawbuf"),
				alSym("info"),
			},
		},
	}, []any{alSym("$x14"), []any{alSym("<"), alSym("acq"), 0}, -1}, []any{
		alSym("let*"),
		[]any{
			[]any{
				alSym("$x2"),
				alSym("cep"),
				[]any{alSym("load"), alSym("i64"), alSym("info"), 0},
				alSym("cmode"),
				[]any{alSym("load"), alSym("i64"), alSym("info"), 8},
				alSym("basep"),
				[]any{alSym("load"), alSym("i64"), alSym("info"), 16},
				alSym("kl"),
				[]any{alSym("if"), []any{alSym("=="), alSym("suite"), 1}, 16, 32},
				alSym("kp"),
				[]any{alSym("if"), []any{alSym("=="), alSym("cmode"), 2}, 0, alSym("basep")},
				alSym("ivp"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cmode"), 2},
					[]any{alSym("+"), alSym("cep"), 40},
					[]any{alSym("+"), alSym("basep"), alSym("kl")},
				},
				alSym("hpp"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cmode"), 2},
					[]any{alSym("+"), alSym("cep"), 1600},
					[]any{alSym("+"), alSym("basep"), []any{alSym("+"), alSym("kl"), 12}},
				},
				alSym("hdr_len"),
				[]any{alSym("+"), alSym("pn_off"), alSym("pn_len")},
			},
			[]any{alSym("optr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("op")}},
			[]any{alSym("iv"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ivp")}},
			[]any{
				alSym("b0"),
				alSym("i64"),
				[]any{
					alSym("or"),
					[]any{alSym("and"), []any{alSym("$x5"), alSym("optr"), 0}, 252},
					[]any{alSym("-"), alSym("pn_len"), 1},
				},
			},
			[]any{alSym("nonce"), alSym("ptr"), []any{alSym("alloca"), 16}},
			[]any{alSym("mask"), alSym("ptr"), []any{alSym("alloca"), 16}},
			[]any{alSym("$x2"), alSym("ok"), 0, alSym("mc"), 0},
		},
		[]any{alSym("$x4"), alSym("optr"), 0, alSym("b0")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("pn_len"), 4},
			[]any{
				alSym("store"),
				alSym("i32"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("op"), alSym("pn_off")}},
				0,
				[]any{alSym("bswap32"), []any{alSym("trunc"), alSym("i32"), alSym("pn")}},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("j"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), alSym("pn_len")},
					[]any{
						alSym("$x4"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), alSym("op"), []any{alSym("+"), alSym("pn_off"), alSym("j")}},
						},
						0,
						[]any{
							alSym("and"),
							[]any{
								alSym("shr"),
								alSym("pn"),
								[]any{alSym("shl"), []any{alSym("-"), []any{alSym("-"), alSym("pn_len"), 1}, alSym("j")}, 3},
							},
							255,
						},
					},
					[]any{alSym("$x23"), alSym("j"), 1},
				},
			},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("nonce"),
			0,
			[]any{alSym("load"), alSym("i32"), alSym("iv"), 0},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("nonce"),
			4,
			[]any{
				alSym("trunc"),
				alSym("i32"),
				[]any{
					alSym("xor"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("iv"), 4}},
					[]any{
						alSym("zext"),
						alSym("i64"),
						[]any{
							alSym("bswap32"),
							[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("pn"), 32}},
						},
					},
				},
			},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("nonce"),
			8,
			[]any{
				alSym("trunc"),
				alSym("i32"),
				[]any{
					alSym("xor"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("iv"), 8}},
					[]any{
						alSym("zext"),
						alSym("i64"),
						[]any{alSym("bswap32"), []any{alSym("trunc"), alSym("i32"), alSym("pn")}},
					},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{alSym("or"), []any{alSym("=="), alSym("suite"), 1}, []any{alSym("=="), alSym("suite"), 2}},
				[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 112}}},
				[]any{
					alSym("$x3"),
					alSym("ctx"),
					0,
					alSym("kp"),
					8,
					[]any{alSym("ptr->i64"), alSym("nonce")},
					16,
					alSym("op"),
					24,
					alSym("hdr_len"),
					32,
					alSym("ip"),
					40,
					alSym("pt_len"),
					48,
					[]any{alSym("+"), alSym("op"), alSym("hdr_len")},
					56,
					[]any{alSym("+"), alSym("op"), []any{alSym("+"), alSym("hdr_len"), alSym("pt_len")}},
					64,
					0,
					72,
					alSym("fl"),
					80,
					12,
					88,
					alSym("cep"),
					96,
					alSym("cmode"),
					104,
					0,
				},
				[]any{
					alSym("set!"),
					alSym("ok"),
					[]any{
						alSym("call"),
						"rt_w1d_aes_gcm_hw_cached",
						alSym("ctx"),
						alSym("suite"),
						alSym("cmode"),
						alSym("pt_len"),
					},
				},
			},
			[]any{
				alSym("set!"),
				alSym("ok"),
				[]any{
					alSym("call"),
					"rt_w1d_sslot_quic_aead",
					alSym("suite"),
					alSym("fl"),
					alSym("kp"),
					alSym("cep"),
					alSym("cmode"),
					[]any{alSym("ptr->i64"), alSym("nonce")},
					alSym("op"),
					alSym("hdr_len"),
					alSym("ip"),
					alSym("pt_len"),
					[]any{alSym("+"), alSym("op"), alSym("hdr_len")},
					[]any{alSym("+"), alSym("op"), []any{alSym("+"), alSym("hdr_len"), alSym("pt_len")}},
					0,
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ok"), 1},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("b0_mask"),
					[]any{alSym("-"), 31, []any{alSym("and"), []any{alSym("shr"), alSym("b0"), 3}, 16}},
					alSym("c5"),
					0,
				},
				[]any{
					alSym("impl"),
					[]any{alSym("x86-64"), []any{alSym("set!"), alSym("c5"), 1}},
					[]any{alSym("aarch64"), []any{alSym("set!"), alSym("c5"), 1}},
					[]any{alSym("portable"), []any{alSym("set!"), alSym("c5"), 0}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("or"), []any{alSym("=="), alSym("suite"), 1}, []any{alSym("=="), alSym("suite"), 2}},
						[]any{
							alSym("and"),
							[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
							[]any{alSym("and"), []any{alSym("!="), alSym("c5"), 0}, []any{alSym("!="), alSym("cep"), 0}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ectx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
						[]any{
							alSym("$x3"),
							alSym("ectx"),
							0,
							alSym("hpp"),
							8,
							[]any{alSym("+"), alSym("op"), []any{alSym("+"), alSym("pn_off"), 4}},
							16,
							[]any{alSym("ptr->i64"), alSym("mask")},
							24,
							[]any{alSym("+"), alSym("cep"), 1536},
							32,
							alSym("cmode"),
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("suite"), 1},
							[]any{alSym("call"), "rt_aead_aes128_ecb_hw", []any{alSym("ptr->i64"), alSym("ectx")}},
							[]any{alSym("call"), "rt_aead_aes256_ecb_hw", []any{alSym("ptr->i64"), alSym("ectx")}},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sslot_quic_hp",
						alSym("suite"),
						alSym("fl"),
						alSym("hpp"),
						alSym("cep"),
						alSym("cmode"),
						[]any{alSym("+"), alSym("op"), []any{alSym("+"), alSym("pn_off"), 4}},
						[]any{alSym("ptr->i64"), alSym("mask")},
					},
				},
				[]any{
					alSym("$x4"),
					alSym("optr"),
					0,
					[]any{
						alSym("xor"),
						alSym("b0"),
						[]any{alSym("and"), []any{alSym("$x5"), alSym("mask"), 0}, alSym("b0_mask")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("pn_len"), 4},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("pptr"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("op"), alSym("pn_off")}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("pptr"),
							0,
							[]any{
								alSym("trunc"),
								alSym("i32"),
								[]any{
									alSym("xor"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("pptr"), 0}},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("mask"), 1}},
								},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("j"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), alSym("pn_len")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("pptr"),
										alSym("ptr"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("op"), []any{alSym("+"), alSym("pn_off"), alSym("j")}},
										},
									},
									[]any{alSym("cur"), alSym("i64"), []any{alSym("$x5"), alSym("pptr"), 0}},
								},
								[]any{
									alSym("$x4"),
									alSym("pptr"),
									0,
									[]any{
										alSym("xor"),
										alSym("cur"),
										[]any{alSym("$x5"), alSym("mask"), []any{alSym("+"), 1, alSym("j")}},
									},
								},
							},
							[]any{alSym("$x23"), alSym("j"), 1},
						},
					},
				},
			},
		},
		[]any{
			alSym("impl"),
			[]any{alSym("wasm32"), []any{alSym("progn")}},
			[]any{
				alSym("portable"),
				[]any{
					alSym("set!"),
					alSym("mc"),
					[]any{alSym("$x6"), []any{alSym("sym-addr"), "rt_multicore_active"}, 0},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{alSym("!="), alSym("cep"), 0},
				[]any{alSym("or"), []any{alSym("!="), alSym("cmode"), 2}, []any{alSym("!="), alSym("mc"), 0}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym("=="), alSym("cmode"), 1}, []any{alSym("!="), alSym("ok"), 1}},
				[]any{alSym("call-void"), "rt_w1d_sslot_gcm_abort", alSym("cep")},
				[]any{alSym("call-void"), "rt_w1d_sslot_gcm_release", alSym("cep"), alSym("cmode")},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("basep"), []any{alSym("ptr->i64"), alSym("rawbuf")}},
			[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rawbuf"), 96},
		},
		[]any{alSym("store-rel"), alSym("i64"), alSym("nonce"), 0, 0},
		[]any{alSym("store-rel"), alSym("i64"), alSym("nonce"), 8, 0},
		[]any{alSym("store-rel"), alSym("i64"), alSym("mask"), 0, 0},
		[]any{alSym("store-rel"), alSym("i64"), alSym("mask"), 8, 0},
		[]any{alSym("ret"), alSym("ok")},
	}}}}
}

// Zero-allocation QUIC v1 packet seal builtin entrypoints (`secret-slot-quic-1rtt-seal-into`).
// local
func xaAirRtW1dSslotQuicSealInto() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1d_sslot_quic_seal_into",
		[]any{
			[]any{alSym("affine"), alSym("i64")},
			[]any{alSym("pkt"), alSym("val")},
			[]any{alSym("suitev"), alSym("val")},
			[]any{alSym("hv"), alSym("val")},
			[]any{alSym("pnv"), alSym("val")},
			[]any{alSym("pnoffv"), alSym("val")},
			[]any{alSym("pnlenv"), alSym("val")},
			[]any{alSym("pt"), alSym("val")},
			[]any{alSym("ptlenv"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("dw"),
				[]any{alSym("val->i64"), alSym("pkt")},
				alSym("sw"),
				[]any{alSym("val->i64"), alSym("pt")},
				alSym("ws"),
				[]any{alSym("val->i64"), alSym("suitev")},
				alSym("wh"),
				[]any{alSym("val->i64"), alSym("hv")},
				alSym("wo"),
				[]any{alSym("val->i64"), alSym("pnoffv")},
				alSym("wl"),
				[]any{alSym("val->i64"), alSym("pnlenv")},
				alSym("wpl"),
				[]any{alSym("val->i64"), alSym("ptlenv")},
			},
			[]any{
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
				"rt_w1d_err_not_u8v_val",
				alSym("dw"),
			},
			[]any{
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("$x6"), alSym("dw"), -5}, 248}, 248},
				"rt_w1d_err_not_u8v_val",
				alSym("dw"),
			},
			[]any{
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 5},
				"rt_w1d_err_not_u8v_val",
				alSym("sw"),
			},
			[]any{
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("$x6"), alSym("sw"), -5}, 248}, 248},
				"rt_w1d_err_not_u8v_val",
				alSym("sw"),
			},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{
							alSym("or"),
							[]any{alSym("or"), alSym("ws"), alSym("wh")},
							[]any{alSym("or"), []any{alSym("or"), alSym("wo"), alSym("wl")}, alSym("wpl")},
						},
						7,
					},
					0,
				},
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("pn"),
					[]any{alSym("call"), "rt_w1d_val_to_i64", alSym("pnv")},
					alSym("suite"),
					[]any{alSym("sar"), alSym("ws"), 3},
					alSym("h"),
					[]any{alSym("sar"), alSym("wh"), 3},
					alSym("pn_off"),
					[]any{alSym("sar"), alSym("wo"), 3},
					alSym("pn_len"),
					[]any{alSym("sar"), alSym("wl"), 3},
					alSym("pt_len"),
					[]any{alSym("sar"), alSym("wpl"), 3},
					alSym("dlen"),
					[]any{alSym("$x6"), alSym("dw"), 3},
					alSym("srclen"),
					[]any{alSym("$x6"), alSym("sw"), 3},
					alSym("same"),
					[]any{alSym("if"), []any{alSym("=="), alSym("dw"), alSym("sw")}, 1, 0},
					alSym("u32lim"),
					[]any{alSym("shl"), 1, 32},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("suite"), 1},
						[]any{alSym(">"), alSym("suite"), 3},
						[]any{alSym("<"), alSym("pn"), 0},
						[]any{alSym(">="), alSym("pn"), []any{alSym("shl"), 1, 62}},
					},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("pn_off"), 1},
						[]any{alSym("<"), alSym("pn_len"), 1},
						[]any{alSym(">"), alSym("pn_len"), 4},
						[]any{alSym("<"), alSym("pt_len"), 0},
						[]any{alSym("<"), []any{alSym("+"), alSym("pn_len"), alSym("pt_len")}, 4},
					},
					"rt_prim_oob_val",
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym(">="), alSym("pt_len"), alSym("u32lim")},
						[]any{alSym(">"), alSym("pn_off"), []any{alSym("-"), alSym("dlen"), alSym("pn_len")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pt_len"), alSym("u32lim")},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_too_long"}},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("hdr_len"), []any{alSym("+"), alSym("pn_off"), alSym("pn_len")}},
					[]any{
						alSym("$x11"),
						[]any{alSym(">="), alSym("hdr_len"), alSym("u32lim")},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_too_long"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), []any{alSym("-"), alSym("dlen"), alSym("hdr_len")}, 16},
							[]any{
								alSym(">"),
								alSym("pt_len"),
								[]any{alSym("-"), []any{alSym("-"), alSym("dlen"), alSym("hdr_len")}, 16},
							},
						},
						"rt_prim_oob_val",
					},
					[]any{
						alSym("$x13"),
						alSym("same"),
						[]any{alSym("$x16"), []any{alSym(">"), alSym("pt_len"), alSym("srclen")}, "rt_prim_oob_val"},
						[]any{
							alSym("$x16"),
							[]any{alSym(">"), alSym("pt_len"), []any{alSym("-"), alSym("srclen"), alSym("hdr_len")}},
							"rt_prim_oob_val",
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("sb"),
							[]any{alSym("tc-load"), alSym("sandbox")},
							alSym("reuse"),
							0,
							alSym("obj"),
							0,
							alSym("dobj"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("pkt")}, 5},
						},
						[]any{
							alSym("$x15"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("affine"), 0},
								[]any{alSym("!="), alSym("sb"), 2},
								[]any{
									alSym("or"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-base")}, 0},
										[]any{
											alSym("and"),
											[]any{alSym("u>="), alSym("dobj"), []any{alSym("tc-load"), alSym("nursery-start")}},
											[]any{alSym("u<"), alSym("dobj"), []any{alSym("tc-load"), alSym("nursery-end")}},
										},
									},
									[]any{alSym("=="), []any{alSym("call"), "rt_w1d_vec_writable", alSym("dobj")}, 1},
								},
							},
							alSym("reuse"),
							1,
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										2,
										[]any{alSym("shr"), []any{alSym("+"), alSym("hdr_len"), alSym("pt_len")}, 4},
									},
									[]any{
										alSym("$x13"),
										alSym("reuse"),
										[]any{alSym("shr"), []any{alSym("and"), []any{alSym("+"), alSym("dlen"), 23}, -8}, 6},
										0,
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("reuse"), 1},
							[]any{alSym("set!"), alSym("obj"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pkt")}, 5}},
							[]any{
								alSym("$x9"),
								[]any{alSym("total"), []any{alSym("and"), []any{alSym("+"), alSym("dlen"), 23}, -8}},
								[]any{alSym("set!"), alSym("obj"), []any{alSym("call"), "rt_alloc", alSym("total")}},
								[]any{
									alSym("$x9"),
									[]any{alSym("dsrc"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pkt")}, 5}},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 8}},
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dsrc"), 8}},
										[]any{alSym("-"), alSym("total"), 8},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("obj")},
										0,
										[]any{alSym("and"), []any{alSym("$x6"), alSym("dsrc"), 0}, -5},
									},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("res"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}},
								[]any{
									alSym("$x2"),
									alSym("ip"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("val->i64"), alSym("pt")}, 11},
										[]any{alSym("if"), []any{alSym("=="), alSym("same"), 1}, alSym("hdr_len"), 0},
									},
									alSym("op"),
									[]any{alSym("+"), []any{alSym("val->i64"), alSym("res")}, 11},
									alSym("rc"),
									[]any{
										alSym("call"),
										"rt_w1d_sslot_quic_seal_exec",
										alSym("suite"),
										alSym("h"),
										alSym("pn"),
										alSym("pn_off"),
										alSym("pn_len"),
										alSym("ip"),
										alSym("pt_len"),
										alSym("op"),
									},
								},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("!="), alSym("rc"), 1},
								[]any{
									alSym("$x13"),
									alSym("rc"),
									[]any{
										alSym("call-void"),
										"rt_w1d_sslot_zero_bytes",
										[]any{alSym("i64->ptr"), alSym("op")},
										[]any{alSym("+"), alSym("hdr_len"), []any{alSym("+"), alSym("pt_len"), 16}},
									},
								},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_secret_slot_quic_1rtt_seal_into",
		[]any{
			[]any{alSym("pkt"), alSym("val")},
			[]any{alSym("suite"), alSym("val")},
			[]any{alSym("h"), alSym("val")},
			[]any{alSym("pn"), alSym("val")},
			[]any{alSym("pnoff"), alSym("val")},
			[]any{alSym("pnlen"), alSym("val")},
			[]any{alSym("pt"), alSym("val")},
			[]any{alSym("ptlen"), alSym("val")},
		},
		alSym("val"),
		[]any{
			alSym("tailcall"),
			"rt_w1d_sslot_quic_seal_into",
			0,
			alSym("pkt"),
			alSym("suite"),
			alSym("h"),
			alSym("pn"),
			alSym("pnoff"),
			alSym("pnlen"),
			alSym("pt"),
			alSym("ptlen"),
		},
	}, []any{
		alSym("routine"),
		"rt_fbip_secret_slot_quic_1rtt_seal_into",
		[]any{
			[]any{alSym("pkt"), alSym("val")},
			[]any{alSym("suite"), alSym("val")},
			[]any{alSym("h"), alSym("val")},
			[]any{alSym("pn"), alSym("val")},
			[]any{alSym("pnoff"), alSym("val")},
			[]any{alSym("pnlen"), alSym("val")},
			[]any{alSym("pt"), alSym("val")},
			[]any{alSym("ptlen"), alSym("val")},
		},
		alSym("val"),
		[]any{
			alSym("tailcall"),
			"rt_w1d_sslot_quic_seal_into",
			1,
			alSym("pkt"),
			alSym("suite"),
			alSym("h"),
			alSym("pn"),
			alSym("pnoff"),
			alSym("pnlen"),
			alSym("pt"),
			alSym("ptlen"),
		},
	}}
}

// Raw-pointer QUIC v1 packet open executor (`rt_w1d_sslot_quic_open_exec`).
// local
func xaAirRtW1dSslotQuicOpenExec() any {
	return []any{[]any{alSym("routine"), "rt_w1d_sslot_quic_open_exec", []any{
		[]any{
			alSym("$x7"),
			alSym("suite"),
			alSym("h"),
			alSym("largest"),
			alSym("pn_off"),
			alSym("sp"),
			alSym("op"),
			alSym("pkt_len"),
		},
	}, alSym("->"), []any{alSym("i64")}, []any{alSym("attrs"), alSym("noguard"), alSym("noinline")}, []any{alSym("let*"), []any{
		[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
		[]any{alSym("rawbuf"), alSym("ptr"), []any{alSym("alloca"), 96}},
		[]any{alSym("info"), alSym("ptr"), []any{alSym("alloca"), 24}},
		[]any{
			alSym("acq"),
			alSym("i64"),
			[]any{
				alSym("call"),
				"rt_w1d_sslot_quic_acquire",
				alSym("h"),
				alSym("suite"),
				alSym("fl"),
				alSym("rawbuf"),
				alSym("info"),
			},
		},
	}, []any{alSym("$x14"), []any{alSym("<"), alSym("acq"), 0}, -1}, []any{alSym("let*"), []any{
		[]any{
			alSym("$x2"),
			alSym("cep"),
			[]any{alSym("load"), alSym("i64"), alSym("info"), 0},
			alSym("cmode"),
			[]any{alSym("load"), alSym("i64"), alSym("info"), 8},
			alSym("basep"),
			[]any{alSym("load"), alSym("i64"), alSym("info"), 16},
			alSym("kl"),
			[]any{alSym("if"), []any{alSym("=="), alSym("suite"), 1}, 16, 32},
			alSym("kp"),
			[]any{alSym("if"), []any{alSym("=="), alSym("cmode"), 2}, 0, alSym("basep")},
			alSym("ivp"),
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("cmode"), 2},
				[]any{alSym("+"), alSym("cep"), 40},
				[]any{alSym("+"), alSym("basep"), alSym("kl")},
			},
			alSym("hpp"),
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("cmode"), 2},
				[]any{alSym("+"), alSym("cep"), 1600},
				[]any{alSym("+"), alSym("basep"), []any{alSym("+"), alSym("kl"), 12}},
			},
		},
		[]any{alSym("nonce"), alSym("ptr"), []any{alSym("alloca"), 16}},
		[]any{alSym("mask"), alSym("ptr"), []any{alSym("alloca"), 16}},
		[]any{alSym("sptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sp")}},
		[]any{alSym("optr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("op")}},
		[]any{alSym("iv"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ivp")}},
		[]any{alSym("c5"), alSym("i64"), 0},
	}, []any{
		alSym("impl"),
		[]any{alSym("x86-64"), []any{alSym("set!"), alSym("c5"), 1}},
		[]any{alSym("aarch64"), []any{alSym("set!"), alSym("c5"), 1}},
		[]any{alSym("portable"), []any{alSym("set!"), alSym("c5"), 0}},
	}, []any{
		alSym("if"),
		[]any{
			alSym("and"),
			[]any{alSym("or"), []any{alSym("=="), alSym("suite"), 1}, []any{alSym("=="), alSym("suite"), 2}},
			[]any{
				alSym("and"),
				[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
				[]any{alSym("and"), []any{alSym("!="), alSym("c5"), 0}, []any{alSym("!="), alSym("cep"), 0}},
			},
		},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("ectx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
			[]any{
				alSym("$x3"),
				alSym("ectx"),
				0,
				alSym("hpp"),
				8,
				[]any{alSym("+"), alSym("sp"), []any{alSym("+"), alSym("pn_off"), 4}},
				16,
				[]any{alSym("ptr->i64"), alSym("mask")},
				24,
				[]any{alSym("+"), alSym("cep"), 1536},
				32,
				alSym("cmode"),
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("suite"), 1},
				[]any{alSym("call"), "rt_aead_aes128_ecb_hw", []any{alSym("ptr->i64"), alSym("ectx")}},
				[]any{alSym("call"), "rt_aead_aes256_ecb_hw", []any{alSym("ptr->i64"), alSym("ectx")}},
			},
		},
		[]any{
			alSym("call-void"),
			"rt_w1d_sslot_quic_hp",
			alSym("suite"),
			alSym("fl"),
			alSym("hpp"),
			alSym("cep"),
			alSym("cmode"),
			[]any{alSym("+"), alSym("sp"), []any{alSym("+"), alSym("pn_off"), 4}},
			[]any{alSym("ptr->i64"), alSym("mask")},
		},
	}, []any{
		alSym("$x8"),
		[]any{
			alSym("prot_b0"),
			[]any{alSym("$x5"), alSym("sptr"), 0},
			alSym("b0_mask"),
			[]any{alSym("-"), 31, []any{alSym("and"), []any{alSym("shr"), alSym("prot_b0"), 3}, 16}},
			alSym("b0"),
			[]any{
				alSym("xor"),
				alSym("prot_b0"),
				[]any{alSym("and"), []any{alSym("$x5"), alSym("mask"), 0}, alSym("b0_mask")},
			},
			alSym("pn_len"),
			[]any{alSym("+"), []any{alSym("and"), alSym("b0"), 3}, 1},
			alSym("hdr_len"),
			[]any{alSym("+"), alSym("pn_off"), alSym("pn_len")},
			alSym("pt_len"),
			[]any{alSym("-"), []any{alSym("-"), alSym("pkt_len"), alSym("hdr_len")}, 16},
			alSym("trunc_pn"),
			0,
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{alSym("!="), alSym("op"), alSym("sp")},
				[]any{alSym(">"), alSym("pn_off"), 1},
			},
			[]any{
				alSym("memcpy"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("op"), 1}},
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), 1}},
				[]any{alSym("-"), alSym("pn_off"), 1},
			},
		},
		[]any{alSym("$x4"), alSym("optr"), 0, alSym("b0")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("pn_len"), 4},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("pnb32"),
						alSym("i32"),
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
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), alSym("pn_off")}},
										0,
									},
								},
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("mask"), 1}},
							},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("op"), alSym("pn_off")}},
					0,
					alSym("pnb32"),
				},
				[]any{
					alSym("set!"),
					alSym("trunc_pn"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("bswap32"), alSym("pnb32")}},
				},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("j"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), alSym("pn_len")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("pnb"),
							[]any{
								alSym("xor"),
								[]any{
									alSym("$x5"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), alSym("sp"), []any{alSym("+"), alSym("pn_off"), alSym("j")}},
									},
									0,
								},
								[]any{alSym("$x5"), alSym("mask"), []any{alSym("+"), 1, alSym("j")}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("trunc_pn"),
							[]any{alSym("or"), []any{alSym("shl"), alSym("trunc_pn"), 8}, alSym("pnb")},
						},
						[]any{
							alSym("$x4"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("op"), []any{alSym("+"), alSym("pn_off"), alSym("j")}},
							},
							0,
							alSym("pnb"),
						},
					},
					[]any{alSym("$x23"), alSym("j"), 1},
				},
			},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("full_pn"),
				[]any{
					alSym("call"),
					"rt_w1d_sslot_quic_decode_pn",
					alSym("largest"),
					alSym("trunc_pn"),
					alSym("pn_len"),
				},
				alSym("ok"),
				0,
				alSym("aead_ran"),
				0,
				alSym("mc"),
				0,
			},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("and"),
					[]any{alSym(">="), alSym("full_pn"), 0},
					[]any{alSym("<"), alSym("full_pn"), []any{alSym("shl"), 1, 62}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("nonce"),
					0,
					[]any{alSym("load"), alSym("i32"), alSym("iv"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("nonce"),
					4,
					[]any{
						alSym("trunc"),
						alSym("i32"),
						[]any{
							alSym("xor"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("iv"), 4}},
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("bswap32"),
									[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("full_pn"), 32}},
								},
							},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("nonce"),
					8,
					[]any{
						alSym("trunc"),
						alSym("i32"),
						[]any{
							alSym("xor"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("iv"), 8}},
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("bswap32"), []any{alSym("trunc"), alSym("i32"), alSym("full_pn")}},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("or"), []any{alSym("=="), alSym("suite"), 1}, []any{alSym("=="), alSym("suite"), 2}},
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 112}}},
						[]any{
							alSym("$x3"),
							alSym("ctx"),
							0,
							alSym("kp"),
							8,
							[]any{alSym("ptr->i64"), alSym("nonce")},
							16,
							alSym("op"),
							24,
							alSym("hdr_len"),
							32,
							[]any{alSym("+"), alSym("sp"), alSym("hdr_len")},
							40,
							alSym("pt_len"),
							48,
							[]any{alSym("+"), alSym("op"), alSym("hdr_len")},
							56,
							[]any{alSym("+"), alSym("sp"), []any{alSym("+"), alSym("hdr_len"), alSym("pt_len")}},
							64,
							1,
							72,
							alSym("fl"),
							80,
							12,
							88,
							alSym("cep"),
							96,
							alSym("cmode"),
							104,
							0,
						},
						[]any{
							alSym("set!"),
							alSym("ok"),
							[]any{
								alSym("call"),
								"rt_w1d_aes_gcm_hw_cached",
								alSym("ctx"),
								alSym("suite"),
								alSym("cmode"),
								alSym("pt_len"),
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("ok"),
						[]any{
							alSym("call"),
							"rt_w1d_sslot_quic_aead",
							alSym("suite"),
							alSym("fl"),
							alSym("kp"),
							alSym("cep"),
							alSym("cmode"),
							[]any{alSym("ptr->i64"), alSym("nonce")},
							alSym("op"),
							alSym("hdr_len"),
							[]any{alSym("+"), alSym("sp"), alSym("hdr_len")},
							alSym("pt_len"),
							[]any{alSym("+"), alSym("op"), alSym("hdr_len")},
							[]any{alSym("+"), alSym("sp"), []any{alSym("+"), alSym("hdr_len"), alSym("pt_len")}},
							1,
						},
					},
				},
				[]any{alSym("set!"), alSym("aead_ran"), 1},
			},
			[]any{
				alSym("impl"),
				[]any{alSym("wasm32"), []any{alSym("progn")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("set!"),
						alSym("mc"),
						[]any{alSym("$x6"), []any{alSym("sym-addr"), "rt_multicore_active"}, 0},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("cep"), 0},
					[]any{alSym("or"), []any{alSym("!="), alSym("cmode"), 2}, []any{alSym("!="), alSym("mc"), 0}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("cmode"), 1},
						[]any{alSym("=="), alSym("aead_ran"), 0},
					},
					[]any{alSym("call-void"), "rt_w1d_sslot_gcm_abort", alSym("cep")},
					[]any{alSym("call-void"), "rt_w1d_sslot_gcm_release", alSym("cep"), alSym("cmode")},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("basep"), []any{alSym("ptr->i64"), alSym("rawbuf")}},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rawbuf"), 96},
			},
			[]any{alSym("store-rel"), alSym("i64"), alSym("nonce"), 0, 0},
			[]any{alSym("store-rel"), alSym("i64"), alSym("nonce"), 8, 0},
			[]any{alSym("store-rel"), alSym("i64"), alSym("mask"), 0, 0},
			[]any{alSym("store-rel"), alSym("i64"), alSym("mask"), 8, 0},
			[]any{
				alSym("$x11"),
				[]any{alSym("=="), alSym("ok"), 1},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{
						alSym("i64->ptr"),
						[]any{alSym("+"), alSym("op"), []any{alSym("-"), alSym("pkt_len"), 16}},
					},
					0,
					alSym("full_pn"),
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("op"), []any{alSym("-"), alSym("pkt_len"), 8}}},
					0,
					[]any{alSym("trunc"), alSym("i32"), alSym("hdr_len")},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("op"), []any{alSym("-"), alSym("pkt_len"), 4}}},
					0,
					[]any{alSym("trunc"), alSym("i32"), alSym("pt_len")},
				},
				[]any{alSym("ret"), 1},
			},
			[]any{alSym("call-void"), "rt_w1d_sslot_zero_bytes", alSym("optr"), alSym("pkt_len")},
			[]any{alSym("ret"), 0},
		},
	}}}}}
}

// Zero-allocation QUIC v1 packet open builtin entrypoints (`secret-slot-quic-1rtt-open-into`).
// local
func xaAirRtW1dSslotQuicOpenInto() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_quic_open_into",
			[]any{
				[]any{alSym("affine"), alSym("i64")},
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("suitev"), alSym("val")},
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("largestv"), alSym("val")},
				[]any{alSym("pnoffv"), alSym("val")},
				[]any{alSym("pkt"), alSym("val")},
				[]any{alSym("pktlenv"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("dw"),
					[]any{alSym("val->i64"), alSym("dst")},
					alSym("sw"),
					[]any{alSym("val->i64"), alSym("pkt")},
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("suitev")},
					alSym("wh"),
					[]any{alSym("val->i64"), alSym("hv")},
					alSym("wo"),
					[]any{alSym("val->i64"), alSym("pnoffv")},
					alSym("wl"),
					[]any{alSym("val->i64"), alSym("pktlenv")},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
					"rt_w1d_err_not_u8v_val",
					alSym("dw"),
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("$x6"), alSym("dw"), -5}, 248}, 248},
					"rt_w1d_err_not_u8v_val",
					alSym("dw"),
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 5},
					"rt_w1d_err_not_u8v_val",
					alSym("sw"),
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("$x6"), alSym("sw"), -5}, 248}, 248},
					"rt_w1d_err_not_u8v_val",
					alSym("sw"),
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{alSym("or"), alSym("ws"), alSym("wh")},
								[]any{alSym("or"), alSym("wo"), alSym("wl")},
							},
							7,
						},
						0,
					},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("largest"),
						[]any{alSym("call"), "rt_w1d_val_to_i64", alSym("largestv")},
						alSym("suite"),
						[]any{alSym("sar"), alSym("ws"), 3},
						alSym("h"),
						[]any{alSym("sar"), alSym("wh"), 3},
						alSym("pn_off"),
						[]any{alSym("sar"), alSym("wo"), 3},
						alSym("pkt_len"),
						[]any{alSym("sar"), alSym("wl"), 3},
						alSym("dlen"),
						[]any{alSym("$x6"), alSym("dw"), 3},
						alSym("srclen"),
						[]any{alSym("$x6"), alSym("sw"), 3},
						alSym("u32lim"),
						[]any{alSym("shl"), 1, 32},
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("suite"), 1},
							[]any{alSym(">"), alSym("suite"), 3},
							[]any{alSym("<"), alSym("largest"), -1},
							[]any{alSym(">="), alSym("largest"), []any{alSym("shl"), 1, 62}},
						},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("pn_off"), 1},
							[]any{alSym("<"), alSym("pkt_len"), 0},
							[]any{alSym(">"), alSym("pkt_len"), alSym("srclen")},
							[]any{alSym(">"), alSym("pkt_len"), alSym("dlen")},
						},
						"rt_prim_oob_val",
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("or"),
							[]any{alSym(">="), alSym("pn_off"), []any{alSym("-"), alSym("u32lim"), 4}},
							[]any{alSym(">="), alSym("pkt_len"), alSym("u32lim")},
						},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_too_long"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("sb"),
							[]any{alSym("tc-load"), alSym("sandbox")},
							alSym("reuse"),
							0,
							alSym("obj"),
							0,
							alSym("dobj"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5},
						},
						[]any{
							alSym("$x15"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("affine"), 0},
								[]any{alSym("!="), alSym("sb"), 2},
								[]any{
									alSym("or"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-base")}, 0},
										[]any{
											alSym("and"),
											[]any{alSym("u>="), alSym("dobj"), []any{alSym("tc-load"), alSym("nursery-start")}},
											[]any{alSym("u<"), alSym("dobj"), []any{alSym("tc-load"), alSym("nursery-end")}},
										},
									},
									[]any{alSym("=="), []any{alSym("call"), "rt_w1d_vec_writable", alSym("dobj")}, 1},
								},
							},
							alSym("reuse"),
							1,
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("pkt_len"), 21},
								[]any{alSym(">"), alSym("pn_off"), []any{alSym("-"), alSym("pkt_len"), 20}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("reuse"), 1},
									[]any{alSym(">"), alSym("pkt_len"), 0},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_sslot_zero_bytes",
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("dst")}, 11}},
									alSym("pkt_len"),
								},
							},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{
									alSym("+"),
									[]any{alSym("+"), 2, []any{alSym("shr"), alSym("pkt_len"), 4}},
									[]any{
										alSym("$x13"),
										alSym("reuse"),
										[]any{alSym("shr"), []any{alSym("and"), []any{alSym("+"), alSym("dlen"), 23}, -8}, 6},
										0,
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("reuse"), 1},
							[]any{alSym("set!"), alSym("obj"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
							[]any{
								alSym("$x9"),
								[]any{alSym("total"), []any{alSym("and"), []any{alSym("+"), alSym("dlen"), 23}, -8}},
								[]any{alSym("set!"), alSym("obj"), []any{alSym("call"), "rt_alloc", alSym("total")}},
								[]any{
									alSym("$x9"),
									[]any{alSym("dsrc"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 8}},
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dsrc"), 8}},
										[]any{alSym("-"), alSym("total"), 8},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("obj")},
										0,
										[]any{alSym("and"), []any{alSym("$x6"), alSym("dsrc"), 0}, -5},
									},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("res"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}},
								[]any{
									alSym("$x2"),
									alSym("sp"),
									[]any{alSym("+"), []any{alSym("val->i64"), alSym("pkt")}, 11},
									alSym("op"),
									[]any{alSym("+"), []any{alSym("val->i64"), alSym("res")}, 11},
									alSym("rc"),
									[]any{
										alSym("call"),
										"rt_w1d_sslot_quic_open_exec",
										alSym("suite"),
										alSym("h"),
										alSym("largest"),
										alSym("pn_off"),
										alSym("sp"),
										alSym("op"),
										alSym("pkt_len"),
									},
								},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{alSym("$x14"), []any{alSym("=="), alSym("rc"), 1}, alSym("res")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_quic_1rtt_open_into",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("suite"), alSym("val")},
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("largest"), alSym("val")},
				[]any{alSym("pnoff"), alSym("val")},
				[]any{alSym("pkt"), alSym("val")},
				[]any{alSym("pktlen"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_sslot_quic_open_into",
				0,
				alSym("dst"),
				alSym("suite"),
				alSym("h"),
				alSym("largest"),
				alSym("pnoff"),
				alSym("pkt"),
				alSym("pktlen"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_secret_slot_quic_1rtt_open_into",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("suite"), alSym("val")},
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("largest"), alSym("val")},
				[]any{alSym("pnoff"), alSym("val")},
				[]any{alSym("pkt"), alSym("val")},
				[]any{alSym("pktlen"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_sslot_quic_open_into",
				1,
				alSym("dst"),
				alSym("suite"),
				alSym("h"),
				alSym("largest"),
				alSym("pnoff"),
				alSym("pkt"),
				alSym("pktlen"),
			},
		},
	}
}

// Pre-expanded HW AES-GCM cache-HIT dispatcher + fast SecretSlot AES-128/256-ECB raw and string builtins.
// local
func xaAirRtW1dSslotEcbRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_aes_gcm_hw_cached",
			[]any{
				[]any{alSym("ctx"), alSym("ptr")},
				[]any{alSym("$x7"), alSym("alg"), alSym("cmode"), alSym("plen")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("cmode"), 2},
							[]any{alSym("<"), alSym("plen"), 256},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("alg"), 1},
							[]any{
								alSym("ret"),
								[]any{alSym("call"), "rt_aead_aes128_gcm_fast_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("call"), "rt_aead_aes256_gcm_fast_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("progn")}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("alg"), 1},
				[]any{
					alSym("ret"),
					[]any{alSym("call"), "rt_aead_aes128_gcm_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("call"), "rt_aead_aes256_gcm_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_ecb_exec_slow",
			[]any{[]any{alSym("$x7"), alSym("alg"), alSym("h"), alSym("fl"), alSym("bp"), alSym("op")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("wantk"),
						[]any{alSym("if"), []any{alSym("=="), alSym("alg"), 5}, 16, 32},
						alSym("nr"),
						[]any{alSym("if"), []any{alSym("=="), alSym("alg"), 5}, 10, 14},
					},
					[]any{alSym("kbuf"), alSym("ptr"), []any{alSym("alloca"), 96}},
					[]any{alSym("info"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("c5"), alSym("i64"), 0},
				},
				[]any{
					alSym("impl"),
					[]any{alSym("x86-64"), []any{alSym("set!"), alSym("c5"), 1}},
					[]any{alSym("aarch64"), []any{alSym("set!"), alSym("c5"), 1}},
					[]any{alSym("portable"), []any{alSym("set!"), alSym("c5"), 0}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
						[]any{alSym("!="), alSym("c5"), 0},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("klen"),
							[]any{
								alSym("call"),
								"rt_w1d_sslot_gcm_acquire",
								alSym("h"),
								alSym("alg"),
								alSym("fl"),
								alSym("kbuf"),
								alSym("info"),
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), alSym("klen"), alSym("wantk")},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 96},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("$x2"),
									alSym("cep"),
									[]any{alSym("load"), alSym("i64"), alSym("info"), 0},
									alSym("cmode"),
									[]any{alSym("load"), alSym("i64"), alSym("info"), 8},
								},
								[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}},
								[]any{alSym("mc"), alSym("i64"), 0},
							},
							[]any{
								alSym("$x3"),
								alSym("ctx"),
								0,
								[]any{alSym("ptr->i64"), alSym("kbuf")},
								8,
								alSym("bp"),
								16,
								alSym("op"),
								24,
								alSym("cep"),
								32,
								alSym("cmode"),
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("alg"), 5},
								[]any{alSym("call"), "rt_aead_aes128_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
								[]any{alSym("call"), "rt_aead_aes256_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
							},
							[]any{
								alSym("impl"),
								[]any{alSym("wasm32"), []any{alSym("progn")}},
								[]any{
									alSym("portable"),
									[]any{
										alSym("set!"),
										alSym("mc"),
										[]any{alSym("$x6"), []any{alSym("sym-addr"), "rt_multicore_active"}, 0},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("cep"), 0},
									[]any{alSym("or"), []any{alSym("!="), alSym("cmode"), 2}, []any{alSym("!="), alSym("mc"), 0}},
								},
								[]any{alSym("call-void"), "rt_w1d_sslot_gcm_release", alSym("cep"), alSym("cmode")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("cmode"), 2},
								[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 32},
							},
							[]any{alSym("ret"), 1},
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("kp"),
						[]any{alSym("call"), "rt_w1d_sslot_borrow", alSym("h"), alSym("wantk"), alSym("kbuf")},
					},
					[]any{alSym("$x14"), []any{alSym("=="), alSym("kp"), 0}, -1},
					[]any{
						alSym("$x12"),
						[]any{alSym("and"), alSym("fl"), 2},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
							[]any{alSym("$x3"), alSym("ctx"), 0, alSym("kp"), 8, alSym("bp"), 16, alSym("op"), 24, 0, 32, 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("alg"), 5},
								[]any{alSym("call"), "rt_aead_aes128_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
								[]any{alSym("call"), "rt_aead_aes256_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_w1d_aes_ecb_enc_sw_run",
								alSym("kp"),
								alSym("nr"),
								alSym("bp"),
								alSym("op"),
							},
							[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("kp"), []any{alSym("ptr->i64"), alSym("kbuf")}},
						[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("kbuf"), 32},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_ecb_exec",
			[]any{[]any{alSym("$x7"), alSym("alg"), alSym("h"), alSym("bp"), alSym("op"), alSym("olen")}},
			alSym("i64"),
			[]any{alSym("$x14"), []any{alSym("<="), alSym("h"), 0}, -1},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("f0"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_aead_hw_flags"}}},
						0,
					},
					alSym("fl"),
					[]any{alSym("$x12"), alSym("f0"), alSym("f0"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
					alSym("fast_arch"),
					0,
					alSym("mc"),
					1,
				},
				[]any{
					alSym("impl"),
					[]any{alSym("x86-64"), []any{alSym("set!"), alSym("fast_arch"), 1}},
					[]any{alSym("aarch64"), []any{alSym("set!"), alSym("fast_arch"), 1}},
					[]any{alSym("portable"), []any{alSym("set!"), alSym("fast_arch"), 0}},
				},
				[]any{
					alSym("impl"),
					[]any{alSym("wasm32"), []any{alSym("progn")}},
					[]any{
						alSym("portable"),
						[]any{
							alSym("set!"),
							alSym("mc"),
							[]any{alSym("$x6"), []any{alSym("sym-addr"), "rt_multicore_active"}, 0},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("fast_arch"), 0},
						[]any{alSym("=="), alSym("mc"), 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("call"), "rt_w1d_sslot_hdr"}},
							},
							[]any{
								alSym("$x2"),
								alSym("ctbl"),
								[]any{alSym("load-acq"), alSym("i64"), alSym("hdr"), 32},
								alSym("tbl"),
								[]any{alSym("load-acq"), alSym("i64"), alSym("hdr"), 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("ctbl"), 0}, []any{alSym("!="), alSym("tbl"), 0}},
							[]any{
								alSym("$x9"),
								[]any{alSym("sh"), 0},
								[]any{
									alSym("impl"),
									[]any{alSym("wasm32"), []any{alSym("progn")}},
									[]any{
										alSym("portable"),
										[]any{
											alSym("$x9"),
											[]any{alSym("b"), []any{alSym("tc-load"), alSym("base")}},
											[]any{
												alSym("set!"),
												alSym("sh"),
												[]any{
													alSym("and"),
													[]any{alSym("+"), []any{alSym("shr"), alSym("b"), 14}, []any{alSym("shr"), alSym("b"), 18}},
													15,
												},
											},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("ep"),
											alSym("i64"),
											[]any{
												alSym("+"),
												[]any{alSym("+"), alSym("ctbl"), []any{alSym("shl"), alSym("sh"), 15}},
												[]any{alSym("shl"), []any{alSym("and"), []any{alSym("+"), alSym("h"), alSym("alg")}, 15}, 11},
											},
										},
										[]any{alSym("e"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ep")}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("e"), 0}, alSym("h")},
											[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("e"), 8}, alSym("alg")},
											[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("e"), 24}, alSym("fl")},
											[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("e"), 16}, 2},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("sp"),
													alSym("ptr"),
													[]any{
														alSym("i64->ptr"),
														[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), []any{alSym("and"), alSym("h"), 4095}, 7}},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), alSym("sp"), 0},
													[]any{alSym("shr"), alSym("h"), 12},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
													[]any{
														alSym("$x3"),
														alSym("ctx"),
														0,
														0,
														8,
														alSym("bp"),
														16,
														alSym("op"),
														24,
														alSym("ep"),
														32,
														[]any{alSym("if"), []any{alSym("=="), alSym("olen"), 5}, 6, 2},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("alg"), 5},
														[]any{alSym("call"), "rt_aead_aes128_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
														[]any{alSym("call"), "rt_aead_aes256_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
													},
													[]any{alSym("ret"), 1},
												},
												[]any{alSym("ret"), -1},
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
					[]any{alSym("=="), alSym("olen"), 16},
					[]any{
						alSym("tailcall"),
						"rt_w1d_sslot_ecb_exec_slow",
						alSym("alg"),
						alSym("h"),
						alSym("fl"),
						alSym("bp"),
						alSym("op"),
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 16}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_w1d_sslot_ecb_exec_slow",
									alSym("alg"),
									alSym("h"),
									alSym("fl"),
									alSym("bp"),
									[]any{alSym("ptr->i64"), alSym("tmp")},
								},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("tmp"), 16},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("op")},
							0,
							[]any{alSym("load"), alSym("i32"), alSym("tmp"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("op")},
							4,
							[]any{alSym("load"), alSym("i8"), alSym("tmp"), 4},
						},
						[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("tmp"), 16},
						[]any{alSym("ret"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_ecb_str_slow",
			[]any{[]any{alSym("$x7"), alSym("alg"), alSym("h")}, []any{alSym("blk"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("call-void"), "rt_w1d_sb_charge", 4},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 16}},
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_w1d_sslot_ecb_exec",
							alSym("alg"),
							alSym("h"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("blk")}, 2}, 16},
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
							16,
						},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("<"), alSym("rc"), 0},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_ecb_str",
			[]any{
				[]any{alSym("alg"), alSym("i64")},
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("blk"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wh"),
					[]any{alSym("val->i64"), alSym("hv")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("blk")},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 0},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 2},
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("$x6"), []any{alSym("-"), alSym("wb"), 2}, 8}, 16},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("h"),
						[]any{alSym("sar"), alSym("wh"), 3},
						alSym("hp0"),
						[]any{alSym("hp-get")},
						alSym("lim"),
						[]any{alSym("hl-get")},
						alSym("nxt"),
						[]any{alSym("+"), alSym("hp0"), 40},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
							[]any{alSym("u<"), alSym("nxt"), alSym("hp0")},
							[]any{alSym("u>"), alSym("nxt"), alSym("lim")},
						},
						"rt_w1d_sslot_ecb_str_slow",
						alSym("alg"),
						alSym("h"),
						alSym("blk"),
					},
					[]any{alSym("hp-set"), alSym("nxt")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}}},
						[]any{alSym("$x3"), alSym("op"), 0, 10256, 8, 16, 32, 0},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("<"),
								[]any{
									alSym("call"),
									"rt_w1d_sslot_ecb_exec",
									alSym("alg"),
									alSym("h"),
									[]any{alSym("+"), []any{alSym("-"), alSym("wb"), 2}, 16},
									[]any{alSym("+"), alSym("hp0"), 16},
									16,
								},
								0,
							},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp0"), 2}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_aes256_ecb",
			[]any{[]any{alSym("hv"), alSym("val")}, []any{alSym("blk"), alSym("val")}},
			alSym("val"),
			[]any{alSym("tailcall"), "rt_w1d_sslot_ecb_str", 6, alSym("hv"), alSym("blk")},
		},
	}
}

// Zero-allocation FBIP `!u8-vec` SecretSlot ECB/HP & word builtins (`secret-slot-aes{128,256}-ecb-into`, `-ecb-u64`, `-hp-mask5`).
// local
func xaAirRtW1dSslotEcbIntoRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_ecb_into",
			[]any{
				[]any{alSym("$x7"), alSym("affine"), alSym("alg")},
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("olenv"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("dw"),
					[]any{alSym("val->i64"), alSym("dst")},
					alSym("sw"),
					[]any{alSym("val->i64"), alSym("src")},
					alSym("wh"),
					[]any{alSym("val->i64"), alSym("hv")},
					alSym("wo"),
					[]any{alSym("val->i64"), alSym("olenv")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("$x6"), alSym("dw"), -5}, 248}, 248},
					},
					"rt_w1d_err_not_u8v_val",
					alSym("dw"),
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 5},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("$x6"), alSym("sw"), -5}, 248}, 248},
					},
					"rt_w1d_err_not_u8v_val",
					alSym("sw"),
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wh"), alSym("wo")}, 7}, 0},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("h"),
						[]any{alSym("sar"), alSym("wh"), 3},
						alSym("olen"),
						[]any{alSym("sar"), alSym("wo"), 3},
						alSym("dlen"),
						[]any{alSym("$x6"), alSym("dw"), 3},
						alSym("slen"),
						[]any{alSym("$x6"), alSym("sw"), 3},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("and"), []any{alSym("!="), alSym("olen"), 5}, []any{alSym("!="), alSym("olen"), 16}},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("slen"), 16},
							[]any{alSym("<"), alSym("dlen"), alSym("olen")},
						},
						"rt_prim_oob_val",
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("sb"),
							[]any{alSym("tc-load"), alSym("sandbox")},
							alSym("reuse"),
							0,
							alSym("obj"),
							0,
							alSym("dobj"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5},
						},
						[]any{
							alSym("$x15"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("affine"), 0},
								[]any{alSym("!="), alSym("sb"), 2},
								[]any{
									alSym("or"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-base")}, 0},
										[]any{
											alSym("and"),
											[]any{alSym("u>="), alSym("dobj"), []any{alSym("tc-load"), alSym("nursery-start")}},
											[]any{alSym("u<"), alSym("dobj"), []any{alSym("tc-load"), alSym("nursery-end")}},
										},
									},
									[]any{alSym("=="), []any{alSym("call"), "rt_w1d_vec_writable", alSym("dobj")}, 1},
								},
							},
							alSym("reuse"),
							1,
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{
									alSym("+"),
									4,
									[]any{
										alSym("$x13"),
										alSym("reuse"),
										[]any{alSym("shr"), []any{alSym("and"), []any{alSym("+"), alSym("dlen"), 23}, -8}, 6},
										0,
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("reuse"), 1},
							[]any{alSym("set!"), alSym("obj"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
							[]any{
								alSym("$x9"),
								[]any{alSym("total"), []any{alSym("and"), []any{alSym("+"), alSym("dlen"), 23}, -8}},
								[]any{alSym("set!"), alSym("obj"), []any{alSym("call"), "rt_alloc", alSym("total")}},
								[]any{
									alSym("$x9"),
									[]any{alSym("dsrc"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 8}},
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dsrc"), 8}},
										[]any{alSym("-"), alSym("total"), 8},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("obj")},
										0,
										[]any{alSym("and"), []any{alSym("$x6"), alSym("dsrc"), 0}, -5},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("res"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}}},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("<"),
									[]any{
										alSym("call"),
										"rt_w1d_sslot_ecb_exec",
										alSym("alg"),
										alSym("h"),
										[]any{alSym("+"), []any{alSym("val->i64"), alSym("src")}, 11},
										[]any{alSym("+"), []any{alSym("val->i64"), alSym("res")}, 11},
										alSym("olen"),
									},
									0,
								},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_aes128_ecb_into",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("olen"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_sslot_ecb_into",
				0,
				5,
				alSym("dst"),
				alSym("h"),
				alSym("src"),
				alSym("olen"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_secret_slot_aes128_ecb_into",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("olen"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_sslot_ecb_into",
				1,
				5,
				alSym("dst"),
				alSym("h"),
				alSym("src"),
				alSym("olen"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_aes256_ecb_into",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("olen"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_sslot_ecb_into",
				0,
				6,
				alSym("dst"),
				alSym("h"),
				alSym("src"),
				alSym("olen"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_secret_slot_aes256_ecb_into",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("olen"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("tailcall"),
				"rt_w1d_sslot_ecb_into",
				1,
				6,
				alSym("dst"),
				alSym("h"),
				alSym("src"),
				alSym("olen"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sslot_ecb_word",
			[]any{
				[]any{alSym("mask5"), alSym("i64")},
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("offv"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wh"),
					[]any{alSym("val->i64"), alSym("hv")},
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("src")},
					alSym("wo"),
					[]any{alSym("val->i64"), alSym("offv")},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wh"), alSym("wo")}, 7}, 0},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("tag"), []any{alSym("and"), alSym("ws"), 7}, alSym("slen"), 0, alSym("sbase"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tag"), 2},
						[]any{
							alSym("progn"),
							[]any{
								alSym("$x10"),
								alSym("slen"),
								[]any{alSym("$x6"), []any{alSym("-"), alSym("ws"), 2}, 8},
								alSym("sbase"),
								[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("tag"), 5},
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("$x6"), alSym("ws"), -5}, 248}, 248},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("$x10"),
									alSym("slen"),
									[]any{alSym("$x6"), alSym("ws"), 3},
									alSym("sbase"),
									[]any{alSym("+"), alSym("ws"), 11},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("h"),
							[]any{alSym("sar"), alSym("wh"), 3},
							alSym("off"),
							[]any{alSym("sar"), alSym("wo"), 3},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("off"), 0},
								[]any{alSym("<"), alSym("slen"), 16},
								[]any{alSym(">"), alSym("off"), []any{alSym("-"), alSym("slen"), 16}},
							},
							"rt_prim_oob_val",
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", 4},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("out16"), alSym("ptr"), []any{alSym("alloca"), 16}}},
							[]any{alSym("$x3"), alSym("out16"), 0, 0, 8, 0},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("rc"),
									[]any{
										alSym("call"),
										"rt_w1d_sslot_ecb_exec",
										5,
										alSym("h"),
										[]any{alSym("+"), alSym("sbase"), alSym("off")},
										[]any{alSym("ptr->i64"), alSym("out16")},
										[]any{alSym("$x12"), alSym("mask5"), 5, 16},
									},
									alSym("w"),
									[]any{alSym("load"), alSym("i64"), alSym("out16"), 0},
								},
								[]any{alSym("store-rel"), alSym("i64"), alSym("out16"), 0, 0},
								[]any{alSym("store-rel"), alSym("i64"), alSym("out16"), 8, 0},
								[]any{alSym("fence")},
								[]any{
									alSym("$x11"),
									[]any{alSym("<"), alSym("rc"), 0},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_sslot_bad"}},
									[]any{alSym("ret"), []any{nil}},
								},
								[]any{
									alSym("$x12"),
									alSym("mask5"),
									[]any{
										alSym("ret"),
										[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("w"), 1099511627775}, 3}},
									},
									[]any{alSym("tailcall"), "rt_w1d_u64_to_val", alSym("w")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_aes128_ecb_u64",
			[]any{
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("offv"), alSym("val")},
			},
			alSym("val"),
			[]any{alSym("tailcall"), "rt_w1d_sslot_ecb_word", 0, alSym("hv"), alSym("src"), alSym("offv")},
		},
		[]any{
			alSym("routine"),
			"rt_b_secret_slot_aes128_hp_mask5",
			[]any{
				[]any{alSym("hv"), alSym("val")},
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("offv"), alSym("val")},
			},
			alSym("val"),
			[]any{alSym("tailcall"), "rt_w1d_sslot_ecb_word", 1, alSym("hv"), alSym("src"), alSym("offv")},
		},
	}
}

// Native fast stack-only HKDF-SHA256 expand and TLS 1.3 HKDF-Expand-Label string builtins.
// local
func xaAirRtW1dHkdfBuiltins() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_hkdf_expand_slow",
			[]any{
				[]any{alSym("prk"), alSym("val")},
				[]any{alSym("info"), alSym("val")},
				[]any{alSym("olen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("p0"),
						[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("prk")}, 2}, 8},
						alSym("i0"),
						[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("info")}, 2}, 8},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{
							alSym("+"),
							2,
							[]any{
								alSym("shr"),
								[]any{
									alSym("+"),
									[]any{alSym("if"), []any{alSym(">"), alSym("p0"), 64}, alSym("p0"), 0},
									[]any{
										alSym("*"),
										[]any{alSym("shr"), []any{alSym("+"), alSym("olen"), 31}, 5},
										[]any{alSym("+"), alSym("i0"), 64},
									},
								},
								6,
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("olen")}},
					[]any{
						alSym("$x2"),
						alSym("pk"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("prk")}, 2},
						alSym("ik"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("info")}, 2},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("<"),
						[]any{
							alSym("call"),
							"rt_zc_hkdf_sha256_expand_raw",
							[]any{alSym("+"), alSym("pk"), 16},
							[]any{alSym("$x6"), alSym("pk"), 8},
							[]any{alSym("+"), alSym("ik"), 16},
							[]any{alSym("$x6"), alSym("ik"), 8},
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
							alSym("olen"),
						},
						0,
					},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_hkdf_bad_arg"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_hkdf_sha256_expand",
			[]any{
				[]any{alSym("prk"), alSym("val")},
				[]any{alSym("info"), alSym("val")},
				[]any{alSym("olenv"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wp"),
					[]any{alSym("val->i64"), alSym("prk")},
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("info")},
					alSym("wo"),
					[]any{alSym("val->i64"), alSym("olenv")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 2},
					},
					"rt_w1d_err_not_str_val",
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("olen"), []any{alSym("sar"), alSym("wo"), 3}},
					[]any{
						alSym("$x11"),
						[]any{alSym("or"), []any{alSym("<"), alSym("olen"), 0}, []any{alSym(">"), alSym("olen"), 8160}},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_hkdf_bad_arg"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("total"),
							[]any{alSym("and"), []any{alSym("+"), alSym("olen"), 24}, -8},
							alSym("hp0"),
							[]any{alSym("hp-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("hp0"), alSym("total")},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym(">"), alSym("olen"), 256},
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("u<"), alSym("nxt"), alSym("hp0")},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							},
							"rt_w1d_hkdf_expand_slow",
							alSym("prk"),
							alSym("info"),
							alSym("olen"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}},
								[]any{
									alSym("$x2"),
									alSym("pk"),
									[]any{alSym("-"), alSym("wp"), 2},
									alSym("ik"),
									[]any{alSym("-"), alSym("wi"), 2},
								},
							},
							[]any{
								alSym("$x3"),
								alSym("op"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("total"), 8}, 16},
								8,
								alSym("olen"),
								[]any{alSym("-"), alSym("total"), 8},
								0,
							},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("<"),
									[]any{
										alSym("call"),
										"rt_zc_hkdf_sha256_expand_raw",
										[]any{alSym("+"), alSym("pk"), 16},
										[]any{alSym("$x6"), alSym("pk"), 8},
										[]any{alSym("+"), alSym("ik"), 16},
										[]any{alSym("$x6"), alSym("ik"), 8},
										[]any{alSym("+"), alSym("hp0"), 16},
										alSym("olen"),
									},
									0,
								},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_hkdf_bad_arg"}},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp0"), 2}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_hkdf_expand_label_slow",
			[]any{
				[]any{alSym("sec"), alSym("val")},
				[]any{alSym("lbl"), alSym("val")},
				[]any{alSym("ctx"), alSym("val")},
				[]any{alSym("olen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("s0"),
						[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sec")}, 2}, 8},
						alSym("l0"),
						[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("lbl")}, 2}, 8},
						alSym("c0"),
						[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ctx")}, 2}, 8},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{
							alSym("+"),
							3,
							[]any{
								alSym("shr"),
								[]any{
									alSym("+"),
									[]any{alSym("if"), []any{alSym(">"), alSym("s0"), 64}, alSym("s0"), 0},
									[]any{
										alSym("*"),
										[]any{alSym("shr"), []any{alSym("+"), alSym("olen"), 31}, 5},
										[]any{alSym("+"), []any{alSym("+"), alSym("l0"), alSym("c0")}, 74},
									},
								},
								6,
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("olen")}},
					[]any{alSym("args"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{
						alSym("$x2"),
						alSym("sk"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("sec")}, 2},
						alSym("lk"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("lbl")}, 2},
						alSym("ck"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("ctx")}, 2},
					},
				},
				[]any{
					alSym("$x3"),
					alSym("args"),
					0,
					[]any{alSym("+"), alSym("sk"), 16},
					8,
					[]any{alSym("$x6"), alSym("sk"), 8},
					16,
					[]any{alSym("+"), alSym("lk"), 16},
					24,
					[]any{alSym("$x6"), alSym("lk"), 8},
					32,
					[]any{alSym("+"), alSym("ck"), 16},
					40,
					[]any{alSym("$x6"), alSym("ck"), 8},
					48,
					[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
					56,
					alSym("olen"),
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("<"), []any{alSym("call"), "rt_zc_hkdf_sha256_expand_label_raw", alSym("args")}, 0},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_hkdf_bad_arg"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_hkdf_sha256_expand_label",
			[]any{
				[]any{alSym("sec"), alSym("val")},
				[]any{alSym("lbl"), alSym("val")},
				[]any{alSym("ctx"), alSym("val")},
				[]any{alSym("olenv"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ws"),
					[]any{alSym("val->i64"), alSym("sec")},
					alSym("wl"),
					[]any{alSym("val->i64"), alSym("lbl")},
					alSym("wc"),
					[]any{alSym("val->i64"), alSym("ctx")},
					alSym("wo"),
					[]any{alSym("val->i64"), alSym("olenv")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wl"), 7}, 2},
							[]any{alSym("!="), []any{alSym("and"), alSym("wc"), 7}, 2},
						},
					},
					"rt_w1d_err_not_str_val",
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("olen"),
						[]any{alSym("sar"), alSym("wo"), 3},
						alSym("sk"),
						[]any{alSym("-"), alSym("ws"), 2},
						alSym("lk"),
						[]any{alSym("-"), alSym("wl"), 2},
						alSym("ck"),
						[]any{alSym("-"), alSym("wc"), 2},
						alSym("llen"),
						[]any{alSym("$x6"), alSym("lk"), 8},
						alSym("clen"),
						[]any{alSym("$x6"), alSym("ck"), 8},
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("olen"), 0},
							[]any{alSym(">"), alSym("olen"), 8160},
							[]any{alSym("<"), alSym("llen"), 1},
							[]any{alSym(">"), alSym("llen"), 249},
							[]any{alSym(">"), alSym("clen"), 255},
						},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_hkdf_bad_arg"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("total"),
							[]any{alSym("and"), []any{alSym("+"), alSym("olen"), 24}, -8},
							alSym("hp0"),
							[]any{alSym("hp-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("hp0"), alSym("total")},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym(">"), alSym("olen"), 256},
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("u<"), alSym("nxt"), alSym("hp0")},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							},
							"rt_w1d_hkdf_expand_label_slow",
							alSym("sec"),
							alSym("lbl"),
							alSym("ctx"),
							alSym("olen"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}},
								[]any{alSym("args"), alSym("ptr"), []any{alSym("alloca"), 64}},
							},
							[]any{
								alSym("$x3"),
								alSym("op"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("total"), 8}, 16},
								8,
								alSym("olen"),
								[]any{alSym("-"), alSym("total"), 8},
								0,
							},
							[]any{
								alSym("$x3"),
								alSym("args"),
								0,
								[]any{alSym("+"), alSym("sk"), 16},
								8,
								[]any{alSym("$x6"), alSym("sk"), 8},
								16,
								[]any{alSym("+"), alSym("lk"), 16},
								24,
								alSym("llen"),
								32,
								[]any{alSym("+"), alSym("ck"), 16},
								40,
								alSym("clen"),
								48,
								[]any{alSym("+"), alSym("hp0"), 16},
								56,
								alSym("olen"),
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("<"), []any{alSym("call"), "rt_zc_hkdf_sha256_expand_label_raw", alSym("args")}, 0},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_hkdf_bad_arg"}},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp0"), 2}}},
						},
					},
				},
			},
		},
	}
}

// Eagerly parse a list of `(name params rets attrs src)` Alien-S v2 specs into AIR routine forms.
func xaAirRtW1dParseOneLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaAirRtW1dParseOneLoop(alTail(xs), alCons(alHead(xaStdParseLisp(nth(4, alHead(xs)))), acc))
	}
}

// Wrap `(name params rets attrs src)` Alien-S v2 specs as lazy `'parse-one` routine shells preserving ABI headers.
func xaAirRtW1dParseOneLazyLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		s := alHead(xs)
		at := nth(3, s)
		sh := func() any {
			if (at == nil) {
				return []any{
					alSym("routine"),
					nth(0, s),
					nth(1, s),
					alSym("->"),
					nth(2, s),
					[]any{alSym("xa-lazy-rt"), alSym("parse-one"), nth(4, s)},
				}
			} else {
				return []any{
					alSym("routine"),
					nth(0, s),
					nth(1, s),
					alSym("->"),
					nth(2, s),
					at,
					[]any{alSym("xa-lazy-rt"), alSym("parse-one"), nth(4, s)},
				}
			}
		}()
		return xaAirRtW1dParseOneLazyLoop(alTail(xs), alCons(sh, acc))
	}
}

// Readable lazy Alien-S v2 specs for keyed HMAC-SHA384 midstate builtins (`bytes-hmac-sha384-init`,
// `bytes-hmac-sha384-mac`). Dispatches short messages (< 112 B) to fused inner+outer AVX-512VL on x86-64
// (writing the 48-byte big-endian tag into the private stack `mblk` buffer) and otherwise uses AVX-512VL /
// BMI2 / ARMv8.2 SHA-512 leaves with constant-time SW fallback.
// local
func xaAirRtW1dHmac384Specs() any {
	return []any{
		[]any{
			"rt_w1d_sha512_blks_fl",
			[]any{
				[]any{alSym("st"), alSym("ptr")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("fl"), alSym("i64")},
				[]any{alSym("kp"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_sha512_blks_fl\" ((st ptr) (blk i64) (n i64) (fl i64) (kp i64)) -> () (attrs noguard)\n        (if (!= (and fl 4) 0) (if (== (call \"rt_sha512_blocks_avx512\" (ptr->i64 st) blk n kp) 1) (ret)))\n        (if (!= (and fl 2) 0) (if (== (call \"rt_sha512_blocks_hw\" (ptr->i64 st) blk n kp) 1) (ret)))\n        (call-void \"rt_w1d_sha512_blocks\" st blk n))",
		},
		[]any{
			"rt_w1d_hmac_sha384_bad_st",
			nil,
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			"(routine \"rt_w1d_hmac_sha384_bad_st\" () -> (val) (attrs noguard noreturn)\n        (call-void \"rt_fatal_str\" (data \"rt_d_hmac_sha384_bad_st\")) (ret (nil)))",
		},
		[]any{
			"rt_w1d_hmac_sha384_init_impl",
			[]any{[]any{alSym("key"), alSym("val")}},
			[]any{alSym("val")},
			nil,
			"(routine \"rt_w1d_hmac_sha384_init_impl\" ((key val)) -> (val)\n        (let ((wk i64 (val->i64 key)))\n          (if (!= (and wk 7) 2) (tailcall \"rt_w1d_err_not_str_val\"))\n          (let* ((hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 152)))\n            (let ((out val (nil)))\n              (if (or (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0) (u< nxt hp0) (u> nxt lim))\n                (progn\n                  (if (== (tc-load sandbox) 2)\n                    (let* ((k0 i64 (load i64 (i64->ptr (- wk 2)) 8)))\n                      (call-void \"rt_w1d_sb_charge\" (+ 2 (shr (select (> k0 128) k0 0) 7)))))\n                  (set! out (call \"rt_str_alloc\" 128)))\n                (progn\n                  (hp-set nxt)\n                  (store i64 (i64->ptr hp0) 0 38928) (store i64 (i64->ptr hp0) 8 128) (store i64 (i64->ptr hp0) 144 0)\n                  (set! out (i64->val (or hp0 2)))))\n              (let* ((scr ptr (alloca 256))\n                     (iv ptr (i64->ptr (val->i64 (data \"rt_d_sha384_iv\"))))\n                     (hcp ptr (i64->ptr (val->i64 (data \"rt_d_hmac_consts\"))))\n                     (ok i64 (- (val->i64 key) 2)) (kp i64 (+ ok 16)) (klen i64 (load i64 (i64->ptr ok) 8))\n                     (oo i64 (- (val->i64 out) 2)) (ip_c i64 (load i64 hcp 0)) (op_c i64 (load i64 hcp 16)) (j i64 0)\n                     (outp ptr (i64->ptr (+ oo 16))))\n                (memset scr (trunc i8 0) 128)\n                (if (> klen 128)\n                  (call-void \"rt_w1d_sha512_raw\" kp klen (ptr->i64 scr) 48)\n                  (if (> klen 0) (memcpy scr (i64->ptr kp) klen)))\n                (while (< j 128)\n                  (let ((kw i64 (load i64 scr j)))\n                    (store i64 (ptr+ scr 128) j (xor kw op_c))\n                    (store i64 scr j (xor kw ip_c)))\n                  (set! j (+ j 8)))\n                (memcpy outp iv 64)\n                (memcpy (ptr+ outp 64) iv 64)\n                (call-void \"rt_w1d_sha512_blocks\" outp (ptr->i64 scr) 1)\n                (call-void \"rt_w1d_sha512_blocks\" (ptr+ outp 64) (+ (ptr->i64 scr) 128) 1)\n                (call-void \"rt_w1d_aead_zero_buf\" scr 256)\n                (ret out))))))",
		},
		[]any{
			"rt_w1d_hmac_sha384_mac_raw",
			[]any{
				[]any{alSym("stp"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("out_obj"), alSym("i64")},
			},
			[]any{alSym("val")},
			nil,
			"(routine \"rt_w1d_hmac_sha384_mac_raw\" ((stp i64) (mp i64) (mlen i64) (out_obj i64)) -> (val)\n        (let* ((f0 i64 (load i64 (i64->ptr (val->i64 (data \"rt_d_sha512_hw_flags\"))) 0))\n               (fl i64 (if (!= f0 0) f0 (call \"rt_w1d_sha512_hw_flags\")))\n               (scr ptr (alloca 320)) (mblk ptr (ptr+ scr 64)) (sptr ptr (i64->ptr stp))\n               (kp i64 (val->i64 (data \"rt_d_sha512_k\"))) (pos i64 0) (wipe_n i64 192))\n          (impl\n            (x86-64\n              (if (and (< mlen 112) (!= (and fl 4) 0))\n                (let ((mptr ptr (i64->ptr mp)) (op ptr (i64->ptr (+ out_obj 16))))\n                  (if (== mlen 64)\n                    (progn\n                      (vstore (vec i8 16) mblk 0 (vload (vec i8 16) mptr 0))\n                      (vstore (vec i8 16) mblk 16 (vload (vec i8 16) mptr 16))\n                      (vstore (vec i8 16) mblk 32 (vload (vec i8 16) mptr 32))\n                      (vstore (vec i8 16) mblk 48 (vload (vec i8 16) mptr 48))\n                      (store i64 mblk 64 128) (store i64 mblk 72 0) (store i64 mblk 80 0) (store i64 mblk 88 0)\n                      (store i64 mblk 96 0) (store i64 mblk 104 0) (store i64 mblk 112 0) (store i64 mblk 120 (bswap64 1536)))\n                    (progn\n                      (if (> mlen 0) (memcpy mblk mptr mlen))\n                      (memset (ptr+ mblk mlen) (trunc i8 0) (- 112 mlen))\n                      (store i8 mblk mlen (trunc i8 128))\n                      (store i64 mblk 112 0)\n                      (store i64 mblk 120 (bswap64 (shl (+ mlen 128) 3)))))\n                  (call \"rt_sha512_blocks_avx512\" stp (ptr->i64 mblk) -1 kp)\n                  (store i64 op 0 (load i64 mblk 0)) (store i64 op 8 (load i64 mblk 8))\n                  (store i64 op 16 (load i64 mblk 16)) (store i64 op 24 (load i64 mblk 24))\n                  (store i64 op 32 (load i64 mblk 32)) (store i64 op 40 (load i64 mblk 40))\n                  (call-void \"rt_w1d_aead_zero_buf\" mblk 128)\n                  (ret (i64->val (or out_obj 2))))))\n            (portable (progn)))\n          (memcpy scr sptr 64)\n          (if (>= mlen 128)\n            (let ((nb i64 (shr mlen 7)))\n              (call-void \"rt_w1d_sha512_blks_fl\" scr mp nb fl kp)\n              (set! pos (shl nb 7))))\n          (let* ((rem i64 (- mlen pos)) (mptr ptr (i64->ptr (+ mp pos)))\n                 (tot i64 (+ mlen 128)) (hi_b i64 (bswap64 (shr tot 61))) (lo_b i64 (bswap64 (shl tot 3)))\n                 (nb i64 (if (< rem 112) 1 2)) (bo i64 (if (< rem 112) 112 240)))\n            (if (== nb 2) (set! wipe_n 320))\n            (memset mblk (trunc i8 0) (shl nb 7))\n            (if (> rem 0) (memcpy mblk mptr rem))\n            (store i8 mblk rem (trunc i8 128))\n            (store i64 mblk bo hi_b)\n            (store i64 mblk (+ bo 8) lo_b)\n            (call-void \"rt_w1d_sha512_blks_fl\" scr (ptr->i64 mblk) nb fl kp))\n          (memset mblk (trunc i8 0) 128)\n          (let ((i i64 0))\n            (while (< i 48)\n              (store i64 mblk i (bswap64 (load i64 scr i)))\n              (set! i (+ i 8))))\n          (store i8 mblk 48 (trunc i8 128))\n          (store i64 mblk 120 (bswap64 1408))\n          (memcpy scr (ptr+ sptr 64) 64)\n          (call-void \"rt_w1d_sha512_blks_fl\" scr (ptr->i64 mblk) 1 fl kp)\n          (let ((i i64 0))\n            (while (< i 48)\n              (store i64 (i64->ptr (+ out_obj 16)) i (bswap64 (load i64 scr i)))\n              (set! i (+ i 8))))\n          (call-void \"rt_w1d_aead_zero_buf\" scr wipe_n)\n          (ret (i64->val (or out_obj 2)))))",
		},
		[]any{
			"rt_w1d_hmac_sha384_mac_impl",
			[]any{[]any{alSym("state128"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
			[]any{alSym("val")},
			nil,
			"(routine \"rt_w1d_hmac_sha384_mac_impl\" ((state128 val) (msg val)) -> (val)\n        (let ((ws i64 (val->i64 state128)) (wm i64 (val->i64 msg)))\n          (if (or (!= (and ws 7) 2) (!= (and wm 7) 2)) (tailcall \"rt_w1d_err_not_str_val\"))\n          (if (!= (load i64 (i64->ptr (- ws 2)) 8) 128) (tailcall \"rt_w1d_hmac_sha384_bad_st\"))\n          (let* ((hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 72)))\n            (let ((out val (nil)))\n              (if (or (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0) (u< nxt hp0) (u> nxt lim))\n                (progn\n                  (if (== (tc-load sandbox) 2)\n                    (call-void \"rt_w1d_sb_charge\" (+ 2 (shr (load i64 (i64->ptr (- wm 2)) 8) 7))))\n                  (set! out (call \"rt_str_alloc\" 48)))\n                (progn\n                  (hp-set nxt)\n                  (store i64 (i64->ptr hp0) 0 18448) (store i64 (i64->ptr hp0) 8 48) (store i64 (i64->ptr hp0) 64 0)\n                  (set! out (i64->val (or hp0 2)))))\n              (let* ((os i64 (- (val->i64 state128) 2)) (om i64 (- (val->i64 msg) 2)) (oo i64 (- (val->i64 out) 2)))\n                (tailcall \"rt_w1d_hmac_sha384_mac_raw\" (+ os 16) (+ om 16) (load i64 (i64->ptr om) 8) oo))))))",
		},
	}
}

// Thin builtin entry wrappers for `bytes-hmac-sha384-{init,mac}` forwarding to lazy `'parse-one` implementations.
// local
func xaAirRtW1dHmac384Entries() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_bytes_hmac_sha384_init",
			[]any{[]any{alSym("key"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_w1d_hmac_sha384_init_impl", alSym("key")},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_hmac_sha384_mac",
			[]any{[]any{alSym("state128"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_w1d_hmac_sha384_mac_impl", alSym("state128"), alSym("msg")},
		},
	}
}

// Unexpanded compact keyed HMAC-SHA256, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list.
// local
func xaAirRtW1dHmacRaw() any {
	return xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dHmacInitRawRoutine(),
			xaAirRtW1dHmacInitBuiltin(),
			xaAirRtW1dHmacMacRawRoutine(),
			xaAirRtW1dHmacMacBuiltin(),
			xaAirRtW1dHmac384Entries(),
			xaAirRtW1dSha256MidstateRoutines(),
			xaAirRtW1dSha256FromMidRawRoutine(),
			xaAirRtW1dSha256FromMidBuiltin(),
			xaAirRtW1dSha256SliceBuiltin(),
			xaAirRtW1dSslotQuicCache(),
			xaAirRtW1dSslotQuicOps(),
			xaAirRtW1dSslotQuicSealExec(),
			xaAirRtW1dSslotQuicSealInto(),
			xaAirRtW1dSslotQuicOpenExec(),
			xaAirRtW1dSslotQuicOpenInto(),
			xaAirRtW1dSslotEcbRoutines(),
			xaAirRtW1dSslotEcbIntoRoutines(),
			xaAirRtW1dHkdfBuiltins(),
		},
	)
}

// Complete keyed HMAC-SHA256, HMAC-SHA384, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list (eagerly expanded).
func xaAirRtW1dHmacRoutines() any {
	return xaAppendFast(
		xaAirRtW1nExpandList(xaAirRtW1dHmacRaw(), nil, xaAirRtW1nStmpl(), nil),
		xaAirRtW1dParseOneLoop(xaAirRtW1dHmac384Specs(), nil),
	)
}

// Lazy keyed HMAC-SHA256, HMAC-SHA384, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list (expanded on demand).
func xaAirRtW1dHmacRoutinesLazy() any {
	return xaAppendFast(
		xaAirRtW1nLazyList(xaAirRtW1dHmacRaw(), alSym("w2p"), nil, nil),
		xaAirRtW1dParseOneLazyLoop(xaAirRtW1dHmac384Specs(), nil),
	)
}

