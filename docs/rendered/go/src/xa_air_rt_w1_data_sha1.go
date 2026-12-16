// [Alien pure view (go) | 13 fns, 0 structs | 0 effectful]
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
	}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{alSym("let*"), []any{
		[]any{alSym("top"), alSym("i64"), []any{alSym("shl"), alSym("nr"), 6}},
		[]any{alSym("r"), alSym("i64"), []any{alSym("-"), alSym("nr"), 1}},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		0,
		[]any{
			alSym("xor"),
			[]any{alSym("load"), alSym("i64"), alSym("pl"), 0},
			[]any{alSym("load"), alSym("i64"), alSym("rkp"), alSym("top")},
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		8,
		[]any{
			alSym("xor"),
			[]any{alSym("load"), alSym("i64"), alSym("pl"), 8},
			[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 8}},
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		16,
		[]any{
			alSym("xor"),
			[]any{alSym("load"), alSym("i64"), alSym("pl"), 16},
			[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 16}},
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		24,
		[]any{
			alSym("xor"),
			[]any{alSym("load"), alSym("i64"), alSym("pl"), 24},
			[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 24}},
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		32,
		[]any{
			alSym("xor"),
			[]any{alSym("load"), alSym("i64"), alSym("pl"), 32},
			[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 32}},
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		40,
		[]any{
			alSym("xor"),
			[]any{alSym("load"), alSym("i64"), alSym("pl"), 40},
			[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 40}},
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		48,
		[]any{
			alSym("xor"),
			[]any{alSym("load"), alSym("i64"), alSym("pl"), 48},
			[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 48}},
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		56,
		[]any{
			alSym("xor"),
			[]any{alSym("load"), alSym("i64"), alSym("pl"), 56},
			[]any{alSym("load"), alSym("i64"), alSym("rkp"), []any{alSym("+"), alSym("top"), 56}},
		},
	}, []any{alSym("while"), []any{alSym(">="), alSym("r"), 0}, []any{alSym("let*"), []any{
		[]any{alSym("ro"), alSym("i64"), []any{alSym("shl"), alSym("r"), 6}},
		[]any{
			alSym("q0"),
			alSym("i64"),
			xaAirRtW1dAesIsr([]any{alSym("load"), alSym("i64"), alSym("pl"), 0}),
		},
		[]any{
			alSym("q1"),
			alSym("i64"),
			xaAirRtW1dAesIsr([]any{alSym("load"), alSym("i64"), alSym("pl"), 8}),
		},
		[]any{
			alSym("q2"),
			alSym("i64"),
			xaAirRtW1dAesIsr([]any{alSym("load"), alSym("i64"), alSym("pl"), 16}),
		},
		[]any{
			alSym("q3"),
			alSym("i64"),
			xaAirRtW1dAesIsr([]any{alSym("load"), alSym("i64"), alSym("pl"), 24}),
		},
		[]any{
			alSym("q4"),
			alSym("i64"),
			xaAirRtW1dAesIsr([]any{alSym("load"), alSym("i64"), alSym("pl"), 32}),
		},
		[]any{
			alSym("q5"),
			alSym("i64"),
			xaAirRtW1dAesIsr([]any{alSym("load"), alSym("i64"), alSym("pl"), 40}),
		},
		[]any{
			alSym("q6"),
			alSym("i64"),
			xaAirRtW1dAesIsr([]any{alSym("load"), alSym("i64"), alSym("pl"), 48}),
		},
		[]any{
			alSym("q7"),
			alSym("i64"),
			xaAirRtW1dAesIsr([]any{alSym("load"), alSym("i64"), alSym("pl"), 56}),
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		0,
		[]any{
			alSym("xor"),
			[]any{alSym("xor"), alSym("q7"), alSym("q5")},
			[]any{alSym("xor"), alSym("q2"), -1},
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		8,
		[]any{alSym("xor"), []any{alSym("xor"), alSym("q0"), alSym("q6")}, alSym("q3")},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		16,
		[]any{
			alSym("xor"),
			[]any{alSym("xor"), alSym("q1"), alSym("q7")},
			[]any{alSym("xor"), alSym("q4"), -1},
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		24,
		[]any{alSym("xor"), []any{alSym("xor"), alSym("q2"), alSym("q0")}, alSym("q5")},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		32,
		[]any{alSym("xor"), []any{alSym("xor"), alSym("q3"), alSym("q1")}, alSym("q6")},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		40,
		[]any{alSym("xor"), []any{alSym("xor"), alSym("q4"), alSym("q2")}, alSym("q7")},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		48,
		[]any{alSym("xor"), []any{alSym("xor"), alSym("q5"), alSym("q3")}, alSym("q0")},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("pl"),
		56,
		[]any{alSym("xor"), []any{alSym("xor"), alSym("q6"), alSym("q4")}, alSym("q1")},
	}, []any{alSym("call-void"), "rt_w1d_aes_bp_sbox_planes", alSym("pl"), -1}, []any{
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
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("d0"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("c0"), xaAirRtW1dAesRr2(alSym("c0"))},
					},
					[]any{
						alSym("d1"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("c1"), xaAirRtW1dAesRr2(alSym("c1"))},
					},
					[]any{
						alSym("d2"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("c2"), xaAirRtW1dAesRr2(alSym("c2"))},
					},
					[]any{
						alSym("d3"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("c3"), xaAirRtW1dAesRr2(alSym("c3"))},
					},
					[]any{
						alSym("d4"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("c4"), xaAirRtW1dAesRr2(alSym("c4"))},
					},
					[]any{
						alSym("d5"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("c5"), xaAirRtW1dAesRr2(alSym("c5"))},
					},
					[]any{
						alSym("d6"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("c6"), xaAirRtW1dAesRr2(alSym("c6"))},
					},
					[]any{
						alSym("d7"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("c7"), xaAirRtW1dAesRr2(alSym("c7"))},
					},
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
					[]any{alSym("v0"), alSym("i64"), xaAirRtW1dAesRr1(alSym("b0"))},
					[]any{alSym("v1"), alSym("i64"), xaAirRtW1dAesRr1(alSym("b1"))},
					[]any{alSym("v2"), alSym("i64"), xaAirRtW1dAesRr1(alSym("b2"))},
					[]any{alSym("v3"), alSym("i64"), xaAirRtW1dAesRr1(alSym("b3"))},
					[]any{alSym("v4"), alSym("i64"), xaAirRtW1dAesRr1(alSym("b4"))},
					[]any{alSym("v5"), alSym("i64"), xaAirRtW1dAesRr1(alSym("b5"))},
					[]any{alSym("v6"), alSym("i64"), xaAirRtW1dAesRr1(alSym("b6"))},
					[]any{alSym("v7"), alSym("i64"), xaAirRtW1dAesRr1(alSym("b7"))},
					[]any{alSym("t0"), alSym("i64"), []any{alSym("xor"), alSym("b0"), alSym("v0")}},
					[]any{alSym("t1"), alSym("i64"), []any{alSym("xor"), alSym("b1"), alSym("v1")}},
					[]any{alSym("t2"), alSym("i64"), []any{alSym("xor"), alSym("b2"), alSym("v2")}},
					[]any{alSym("t3"), alSym("i64"), []any{alSym("xor"), alSym("b3"), alSym("v3")}},
					[]any{alSym("t4"), alSym("i64"), []any{alSym("xor"), alSym("b4"), alSym("v4")}},
					[]any{alSym("t5"), alSym("i64"), []any{alSym("xor"), alSym("b5"), alSym("v5")}},
					[]any{alSym("t6"), alSym("i64"), []any{alSym("xor"), alSym("b6"), alSym("v6")}},
					[]any{alSym("t7"), alSym("i64"), []any{alSym("xor"), alSym("b7"), alSym("v7")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					0,
					[]any{
						alSym("xor"),
						[]any{alSym("xor"), alSym("t7"), alSym("v0")},
						xaAirRtW1dAesRr2(alSym("t0")),
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					8,
					[]any{
						alSym("xor"),
						[]any{alSym("xor"), []any{alSym("xor"), alSym("t0"), alSym("t7")}, alSym("v1")},
						xaAirRtW1dAesRr2(alSym("t1")),
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					16,
					[]any{
						alSym("xor"),
						[]any{alSym("xor"), alSym("t1"), alSym("v2")},
						xaAirRtW1dAesRr2(alSym("t2")),
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					24,
					[]any{
						alSym("xor"),
						[]any{alSym("xor"), []any{alSym("xor"), alSym("t2"), alSym("t7")}, alSym("v3")},
						xaAirRtW1dAesRr2(alSym("t3")),
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					32,
					[]any{
						alSym("xor"),
						[]any{alSym("xor"), []any{alSym("xor"), alSym("t3"), alSym("t7")}, alSym("v4")},
						xaAirRtW1dAesRr2(alSym("t4")),
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					40,
					[]any{
						alSym("xor"),
						[]any{alSym("xor"), alSym("t4"), alSym("v5")},
						xaAirRtW1dAesRr2(alSym("t5")),
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					48,
					[]any{
						alSym("xor"),
						[]any{alSym("xor"), alSym("t5"), alSym("v6")},
						xaAirRtW1dAesRr2(alSym("t6")),
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pl"),
					56,
					[]any{
						alSym("xor"),
						[]any{alSym("xor"), alSym("t6"), alSym("v7")},
						xaAirRtW1dAesRr2(alSym("t7")),
					},
				},
			},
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
	}}, []any{alSym("set!"), alSym("r"), []any{alSym("-"), alSym("r"), 1}}}}}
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

// Variable-base 4-bit odd-signed-window P-256 scalar multiplication helper for `i64-vec-ecc` op 16 (e=1).
// local
func xaAirRtW1dEccVmulRoutine() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_ecc_p256_vmul",
			[]any{[]any{alSym("$x7"), alSym("sb"), alSym("kp"), alSym("hw")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("k"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("kp")}},
					[]any{
						alSym("$x2"),
						alSym("k0"),
						[]any{alSym("load"), alSym("i64"), alSym("k"), 0},
						alSym("k1"),
						[]any{alSym("load"), alSym("i64"), alSym("k"), 8},
						alSym("k2"),
						[]any{alSym("load"), alSym("i64"), alSym("k"), 16},
						alSym("k3"),
						[]any{alSym("load"), alSym("i64"), alSym("k"), 24},
						alSym("k4"),
						[]any{alSym("load"), alSym("i64"), alSym("k"), 32},
						alSym("w0"),
						[]any{alSym("or"), alSym("k0"), []any{alSym("shl"), alSym("k1"), 52}},
						alSym("w1"),
						[]any{alSym("or"), []any{alSym("shr"), alSym("k1"), 12}, []any{alSym("shl"), alSym("k2"), 40}},
						alSym("w2"),
						[]any{alSym("or"), []any{alSym("shr"), alSym("k2"), 24}, []any{alSym("shl"), alSym("k3"), 28}},
						alSym("w3"),
						[]any{alSym("or"), []any{alSym("shr"), alSym("k3"), 36}, []any{alSym("shl"), alSym("k4"), 16}},
					},
					[]any{alSym("qt"), alSym("ptr"), []any{alSym("alloca"), 512}},
					[]any{alSym("qti"), alSym("i64"), []any{alSym("ptr->i64"), alSym("qt")}},
					[]any{alSym("u"), alSym("ptr"), []any{alSym("alloca"), 32}},
					[]any{alSym("z0"), alSym("ptr"), []any{alSym("alloca"), 32}},
					[]any{alSym("ny"), alSym("ptr"), []any{alSym("alloca"), 32}},
					[]any{
						alSym("$x2"),
						alSym("z0i"),
						[]any{alSym("ptr->i64"), alSym("z0")},
						alSym("nyi"),
						[]any{alSym("ptr->i64"), alSym("ny")},
						alSym("m"),
						0,
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("m"), 8},
					[]any{
						alSym("memcpy"),
						[]any{alSym("ptr+"), alSym("qt"), []any{alSym("shl"), alSym("m"), 6}},
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("+"), alSym("sb"), 800}, []any{alSym("*"), alSym("m"), 96}},
						},
						64,
					},
					[]any{alSym("$x23"), alSym("m"), 1},
				},
				[]any{
					alSym("$x3"),
					alSym("u"),
					0,
					[]any{alSym("or"), []any{alSym("shr"), alSym("w0"), 1}, []any{alSym("shl"), alSym("w1"), 63}},
					8,
					[]any{alSym("or"), []any{alSym("shr"), alSym("w1"), 1}, []any{alSym("shl"), alSym("w2"), 63}},
					16,
					[]any{alSym("or"), []any{alSym("shr"), alSym("w2"), 1}, []any{alSym("shl"), alSym("w3"), 63}},
					24,
					[]any{alSym("shr"), alSym("w3"), 1},
				},
				[]any{alSym("memset"), alSym("z0"), 0, 32},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("idx63"),
						[]any{
							alSym("and"),
							[]any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("u"), 24}, 60},
							7,
						},
					},
					[]any{
						alSym("$x12"),
						alSym("hw"),
						[]any{alSym("call-void"), "rt_ecc_lookup_hw", alSym("sb"), alSym("qti"), 2, 8, alSym("idx63")},
						[]any{alSym("call-void"), "rt_w1d_ecc_lookup", alSym("sb"), alSym("qti"), 8, 8, alSym("idx63")},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sb"), 64}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sb"), 672}},
						32,
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("j"), 62},
					[]any{
						alSym("while"),
						[]any{alSym(">="), alSym("j"), 1},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("wj"),
								[]any{
									alSym("load"),
									alSym("i64"),
									alSym("u"),
									[]any{alSym("shl"), []any{alSym("shr"), alSym("j"), 4}, 3},
								},
								alSym("vj"),
								[]any{
									alSym("and"),
									[]any{alSym("shr"), alSym("wj"), []any{alSym("shl"), []any{alSym("and"), alSym("j"), 15}, 2}},
									15,
								},
								alSym("neg"),
								[]any{alSym("xor"), []any{alSym("shr"), alSym("vj"), 3}, 1},
								alSym("idx"),
								[]any{alSym("and"), []any{alSym("xor"), alSym("vj"), []any{alSym("-"), 0, alSym("neg")}}, 7},
							},
							[]any{
								alSym("$x12"),
								alSym("hw"),
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_p256_dbl_hw", alSym("sb"), 4},
									[]any{
										alSym("call-void"),
										"rt_ecc_lookup_hw",
										[]any{alSym("+"), alSym("sb"), 96},
										alSym("qti"),
										2,
										8,
										alSym("idx"),
									},
									[]any{
										alSym("call-void"),
										"rt_p256_madd_hw",
										alSym("sb"),
										[]any{alSym("+"), alSym("sb"), 96},
										alSym("neg"),
										[]any{alSym("+"), alSym("sb"), 320},
									},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1d_ecc_p256_dbl_sw", alSym("sb"), 4},
									[]any{
										alSym("call-void"),
										"rt_w1d_ecc_lookup",
										[]any{alSym("+"), alSym("sb"), 96},
										alSym("qti"),
										8,
										8,
										alSym("idx"),
									},
									[]any{
										alSym("call-void"),
										"rt_w1d_ecc_p256_madd_sw",
										alSym("sb"),
										[]any{alSym("+"), alSym("sb"), 96},
										alSym("neg"),
										[]any{alSym("+"), alSym("sb"), 320},
									},
								},
							},
						},
						[]any{alSym("$x24"), alSym("j"), 1},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("v0"),
						[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("u"), 0}, 15},
						alSym("neg0"),
						[]any{alSym("xor"), []any{alSym("shr"), alSym("v0"), 3}, 1},
						alSym("idx0"),
						[]any{alSym("and"), []any{alSym("xor"), alSym("v0"), []any{alSym("-"), 0, alSym("neg0")}}, 7},
					},
					[]any{
						alSym("$x12"),
						alSym("hw"),
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_p256_dbl_hw", alSym("sb"), 4},
							[]any{
								alSym("call-void"),
								"rt_ecc_lookup_hw",
								[]any{alSym("+"), alSym("sb"), 192},
								alSym("qti"),
								2,
								8,
								alSym("idx0"),
							},
							[]any{
								alSym("call-void"),
								"rt_p256_sub_hw",
								alSym("nyi"),
								alSym("z0i"),
								[]any{alSym("+"), alSym("sb"), 224},
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1d_ecc_p256_dbl_sw", alSym("sb"), 4},
							[]any{
								alSym("call-void"),
								"rt_w1d_ecc_lookup",
								[]any{alSym("+"), alSym("sb"), 192},
								alSym("qti"),
								8,
								8,
								alSym("idx0"),
							},
							[]any{
								alSym("call-void"),
								"rt_w1d_ecc_sub",
								alSym("nyi"),
								alSym("z0i"),
								[]any{alSym("+"), alSym("sb"), 224},
								1,
							},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_ecc_cmov",
						[]any{alSym("+"), alSym("sb"), 224},
						alSym("nyi"),
						4,
						[]any{alSym("-"), 0, alSym("neg0")},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sb"), 256}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sb"), 672}},
						32,
					},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("qt"), 512},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("u"), 32},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("ny"), 32},
			},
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
				xaAppendFast(xaAirRtW1dAesModeBuiltins(), xaAirRtW1dEccVmulRoutine()),
			),
		),
	))
}

// Complete SHA-1, HMAC-SHA1, and AES block-mode routine list merged into `xa-air-rt-w1d-routines` (eagerly expanded).
func xaAirRtW1dSha1Routines() any {
	return xaAirRtW1nExpandList(xaAirRtW1dSha1Raw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy SHA-1, HMAC-SHA1, and AES block-mode routine list merged into `xa-air-rt-w1d-routines-lazy` (expanded on demand).
func xaAirRtW1dSha1RoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW1dSha1Raw(), alSym("w2p"), nil, nil)
}

