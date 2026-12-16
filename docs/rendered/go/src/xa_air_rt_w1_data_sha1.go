// [Alien pure view (go) | 17 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Serialize a list of unsigned 32-bit integers into little-endian bytes for static .rodata.
// local
func xaAirRtW1dSha1U32Bytes(ws any, acc any) any {
	if (ws == nil) {
		return reverse(acc)
	} else {
		w := alHead(ws)
		return xaAirRtW1dSha1U32Bytes(
			alTail(ws),
			alCons((alShr(w, 24) & 255), alCons((alShr(w, 16) & 255), alCons((alShr(w, 8) & 255), alCons((w & 255), acc)))),
		)
	}
}

// Static FIPS 180-4 Section 5.3.1 SHA-1 initial hash values H0..H4 in native little-endian u32 order.
func xaAirRtW1dSha1Data() any {
	return []any{
		[]any{
			alSym("data"),
			"rt_d_sha1_iv",
			"raw",
			xaAirRtW1dSha1U32Bytes([]any{1732584193, 4023233417, 2562383102, 271733878, 3285377520}, nil),
		},
	}
}

// Compact constant-time 80-round FIPS 180-4 SHA-1 multi-block SW fallback compressor `rt_w1d_sha1_compress`.
// local
func xaAirRtW1dSha1CompressRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1d_sha1_compress",
		[]any{
			[]any{alSym("st"), alSym("ptr")},
			[]any{alSym("$x7"), alSym("blk"), alSym("nblks")},
			[]any{alSym("wp"), alSym("ptr")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}},
				[]any{alSym("rem"), alSym("i64"), alSym("nblks")},
			},
			[]any{
				alSym("while"),
				[]any{alSym(">"), alSym("rem"), 0},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("a"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
						alSym("b"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
						alSym("c"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
						alSym("d"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
						alSym("e"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
						alSym("rnd"),
						0,
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("rnd"), 80},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("s"),
								[]any{alSym("and"), alSym("rnd"), 15},
								alSym("s4"),
								[]any{alSym("shl"), alSym("s"), 2},
								alSym("w"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rnd"), 16},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("bp"), alSym("s4")}},
									},
									[]any{
										alSym("rotr32"),
										[]any{
											alSym("xor"),
											[]any{
												alSym("xor"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i32"),
														alSym("wp"),
														[]any{alSym("shl"), []any{alSym("and"), []any{alSym("+"), alSym("s"), 13}, 15}, 2},
													},
												},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i32"),
														alSym("wp"),
														[]any{alSym("shl"), []any{alSym("and"), []any{alSym("+"), alSym("s"), 8}, 15}, 2},
													},
												},
											},
											[]any{
												alSym("xor"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i32"),
														alSym("wp"),
														[]any{alSym("shl"), []any{alSym("and"), []any{alSym("+"), alSym("s"), 2}, 15}, 2},
													},
												},
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("wp"), alSym("s4")}},
											},
										},
										31,
									},
								},
								alSym("f"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rnd"), 20},
									[]any{
										alSym("xor"),
										alSym("d"),
										[]any{alSym("and"), alSym("b"), []any{alSym("xor"), alSym("c"), alSym("d")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("rnd"), 40},
										[]any{alSym("xor"), alSym("b"), []any{alSym("xor"), alSym("c"), alSym("d")}},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("rnd"), 60},
											[]any{
												alSym("or"),
												[]any{alSym("and"), alSym("b"), alSym("c")},
												[]any{alSym("and"), alSym("d"), []any{alSym("or"), alSym("b"), alSym("c")}},
											},
											[]any{alSym("xor"), alSym("b"), []any{alSym("xor"), alSym("c"), alSym("d")}},
										},
									},
								},
								alSym("k"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rnd"), 20},
									1518500249,
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("rnd"), 40},
										1859775393,
										[]any{alSym("if"), []any{alSym("<"), alSym("rnd"), 60}, -1894007588, -899497514},
									},
								},
								alSym("t0"),
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), alSym("e"), []any{alSym("rotr32"), alSym("a"), 27}},
										[]any{alSym("+"), alSym("f"), alSym("k")},
									},
									alSym("w"),
								},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("wp"),
								alSym("s4"),
								[]any{alSym("trunc"), alSym("i32"), alSym("w")},
							},
							[]any{
								alSym("$x10"),
								alSym("e"),
								alSym("d"),
								alSym("d"),
								alSym("c"),
								alSym("c"),
								[]any{alSym("rotr32"), alSym("b"), 2},
								alSym("b"),
								alSym("a"),
								alSym("a"),
								alSym("t0"),
							},
							[]any{alSym("$x23"), alSym("rnd"), 1},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						0,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
								alSym("a"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						4,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
								alSym("b"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						8,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
								alSym("c"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						12,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
								alSym("d"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						16,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
								alSym("e"),
							},
						},
					},
					[]any{alSym("set!"), alSym("bp"), []any{alSym("ptr+"), alSym("bp"), 64}},
					[]any{alSym("$x24"), alSym("rem"), 1},
				},
			},
		},
	}
}

// SHA-1 block-zero helper, HW leaf stub, raw driver and `bytes-sha1` builtin entrypoint.
// local
func xaAirRtW1dSha1HashRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_sha1_blocks_shani",
			[]any{[]any{alSym("st"), alSym("ptr")}, []any{alSym("$x7"), alSym("blk"), alSym("nblks")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline"), alSym("hw-sha1")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha1_zero64",
			[]any{[]any{alSym("p"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("$x3"), alSym("p"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0, 56, 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha1_raw",
			[]any{[]any{alSym("$x7"), alSym("mp"), alSym("mlen"), alSym("op")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("iv"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha1_iv"}}},
					},
					[]any{alSym("shani"), alSym("i64"), []any{alSym("call"), "rt_w1d_sha256_hw_flag"}},
					[]any{alSym("scr"), alSym("ptr"), []any{alSym("alloca"), 224}},
					[]any{alSym("st"), alSym("ptr"), alSym("scr")},
					[]any{alSym("wp"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 24}},
					[]any{alSym("blk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 88}},
					[]any{
						alSym("$x2"),
						alSym("nfull"),
						[]any{alSym("shr"), alSym("mlen"), 6},
						alSym("rem"),
						[]any{alSym("and"), alSym("mlen"), 63},
					},
				},
				[]any{
					alSym("$x3"),
					alSym("st"),
					0,
					[]any{alSym("load"), alSym("i64"), alSym("iv"), 0},
					8,
					[]any{alSym("load"), alSym("i64"), alSym("iv"), 8},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("st"),
					16,
					[]any{alSym("load"), alSym("i32"), alSym("iv"), 16},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("nfull"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("shani"), 1},
						[]any{alSym("call-void"), "rt_sha1_blocks_shani", alSym("st"), alSym("mp"), alSym("nfull")},
						[]any{
							alSym("call-void"),
							"rt_w1d_sha1_compress",
							alSym("st"),
							alSym("mp"),
							alSym("nfull"),
							alSym("wp"),
						},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_sha1_zero64", alSym("blk")},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("rem"), 56},
					[]any{alSym("call-void"), "rt_w1d_sha1_zero64", []any{alSym("ptr+"), alSym("blk"), 64}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("rem"), 0},
					[]any{
						alSym("memcpy"),
						alSym("blk"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("mp"), []any{alSym("shl"), alSym("nfull"), 6}}},
						alSym("rem"),
					},
				},
				[]any{alSym("$x4"), alSym("blk"), alSym("rem"), 128},
				[]any{
					alSym("$x9"),
					[]any{alSym("nb"), []any{alSym("if"), []any{alSym(">="), alSym("rem"), 56}, 2, 1}},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("blk"),
						[]any{alSym("-"), []any{alSym("shl"), alSym("nb"), 6}, 8},
						[]any{alSym("bswap64"), []any{alSym("shl"), alSym("mlen"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("shani"), 1},
						[]any{
							alSym("call-void"),
							"rt_sha1_blocks_shani",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("blk")},
							alSym("nb"),
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sha1_compress",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("blk")},
							alSym("nb"),
							alSym("wp"),
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("o"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("op")}}},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("o"),
						0,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("o"),
						4,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("o"),
						8,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("o"),
						12,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("o"),
						16,
						[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("shani"), 1},
					[]any{
						alSym("progn"),
						[]any{alSym("$x3"), alSym("st"), 0, 0, 8, 0, 16, 0},
						[]any{alSym("call-void"), "rt_w1d_sha1_zero64", alSym("blk")},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("rem"), 56},
							[]any{alSym("call-void"), "rt_w1d_sha1_zero64", []any{alSym("ptr+"), alSym("blk"), 64}},
						},
					},
					[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("scr"), 224},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_sha1",
			[]any{[]any{alSym("data"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{alSym("wd"), []any{alSym("val->i64"), alSym("data")}},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 2},
					[]any{alSym("call-void"), "rt_err_not_str"},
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
							[]any{alSym("shr"), []any{alSym("$x6"), []any{alSym("-"), alSym("wd"), 2}, 8}, 6},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 20}},
						[]any{
							alSym("$x2"),
							alSym("od"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("data")}, 2},
							alSym("oo"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sha1_raw",
						[]any{alSym("+"), alSym("od"), 16},
						[]any{alSym("$x6"), alSym("od"), 8},
						[]any{alSym("+"), alSym("oo"), 16},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}
}

// RFC 2104 HMAC-SHA1 raw driver and `bytes-hmac-sha1` builtin entrypoint.
// local
func xaAirRtW1dHmacSha1Routines() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1d_hmac_sha1_raw",
		[]any{[]any{alSym("$x7"), alSym("kp"), alSym("klen"), alSym("mp"), alSym("mlen"), alSym("op")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("iv"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha1_iv"}}},
				},
				[]any{
					alSym("hcp"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_hmac_consts"}}},
				},
				[]any{
					alSym("$x2"),
					alSym("shani"),
					[]any{alSym("call"), "rt_w1d_sha256_hw_flag"},
					alSym("ip_c"),
					[]any{alSym("load"), alSym("i64"), alSym("hcp"), 0},
					alSym("op_c"),
					[]any{alSym("load"), alSym("i64"), alSym("hcp"), 16},
				},
				[]any{alSym("scr"), alSym("ptr"), []any{alSym("alloca"), 408}},
				[]any{alSym("st"), alSym("ptr"), alSym("scr")},
				[]any{alSym("wp"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 24}},
				[]any{alSym("ipad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 88}},
				[]any{alSym("blk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 152}},
				[]any{alSym("opad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 280}},
				[]any{alSym("oblk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 344}},
				[]any{
					alSym("$x2"),
					alSym("nfull"),
					[]any{alSym("shr"), alSym("mlen"), 6},
					alSym("rem"),
					[]any{alSym("and"), alSym("mlen"), 63},
					alSym("j"),
					0,
				},
			},
			[]any{alSym("call-void"), "rt_w1d_sha1_zero64", alSym("ipad")},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("klen"), 64},
				[]any{
					alSym("call-void"),
					"rt_w1d_sha1_raw",
					alSym("kp"),
					alSym("klen"),
					[]any{alSym("ptr->i64"), alSym("ipad")},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("klen"), 0},
					[]any{alSym("memcpy"), alSym("ipad"), []any{alSym("i64->ptr"), alSym("kp")}, alSym("klen")},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("j"), 64},
				[]any{
					alSym("$x9"),
					[]any{alSym("kw"), []any{alSym("load"), alSym("i64"), alSym("ipad"), alSym("j")}},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("opad"),
						alSym("j"),
						[]any{alSym("xor"), alSym("kw"), alSym("op_c")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("ipad"),
						alSym("j"),
						[]any{alSym("xor"), alSym("kw"), alSym("ip_c")},
					},
				},
				[]any{alSym("$x23"), alSym("j"), 8},
			},
			[]any{
				alSym("$x3"),
				alSym("st"),
				0,
				[]any{alSym("load"), alSym("i64"), alSym("iv"), 0},
				8,
				[]any{alSym("load"), alSym("i64"), alSym("iv"), 8},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("st"),
				16,
				[]any{alSym("load"), alSym("i32"), alSym("iv"), 16},
			},
			[]any{alSym("call-void"), "rt_w1d_sha1_zero64", alSym("blk")},
			[]any{
				alSym("if"),
				[]any{alSym(">="), alSym("rem"), 56},
				[]any{alSym("call-void"), "rt_w1d_sha1_zero64", []any{alSym("ptr+"), alSym("blk"), 64}},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("rem"), 0},
				[]any{
					alSym("memcpy"),
					alSym("blk"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("mp"), []any{alSym("shl"), alSym("nfull"), 6}}},
					alSym("rem"),
				},
			},
			[]any{alSym("$x4"), alSym("blk"), alSym("rem"), 128},
			[]any{
				alSym("$x9"),
				[]any{alSym("nb"), []any{alSym("if"), []any{alSym(">="), alSym("rem"), 56}, 2, 1}},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("blk"),
					[]any{alSym("-"), []any{alSym("shl"), alSym("nb"), 6}, 8},
					[]any{alSym("bswap64"), []any{alSym("shl"), []any{alSym("+"), alSym("mlen"), 64}, 3}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("shani"), 1},
					[]any{
						alSym("$x13"),
						alSym("nfull"),
						[]any{
							alSym("call-void"),
							"rt_sha1_blocks_shani",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("ipad")},
							[]any{alSym("+"), alSym("nb"), 1},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_sha1_blocks_shani",
								alSym("st"),
								[]any{alSym("ptr->i64"), alSym("ipad")},
								1,
							},
							[]any{alSym("call-void"), "rt_sha1_blocks_shani", alSym("st"), alSym("mp"), alSym("nfull")},
							[]any{
								alSym("call-void"),
								"rt_sha1_blocks_shani",
								alSym("st"),
								[]any{alSym("ptr->i64"), alSym("blk")},
								alSym("nb"),
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_w1d_sha1_compress",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("ipad")},
							1,
							alSym("wp"),
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("nfull"), 0},
							[]any{
								alSym("call-void"),
								"rt_w1d_sha1_compress",
								alSym("st"),
								alSym("mp"),
								alSym("nfull"),
								alSym("wp"),
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sha1_compress",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("blk")},
							alSym("nb"),
							alSym("wp"),
						},
					},
				},
			},
			[]any{alSym("call-void"), "rt_w1d_sha1_zero64", alSym("oblk")},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("oblk"),
				0,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("oblk"),
				4,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("oblk"),
				8,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("oblk"),
				12,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("oblk"),
				16,
				[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
			},
			[]any{alSym("$x4"), alSym("oblk"), 20, 128},
			[]any{alSym("store"), alSym("i64"), alSym("oblk"), 56, []any{alSym("bswap64"), 672}},
			[]any{
				alSym("$x3"),
				alSym("st"),
				0,
				[]any{alSym("load"), alSym("i64"), alSym("iv"), 0},
				8,
				[]any{alSym("load"), alSym("i64"), alSym("iv"), 8},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("st"),
				16,
				[]any{alSym("load"), alSym("i32"), alSym("iv"), 16},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("shani"), 1},
				[]any{
					alSym("call-void"),
					"rt_sha1_blocks_shani",
					alSym("st"),
					[]any{alSym("ptr->i64"), alSym("opad")},
					2,
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_sha1_compress",
					alSym("st"),
					[]any{alSym("ptr->i64"), alSym("opad")},
					2,
					alSym("wp"),
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("o"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("op")}}},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("o"),
					0,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("o"),
					4,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("o"),
					8,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("o"),
					12,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("o"),
					16,
					[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("shani"), 1},
				[]any{
					alSym("progn"),
					[]any{alSym("$x3"), alSym("st"), 0, 0, 8, 0, 16, 0},
					[]any{alSym("call-void"), "rt_w1d_sha1_zero64", alSym("ipad")},
					[]any{alSym("call-void"), "rt_w1d_sha1_zero64", alSym("blk")},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("rem"), 56},
						[]any{alSym("call-void"), "rt_w1d_sha1_zero64", []any{alSym("ptr+"), alSym("blk"), 64}},
					},
					[]any{alSym("call-void"), "rt_w1d_sha1_zero64", alSym("opad")},
					[]any{alSym("call-void"), "rt_w1d_sha1_zero64", alSym("oblk")},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("scr"), 408},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_bytes_hmac_sha1",
		[]any{[]any{alSym("key"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("wk"),
				[]any{alSym("val->i64"), alSym("key")},
				alSym("wm"),
				[]any{alSym("val->i64"), alSym("msg")},
			},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
					[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 2},
				},
				[]any{alSym("call-void"), "rt_err_not_str"},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("klen0"),
						[]any{alSym("$x6"), []any{alSym("-"), alSym("wk"), 2}, 8},
						alSym("mlen0"),
						[]any{alSym("$x6"), []any{alSym("-"), alSym("wm"), 2}, 8},
						alSym("kcost"),
						[]any{alSym("select"), []any{alSym(">"), alSym("klen0"), 64}, alSym("klen0"), 0},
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
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 20}},
					[]any{
						alSym("$x2"),
						alSym("ok"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2},
						alSym("om"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2},
						alSym("oo"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_hmac_sha1_raw",
					[]any{alSym("+"), alSym("ok"), 16},
					[]any{alSym("$x6"), alSym("ok"), 8},
					[]any{alSym("+"), alSym("om"), 16},
					[]any{alSym("$x6"), alSym("om"), 8},
					[]any{alSym("+"), alSym("oo"), 16},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
	}}
}

// Generated routine `rt_w1d_aes_dec_planes(rkp, nr, pl)`: constant-time 4-block bitsliced AES decryption in place.
// local
func xaAirRtW1dAesDecPlanesRoutine() any {
	return []any{alSym("routine"), "rt_w1d_aes_dec_planes", []any{
		[]any{alSym("rkp"), alSym("ptr")},
		[]any{alSym("nr"), alSym("i64")},
		[]any{alSym("pl"), alSym("ptr")},
	}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("top"), alSym("i64"), []any{alSym("shl"), alSym("nr"), 6}},
			[]any{alSym("r"), alSym("i64"), []any{alSym("-"), alSym("nr"), 1}},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			alSym("pl"),
			0,
			[]any{
				alSym("xor"),
				[]any{alSym("load"), alSym("i64"), alSym("pl"), 0},
				[]any{alSym("load"), alSym("i64"), alSym("rkp"), alSym("top")},
			},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			alSym("pl"),
			8,
			[]any{
				alSym("xor"),
				[]any{alSym("load"), alSym("i64"), alSym("pl"), 8},
				[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 8}},
			},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			alSym("pl"),
			16,
			[]any{
				alSym("xor"),
				[]any{alSym("load"), alSym("i64"), alSym("pl"), 16},
				[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 16}},
			},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			alSym("pl"),
			24,
			[]any{
				alSym("xor"),
				[]any{alSym("load"), alSym("i64"), alSym("pl"), 24},
				[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 24}},
			},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			alSym("pl"),
			32,
			[]any{
				alSym("xor"),
				[]any{alSym("load"), alSym("i64"), alSym("pl"), 32},
				[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 32}},
			},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			alSym("pl"),
			40,
			[]any{
				alSym("xor"),
				[]any{alSym("load"), alSym("i64"), alSym("pl"), 40},
				[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 40}},
			},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			alSym("pl"),
			48,
			[]any{
				alSym("xor"),
				[]any{alSym("load"), alSym("i64"), alSym("pl"), 48},
				[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 48}},
			},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			alSym("pl"),
			56,
			[]any{
				alSym("xor"),
				[]any{alSym("load"), alSym("i64"), alSym("pl"), 56},
				[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 56}},
			},
		},
		[]any{
			alSym("while"),
			[]any{alSym(">="), alSym("r"), 0},
			[]any{
				alSym("let*"),
				alCons([]any{alSym("ro"), alSym("i64"), []any{alSym("shl"), alSym("r"), 6}}, xaAirRtW1dAesPlaneBinds("q", 1, 0, nil)),
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					0,
					[]any{
						alSym("xor"),
						[]any{alSym("xor"), alSym("q7"), alSym("q5")},
						[]any{alSym("xor"), alSym("q2"), -1},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					8,
					[]any{alSym("xor"), []any{alSym("xor"), alSym("q0"), alSym("q6")}, alSym("q3")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					16,
					[]any{
						alSym("xor"),
						[]any{alSym("xor"), alSym("q1"), alSym("q7")},
						[]any{alSym("xor"), alSym("q4"), -1},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					24,
					[]any{alSym("xor"), []any{alSym("xor"), alSym("q2"), alSym("q0")}, alSym("q5")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					32,
					[]any{alSym("xor"), []any{alSym("xor"), alSym("q3"), alSym("q1")}, alSym("q6")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					40,
					[]any{alSym("xor"), []any{alSym("xor"), alSym("q4"), alSym("q2")}, alSym("q7")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					48,
					[]any{alSym("xor"), []any{alSym("xor"), alSym("q5"), alSym("q3")}, alSym("q0")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					56,
					[]any{alSym("xor"), []any{alSym("xor"), alSym("q6"), alSym("q4")}, alSym("q1")},
				},
				[]any{alSym("call-void"), "rt_w1d_aes_bp_sbox_planes", alSym("pl"), -1},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("s0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pl"), 0}},
						[]any{alSym("s1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pl"), 8}},
						[]any{alSym("s2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pl"), 16}},
						[]any{alSym("s3"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pl"), 24}},
						[]any{alSym("s4"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pl"), 32}},
						[]any{alSym("s5"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pl"), 40}},
						[]any{alSym("s6"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pl"), 48}},
						[]any{alSym("s7"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pl"), 56}},
						[]any{
							alSym("c0"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								[]any{
									alSym("xor"),
									[]any{alSym("xor"), alSym("s7"), alSym("s5")},
									[]any{alSym("xor"), alSym("s2"), -1},
								},
								[]any{alSym("load"), alSym("i64"), alSym("rkp"), alSym("ro")},
							},
						},
						[]any{
							alSym("c1"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								[]any{alSym("xor"), []any{alSym("xor"), alSym("s0"), alSym("s6")}, alSym("s3")},
								[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("ro"), 8}},
							},
						},
						[]any{
							alSym("c2"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								[]any{
									alSym("xor"),
									[]any{alSym("xor"), alSym("s1"), alSym("s7")},
									[]any{alSym("xor"), alSym("s4"), -1},
								},
								[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("ro"), 16}},
							},
						},
						[]any{
							alSym("c3"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								[]any{alSym("xor"), []any{alSym("xor"), alSym("s2"), alSym("s0")}, alSym("s5")},
								[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("ro"), 24}},
							},
						},
						[]any{
							alSym("c4"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								[]any{alSym("xor"), []any{alSym("xor"), alSym("s3"), alSym("s1")}, alSym("s6")},
								[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("ro"), 32}},
							},
						},
						[]any{
							alSym("c5"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								[]any{alSym("xor"), []any{alSym("xor"), alSym("s4"), alSym("s2")}, alSym("s7")},
								[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("ro"), 40}},
							},
						},
						[]any{
							alSym("c6"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								[]any{alSym("xor"), []any{alSym("xor"), alSym("s5"), alSym("s3")}, alSym("s0")},
								[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("ro"), 48}},
							},
						},
						[]any{
							alSym("c7"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								[]any{alSym("xor"), []any{alSym("xor"), alSym("s6"), alSym("s4")}, alSym("s1")},
								[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("ro"), 56}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("r"), 0},
						alCons(alSym("let*"), alCons(xaAppendFast(
							xaAirRtW1dAesPlaneBinds("d", 4, 0, nil),
							xaAppendFast(
								[]any{
									[]any{alSym("b0"), alSym("i64"), []any{alSym("xor"), alSym("c0"), alSym("d6")}},
									[]any{
										alSym("b1"),
										alSym("i64"),
										[]any{alSym("xor"), alSym("c1"), []any{alSym("xor"), alSym("d7"), alSym("d6")}},
									},
									[]any{
										alSym("b2"),
										alSym("i64"),
										[]any{alSym("xor"), alSym("c2"), []any{alSym("xor"), alSym("d0"), alSym("d7")}},
									},
									[]any{
										alSym("b3"),
										alSym("i64"),
										[]any{alSym("xor"), alSym("c3"), []any{alSym("xor"), alSym("d1"), alSym("d6")}},
									},
									[]any{
										alSym("b4"),
										alSym("i64"),
										[]any{
											alSym("xor"),
											alSym("c4"),
											[]any{alSym("xor"), []any{alSym("xor"), alSym("d2"), alSym("d7")}, alSym("d6")},
										},
									},
									[]any{
										alSym("b5"),
										alSym("i64"),
										[]any{alSym("xor"), alSym("c5"), []any{alSym("xor"), alSym("d3"), alSym("d7")}},
									},
									[]any{alSym("b6"), alSym("i64"), []any{alSym("xor"), alSym("c6"), alSym("d4")}},
									[]any{alSym("b7"), alSym("i64"), []any{alSym("xor"), alSym("c7"), alSym("d5")}},
								},
								xaAppendFast(
									xaAirRtW1dAesPlaneBinds("v", 3, 0, nil),
									[]any{
										[]any{alSym("t0"), alSym("i64"), []any{alSym("xor"), alSym("b0"), alSym("v0")}},
										[]any{alSym("t1"), alSym("i64"), []any{alSym("xor"), alSym("b1"), alSym("v1")}},
										[]any{alSym("t2"), alSym("i64"), []any{alSym("xor"), alSym("b2"), alSym("v2")}},
										[]any{alSym("t3"), alSym("i64"), []any{alSym("xor"), alSym("b3"), alSym("v3")}},
										[]any{alSym("t4"), alSym("i64"), []any{alSym("xor"), alSym("b4"), alSym("v4")}},
										[]any{alSym("t5"), alSym("i64"), []any{alSym("xor"), alSym("b5"), alSym("v5")}},
										[]any{alSym("t6"), alSym("i64"), []any{alSym("xor"), alSym("b6"), alSym("v6")}},
										[]any{alSym("t7"), alSym("i64"), []any{alSym("xor"), alSym("b7"), alSym("v7")}},
									},
								),
							),
						), xaAirRtW1dAesMcStores(nil, 0, nil))),
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), alSym("pl"), 0, alSym("c0")},
							[]any{alSym("store"), alSym("i64"), alSym("pl"), 8, alSym("c1")},
							[]any{alSym("store"), alSym("i64"), alSym("pl"), 16, alSym("c2")},
							[]any{alSym("store"), alSym("i64"), alSym("pl"), 24, alSym("c3")},
							[]any{alSym("store"), alSym("i64"), alSym("pl"), 32, alSym("c4")},
							[]any{alSym("store"), alSym("i64"), alSym("pl"), 40, alSym("c5")},
							[]any{alSym("store"), alSym("i64"), alSym("pl"), 48, alSym("c6")},
							[]any{alSym("store"), alSym("i64"), alSym("pl"), 56, alSym("c7")},
						},
					},
				},
			},
			[]any{alSym("set!"), alSym("r"), []any{alSym("-"), alSym("r"), 1}},
		},
	}}
}

// Portable constant-time bitsliced AES-128/256 inverse block cipher and ECB builtins.
// local
func xaAirRtW1dAesBlkSw() any {
	return alCons(xaAirRtW1dAesDecPlanesRoutine(), []any{
		[]any{
			alSym("routine"),
			"rt_w1d_aes_dec_sw",
			[]any{
				[]any{alSym("rk"), alSym("ptr")},
				[]any{alSym("$x7"), alSym("nr"), alSym("inp"), alSym("outp")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("rkp"), alSym("ptr"), []any{alSym("alloca"), 960}},
					[]any{alSym("pl"), alSym("ptr"), []any{alSym("alloca"), 64}},
				},
				[]any{alSym("call-void"), "rt_w1d_aes_pack_rk", alSym("rk"), alSym("nr"), alSym("rkp")},
				[]any{alSym("call-void"), "rt_w1d_aes_pack1", alSym("inp"), alSym("pl"), 0},
				[]any{alSym("call-void"), "rt_w1d_aes_dec_planes", alSym("rkp"), alSym("nr"), alSym("pl")},
				[]any{alSym("call-void"), "rt_w1d_aes_unpack1", alSym("pl"), 0, alSym("outp")},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("pl"), 64},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rkp"), 960},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_ecb_dec_sw_run",
			[]any{[]any{alSym("$x7"), alSym("kp"), alSym("nr"), alSym("bp"), alSym("op")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("rk"), alSym("ptr"), []any{alSym("alloca"), 240}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("nr"), 14},
					[]any{alSym("call-void"), "rt_w1d_aes256_expand_sw", alSym("kp"), alSym("rk")},
					[]any{alSym("call-void"), "rt_w1d_aes128_expand_sw", alSym("kp"), alSym("rk")},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_aes_dec_sw",
					alSym("rk"),
					alSym("nr"),
					alSym("bp"),
					alSym("op"),
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rk"), 240},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_ecb_op",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("blk"), alSym("val")},
				[]any{alSym("$x7"), alSym("klen"), alSym("isdec")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wk"),
					[]any{alSym("val->i64"), alSym("key")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("blk")},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 2},
					},
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("$x6"), []any{alSym("-"), alSym("wk"), 2}, 8}, alSym("klen")},
					[]any{
						alSym("$x13"),
						alSym("isdec"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("klen"), 32},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes256_ecb_bad_key"}},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_key"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("klen"), 32},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes256_dec_bad_key"}},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes128_dec_bad_key"}},
						},
					},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("$x6"), []any{alSym("-"), alSym("wb"), 2}, 8}, 16},
					[]any{
						alSym("$x13"),
						alSym("isdec"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("klen"), 32},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes256_ecb_bad_blk"}},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aead_bad_blk"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("klen"), 32},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes256_dec_bad_blk"}},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes128_dec_bad_blk"}},
						},
					},
					[]any{alSym("ret"), []any{nil}},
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
							alSym("$x2"),
							alSym("kp"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
							alSym("bp"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("blk")}, 2}, 16},
							alSym("op"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
							alSym("nr"),
							[]any{alSym("if"), []any{alSym("=="), alSym("klen"), 32}, 14, 10},
							alSym("fl"),
							[]any{alSym("call"), "rt_w1d_aead_hw_flags"},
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
								alSym("kp"),
								8,
								alSym("bp"),
								16,
								alSym("op"),
								24,
								alSym("nr"),
								32,
								alSym("isdec"),
							},
							[]any{alSym("call"), "rt_aead_aes_ecb_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("$x12"),
								alSym("isdec"),
								[]any{
									alSym("call-void"),
									"rt_w1d_aes_ecb_dec_sw_run",
									alSym("kp"),
									alSym("nr"),
									alSym("bp"),
									alSym("op"),
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_aes_ecb_enc_sw_run",
									alSym("kp"),
									alSym("nr"),
									alSym("bp"),
									alSym("op"),
								},
							},
							[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes256_ecb_block",
			[]any{[]any{alSym("key"), alSym("val")}, []any{alSym("blk"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_w1d_aes_ecb_op", alSym("key"), alSym("blk"), 32, 0},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes128_ecb_decrypt_block",
			[]any{[]any{alSym("key"), alSym("val")}, []any{alSym("blk"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_w1d_aes_ecb_op", alSym("key"), alSym("blk"), 16, 1},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes256_ecb_decrypt_block",
			[]any{[]any{alSym("key"), alSym("val")}, []any{alSym("blk"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_w1d_aes_ecb_op", alSym("key"), alSym("blk"), 32, 1},
		},
	})
}

// AES-128 CBC-MAC and AES-128 CTR32BE runtime builtins (`bytes-aes128-cbc-mac`, `bytes-aes128-ctr32be`).
// local
func xaAirRtW1dAesModeBuiltins() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_aes_cbcmac_sw_run",
			[]any{[]any{alSym("$x7"), alSym("kp"), alSym("bp"), alSym("blen"), alSym("op")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("optr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("op")}},
					[]any{alSym("rk"), alSym("ptr"), []any{alSym("alloca"), 176}},
					[]any{alSym("rkp"), alSym("ptr"), []any{alSym("alloca"), 704}},
					[]any{alSym("pl"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("pos"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_w1d_aes128_expand_sw", alSym("kp"), alSym("rk")},
				[]any{alSym("call-void"), "rt_w1d_aes_pack_rk", alSym("rk"), 10, alSym("rkp")},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("blen")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), alSym("pos")}},
							},
						},
						[]any{
							alSym("$x3"),
							alSym("tmp"),
							0,
							[]any{
								alSym("xor"),
								[]any{alSym("load"), alSym("i64"), alSym("optr"), 0},
								[]any{alSym("load"), alSym("i64"), alSym("cur"), 0},
							},
							8,
							[]any{
								alSym("xor"),
								[]any{alSym("load"), alSym("i64"), alSym("optr"), 8},
								[]any{alSym("load"), alSym("i64"), alSym("cur"), 8},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_aes_pack1",
							[]any{alSym("ptr->i64"), alSym("tmp")},
							alSym("pl"),
							0,
						},
						[]any{alSym("call-void"), "rt_w1d_aes_enc_planes", alSym("rkp"), 10, alSym("pl")},
						[]any{alSym("call-void"), "rt_w1d_aes_unpack1", alSym("pl"), 0, alSym("op")},
					},
					[]any{alSym("$x23"), alSym("pos"), 16},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("tmp"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("pl"), 64},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rkp"), 704},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rk"), 176},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_aes_ctr_sw_run",
			[]any{[]any{alSym("$x7"), alSym("kp"), alSym("ivp"), alSym("dp"), alSym("dlen"), alSym("op")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("rk"), alSym("ptr"), []any{alSym("alloca"), 176}},
					[]any{alSym("rkp"), alSym("ptr"), []any{alSym("alloca"), 704}},
					[]any{alSym("pl"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("ctr"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("ks"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("pos"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_w1d_aes128_expand_sw", alSym("kp"), alSym("rk")},
				[]any{alSym("call-void"), "rt_w1d_aes_pack_rk", alSym("rk"), 10, alSym("rkp")},
				[]any{alSym("memcpy"), alSym("ctr"), []any{alSym("i64->ptr"), alSym("ivp")}, 16},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("dlen")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("rem"),
							[]any{alSym("-"), alSym("dlen"), alSym("pos")},
							alSym("nb0"),
							[]any{alSym("shr"), []any{alSym("+"), alSym("rem"), 15}, 4},
							alSym("nb"),
							[]any{alSym("if"), []any{alSym(">"), alSym("nb0"), 4}, 4, alSym("nb0")},
							alSym("l"),
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("l"), alSym("nb")},
							[]any{
								alSym("call-void"),
								"rt_w1d_aes_pack1",
								[]any{alSym("ptr->i64"), alSym("ctr")},
								alSym("pl"),
								[]any{alSym("shl"), alSym("l"), 4},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("ctr"),
								12,
								[]any{
									alSym("bswap32"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("+"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("bswap32"), []any{alSym("load"), alSym("i32"), alSym("ctr"), 12}},
											},
											1,
										},
									},
								},
							},
							[]any{alSym("$x23"), alSym("l"), 1},
						},
						[]any{alSym("call-void"), "rt_w1d_aes_enc_planes", alSym("rkp"), 10, alSym("pl")},
						[]any{alSym("set!"), alSym("l"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("l"), alSym("nb")},
							[]any{
								alSym("call-void"),
								"rt_w1d_aes_unpack1",
								alSym("pl"),
								[]any{alSym("shl"), alSym("l"), 4},
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("ks")}, []any{alSym("shl"), alSym("l"), 4}},
							},
							[]any{alSym("$x23"), alSym("l"), 1},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("chunk"),
								[]any{alSym("if"), []any{alSym(">="), alSym("rem"), 64}, 64, alSym("rem")},
								alSym("j"),
								0,
							},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("j"), 8}, alSym("chunk")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), alSym("op"), []any{alSym("+"), alSym("pos"), alSym("j")}},
									},
									0,
									[]any{
										alSym("xor"),
										[]any{
											alSym("$x6"),
											[]any{alSym("+"), alSym("dp"), []any{alSym("+"), alSym("pos"), alSym("j")}},
											0,
										},
										[]any{alSym("load"), alSym("i64"), alSym("ks"), alSym("j")},
									},
								},
								[]any{alSym("$x23"), alSym("j"), 8},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("j"), alSym("chunk")},
								[]any{
									alSym("$x4"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), alSym("op"), []any{alSym("+"), alSym("pos"), alSym("j")}},
									},
									0,
									[]any{
										alSym("xor"),
										[]any{
											alSym("$x5"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), alSym("dp"), []any{alSym("+"), alSym("pos"), alSym("j")}},
											},
											0,
										},
										[]any{alSym("$x5"), alSym("ks"), alSym("j")},
									},
								},
								[]any{alSym("$x23"), alSym("j"), 1},
							},
							[]any{alSym("$x23"), alSym("pos"), alSym("chunk")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("ctr"), 16},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("ks"), 64},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("pl"), 64},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rkp"), 704},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rk"), 176},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes128_cbc_mac",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("iv"), alSym("val")},
				[]any{alSym("blks"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wk"),
					[]any{alSym("val->i64"), alSym("key")},
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("iv")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("blks")},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 2},
							[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 2},
						},
					},
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("$x6"), []any{alSym("-"), alSym("wk"), 2}, 8}, 16},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes128_cbc_bad_key"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("ilen"),
						[]any{alSym("$x6"), []any{alSym("-"), alSym("wi"), 2}, 8},
						alSym("blen"),
						[]any{alSym("$x6"), []any{alSym("-"), alSym("wb"), 2}, 8},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), alSym("ilen"), 16},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes128_cbc_bad_iv"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), []any{alSym("and"), alSym("blen"), 15}, 0},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes128_cbc_bad_blks"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("nblks"), []any{alSym("shr"), alSym("blen"), 4}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), 1, alSym("nblks")}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 16}},
								[]any{
									alSym("$x2"),
									alSym("kp"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
									alSym("ivp"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("iv")}, 2}, 16},
									alSym("bp"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("blks")}, 2}, 16},
									alSym("op"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
									alSym("fl"),
									[]any{alSym("call"), "rt_w1d_aead_hw_flags"},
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
										alSym("kp"),
										8,
										alSym("ivp"),
										16,
										alSym("bp"),
										24,
										alSym("nblks"),
										32,
										alSym("op"),
									},
									[]any{alSym("call"), "rt_aead_aes128_cbcmac_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), alSym("op")},
										[]any{alSym("i64->ptr"), alSym("ivp")},
										16,
									},
									[]any{
										alSym("$x11"),
										[]any{alSym(">"), alSym("nblks"), 0},
										[]any{
											alSym("call-void"),
											"rt_w1d_aes_cbcmac_sw_run",
											alSym("kp"),
											alSym("bp"),
											alSym("blen"),
											alSym("op"),
										},
										[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
									},
								},
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes128_ctr32be",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("iv"), alSym("val")},
				[]any{alSym("data"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wk"),
					[]any{alSym("val->i64"), alSym("key")},
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("iv")},
					alSym("wd"),
					[]any{alSym("val->i64"), alSym("data")},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 2},
							[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 2},
						},
					},
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("$x6"), []any{alSym("-"), alSym("wk"), 2}, 8}, 16},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes128_ctr_bad_key"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("$x6"), []any{alSym("-"), alSym("wi"), 2}, 8}, 16},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_aes128_ctr_bad_iv"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("dlen"), []any{alSym("$x6"), []any{alSym("-"), alSym("wd"), 2}, 8}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("dlen"), 4}},
						},
					},
					[]any{
						alSym("$x14"),
						[]any{alSym("=="), alSym("dlen"), 0},
						[]any{alSym("call"), "rt_str_alloc", 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("dlen")}},
							[]any{
								alSym("$x2"),
								alSym("kp"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
								alSym("ivp"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("iv")}, 2}, 16},
								alSym("dp"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("data")}, 2}, 16},
								alSym("op"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
								alSym("fl"),
								[]any{alSym("call"), "rt_w1d_aead_hw_flags"},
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
									alSym("kp"),
									8,
									alSym("ivp"),
									16,
									alSym("dp"),
									24,
									alSym("dlen"),
									32,
									alSym("op"),
								},
								[]any{alSym("call"), "rt_aead_aes128_ctr_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_w1d_aes_ctr_sw_run",
									alSym("kp"),
									alSym("ivp"),
									alSym("dp"),
									alSym("dlen"),
									alSym("op"),
								},
								[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
							},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
	}
}

// Readable lazy Alien-S v2 specs (part 1: error trap, AES block helper, feed, and CBC-MAC core) for AES-128-CCM*.
// local
func xaAirRtW1dAesCcmCoreSpecs() any {
	return []any{
		[]any{
			"rt_w1d_ccm_bad",
			nil,
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			"(routine \"rt_w1d_ccm_bad\" () -> (val) (attrs noguard noreturn)\n        (call-void \"rt_fatal_str\" (data \"rt_d_aes128_ccm_bad\")) (ret (nil)))",
		},
		[]any{
			"rt_w1d_ccm_aes",
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("ivp"), alSym("i64")},
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("fl"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_ccm_aes\" ((kp i64) (ivp i64) (dp i64) (n i64) (op i64) (fl i64)) -> () (attrs noguard)\n        (if (<= n 0) (ret))\n        (if (!= (and fl 256) 0)\n          (if (!= (and fl 2) 0)\n            (let ((ctx ptr (alloca 40)))\n              (store i64 ctx 0 kp) (store i64 ctx 8 ivp) (store i64 ctx 16 dp) (store i64 ctx 24 n) (store i64 ctx 32 ivp)\n              (call \"rt_aead_aes128_cbcmac_hw\" (ptr->i64 ctx)))\n            (call-void \"rt_w1d_aes_cbcmac_sw_run\" kp dp (shl n 4) ivp))\n          (if (!= (and fl 2) 0)\n            (let ((ctx ptr (alloca 40)))\n              (store i64 ctx 0 kp) (store i64 ctx 8 ivp) (store i64 ctx 16 dp) (store i64 ctx 24 n) (store i64 ctx 32 op)\n              (call \"rt_aead_aes128_ctr_hw\" (ptr->i64 ctx)))\n            (call-void \"rt_w1d_aes_ctr_sw_run\" kp ivp dp n op))))",
		},
		[]any{
			"rt_w1d_ccm_feed",
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("out16"), alSym("i64")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
				[]any{alSym("fl"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_ccm_feed\" ((kp i64) (out16 i64) (bp i64) (len i64) (fl i64)) -> () (attrs noguard)\n        (let* ((nf i64 (shr len 4)) (tl i64 (and len 15)) (mfl i64 (or fl 256)))\n          (if (> nf 0) (call-void \"rt_w1d_ccm_aes\" kp out16 bp nf 0 mfl))\n          (if (> tl 0)\n            (let ((buf ptr (alloca 16)))\n              (store i64 buf 0 0) (store i64 buf 8 0)\n              (memcpy buf (i64->ptr (+ bp (shl nf 4))) tl)\n              (call-void \"rt_w1d_ccm_aes\" kp out16 (ptr->i64 buf) 1 0 mfl)\n              (call-void \"rt_w1d_aead_zero_buf\" buf 16)))))",
		},
		[]any{
			"rt_w1d_ccm_mac",
			[]any{
				[]any{alSym("args"), alSym("ptr")},
				[]any{alSym("out16"), alSym("i64")},
				[]any{alSym("fl"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_ccm_mac\" ((args ptr) (out16 i64) (fl i64)) -> () (attrs noguard)\n        (let* ((kp i64 (load i64 args 0)) (np i64 (load i64 args 8)) (nlen i64 (load i64 args 16))\n               (ap i64 (load i64 args 24)) (alen i64 (load i64 args 32))\n               (pp i64 (load i64 args 40)) (plen i64 (load i64 args 48)) (tlen i64 (load i64 args 56))\n               (lval i64 (- 15 nlen)) (k i64 0) (mfl i64 (or fl 256))\n               (buf ptr (alloca 16)) (bi i64 (ptr->i64 buf)))\n          (store i64 (i64->ptr out16) 0 0) (store i64 (i64->ptr out16) 8 0)\n          (store i64 buf 0 0) (store i64 buf 8 0)\n          (store i8 buf 0 (trunc i8 (or (if (> alen 0) 64 0) (or (shl (shr (- tlen 2) 1) 3) (- lval 1)))))\n          (memcpy (ptr+ buf 1) (i64->ptr np) nlen)\n          (while (< k lval)\n            (store i8 buf (- 15 k) (trunc i8 (and (shr plen (shl k 3)) 255)))\n            (set! k (+ k 1)))\n          (call-void \"rt_w1d_ccm_aes\" kp out16 bi 1 0 mfl)\n          (if (> alen 0)\n            (let* ((hlen i64 (if (< alen 65280) 2 (if (< alen 4294967296) 6 10)))\n                   (take i64 (if (< (- 16 hlen) alen) (- 16 hlen) alen)))\n              (store i64 buf 0 0) (store i64 buf 8 0)\n              (if (== hlen 2)\n                (progn\n                  (store i8 buf 0 (trunc i8 (and (shr alen 8) 255)))\n                  (store i8 buf 1 (trunc i8 (and alen 255))))\n                (if (== hlen 6)\n                  (progn\n                    (store i8 buf 0 (trunc i8 255)) (store i8 buf 1 (trunc i8 254))\n                    (store i32 buf 2 (bswap32 (trunc i32 alen))))\n                  (progn\n                    (store i8 buf 0 (trunc i8 255)) (store i8 buf 1 (trunc i8 255))\n                    (store i64 buf 2 (bswap64 alen)))))\n              (memcpy (ptr+ buf hlen) (i64->ptr ap) take)\n              (call-void \"rt_w1d_ccm_aes\" kp out16 bi 1 0 mfl)\n              (if (> alen take) (call-void \"rt_w1d_ccm_feed\" kp out16 (+ ap take) (- alen take) fl))))\n          (call-void \"rt_w1d_ccm_feed\" kp out16 pp plen fl)\n          (call-void \"rt_w1d_aead_zero_buf\" buf 16)))",
		},
	}
}

// Readable lazy Alien-S v2 specs (part 2: fused x86-64 / portable driver and builtin entry) for AES-128-CCM*.
// local
func xaAirRtW1dAesCcmRunSpecs() any {
	return []any{
		[]any{
			"rt_w1d_ccm_mask_out",
			[]any{
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("plen"), alSym("i64")},
				[]any{alSym("ok"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_ccm_mask_out\" ((op i64) (plen i64) (ok i64)) -> () (attrs noguard)\n        (let* ((mask i64 (- 0 ok)) (n8 i64 (and plen -8)) (i i64 0))\n          (while (< i n8)\n            (let ((p ptr (i64->ptr (+ op i))))\n              (store i64 p 0 (and (load i64 p 0) mask)))\n            (set! i (+ i 8)))\n          (while (< i plen)\n            (let ((p ptr (i64->ptr (+ op i))))\n              (store i8 p 0 (trunc i8 (and (zext i64 (load i8 p 0)) mask))))\n            (set! i (+ i 1)))))",
		},
		[]any{
			"rt_w1d_ccm_run",
			[]any{
				[]any{alSym("args"), alSym("ptr")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("is_open"), alSym("i64")},
			},
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_ccm_run\" ((args ptr) (op i64) (is_open i64)) -> (i64) (attrs noguard)\n        (let* ((f0 i64 (load-acq i64 (i64->ptr (val->i64 (data \"rt_d_aead_hw_flags\"))) 0))\n               (fl i64 (and (if (!= f0 0) f0 (call \"rt_w1d_aead_hw_flags\")) 2))\n               (kp i64 (load i64 args 0)) (np i64 (load i64 args 8)) (nlen i64 (load i64 args 16))\n               (ap i64 (load i64 args 24)) (alen i64 (load i64 args 32))\n               (pp i64 (load i64 args 40)) (plen i64 (load i64 args 48)) (tlen i64 (load i64 args 56))\n               (lval i64 (- 15 nlen)) (ok i64 1)\n               (st ptr (alloca 48)) (a0 ptr st) (tm ptr (ptr+ st 16)) (s0 ptr (ptr+ st 32)))\n          (store i64 a0 0 0) (store i64 a0 8 0)\n          (store i8 a0 0 (trunc i8 (- lval 1)))\n          (memcpy (ptr+ a0 1) (i64->ptr np) nlen)\n          (impl\n            (x86-64\n              (if (and (!= (and fl 2) 0) (> tlen 0) (<= alen 240))\n                (let* ((hdr ptr (alloca 272)) (ctx ptr (alloca 72))\n                       (bpos i64 (if (> alen 0) (and (+ (+ 18 alen) 15) -16) 16)))\n                  (store i8 hdr 0 (trunc i8 (or (if (> alen 0) 64 0) (or (shl (shr (- tlen 2) 1) 3) (- lval 1)))))\n                  (memcpy (ptr+ hdr 1) (i64->ptr np) nlen)\n                  (let ((k i64 0))\n                    (while (< k lval)\n                      (store i8 hdr (- 15 k) (trunc i8 (and (shr plen (shl k 3)) 255)))\n                      (set! k (+ k 1))))\n                  (if (> alen 0)\n                    (progn\n                      (store i8 hdr 16 (trunc i8 (and (shr alen 8) 255)))\n                      (store i8 hdr 17 (trunc i8 (and alen 255)))\n                      (memcpy (ptr+ hdr 18) (i64->ptr ap) alen)\n                      (let ((pa i64 (- bpos (+ 18 alen))))\n                        (if (> pa 0) (memset (ptr+ hdr (+ 18 alen)) (trunc i8 0) pa)))))\n                  (store i64 ctx 0 kp) (store i64 ctx 8 (ptr->i64 a0)) (store i64 ctx 16 (ptr->i64 hdr))\n                  (store i64 ctx 24 (if (== is_open 0) -1 -2)) (store i64 ctx 32 (shr bpos 4))\n                  (store i64 ctx 40 pp) (store i64 ctx 48 plen) (store i64 ctx 56 op) (store i64 ctx 64 (ptr->i64 tm))\n                  (call \"rt_aead_aes128_cbcmac_hw\" (ptr->i64 ctx))\n                  (if (== is_open 0)\n                    (memcpy (i64->ptr (+ op plen)) tm tlen)\n                    (let ((diff i64 0) (i i64 0))\n                      (if (== tlen 8)\n                        (set! diff (xor (load i64 tm 0) (load i64 (i64->ptr (+ pp plen)) 0)))\n                        (while (< i tlen)\n                          (set! diff (or diff (xor (zext i64 (load i8 tm i))\n                                                   (zext i64 (load i8 (i64->ptr (+ pp (+ plen i))) 0)))))\n                          (set! i (+ i 1))))\n                      (set! ok (select (== diff 0) 1 0))\n                      (call-void \"rt_w1d_ccm_mask_out\" op plen ok)))\n                  (call-void \"rt_w1d_aead_zero_buf\" hdr bpos)\n                  (call-void \"rt_w1d_aead_zero_buf\" st 32)\n                  (ret ok))))\n            (portable (progn)))\n          (if (== tlen 0)\n            (progn\n              (store i8 a0 15 (trunc i8 1))\n              (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl))\n            (progn\n              (store i64 s0 0 0) (store i64 s0 8 0)\n              (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) (ptr->i64 s0) 16 (ptr->i64 s0) fl)\n              (store i8 a0 15 (trunc i8 1))\n              (if (== is_open 0)\n                (progn\n                  (call-void \"rt_w1d_ccm_mac\" args (ptr->i64 tm) fl)\n                  (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl)\n                  (let ((i i64 0))\n                    (while (< i tlen)\n                      (store i8 (i64->ptr (+ op (+ plen i))) 0\n                        (trunc i8 (xor (zext i64 (load i8 tm i)) (zext i64 (load i8 s0 i)))))\n                      (set! i (+ i 1)))))\n                (progn\n                  (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl)\n                  (store i64 args 40 op)\n                  (call-void \"rt_w1d_ccm_mac\" args (ptr->i64 tm) fl)\n                  (let ((diff i64 0) (i i64 0))\n                    (while (< i tlen)\n                      (set! diff (or diff (xor (xor (zext i64 (load i8 tm i)) (zext i64 (load i8 s0 i)))\n                                               (zext i64 (load i8 (i64->ptr (+ pp (+ plen i))) 0)))))\n                      (set! i (+ i 1)))\n                    (set! ok (select (== diff 0) 1 0))\n                    (call-void \"rt_w1d_ccm_mask_out\" op plen ok))))))\n          (call-void \"rt_w1d_aead_zero_buf\" st 48)\n          (if (== (and fl 2) 0) (call-void \"rt_w1d_aes_scrub_stack\"))\n          (ret ok)))",
		},
		[]any{
			"rt_w1d_ccm_entry",
			[]any{
				[]any{alSym("is_open"), alSym("i64")},
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("data"), alSym("val")},
				[]any{alSym("tlenv"), alSym("val")},
			},
			[]any{alSym("val")},
			nil,
			"(routine \"rt_w1d_ccm_entry\" ((is_open i64) (key val) (nonce val) (aad val) (data val) (tlenv val)) -> (val)\n        (let ((wk i64 (val->i64 key)) (wn i64 (val->i64 nonce)) (wa i64 (val->i64 aad))\n              (wd i64 (val->i64 data)) (wt i64 (val->i64 tlenv)))\n          (if (or (!= (and wk 7) 2) (or (!= (and wn 7) 2) (or (!= (and wa 7) 2) (!= (and wd 7) 2))))\n            (tailcall \"rt_w1d_err_not_str_val\"))\n          (if (!= (and wt 7) 0) (tailcall \"rt_w1d_err_not_num_val\"))\n          (let* ((ok i64 (- wk 2)) (on i64 (- wn 2)) (oa i64 (- wa 2)) (od i64 (- wd 2))\n                 (klen i64 (load i64 (i64->ptr ok) 8)) (nlen i64 (load i64 (i64->ptr on) 8))\n                 (alen i64 (load i64 (i64->ptr oa) 8)) (dlen i64 (load i64 (i64->ptr od) 8)) (tlen i64 (sar wt 3)))\n            (if (or (!= klen 16) (< nlen 7) (> nlen 13)\n                    (and (!= tlen 0) (or (< tlen 4) (> tlen 16) (!= (and tlen 1) 0))))\n              (tailcall \"rt_w1d_ccm_bad\"))\n            (if (and (!= is_open 0) (< dlen tlen)) (ret (nil)))\n            (let* ((plen i64 (if (== is_open 0) dlen (- dlen tlen)))\n                   (lval i64 (- 15 nlen))\n                   (out_len i64 (if (== is_open 0) (+ plen tlen) plen)))\n              (if (or (< plen 0) (> plen (- 268435456 tlen))\n                      (and (== lval 2) (>= plen 65536))\n                      (and (== lval 3) (>= plen 16777216)))\n                (tailcall \"rt_w1d_ccm_bad\"))\n              (let* ((totb i64 (and (+ out_len 24) -8)) (hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 totb))\n                     (fast i64 (select (or (> out_len 256) (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0)\n                                           (u< nxt hp0) (u> nxt lim)) 0 1)))\n                (let ((out val (nil)))\n                  (if (!= fast 0)\n                    (progn\n                      (hp-set nxt)\n                      (store i64 (i64->ptr hp0) 0 (or (shl totb 8) 16))\n                      (store i64 (i64->ptr hp0) 8 out_len)\n                      (store i64 (i64->ptr hp0) (- totb 8) 0)\n                      (set! out (i64->val (or hp0 2))))\n                    (progn\n                      (if (== (tc-load sandbox) 2)\n                        (call-void \"rt_w1d_sb_charge\" (+ 3 (shr (+ alen (shl plen 1)) 4))))\n                      (set! out (call \"rt_str_alloc_any\" out_len))))\n                  (let* ((args ptr (alloca 64))\n                         (ok2 i64 (- (val->i64 key) 2)) (on2 i64 (- (val->i64 nonce) 2))\n                         (oa2 i64 (- (val->i64 aad) 2)) (od2 i64 (- (val->i64 data) 2)) (oo i64 (- (val->i64 out) 2)))\n                    (store i64 args 0 (+ ok2 16)) (store i64 args 8 (+ on2 16)) (store i64 args 16 nlen)\n                    (store i64 args 24 (+ oa2 16)) (store i64 args 32 alen)\n                    (store i64 args 40 (+ od2 16)) (store i64 args 48 plen) (store i64 args 56 tlen)\n                    (let ((rc i64 (call \"rt_w1d_ccm_run\" args (+ oo 16) is_open)))\n                      (ret (i64->val (select (== rc 1) (val->i64 out) 7)))))))))))",
		},
	}
}

// Thin builtin entry wrappers for `bytes-aes128-ccm-star-{seal,open}` forwarding to `rt_w1d_ccm_entry`.
// local
func xaAirRtW1dAesCcmEntries() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes128_ccm_star_seal",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("pt"), alSym("val")},
				[]any{alSym("tlen"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("tailcall"),
				"rt_w1d_ccm_entry",
				0,
				alSym("key"),
				alSym("nonce"),
				alSym("aad"),
				alSym("pt"),
				alSym("tlen"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_aes128_ccm_star_open",
			[]any{
				[]any{alSym("key"), alSym("val")},
				[]any{alSym("nonce"), alSym("val")},
				[]any{alSym("aad"), alSym("val")},
				[]any{alSym("ct"), alSym("val")},
				[]any{alSym("tlen"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("tailcall"),
				"rt_w1d_ccm_entry",
				1,
				alSym("key"),
				alSym("nonce"),
				alSym("aad"),
				alSym("ct"),
				alSym("tlen"),
			},
		},
	}
}

// Readable lazy Alien-S v2 specs (part 1): original 4-bit op 16 `rt_w1d_ecc_p256_vmul`, field dispatch `rt_w1d_p256_op`,
// and dedicated op 27 `rt_w1d_p256_inv` (x86-64 half-delta safegcd or portable 12-mul addition chain).
// local
func xaAirRtW1dEccVmul4InvSpecs() any {
	return []any{
		[]any{
			"rt_w1d_ecc_p256_vmul",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_ecc_p256_vmul\" ((sb i64) (kp i64) (hw i64)) -> () (attrs noguard)\n        (let* ((k ptr (i64->ptr kp))\n               (k0 i64 (load i64 k 0)) (k1 i64 (load i64 k 8)) (k2 i64 (load i64 k 16))\n               (k3 i64 (load i64 k 24)) (k4 i64 (load i64 k 32))\n               (w0 i64 (or k0 (shl k1 52))) (w1 i64 (or (shr k1 12) (shl k2 40)))\n               (w2 i64 (or (shr k2 24) (shl k3 28))) (w3 i64 (or (shr k3 36) (shl k4 16)))\n               (qt ptr (alloca 512)) (qti i64 (ptr->i64 qt)) (u ptr (alloca 32))\n               (z0 ptr (alloca 32)) (ny ptr (alloca 32))\n               (z0i i64 (ptr->i64 z0)) (nyi i64 (ptr->i64 ny)) (m i64 0))\n          (while (< m 8)\n            (memcpy (ptr+ qt (shl m 6)) (i64->ptr (+ (+ sb 800) (* m 96))) 64)\n            (set! m (+ m 1)))\n          (store i64 u 0 (or (shr w0 1) (shl w1 63)))\n          (store i64 u 8 (or (shr w1 1) (shl w2 63)))\n          (store i64 u 16 (or (shr w2 1) (shl w3 63)))\n          (store i64 u 24 (shr w3 1))\n          (memset z0 (trunc i8 0) 32)\n          (let ((idx63 i64 (and (shr (load i64 u 24) 60) 7)))\n            (if (!= hw 0)\n              (call-void \"rt_ecc_lookup_hw\" sb qti 2 8 idx63)\n              (call-void \"rt_w1d_ecc_lookup\" sb qti 8 8 idx63))\n            (memcpy (i64->ptr (+ sb 64)) (i64->ptr (+ sb 672)) 32))\n          (let ((j i64 62))\n            (while (>= j 1)\n              (let* ((wj i64 (load i64 u (shl (shr j 4) 3)))\n                     (vj i64 (and (shr wj (shl (and j 15) 2)) 15))\n                     (neg i64 (xor (shr vj 3) 1))\n                     (idx i64 (and (xor vj (- 0 neg)) 7)))\n                (if (!= hw 0)\n                  (progn\n                    (call-void \"rt_p256_dbl_hw\" sb 4)\n                    (call-void \"rt_ecc_lookup_hw\" (+ sb 96) qti 2 8 idx)\n                    (call-void \"rt_p256_madd_hw\" sb (+ sb 96) neg (+ sb 320)))\n                  (progn\n                    (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 4)\n                    (call-void \"rt_w1d_ecc_lookup\" (+ sb 96) qti 8 8 idx)\n                    (call-void \"rt_w1d_ecc_p256_madd_sw\" sb (+ sb 96) neg (+ sb 320)))))\n              (set! j (- j 1))))\n          (let* ((v0 i64 (and (load i64 u 0) 15)) (neg0 i64 (xor (shr v0 3) 1))\n                 (idx0 i64 (and (xor v0 (- 0 neg0)) 7)))\n            (if (!= hw 0)\n              (progn\n                (call-void \"rt_p256_dbl_hw\" sb 4)\n                (call-void \"rt_ecc_lookup_hw\" (+ sb 192) qti 2 8 idx0)\n                (call-void \"rt_p256_sub_hw\" nyi z0i (+ sb 224)))\n              (progn\n                (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 4)\n                (call-void \"rt_w1d_ecc_lookup\" (+ sb 192) qti 8 8 idx0)\n                (call-void \"rt_w1d_ecc_sub\" nyi z0i (+ sb 224) 1)))\n            (call-void \"rt_w1d_ecc_cmov\" (+ sb 224) nyi 4 (- 0 neg0))\n            (memcpy (i64->ptr (+ sb 256)) (i64->ptr (+ sb 672)) 32))\n          (call-void \"rt_w1d_aead_zero_buf\" qt 512)\n          (call-void \"rt_w1d_aead_zero_buf\" u 32)\n          (call-void \"rt_w1d_aead_zero_buf\" ny 32)))",
		},
		[]any{
			"rt_w1d_p256_op",
			[]any{
				[]any{alSym("k"), alSym("i64")},
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("a"), alSym("i64")},
				[]any{alSym("b"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
				[]any{alSym("tp"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_p256_op\" ((k i64) (d i64) (a i64) (b i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (if (== k 0)\n          (if (!= hw 0) (call-void \"rt_p256_mont_mul_hw\" d a b) (call-void \"rt_w1d_ecc_mul\" d a b 1 tp))\n          (if (== k 1)\n            (if (!= hw 0) (call-void \"rt_p256_mont_sq_hw\" d a b) (call-void \"rt_w1d_ecc_sqr\" d a b 1 tp))\n            (if (== k 2)\n              (if (!= hw 0) (call-void \"rt_p256_add_hw\" d a b) (call-void \"rt_w1d_ecc_add\" d a b 1))\n              (if (!= hw 0) (call-void \"rt_p256_sub_hw\" d a b) (call-void \"rt_w1d_ecc_sub\" d a b 1))))))",
		},
		[]any{
			"rt_w1d_p256_inv",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
				[]any{alSym("tp"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_p256_inv\" ((dp i64) (ap i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (if (!= hw 0) (progn (call-void \"rt_p256_mont_sq_hw\" dp ap 0) (ret)))\n        (let* ((t ptr (alloca 192))\n               (i0 i64 (ptr->i64 t)) (i1 i64 (+ i0 32)) (i2 i64 (+ i0 64))\n               (i3 i64 (+ i0 96)) (i4 i64 (+ i0 128)) (ai i64 (+ i0 160)))\n          (memcpy (i64->ptr ai) (i64->ptr ap) 32)\n          (call-void \"rt_w1d_ecc_sqr\" i0 ai 1 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i1 i0 1 1 tp) (call-void \"rt_w1d_ecc_mul\" i1 i1 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i2 i1 3 1 tp) (call-void \"rt_w1d_ecc_mul\" i2 i2 i1 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i3 i2 6 1 tp) (call-void \"rt_w1d_ecc_mul\" i3 i3 i2 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i2 i3 3 1 tp) (call-void \"rt_w1d_ecc_mul\" i2 i2 i1 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i3 i2 15 1 tp) (call-void \"rt_w1d_ecc_mul\" i3 i3 i2 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i4 i3 2 1 tp) (call-void \"rt_w1d_ecc_mul\" i4 i4 i0 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i4 32 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 128 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i4 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 32 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i4 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 30 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i3 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 2 1 tp) (call-void \"rt_w1d_ecc_mul\" i1 i0 ai 1 tp)\n          (memcpy (i64->ptr dp) (i64->ptr i1) 32)\n          (call-void \"rt_w1d_aead_zero_buf\" t 192)))",
		},
		[]any{
			"rt_w1d_ecc_x25519_ladder",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
				[]any{alSym("tp"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_ecc_x25519_ladder\" ((sb i64) (kp i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (let* ((k ptr (alloca 32)) (ki i64 (ptr->i64 k)) (kp0 ptr (i64->ptr kp)) (swap i64 0) (i i64 254))\n          (store i64 k 0  (or (and (load i64 kp0 0) 4294967295) (shl (load i64 kp0 8) 32)))\n          (store i64 k 8  (or (and (load i64 kp0 16) 4294967295) (shl (load i64 kp0 24) 32)))\n          (store i64 k 16 (or (and (load i64 kp0 32) 4294967295) (shl (load i64 kp0 40) 32)))\n          (store i64 k 24 (or (and (load i64 kp0 48) 4294967295) (shl (load i64 kp0 56) 32)))\n          (while (>= i 0)\n            (let* ((w i64 (load i64 (i64->ptr ki) (shl (shr i 6) 3)))\n                   (bit i64 (and (shr w (and i 63)) 1))\n                   (sw i64 (xor swap bit)))\n              (set! swap bit)\n              (call-void \"rt_w1d_ecc_cswap\" (+ sb 32) (+ sb 96) 8 (- 0 sw))\n              (if (!= hw 0)\n                (progn\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 160) (+ sb 32) (+ sb 64))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 224) (+ sb 32) (+ sb 64))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 320) (+ sb 96) (+ sb 128))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 352) (+ sb 96) (+ sb 128))\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 192) (+ sb 160) 1)\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 256) (+ sb 224) 1)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 384) (+ sb 352) (+ sb 160))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 416) (+ sb 320) (+ sb 224))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 96) (+ sb 384) (+ sb 416))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 128) (+ sb 384) (+ sb 416))\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 96) (+ sb 96) 1)\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 128) (+ sb 128) 1)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 128) (+ sb 128) sb)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 32) (+ sb 192) (+ sb 256))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 288) (+ sb 192) (+ sb 256))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 160) (+ sb 288) (+ sb 448))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 160) (+ sb 160) (+ sb 192))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 64) (+ sb 288) (+ sb 160)))\n                (progn\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 160) (+ sb 32) (+ sb 64) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 224) (+ sb 32) (+ sb 64) 0)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 320) (+ sb 96) (+ sb 128) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 352) (+ sb 96) (+ sb 128) 0)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 192) (+ sb 160) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 256) (+ sb 224) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 384) (+ sb 352) (+ sb 160) 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 416) (+ sb 320) (+ sb 224) 0 tp)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 96) (+ sb 384) (+ sb 416) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 128) (+ sb 384) (+ sb 416) 0)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 96) (+ sb 96) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 128) (+ sb 128) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 128) (+ sb 128) sb 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 32) (+ sb 192) (+ sb 256) 0 tp)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 288) (+ sb 192) (+ sb 256) 0)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 160) (+ sb 288) (+ sb 448) 0 tp)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 160) (+ sb 160) (+ sb 192) 0)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 64) (+ sb 288) (+ sb 160) 0 tp))))\n            (set! i (- i 1)))\n          (call-void \"rt_w1d_ecc_cswap\" (+ sb 32) (+ sb 96) 8 (- 0 swap))\n          (call-void \"rt_w1d_aead_zero_buf\" (i64->ptr ki) 32)))",
		},
	}
}

// Readable lazy Alien-S v2 specs (part 2): dedicated op 26 `rt_w1d_ecc_p256_vmul5` (5-bit 16-entry affine multiply).
// local
func xaAirRtW1dEccVmul5Specs() any {
	return []any{
		[]any{
			"rt_w1d_ecc_p256_vmul5",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("hw"), alSym("i64")},
			},
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			"(routine \"rt_w1d_ecc_p256_vmul5\" ((sb i64) (kp i64) (hw i64)) -> () (attrs noguard)\n        (let* ((buf ptr (alloca 2144))\n               (qti i64 (ptr->i64 buf)) (hsi i64 (+ qti 1024)) (sci i64 (+ qti 1504))\n               (p0x i64 sci) (p0y i64 (+ sci 32)) (p2x i64 (+ sci 64)) (p2y i64 (+ sci 96))\n               (zacc i64 (+ sci 128)) (zinv i64 (+ sci 160))\n               (t0 i64 (+ sci 192)) (t1 i64 (+ sci 224)) (t2 i64 (+ sci 256))\n               (t3 i64 (+ sci 288)) (t4 i64 (+ sci 320)) (t5 i64 (+ sci 352))\n               (tp i64 (+ sci 384)) (ui i64 (+ sci 448)) (z0i i64 (+ sci 480))\n               (nyi i64 (+ sci 512)) (qpi i64 (+ sci 544)) (stp i64 (+ sci 608))\n               (c1 i64 (+ sb 672)) (qx0 i64 (+ sb 800)) (qy0 i64 (+ sb 832)) (i i64 1))\n          (memcpy buf (i64->ptr qx0) 64)\n          (call-void \"rt_w1d_p256_op\" 2 zacc qy0 qy0 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t0 qy0 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t1 qx0 t0 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t1 t1 t1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 p0x t1 t1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 t2 qx0 c1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 qx0 c1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t2 t2 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t2 t2 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t2 t3 t2 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t3 t2 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t4 p0x p0x hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 p2x t3 t4 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t3 t0 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 p0y t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 t3 p0x p2x hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t3 t2 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 p2y t3 p0y hw tp)\n          (while (< i 16)\n            (let* ((px i64 (if (== i 1) p0x (+ qti (shl (- i 1) 6)))) (py i64 (+ px 32))\n                   (qi i64 (+ qti (shl i 6))) (qyi i64 (+ qi 32)) (hi i64 (+ hsi (shl (- i 1) 5))))\n              (call-void \"rt_w1d_p256_op\" 3 hi p2x px hw tp)\n              (call-void \"rt_w1d_p256_op\" 1 t0 hi 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t1 px t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 p2x p2x t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t2 p2x t1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t4 p2y py hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t3 py t2 hw tp)\n              (if (< i 15) (call-void \"rt_w1d_p256_op\" 0 p2y p2y t2 hw tp))\n              (call-void \"rt_w1d_p256_op\" 1 t5 t4 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t5 t5 t1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 qi t5 p2x hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t5 t1 qi hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t5 t4 t5 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 qyi t5 t3 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 zacc zacc hi hw tp))\n            (set! i (+ i 1)))\n          (call-void \"rt_w1d_p256_inv\" zinv zacc hw tp)\n          (set! i 15)\n          (while (>= i 1)\n            (let* ((qi i64 (+ qti (shl i 6))) (qyi i64 (+ qi 32)))\n              (call-void \"rt_w1d_p256_op\" 1 t0 zinv 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t1 t0 zinv hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 qi qi t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 qyi qyi t1 hw tp)\n              (if (> i 1) (call-void \"rt_w1d_p256_op\" 0 zinv zinv (+ hsi (shl (- i 1) 5)) hw tp)))\n            (set! i (- i 1)))\n          (let* ((k ptr (i64->ptr kp)) (u ptr (i64->ptr ui))\n                 (k0 i64 (load i64 k 0)) (k1 i64 (load i64 k 8)) (k2 i64 (load i64 k 16))\n                 (k3 i64 (load i64 k 24)) (k4 i64 (load i64 k 32))\n                 (w0 i64 (or k0 (shl k1 52))) (w1 i64 (or (shr k1 12) (shl k2 40)))\n                 (w2 i64 (or (shr k2 24) (shl k3 28))) (w3 i64 (or (shr k3 36) (shl k4 16))))\n            (store i64 u 0 (or (shr w0 1) (shl w1 63)))\n            (store i64 u 8 (or (shr w1 1) (shl w2 63)))\n            (store i64 u 16 (or (shr w2 1) (shl w3 63)))\n            (store i64 u 24 (shr w3 1))\n            (memset (i64->ptr z0i) (trunc i8 0) 32)\n            (memcpy (i64->ptr sb) buf 64)\n            (memcpy (i64->ptr (+ sb 64)) (i64->ptr c1) 32)\n            (let ((j i64 50))\n              (while (>= j 1)\n                (let* ((bit i64 (* j 5)) (wi i64 (shr bit 6)) (bo i64 (and bit 63))\n                       (lo i64 (load i64 u (shl wi 3)))\n                       (vj i64 (and (if (<= bo 59)\n                                      (shr lo bo)\n                                      (or (shr lo bo) (shl (load i64 u (shl (+ wi 1) 3)) (- 64 bo))))\n                                    31))\n                       (neg i64 (xor (shr vj 4) 1))\n                       (idx i64 (and (xor vj (- 0 neg)) 15)))\n                  (if (!= hw 0)\n                    (progn\n                      (call-void \"rt_p256_dbl_hw\" sb 5)\n                      (call-void \"rt_ecc_lookup_hw\" qpi qti 2 16 idx)\n                      (call-void \"rt_p256_madd_hw\" sb qpi neg stp))\n                    (progn\n                      (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 5)\n                      (call-void \"rt_w1d_ecc_lookup\" qpi qti 8 16 idx)\n                      (call-void \"rt_w1d_ecc_p256_madd_sw\" sb qpi neg stp))))\n                (set! j (- j 1))))\n            (let* ((v0 i64 (and (load i64 u 0) 31)) (neg0 i64 (xor (shr v0 4) 1))\n                   (idx0 i64 (and (xor v0 (- 0 neg0)) 15)))\n              (if (!= hw 0)\n                (progn\n                  (call-void \"rt_p256_dbl_hw\" sb 5)\n                  (call-void \"rt_ecc_lookup_hw\" (+ sb 192) qti 2 16 idx0)\n                  (call-void \"rt_p256_sub_hw\" nyi z0i (+ sb 224)))\n                (progn\n                  (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 5)\n                  (call-void \"rt_w1d_ecc_lookup\" (+ sb 192) qti 8 16 idx0)\n                  (call-void \"rt_w1d_ecc_sub\" nyi z0i (+ sb 224) 1)))\n              (call-void \"rt_w1d_ecc_cmov\" (+ sb 224) nyi 4 (- 0 neg0))\n              (memcpy (i64->ptr (+ sb 256)) (i64->ptr c1) 32)))\n          (call-void \"rt_w1d_aead_zero_buf\" buf 2144)))",
		},
	}
}

// Target stubs for the AES ECB/CBC-MAC/CTR, fast cache-HIT GCM, and SIMD ChaCha20 leaves (`a64-p` selects `a64-aead-hw`).
func xaAirRtW1dAesBlkStubs(a64P any) any {
	if alTruthy(a64P) {
		return []any{
			[]any{
				alSym("routine"),
				"rt_aead_aes_ecb_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline"), alSym("a64-aead-hw")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_aes256_ecb_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline"), alSym("a64-aead-hw")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_aes128_gcm_fast_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_aes256_gcm_fast_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_aes128_cbcmac_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline"), alSym("a64-aead-hw")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_aes128_ctr_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline"), alSym("a64-aead-hw")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_chacha20_block_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline"), alSym("a64-aead-hw")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_chacha20_xor_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline"), alSym("a64-aead-hw")},
				[]any{alSym("ret"), 0},
			},
		}
	} else {
		return []any{
			[]any{
				alSym("routine"),
				"rt_aead_aes_ecb_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_aes256_ecb_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_aes128_gcm_fast_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_aes256_gcm_fast_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_aes128_cbcmac_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_aes128_ctr_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_chacha20_block_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_aead_chacha20_xor_hw",
				[]any{[]any{alSym("ctx"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{alSym("ret"), 0},
			},
		}
	}
}

// Unexpanded compact SHA-1, HMAC-SHA1, and AES block-mode routine list.
// local
func xaAirRtW1dSha1Raw() any {
	return alCons(xaAirRtW1dSha1CompressRoutine(), xaAppendFast(
		xaAirRtW1dSha1HashRoutines(),
		xaAppendFast(
			xaAirRtW1dHmacSha1Routines(),
			xaAppendFast(
				xaAirRtW1dAesBlkSw(),
				xaAppendFast(xaAirRtW1dAesModeBuiltins(), xaAirRtW1dAesCcmEntries()),
			),
		),
	))
}

// Complete SHA-1, HMAC-SHA1, AES block-mode/CCM*, and P-256 ECC routine list merged into `xa-air-rt-w1d-routines` (eagerly expanded).
func xaAirRtW1dSha1Routines() any {
	return xaAppendFast(
		xaAirRtW1nExpandList(xaAirRtW1dSha1Raw(), nil, xaAirRtW1nStmpl(), nil),
		xaAppendFast(
			xaAirRtW1dParseOneLoop(xaAirRtW1dAesCcmCoreSpecs(), nil),
			xaAppendFast(
				xaAirRtW1dParseOneLoop(xaAirRtW1dAesCcmRunSpecs(), nil),
				xaAppendFast(
					xaAirRtW1dParseOneLoop(xaAirRtW1dEccVmul4InvSpecs(), nil),
					xaAirRtW1dParseOneLoop(xaAirRtW1dEccVmul5Specs(), nil),
				),
			),
		),
	)
}

// Lazy SHA-1, HMAC-SHA1, AES block-mode/CCM*, and P-256 ECC routine list merged into `xa-air-rt-w1d-routines-lazy` (expanded on demand).
func xaAirRtW1dSha1RoutinesLazy() any {
	return xaAppendFast(
		xaAirRtW1nLazyList(xaAirRtW1dSha1Raw(), alSym("w2p"), nil, nil),
		xaAppendFast(
			xaAirRtW1dParseOneLazyLoop(xaAirRtW1dAesCcmCoreSpecs(), nil),
			xaAppendFast(
				xaAirRtW1dParseOneLazyLoop(xaAirRtW1dAesCcmRunSpecs(), nil),
				xaAppendFast(
					xaAirRtW1dParseOneLazyLoop(xaAirRtW1dEccVmul4InvSpecs(), nil),
					xaAirRtW1dParseOneLazyLoop(xaAirRtW1dEccVmul5Specs(), nil),
				),
			),
		),
	)
}

