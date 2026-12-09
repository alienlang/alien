// [Alien pure view (go) | 9 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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

// Emit the core state-update pair for one SHA-1 round `rnd` using current schedule word `w`.
// local
func xaAirRtW1dSha1Step(rnd any, va any, vb any, vc any, vd any, ve any) any {
	fexpr := func() any {
		if (rnd < 20) {
			return []any{alSym("xor"), vd, []any{alSym("and"), vb, []any{alSym("xor"), vc, vd}}}
		} else if (rnd < 40) {
			return []any{alSym("xor"), vb, []any{alSym("xor"), vc, vd}}
		} else if (rnd < 60) {
			return []any{
				alSym("or"),
				[]any{alSym("and"), vb, vc},
				[]any{alSym("and"), vd, []any{alSym("or"), vb, vc}},
			}
		} else {
			return []any{alSym("xor"), vb, []any{alSym("xor"), vc, vd}}
		}
	}()
	kconst := func() any {
		if (rnd < 20) {
			return 1518500249
		} else if (rnd < 40) {
			return 1859775393
		} else if (rnd < 60) {
			return -1894007588
		} else {
			return -899497514
		}
	}()
	return []any{
		[]any{
			alSym("set!"),
			ve,
			[]any{
				alSym("+"),
				[]any{
					alSym("+"),
					[]any{alSym("+"), ve, []any{alSym("rotr32"), va, 27}},
					[]any{alSym("+"), fexpr, kconst},
				},
				alSym("w"),
			},
		},
		[]any{alSym("set!"), vb, []any{alSym("rotr32"), vb, 2}},
	}
}

// Emit cyclic 16-word message-schedule expansion and state update for SHA-1 round `rnd` in 16..79.
// local
func xaAirRtW1dSha1SchedStep(rnd any, va any, vb any, vc any, vd any, ve any) any {
	s := (rnd & 15)
	i2 := ((s + 2) & 15)
	i8 := ((s + 8) & 15)
	i13 := ((s + 13) & 15)
	wload := []any{
		alSym("set!"),
		alSym("w"),
		[]any{
			alSym("rotr32"),
			[]any{
				alSym("xor"),
				[]any{
					alSym("xor"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("wp"), (i13 * 4)}},
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("wp"), (i8 * 4)}},
				},
				[]any{
					alSym("xor"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("wp"), (i2 * 4)}},
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("wp"), (s * 4)}},
				},
			},
			31,
		},
	}
	step := xaAirRtW1dSha1Step(rnd, va, vb, vc, vd, ve)
	if (rnd < 77) {
		return alCons(wload, alCons([]any{
			alSym("store"),
			alSym("i32"),
			alSym("wp"),
			(s * 4),
			[]any{alSym("trunc"), alSym("i32"), alSym("w")},
		}, step))
	} else {
		return alCons(wload, step)
	}
}

// Flatten all 80 unrolled SHA-1 rounds while rotating the five working variable names each step.
// local
func xaAirRtW1dSha1Rounds(rnd any, stvars any, acc any) any {
	if (rnd >= 80) {
		return acc
	} else {
		va := nth(0, stvars)
		vb := nth(1, stvars)
		vc := nth(2, stvars)
		vd := nth(3, stvars)
		ve := nth(4, stvars)
		nst := []any{ve, va, vb, vc, vd}
		stmts := func() any {
			if (rnd < 16) {
				step := xaAirRtW1dSha1Step(rnd, va, vb, vc, vd, ve)
				if ((rnd & 1) == 0) {
					return alCons([]any{
						alSym("set!"),
						alSym("qw"),
						[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("bp"), (rnd * 4)}},
					}, alCons([]any{alSym("set!"), alSym("w"), []any{alSym("shr"), alSym("qw"), 32}}, alCons([]any{
						alSym("store"),
						alSym("i32"),
						alSym("wp"),
						(rnd * 4),
						[]any{alSym("trunc"), alSym("i32"), alSym("w")},
					}, step)))
				} else {
					return alCons([]any{alSym("set!"), alSym("w"), alSym("qw")}, alCons([]any{
						alSym("store"),
						alSym("i32"),
						alSym("wp"),
						(rnd * 4),
						[]any{alSym("trunc"), alSym("i32"), alSym("w")},
					}, step))
				}
			} else {
				return xaAirRtW1dSha1SchedStep(rnd, va, vb, vc, vd, ve)
			}
		}()
		return xaAirRtW1dSha1Rounds((rnd + 1), nst, xaAppendFast(acc, stmts))
	}
}

// Fully unrolled constant-time 80-round FIPS 180-4 SHA-1 multi-block compressor `rt_w1d_sha1_compress`.
// local
func xaAirRtW1dSha1CompressRoutine() any {
	rounds := xaAirRtW1dSha1Rounds(0, []any{alSym("a"), alSym("b"), alSym("c"), alSym("d"), alSym("e")}, nil)
	return []any{
		alSym("routine"),
		"rt_w1d_sha1_compress",
		[]any{
			[]any{alSym("st"), alSym("ptr")},
			[]any{alSym("blk"), alSym("i64")},
			[]any{alSym("nblks"), alSym("i64")},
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
				[]any{alSym("qw"), alSym("i64"), 0},
				[]any{alSym("w"), alSym("i64"), 0},
			},
			[]any{
				alSym("while"),
				[]any{alSym(">"), alSym("rem"), 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("a"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
						},
						[]any{
							alSym("b"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
						},
						[]any{
							alSym("c"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
						},
						[]any{
							alSym("d"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
						},
						[]any{
							alSym("e"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
						},
					},
					alCons(alSym("progn"), rounds),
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
					[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 1}},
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
			[]any{
				[]any{alSym("st"), alSym("ptr")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("nblks"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline"), alSym("hw-sha1")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha1_zero64",
			[]any{[]any{alSym("p"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("store"), alSym("i64"), alSym("p"), 0, 0},
			[]any{alSym("store"), alSym("i64"), alSym("p"), 8, 0},
			[]any{alSym("store"), alSym("i64"), alSym("p"), 16, 0},
			[]any{alSym("store"), alSym("i64"), alSym("p"), 24, 0},
			[]any{alSym("store"), alSym("i64"), alSym("p"), 32, 0},
			[]any{alSym("store"), alSym("i64"), alSym("p"), 40, 0},
			[]any{alSym("store"), alSym("i64"), alSym("p"), 48, 0},
			[]any{alSym("store"), alSym("i64"), alSym("p"), 56, 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha1_raw",
			[]any{
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
			},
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
						alSym("shani"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
							0,
						},
					},
					[]any{alSym("scr"), alSym("ptr"), []any{alSym("alloca"), 224}},
					[]any{alSym("st"), alSym("ptr"), alSym("scr")},
					[]any{alSym("wp"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 24}},
					[]any{alSym("blk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 88}},
					[]any{alSym("nfull"), alSym("i64"), []any{alSym("shr"), alSym("mlen"), 6}},
					[]any{alSym("rem"), alSym("i64"), []any{alSym("and"), alSym("mlen"), 63}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					0,
					[]any{alSym("load"), alSym("i64"), alSym("iv"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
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
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("blk"),
					alSym("rem"),
					[]any{alSym("trunc"), alSym("i8"), 128},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("nb"), alSym("i64"), []any{alSym("if"), []any{alSym(">="), alSym("rem"), 56}, 2, 1}}},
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
						[]any{alSym("store"), alSym("i64"), alSym("st"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 8, 0},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 16, 0},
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
				alSym("let"),
				[]any{[]any{alSym("wd"), alSym("i64"), []any{alSym("val->i64"), alSym("data")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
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
							[]any{
								alSym("shr"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wd"), 2}},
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
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 20}},
						[]any{alSym("od"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("data")}, 2}},
						[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sha1_raw",
						[]any{alSym("+"), alSym("od"), 16},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("od")}, 8},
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
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_hmac_sha1_raw",
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("klen"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
			},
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
						alSym("shani"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
							0,
						},
					},
					[]any{alSym("ip_c"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hcp"), 0}},
					[]any{alSym("op_c"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hcp"), 16}},
					[]any{alSym("scr"), alSym("ptr"), []any{alSym("alloca"), 408}},
					[]any{alSym("st"), alSym("ptr"), alSym("scr")},
					[]any{alSym("wp"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 24}},
					[]any{alSym("ipad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 88}},
					[]any{alSym("blk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 152}},
					[]any{alSym("opad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 280}},
					[]any{alSym("oblk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scr"), 344}},
					[]any{alSym("nfull"), alSym("i64"), []any{alSym("shr"), alSym("mlen"), 6}},
					[]any{alSym("rem"), alSym("i64"), []any{alSym("and"), alSym("mlen"), 63}},
					[]any{alSym("j"), alSym("i64"), 0},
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
						alSym("let"),
						[]any{[]any{alSym("kw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ipad"), alSym("j")}}},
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
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					0,
					[]any{alSym("load"), alSym("i64"), alSym("iv"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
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
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("blk"),
					alSym("rem"),
					[]any{alSym("trunc"), alSym("i8"), 128},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("nb"), alSym("i64"), []any{alSym("if"), []any{alSym(">="), alSym("rem"), 56}, 2, 1}}},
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
							alSym("if"),
							[]any{alSym("=="), alSym("nfull"), 0},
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
				[]any{alSym("store"), alSym("i8"), alSym("oblk"), 20, []any{alSym("trunc"), alSym("i8"), 128}},
				[]any{alSym("store"), alSym("i64"), alSym("oblk"), 56, []any{alSym("bswap64"), 672}},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					0,
					[]any{alSym("load"), alSym("i64"), alSym("iv"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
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
						[]any{alSym("store"), alSym("i64"), alSym("st"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 8, 0},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 16, 0},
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
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_hmac_sha1",
			[]any{[]any{alSym("key"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
					[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("msg")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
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
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wk"), 2}},
									8,
								},
							},
							[]any{
								alSym("mlen0"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wm"), 2}},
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
							[]any{alSym("+"), 2, []any{alSym("shr"), []any{alSym("+"), alSym("kcost"), alSym("mlen0")}, 6}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 20}},
						[]any{alSym("ok"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}},
						[]any{alSym("om"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2}},
						[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_hmac_sha1_raw",
						[]any{alSym("+"), alSym("ok"), 16},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ok")}, 8},
						[]any{alSym("+"), alSym("om"), 16},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("om")}, 8},
						[]any{alSym("+"), alSym("oo"), 16},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}
}

// Complete SHA-1 and HMAC-SHA1 routine list merged into `xa-air-rt-w1d-routines`.
func xaAirRtW1dSha1Routines() any {
	return alCons(xaAirRtW1dSha1CompressRoutine(), xaAppendFast(xaAirRtW1dSha1HashRoutines(), xaAirRtW1dHmacSha1Routines()))
}

