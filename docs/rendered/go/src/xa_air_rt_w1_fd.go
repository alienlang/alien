// [Alien pure view (go) | 38 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alApply(fn any, args any) any { _ = args; return fn }

// Returns static data forms: fd/adler error messages, 4 KiB CRC32C table, 1 KiB wasm32 IEEE CRC-32 table,
// and 8 KiB native slicing-by-8 IEEE CRC-32 table.
func xaAirRtW1fData() any {
	return []any{
		[]any{alSym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"},
		[]any{
			alSym("data"),
			"rt_d_w1f_bad_adler_state",
			"string",
			"adler32-*: non-canonical state (expected a, b in 0..65520)",
		},
		[]any{
			alSym("data"),
			"rt_d_w1f_bad_adler_len",
			"string",
			"adler32-combine: len2 must be non-negative",
		},
		[]any{alSym("data"), "rt_d_w1f_no_hw_media", "string", "ALIEN_NO_HW_MEDIA"},
		[]any{alSym("data"), "rt_d_w1f_a64_crc32", "string", "ALIEN_A64_CRC32"},
		[]any{alSym("data"), "rt_d_w1f_crc32c_tab", "raw", xaAirRtW1fCrcTableBytes()},
		[]any{alSym("data"), "rt_d_w1f_crc32_ieee_t0", "raw", xaAirRtW1fCrcIeeeT0Bytes()},
		[]any{alSym("data"), "rt_d_w1f_crc32_ieee_s8", "raw", xaAirRtW1fCrcIeeeS8Bytes()},
		[]any{alSym("data"), "rt_d_w1r5_qrecip", "raw", xaAirRtW1r5QrecipBytes()},
	}
}

// Fold 8 reflected CRC32C (polynomial 0x82F63B78) shift steps into c, for the build-time slicing table.
func xaAirRtW1fCrcSteps(c any, k any) any {
	if (k >= 8) {
		return c
	} else {
		return xaAirRtW1fCrcSteps(
			func() any { if ((c & 1) == 1) { return (alShr(c, 1) ^ 2197175160) }; return alShr(c, 1) }(),
			alWrap((k + 1)),
		)
	}
}

// Build the 256-entry base CRC32C table T0 (byte -> CRC) as a list, accumulating in reverse.
func xaAirRtW1fCrcT0(i any, acc any) any {
	if (i >= 256) {
		return reverse(acc)
	} else {
		return xaAirRtW1fCrcT0(alWrap((i + 1)), alCons(xaAirRtW1fCrcSteps(i, 0), acc))
	}
}

// Derive the next slicing table Tk[i] = (Tk-1[i] >> 8) ^ T0[Tk-1[i] & 255] from the previous table list.
func xaAirRtW1fCrcNext(prev any, t0v any, acc any) any {
	if (prev == nil) {
		return reverse(acc)
	} else {
		x := alHead(prev)
		return xaAirRtW1fCrcNext(alTail(prev), t0v, alCons((alShr(x, 8) ^ alAt(t0v, (x & 255))), acc))
	}
}

// Append the little-endian bytes of each u32 in ws onto acc (reversed), for the raw slicing-table data.
func xaAirRtW1fCrcLeBytes(ws any, acc any) any {
	if (ws == nil) {
		return acc
	} else {
		w := alHead(ws)
		return xaAirRtW1fCrcLeBytes(
			alTail(ws),
			alCons((alShr(w, 24) & 255), alCons((alShr(w, 16) & 255), alCons((alShr(w, 8) & 255), alCons((w & 255), acc)))),
		)
	}
}

// Return the 4 KiB slicing-by-4 CRC32C table (T0..T3, 256 LE u32 each) as a raw byte list for the portable loop.
func xaAirRtW1fCrcTableBytes() any {
	t0 := xaAirRtW1fCrcT0(0, nil)
	t0v := alApply(vec, t0)
	t1 := xaAirRtW1fCrcNext(t0, t0v, nil)
	t2 := xaAirRtW1fCrcNext(t1, t0v, nil)
	t3 := xaAirRtW1fCrcNext(t2, t0v, nil)
	return reverse(
		xaAirRtW1fCrcLeBytes(
			t3,
			xaAirRtW1fCrcLeBytes(t2, xaAirRtW1fCrcLeBytes(t1, xaAirRtW1fCrcLeBytes(t0, nil))),
		),
	)
}

// Fold 8 reflected IEEE 802.3 CRC-32 (polynomial 0xEDB88320) shift steps into c, for build-time tables.
func xaAirRtW1fCrcIeeeSteps(c any, k any) any {
	if (k >= 8) {
		return c
	} else {
		return xaAirRtW1fCrcIeeeSteps(
			func() any { if ((c & 1) == 1) { return (alShr(c, 1) ^ 3988292384) }; return alShr(c, 1) }(),
			alWrap((k + 1)),
		)
	}
}

// Build the 256-entry base IEEE CRC-32 table T0 (byte -> CRC) as a list, accumulating in reverse.
func xaAirRtW1fCrcIeeeT0(i any, acc any) any {
	if (i >= 256) {
		return reverse(acc)
	} else {
		return xaAirRtW1fCrcIeeeT0(alWrap((i + 1)), alCons(xaAirRtW1fCrcIeeeSteps(i, 0), acc))
	}
}

// Return the compact 1 KiB IEEE CRC-32 table T0 (256 LE u32s) for wasm32 so web/WASI bundles stay lean.
func xaAirRtW1fCrcIeeeT0Bytes() any {
	return reverse(xaAirRtW1fCrcLeBytes(xaAirRtW1fCrcIeeeT0(0, nil), nil))
}

// Return the 8 KiB slicing-by-8 IEEE CRC-32 table (T0..T7, 256 LE u32 each) for the native portable fallback.
func xaAirRtW1fCrcIeeeS8Bytes() any {
	t0 := xaAirRtW1fCrcIeeeT0(0, nil)
	t0v := alApply(vec, t0)
	t1 := xaAirRtW1fCrcNext(t0, t0v, nil)
	t2 := xaAirRtW1fCrcNext(t1, t0v, nil)
	t3 := xaAirRtW1fCrcNext(t2, t0v, nil)
	t4 := xaAirRtW1fCrcNext(t3, t0v, nil)
	t5 := xaAirRtW1fCrcNext(t4, t0v, nil)
	t6 := xaAirRtW1fCrcNext(t5, t0v, nil)
	t7 := xaAirRtW1fCrcNext(t6, t0v, nil)
	__th_1 := nil
	__th_2 := xaAirRtW1fCrcLeBytes(t0, __th_1)
	__th_3 := xaAirRtW1fCrcLeBytes(t1, __th_2)
	__th_4 := xaAirRtW1fCrcLeBytes(t2, __th_3)
	__th_5 := xaAirRtW1fCrcLeBytes(t3, __th_4)
	__th_6 := xaAirRtW1fCrcLeBytes(t4, __th_5)
	__th_7 := xaAirRtW1fCrcLeBytes(t5, __th_6)
	__th_8 := xaAirRtW1fCrcLeBytes(t6, __th_7)
	__th_9 := xaAirRtW1fCrcLeBytes(t7, __th_8)
	return reverse(__th_9)
}

// Static quoted AIR routine/sub-form template table part 1.
// local
func xaAirRtW1fTmpls1() any {
	return []any{
		[]any{
			0,
			[]any{alSym("__name__"), alSym("__w__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("off"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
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
							248,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}}},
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
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 3},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u>"), alSym("o"), alSym("n")},
									[]any{alSym("u>"), alSym("__w__"), []any{alSym("-"), alSym("n"), alSym("o")}},
								},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							alSym("__body__"),
						},
					},
				},
			},
		},
		[]any{
			1,
			[]any{alSym("__name__"), alSym("__w__"), alSym("__aff__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("v"), alSym("val")},
					[]any{alSym("off"), alSym("val")},
					[]any{alSym("x"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("tailcall"),
					"rt_w1f_u8_set_word",
					alSym("v"),
					alSym("off"),
					alSym("x"),
					alSym("__w__"),
					alSym("__aff__"),
				},
			},
		},
		[]any{
			2,
			[]any{
				alSym("__name__"),
				alSym("__params__"),
				alSym("__p1__"),
				alSym("__p2__"),
				alSym("__b1__"),
				alSym("__b2__"),
				alSym("__str__"),
				alSym("__pack_rem__"),
				alSym("__planar_rem__"),
				alSym("__dspan__"),
				alSym("__sspan__"),
				alSym("__hw__"),
				alSym("__sw__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				alSym("__params__"),
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("dw"), alSym("i64"), []any{alSym("val->i64"), alSym("dst")}},
						[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("src")}},
					},
					[]any{alSym("$x1"), 22, []any{[]any{alSym("dw")}, []any{alSym("sw")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("ch_v")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{alSym("val->i64"), alSym("doff_v")},
									[]any{
										alSym("or"),
										[]any{alSym("val->i64"), alSym("__p1__")},
										[]any{
											alSym("or"),
											[]any{alSym("val->i64"), alSym("__p2__")},
											[]any{alSym("val->i64"), alSym("cnt_v")},
										},
									},
								},
								7,
							},
							0,
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("doff"),
								alSym("i64"),
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("doff_v")}, 3},
							},
							alSym("__b1__"),
							alSym("__b2__"),
							[]any{
								alSym("ch"),
								alSym("i64"),
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("ch_v")}, 3},
							},
							[]any{
								alSym("cnt"),
								alSym("i64"),
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
							},
							[]any{
								alSym("dlen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
							},
							[]any{
								alSym("slen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sw")}, 3},
							},
							[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("ch"), 2},
								[]any{alSym(">"), alSym("ch"), 4},
								[]any{alSym("<"), alSym("cnt"), 0},
								[]any{alSym("<"), alSym("__str__"), alSym("cnt")},
								[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
								[]any{alSym("u>"), alSym("soff"), alSym("slen")},
								[]any{alSym("u>"), alSym("cnt"), []any{alSym("udiv"), alSym("__pack_rem__"), alSym("ch")}},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("cnt"), 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u>"), alSym("cnt"), alSym("__planar_rem__")},
									[]any{
										alSym("u>"),
										[]any{alSym("-"), alSym("ch"), 1},
										[]any{alSym("udiv"), []any{alSym("-"), alSym("__planar_rem__"), alSym("cnt")}, alSym("__str__")},
									},
								},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("*"), alSym("ch"), alSym("cnt")}, 6}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("dspan"), alSym("i64"), alSym("__dspan__")},
								[]any{alSym("sspan"), alSym("i64"), alSym("__sspan__")},
								[]any{
									alSym("ov"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("dw"), alSym("sw")},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("doff"), alSym("soff")},
												[]any{alSym("u<"), []any{alSym("-"), alSym("soff"), alSym("doff")}, alSym("dspan")},
												[]any{alSym("u<"), []any{alSym("-"), alSym("doff"), alSym("soff")}, alSym("sspan")},
											},
										},
										1,
										0,
									},
								},
								[]any{
									alSym("in_p"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("affine"), 0},
											[]any{alSym("!="), alSym("sb"), 2},
											[]any{alSym("=="), alSym("ov"), 0},
											[]any{
												alSym("=="),
												[]any{alSym("call"), "rt_w1d_vec_writable", []any{alSym("-"), alSym("dw"), 5}},
												1,
											},
										},
										1,
										0,
									},
								},
								[]any{
									alSym("out"),
									alSym("val"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("in_p"), 0},
										alSym("dst"),
										[]any{alSym("call"), "rt_w1f_clone_u8v", alSym("dst"), alSym("dlen"), alSym("sb")},
									},
								},
								[]any{
									alSym("dp"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 11}, alSym("doff")},
								},
								[]any{
									alSym("sp"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("src")}, 11}, alSym("soff")},
								},
								[]any{alSym("done"), alSym("i64"), 0},
							},
							[]any{
								alSym("impl"),
								[]any{
									alSym("wasm32"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">="), alSym("cnt"), 16},
											[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 1}, 0},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -16}},
											alSym("__hw__"),
										},
									},
								},
								[]any{alSym("windows"), []any{alSym("progn")}},
								[]any{
									alSym("aarch64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">="), alSym("cnt"), 16},
											[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 4}, 0},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -16}},
											alSym("__hw__"),
										},
									},
								},
								[]any{
									alSym("portable"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">="), alSym("cnt"), 16},
											[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 12}, 0},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -16}},
											alSym("__hw__"),
										},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("<"), alSym("done"), alSym("cnt")}, alSym("__sw__")},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			3,
			[]any{
				alSym("__name__"),
				alSym("__params__"),
				alSym("__n__"),
				alSym("__v__"),
				alSym("__c0__"),
				alSym("__c1__"),
				alSym("__c2__"),
				alSym("__body__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				alSym("__params__"),
				alSym("->"),
				[]any{alSym("i64")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("+"), alSym("__n__"), 1}, 6}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("prev"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("toff")}, alSym("__c0__")},
						},
						[]any{alSym("tot"), alSym("i64"), 0},
						[]any{alSym("__v__"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("prev"), 0},
							[]any{alSym("u>"), alSym("prev"), alSym("min_t")},
						},
						[]any{alSym("ret"), -1},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("__v__"), alSym("__n__")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nxt"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("toff")}, alSym("__c1__")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("nxt"), alSym("prev")},
									[]any{alSym("u>"), alSym("nxt"), alSym("min_t")},
									[]any{alSym("u>"), []any{alSym("-"), alSym("nxt"), alSym("prev")}, 65536},
								},
								[]any{alSym("ret"), -1},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("nt"), alSym("i64"), []any{alSym("-"), alSym("nxt"), alSym("prev")}}},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), []any{alSym("-"), 4611686018427387903, alSym("tot")}, alSym("nt")},
									[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), alSym("nt")}},
									[]any{alSym("set!"), alSym("tot"), 4611686018427387903},
								},
							},
							[]any{alSym("set!"), alSym("prev"), alSym("nxt")},
						},
						[]any{alSym("set!"), alSym("__v__"), []any{alSym("+"), alSym("__v__"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sb"), 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("tot"), 6}},
						},
					},
					[]any{alSym("set!"), alSym("__v__"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("__v__"), alSym("__n__")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									true,
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("toff")}, alSym("__c2__")},
								},
								[]any{
									alSym("t1"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("toff")}, alSym("__c1__")},
								},
								[]any{alSym("saw"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), true, alSym("t1")},
								alSym("__body__"),
								[]any{alSym("set!"), true, []any{alSym("+"), true, 1}},
							},
						},
						[]any{alSym("set!"), alSym("__v__"), []any{alSym("+"), alSym("__v__"), 1}},
					},
					[]any{alSym("ret"), alSym("tot")},
				},
			},
		},
		[]any{
			4,
			[]any{alSym("__name__"), alSym("__aff__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("op"), alSym("val")},
					[]any{alSym("dst"), alSym("val")},
					[]any{alSym("doff"), alSym("val")},
					[]any{alSym("a"), alSym("val")},
					[]any{alSym("aoff"), alSym("val")},
					[]any{alSym("b"), alSym("val")},
					[]any{alSym("boff"), alSym("val")},
					[]any{alSym("cnt"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("tailcall"),
					"rt_w1f_u8_byte_op",
					alSym("op"),
					alSym("dst"),
					alSym("doff"),
					alSym("a"),
					alSym("aoff"),
					alSym("b"),
					alSym("boff"),
					alSym("cnt"),
					alSym("__aff__"),
				},
			},
		},
		[]any{
			5,
			[]any{alSym("__name__"), alSym("__p1__"), alSym("__fn__"), alSym("__aff__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("dst"), alSym("val")},
					[]any{alSym("doff"), alSym("val")},
					[]any{alSym("src"), alSym("val")},
					[]any{alSym("soff"), alSym("val")},
					[]any{alSym("__p1__"), alSym("val")},
					[]any{alSym("cnt"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("tailcall"),
					alSym("__fn__"),
					alSym("dst"),
					alSym("doff"),
					alSym("src"),
					alSym("soff"),
					alSym("__p1__"),
					alSym("cnt"),
					alSym("__aff__"),
				},
			},
		},
		[]any{
			6,
			[]any{
				alSym("__name__"),
				alSym("__p1__"),
				alSym("__p2__"),
				alSym("__p3__"),
				alSym("__fn__"),
				alSym("__aff__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("dst"), alSym("val")},
					[]any{alSym("doff"), alSym("val")},
					[]any{alSym("__p1__"), alSym("val")},
					[]any{alSym("__p2__"), alSym("val")},
					[]any{alSym("__p3__"), alSym("val")},
					[]any{alSym("ch"), alSym("val")},
					[]any{alSym("cnt"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("tailcall"),
					alSym("__fn__"),
					alSym("dst"),
					alSym("doff"),
					alSym("__p1__"),
					alSym("__p2__"),
					alSym("__p3__"),
					alSym("ch"),
					alSym("cnt"),
					alSym("__aff__"),
				},
			},
		},
		[]any{
			7,
			[]any{alSym("__name__"), alSym("__aff__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("dst"), alSym("val")},
					[]any{alSym("doff"), alSym("val")},
					[]any{alSym("s0"), alSym("val")},
					[]any{alSym("s1"), alSym("val")},
					[]any{alSym("s2"), alSym("val")},
					[]any{alSym("s3"), alSym("val")},
					[]any{alSym("offs"), alSym("val")},
					[]any{alSym("spec"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("tailcall"),
					"rt_w1f_u8_macc",
					alSym("dst"),
					alSym("doff"),
					alSym("s0"),
					alSym("s1"),
					alSym("s2"),
					alSym("s3"),
					alSym("offs"),
					alSym("spec"),
					alSym("__aff__"),
				},
			},
		},
		[]any{
			8,
			[]any{
				alSym("__name__"),
				alSym("__p1__"),
				alSym("__p2__"),
				alSym("__p3__"),
				alSym("__fn__"),
				alSym("__aff__"),
			},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("__p1__"), alSym("val")},
					[]any{alSym("doff"), alSym("val")},
					[]any{alSym("__p2__"), alSym("val")},
					[]any{alSym("__p3__"), alSym("val")},
					[]any{alSym("tidx"), alSym("val")},
					[]any{alSym("tw"), alSym("val")},
					[]any{alSym("toff"), alSym("val")},
					[]any{alSym("params"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("tailcall"),
					alSym("__fn__"),
					alSym("__p1__"),
					alSym("doff"),
					alSym("__p2__"),
					alSym("__p3__"),
					alSym("tidx"),
					alSym("tw"),
					alSym("toff"),
					alSym("params"),
					alSym("__aff__"),
				},
			},
		},
		[]any{
			9,
			[]any{alSym("__name__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("dst"), alSym("val")},
					[]any{alSym("doff_v"), alSym("val")},
					[]any{alSym("src"), alSym("val")},
					[]any{alSym("soff_v"), alSym("val")},
					[]any{alSym("cnt_v"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("dw"), alSym("i64"), []any{alSym("val->i64"), alSym("dst")}},
						[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("src")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("dw")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, -5},
								248,
							},
							248,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("dw")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 5},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("sw")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sw")}, -5},
								248,
							},
							248,
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("sw")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{alSym("val->i64"), alSym("doff_v")},
									[]any{
										alSym("or"),
										[]any{alSym("val->i64"), alSym("soff_v")},
										[]any{alSym("val->i64"), alSym("cnt_v")},
									},
								},
								7,
							},
							0,
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					alSym("__body__"),
				},
			},
		},
		[]any{
			10,
			[]any{alSym("__name__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("flt_v"), alSym("val")},
					[]any{alSym("bpp_v"), alSym("val")},
					[]any{alSym("dst"), alSym("val")},
					[]any{alSym("doff_v"), alSym("val")},
					[]any{alSym("raw"), alSym("val")},
					[]any{alSym("roff_v"), alSym("val")},
					[]any{alSym("prev"), alSym("val")},
					[]any{alSym("poff_v"), alSym("val")},
					[]any{alSym("rb_v"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{alSym("val->i64"), alSym("flt_v")},
								[]any{alSym("val->i64"), alSym("bpp_v")},
							},
							7,
						},
						0,
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{alSym("val->i64"), alSym("doff_v")},
								[]any{
									alSym("or"),
									[]any{alSym("val->i64"), alSym("roff_v")},
									[]any{
										alSym("or"),
										[]any{alSym("val->i64"), alSym("poff_v")},
										[]any{alSym("val->i64"), alSym("rb_v")},
									},
								},
							},
							7,
						},
						0,
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("dbase"), alSym("i64")}, []any{alSym("dlen"), alSym("i64")}},
					[]any{alSym("call"), "rt_mut_bytes_resolve", alSym("dst")},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("rbase"), alSym("i64")}, []any{alSym("rlen"), alSym("i64")}},
						[]any{alSym("call"), "rt_mut_bytes_src_resolve", alSym("raw")},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("pbase"), alSym("i64")}, []any{alSym("plen"), alSym("i64")}},
							[]any{alSym("call"), "rt_mut_bytes_src_resolve", alSym("prev")},
							alSym("__body__"),
						},
					},
				},
			},
		},
		[]any{
			11,
			[]any{alSym("__name__"), alSym("__mode__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("fd_v"), alSym("val")},
					[]any{alSym("off_v"), alSym("val")},
					[]any{alSym("len_v"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("tailcall"),
					"rt_w1f_fallocate",
					alSym("fd_v"),
					alSym("off_v"),
					alSym("len_v"),
					alSym("__mode__"),
				},
			},
		},
		[]any{
			12,
			[]any{alSym("__name__"), alSym("__len__"), alSym("__tg__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("dst"), alSym("val")},
					[]any{alSym("dlen"), alSym("i64")},
					[]any{alSym("sb"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("total"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), alSym("__len__"), 23}, -8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sb"), 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("shr"), alSym("total"), 6}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("total")}},
							[]any{alSym("dsrc"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
						},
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
							[]any{alSym("or"), []any{alSym("shl"), alSym("total"), 8}, alSym("__tg__")},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}},
					},
				},
			},
		},
		[]any{
			20,
			[]any{alSym("__n__")},
			[]any{
				[]any{
					alSym("set!"),
					alSym("a"),
					[]any{
						alSym("+"),
						alSym("a"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), alSym("q"), alSym("__n__")},
						},
					},
				},
				[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
			},
		},
		[]any{
			21,
			[]any{alSym("__n__")},
			[]any{
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("dptr"),
					alSym("__n__"),
					[]any{
						alSym("load"),
						alSym("i8"),
						alSym("lptr"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), alSym("sptr"), alSym("__n__")},
						},
					},
				},
			},
		},
		[]any{
			22,
			[]any{alSym("__v__")},
			[]any{
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("__v__"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("__v__")}, -5},
								248,
							},
							248,
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("__v__")},
				},
			},
		},
		[]any{
			23,
			[]any{alSym("__v__"), alSym("__tg__")},
			[]any{
				[]any{alSym("!="), []any{alSym("and"), alSym("__v__"), 7}, 5},
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("__v__")}, -5},
						248,
					},
					alSym("__tg__"),
				},
			},
		},
		[]any{
			24,
			[]any{alSym("__v__"), alSym("__sp__"), alSym("__n__")},
			[]any{
				[]any{
					alSym("__v__"),
					[]any{alSym("vec"), alSym("i32"), 4},
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("__sp__"), alSym("__n__")},
				},
			},
		},
		[]any{
			25,
			[]any{alSym("__dp__"), alSym("__n__"), alSym("__v__")},
			[]any{
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i32"), 4},
					alSym("__dp__"),
					alSym("__n__"),
					alSym("__v__"),
				},
			},
		},
	}
}

// Static quoted AIR routine/sub-form template table part 2.
// local
func xaAirRtW1fTmpls2() any {
	return []any{
		[]any{
			26,
			[]any{alSym("__v__"), alSym("__sp__"), alSym("__n__")},
			[]any{
				[]any{
					alSym("__v__"),
					[]any{alSym("vec"), alSym("i32"), 8},
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("__sp__"), alSym("__n__")},
				},
			},
		},
		[]any{
			27,
			[]any{alSym("__dp__"), alSym("__n__"), alSym("__v__")},
			[]any{
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i32"), 8},
					alSym("__dp__"),
					alSym("__n__"),
					alSym("__v__"),
				},
			},
		},
		[]any{
			28,
			[]any{alSym("__w__"), alSym("__n__")},
			[]any{
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i64"), alSym("__w__")},
					alSym("dp"),
					alSym("__n__"),
					alSym("v"),
				},
			},
		},
		[]any{
			29,
			[]any{alSym("__dp__"), alSym("__sp__"), alSym("__n__"), alSym("__dend__"), alSym("__send__")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("adv"), alSym("i64"), []any{alSym("-"), 32, []any{alSym("and"), alSym("d"), 31}}},
					[]any{
						alSym("__dp__"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("adv")}},
					},
					[]any{
						alSym("__sp__"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("s"), alSym("adv")}},
					},
					[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("__n__"), alSym("adv")}},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i32"), 8},
					[]any{alSym("i64->ptr"), alSym("d")},
					0,
					[]any{
						alSym("vload"),
						[]any{alSym("vec"), alSym("i32"), 8},
						[]any{alSym("i64->ptr"), alSym("s")},
						0,
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u>="), alSym("rem"), 256},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("$x1"),
								26,
								[]any{
									[]any{alSym("v0"), alSym("__sp__"), 0},
									[]any{alSym("v1"), alSym("__sp__"), 32},
									[]any{alSym("v2"), alSym("__sp__"), 64},
									[]any{alSym("v3"), alSym("__sp__"), 96},
								},
							},
						},
						[]any{
							alSym("$x1"),
							27,
							[]any{
								[]any{alSym("__dp__"), 0, alSym("v0")},
								[]any{alSym("__dp__"), 32, alSym("v1")},
								[]any{alSym("__dp__"), 64, alSym("v2")},
								[]any{alSym("__dp__"), 96, alSym("v3")},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("$x1"),
								26,
								[]any{
									[]any{alSym("v4"), alSym("__sp__"), 128},
									[]any{alSym("v5"), alSym("__sp__"), 160},
									[]any{alSym("v6"), alSym("__sp__"), 192},
									[]any{alSym("v7"), alSym("__sp__"), 224},
								},
							},
						},
						[]any{
							alSym("$x1"),
							27,
							[]any{
								[]any{alSym("__dp__"), 128, alSym("v4")},
								[]any{alSym("__dp__"), 160, alSym("v5")},
								[]any{alSym("__dp__"), 192, alSym("v6")},
								[]any{alSym("__dp__"), 224, alSym("v7")},
							},
						},
					},
					[]any{alSym("set!"), alSym("__dp__"), []any{alSym("ptr+"), alSym("__dp__"), 256}},
					[]any{alSym("set!"), alSym("__sp__"), []any{alSym("ptr+"), alSym("__sp__"), 256}},
					[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 256}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u>="), alSym("rem"), 32},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i32"), 8},
						alSym("__dp__"),
						0,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("__sp__"), 0},
					},
					[]any{alSym("set!"), alSym("__dp__"), []any{alSym("ptr+"), alSym("__dp__"), 32}},
					[]any{alSym("set!"), alSym("__sp__"), []any{alSym("ptr+"), alSym("__sp__"), 32}},
					[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 32}},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i32"), 8},
					alSym("__dend__"),
					0,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("__send__"), 0},
				},
			},
		},
		[]any{
			30,
			[]any{alSym("__dp__"), alSym("__sp__"), alSym("__n__"), alSym("__dend__"), alSym("__send__")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("__dp__"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("d")}},
					[]any{alSym("__sp__"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("s")}},
					[]any{alSym("rem"), alSym("i64"), alSym("__n__")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("rem"), 64},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v0"),
								[]any{alSym("vec"), alSym("i32"), 8},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("__sp__"), 0},
							},
							[]any{
								alSym("v1"),
								[]any{alSym("vec"), alSym("i32"), 8},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("__sp__"), 32},
							},
						},
						[]any{alSym("vstore"), []any{alSym("vec"), alSym("i32"), 8}, alSym("__dp__"), 0, alSym("v0")},
						[]any{alSym("vstore"), []any{alSym("vec"), alSym("i32"), 8}, alSym("__dp__"), 32, alSym("v1")},
						[]any{alSym("set!"), alSym("__dp__"), []any{alSym("ptr+"), alSym("__dp__"), 64}},
						[]any{alSym("set!"), alSym("__sp__"), []any{alSym("ptr+"), alSym("__sp__"), 64}},
						[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 64}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("rem"), 32},
					[]any{
						alSym("progn"),
						[]any{
							alSym("vstore"),
							[]any{alSym("vec"), alSym("i32"), 8},
							alSym("__dp__"),
							0,
							[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("__sp__"), 0},
						},
						[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 32}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("rem"), 0},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i32"), 8},
						alSym("__dend__"),
						0,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("__send__"), 0},
					},
				},
			},
		},
		[]any{
			31,
			[]any{alSym("__v__"), alSym("__a__"), alSym("__n__")},
			[]any{
				[]any{
					alSym("__v__"),
					alSym("i64"),
					[]any{
						alSym("zext"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i32"),
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("+"),
									alSym("tbase"),
									[]any{alSym("shl"), []any{alSym("and"), alSym("__a__"), 255}, 2},
								},
							},
							alSym("__n__"),
						},
					},
				},
			},
		},
		[]any{
			32,
			[]any{alSym("__v__"), alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("__v__"), alSym("__a__")}, 0},
					[]any{alSym("set!"), alSym("__b__"), []any{alSym("or"), alSym("__b__"), alSym("__c0__")}},
				},
			},
		},
		[]any{
			33,
			[]any{alSym("__v__")},
			[]any{
				alSym("impl"),
				[]any{alSym("wasm32"), []any{alSym("progn")}},
				[]any{alSym("windows"), []any{alSym("progn")}},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 4}, 0},
						[]any{alSym("set!"), alSym("__v__"), 1},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 4}, 0},
						[]any{alSym("set!"), alSym("__v__"), 1},
					},
				},
			},
		},
		[]any{
			34,
			[]any{alSym("__c0__"), alSym("__a__"), alSym("__b__")},
			[]any{
				alSym("impl"),
				[]any{alSym("wasm32"), []any{alSym("progn")}},
				[]any{alSym("windows"), []any{alSym("progn")}},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("fbm"), alSym("i64"), alSym("__c0__")},
							[]any{
								alSym("hd"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_r5_color_hw",
									alSym("fbm"),
									alSym("dp_r"),
									alSym("yp_r"),
									alSym("__a__"),
									alSym("__b__"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("hd"), 0},
							[]any{alSym("set!"), alSym("done"), alSym("hd")},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("fbm"), alSym("i64"), alSym("__c0__")},
							[]any{
								alSym("hd"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_r5_png_unfilter_hw",
									alSym("fbm"),
									alSym("dp_r"),
									alSym("yp_r"),
									alSym("__a__"),
									alSym("__b__"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("hd"), 0},
							[]any{alSym("set!"), alSym("done"), alSym("hd")},
						},
					},
				},
			},
		},
		[]any{
			35,
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("done"), alSym("__a__")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rc"), alSym("i64"), alSym("__b__")}},
					[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
					[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, alSym("__c0__")},
					[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
					[]any{alSym("set!"), alSym("done"), []any{alSym("+"), alSym("done"), alSym("rc")}},
				},
			},
		},
		[]any{
			36,
			[]any{alSym("__v__"), alSym("__p1__"), alSym("__n__")},
			[]any{
				[]any{
					alSym("__v__"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("__p1__")}, alSym("__n__")},
				},
			},
		},
		[]any{
			37,
			[]any{alSym("__v__"), alSym("__a__")},
			[]any{
				[]any{
					alSym("__v__"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("__a__")}, 3},
				},
			},
		},
		[]any{
			38,
			[]any{alSym("__p1__"), alSym("__n__"), alSym("__v__")},
			[]any{
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("__p1__")},
					alSym("__n__"),
					alSym("__v__"),
				},
			},
		},
		[]any{
			39,
			[]any{alSym("__n__"), alSym("__s__")},
			[]any{
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("ptrs")},
					alSym("__n__"),
					[]any{
						alSym("+"),
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("__s__")}, 11},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("o2")}, alSym("__n__")},
					},
				},
			},
		},
		[]any{
			40,
			[]any{alSym("__v__"), alSym("__s__")},
			[]any{
				[]any{
					alSym("__v__"),
					alSym("i8"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("__s__"), 4},
						[]any{alSym("load"), alSym("i8"), alSym("sptr"), alSym("__s__")},
						[]any{
							alSym("trunc"),
							alSym("i8"),
							[]any{alSym("if"), []any{alSym("=="), alSym("__s__"), 4}, 0, 255},
						},
					},
				},
			},
		},
		[]any{
			41,
			[]any{alSym("__n__"), alSym("__ty__")},
			[]any{
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("n"), alSym("__n__")},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("w0"), alSym("__ty__"), []any{alSym("load"), alSym("__ty__"), alSym("sp"), 0}},
							[]any{
								alSym("w1"),
								alSym("__ty__"),
								[]any{
									alSym("load"),
									alSym("__ty__"),
									alSym("sp"),
									[]any{alSym("-"), alSym("n"), alSym("__n__")},
								},
							},
						},
						[]any{alSym("store"), alSym("__ty__"), alSym("dp"), 0, alSym("w0")},
						[]any{
							alSym("store"),
							alSym("__ty__"),
							alSym("dp"),
							[]any{alSym("-"), alSym("n"), alSym("__n__")},
							alSym("w1"),
						},
						[]any{alSym("ret"), alSym("dst")},
					},
				},
			},
		},
		[]any{
			42,
			[]any{alSym("__a__"), alSym("__n__")},
			[]any{
				[]any{
					alSym("store"),
					alSym("i16"),
					[]any{alSym("i64->ptr"), alSym("dp")},
					alSym("__a__"),
					[]any{
						alSym("trunc"),
						alSym("i16"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("bits"), alSym("__n__")}, 0},
							alSym("v"),
							0,
						},
					},
				},
			},
		},
		[]any{
			44,
			[]any{alSym("__v__"), alSym("__a__")},
			[]any{[]any{alSym("__v__"), alSym("i64"), []any{alSym("val->i64"), alSym("__a__")}}},
		},
		[]any{
			46,
			[]any{alSym("__v__"), alSym("__a__")},
			[]any{
				[]any{
					alSym("__v__"),
					alSym("i64"),
					[]any{alSym("+"), []any{alSym("val->i64"), alSym("__a__")}, 11},
				},
			},
		},
		[]any{
			47,
			[]any{alSym("__body__")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_media_hw_flags"}},
					},
					[]any{alSym("f"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("p"), 0}},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("f"), 0}, []any{alSym("ret"), alSym("f")}},
				alSym("__body__"),
			},
		},
	}
}

// Look up a numeric template id in the static template table.
// local
func xaAirRtW1fFind(k any, ts any) any {
	if (ts == nil) {
		panic("xa-air-rt-w1f-find: unknown template")
	} else if (alHead(alHead(ts)) == k) {
		return alHead(ts)
	} else {
		return xaAirRtW1fFind(k, alTail(ts))
	}
}

// Prepend reversed lists of spliced forms onto `acc` (tail-recursive).
// local
func xaAirRtW1fFlat(xss any, acc any) any {
	if (xss == nil) {
		return acc
	} else {
		return xaAirRtW1fFlat(alTail(xss), xaAppendFast(alHead(xss), acc))
	}
}

// Expand `$x0` (single-form template) and `$x1` (spliced multi-row template) forms in one tail-recursive pass.
// local
func xaAirRtW1fWalk(pending any, done any, stk any, tmpls any) any {
	if (pending == nil) {
		built := reverse(done)
		if (stk == nil) {
			return built
		} else {
			up := alHead(stk)
			return xaAirRtW1fWalk(alHead(up), alCons(built, alTail(up)), alTail(stk), tmpls)
		}
	} else if pairp(alHead(pending)) {
		el := alHead(pending)
		if alEq(alHead(el), alSym("$x0")) {
			e := xaAirRtW1fFind(nth(1, el), tmpls)
			sub := alHead(xaAirRtSubRows(nth(2, e), nth(1, e), []any{alTail(alTail(el))}, nil))
			return xaAirRtW1fWalk(alCons(sub, alTail(pending)), done, stk, tmpls)
		} else if alEq(alHead(el), alSym("$x1")) {
			e := xaAirRtW1fFind(nth(1, el), tmpls)
			subs := xaAirRtSubRows(nth(2, e), nth(1, e), nth(2, el), nil)
			return xaAirRtW1fWalk(xaAirRtW1fFlat(reverse(subs), alTail(pending)), done, stk, tmpls)
		} else {
			return xaAirRtW1fWalk(el, nil, alCons(alCons(alTail(pending), done), stk), tmpls)
		}
	} else {
		return xaAirRtW1fWalk(alTail(pending), alCons(alHead(pending), done), stk, tmpls)
	}
}

// Expand a list of static quoted part lists into verbatim AIR routines in a single pass.
// Items with `->` at index 3 are verbatim `(routine ...)` forms; others are `(routine name tid args...)`.
// local
func xaAirRtW1fExpand(parts any, items any, tmpls any, acc any) any {
	if (!(items == nil)) {
		it := alHead(items)
		r := func() any {
			if alEq(nth(3, it), alSym("->")) {
				return it
			} else {
				e := xaAirRtW1fFind(nth(2, it), tmpls)
				return alHead(xaAirRtSubRows(nth(2, e), nth(1, e), []any{alCons(nth(1, it), alTail(alTail(alTail(it))))}, nil))
			}
		}()
		return xaAirRtW1fExpand(parts, alTail(items), tmpls, alCons(xaAirRtW1fWalk(r, nil, nil, tmpls), acc))
	} else if (parts == nil) {
		return reverse(acc)
	} else {
		return xaAirRtW1fExpand(alTail(parts), alHead(parts), tmpls, acc)
	}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 1.
// local
func xaAirRtW1fPart01() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1f_flags",
			[]any{[]any{alSym("af"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("mode"), alSym("i64"), []any{alSym("and"), alSym("af"), 3}},
					[]any{alSym("kf"), alSym("i64"), alSym("mode")},
				},
				[]any{
					alSym("$x1"),
					32,
					[]any{
						[]any{alSym("af"), 4, alSym("kf"), 64},
						[]any{alSym("af"), 8, alSym("kf"), 128},
						[]any{alSym("af"), 16, alSym("kf"), 512},
						[]any{alSym("af"), 32, alSym("kf"), 1024},
						[]any{
							alSym("af"),
							64,
							alSym("kf"),
							[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 131072, 32768},
						},
						[]any{alSym("af"), 128, alSym("kf"), 2048},
						[]any{alSym("af"), 384, alSym("kf"), 256},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("or"),
						alSym("kf"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 524288, 524288},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_open",
			[]any{
				[]any{alSym("path"), alSym("val")},
				[]any{alSym("flags"), alSym("val")},
				[]any{alSym("mode"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("path")}, 7}, 2},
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
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("flags")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("mode")}, 7}, 0},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x1"),
						37,
						[]any{[]any{alSym("af"), alSym("flags")}, []any{alSym("am"), alSym("mode")}},
					},
					[]any{alSym("kf"), alSym("i64"), []any{alSym("call"), "rt_w1f_flags", alSym("af")}},
					[]any{
						alSym("cpath"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
					},
					[]any{alSym("rc"), alSym("i64"), -4},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("rc"), -4},
					[]any{
						alSym("set!"),
						alSym("rc"),
						[]any{alSym("sys"), alSym("openat"), -100, alSym("cpath"), alSym("kf"), alSym("am")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("rc"), 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("af"), 256}, 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{
								alSym("src"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1s_stat_fd", alSym("rc"), alSym("st")},
							},
							[]any{
								alSym("fmode"),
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
								[]any{alSym("!="), []any{alSym("and"), alSym("fmode"), 61440}, 32768},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("rc")},
								[]any{alSym("set!"), alSym("rc"), -22},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_close",
			[]any{[]any{alSym("fd_v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("fd"), 2147483647},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rc"), alSym("i64"), []any{alSym("sys"), alSym("close"), alSym("fd")}}},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_size",
			[]any{[]any{alSym("fd_v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("fd"), 2147483647},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
						[]any{
							alSym("rc"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("rc"), 0},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("fsize"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 8}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("fsize"), -1152921504606846976},
								[]any{alSym("<="), alSym("fsize"), 1152921504606846975},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("fsize"), 3}}},
							[]any{alSym("tailcall"), "rt_i64_to_val", alSym("fsize")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_pread",
			[]any{
				[]any{alSym("fd_v"), alSym("val")},
				[]any{alSym("len_v"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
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
					[]any{
						alSym("$x1"),
						37,
						[]any{
							[]any{alSym("fd"), alSym("fd_v")},
							[]any{alSym("rlen"), alSym("len_v")},
							[]any{alSym("off"), alSym("off_v")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("off"), 0},
						[]any{alSym("u>"), alSym("fd"), 2147483647},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("rlen"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("rlen"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("rlen"), 67108864},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("rlen")}},
						[]any{
							alSym("buf"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
						},
						[]any{alSym("done"), alSym("i64"), 0},
					},
					[]any{
						alSym("$x0"),
						35,
						alSym("rlen"),
						[]any{
							alSym("sys"),
							alSym("pread64"),
							alSym("fd"),
							[]any{alSym("+"), alSym("buf"), alSym("done")},
							[]any{alSym("-"), alSym("rlen"), alSym("done")},
							[]any{alSym("+"), alSym("off"), alSym("done")},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("done"), alSym("rlen")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("done"), 0},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("shrunk"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("done")}}},
								[]any{
									alSym("memcpy"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("shrunk")}, 2}, 16},
									},
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
									},
									alSym("done"),
								},
								[]any{alSym("ret"), alSym("shrunk")},
							},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_pwrite",
			[]any{
				[]any{alSym("fd_v"), alSym("val")},
				[]any{alSym("data_v"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("data_v")}, 7}, 2},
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
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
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
					[]any{
						alSym("$x1"),
						37,
						[]any{[]any{alSym("fd"), alSym("fd_v")}, []any{alSym("off"), alSym("off_v")}},
					},
					[]any{
						alSym("co"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("data_v")}, 2},
					},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("co")}, 8},
					},
					[]any{alSym("buf"), alSym("i64"), []any{alSym("+"), alSym("co"), 16}},
					[]any{alSym("done"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("fd"), 2147483647},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("off"), 0},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -22, 3}}},
				},
				[]any{
					alSym("$x0"),
					35,
					alSym("slen"),
					[]any{
						alSym("sys"),
						alSym("pwrite64"),
						alSym("fd"),
						[]any{alSym("+"), alSym("buf"), alSym("done")},
						[]any{alSym("-"), alSym("slen"), alSym("done")},
						[]any{alSym("+"), alSym("off"), alSym("done")},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("done"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_write_append",
			[]any{[]any{alSym("fd_v"), alSym("val")}, []any{alSym("data_v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("data_v")}, 7}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
					},
					[]any{
						alSym("co"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("data_v")}, 2},
					},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("co")}, 8},
					},
					[]any{alSym("buf"), alSym("i64"), []any{alSym("+"), alSym("co"), 16}},
					[]any{alSym("done"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("fd"), 2147483647},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
				},
				[]any{
					alSym("$x0"),
					35,
					alSym("slen"),
					[]any{
						alSym("sys"),
						alSym("write"),
						alSym("fd"),
						[]any{alSym("+"), alSym("buf"), alSym("done")},
						[]any{alSym("-"), alSym("slen"), alSym("done")},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("done"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_pread_u8",
			[]any{
				[]any{alSym("fd_v"), alSym("val")},
				[]any{alSym("len_v"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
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
					[]any{
						alSym("$x1"),
						37,
						[]any{
							[]any{alSym("fd"), alSym("fd_v")},
							[]any{alSym("rlen"), alSym("len_v")},
							[]any{alSym("off"), alSym("off_v")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("off"), 0},
						[]any{alSym("<"), alSym("rlen"), 0},
						[]any{alSym("u>"), alSym("fd"), 2147483647},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("rlen"), 0},
					[]any{
						alSym("ret"),
						[]any{
							alSym("call"),
							"rt_b_u8_vec_make",
							[]any{alSym("fix-word"), 0},
							[]any{alSym("fix-word"), 0},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("rlen"), 67108864},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("u8v"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_b_u8_vec_make",
								[]any{alSym("fix-word"), []any{alSym("shl"), alSym("rlen"), 3}},
								[]any{alSym("fix-word"), 0},
							},
						},
						[]any{
							alSym("base"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("u8v")}, 5}, 16},
						},
						[]any{alSym("done"), alSym("i64"), 0},
					},
					[]any{
						alSym("$x0"),
						35,
						alSym("rlen"),
						[]any{
							alSym("sys"),
							alSym("pread64"),
							alSym("fd"),
							[]any{alSym("+"), alSym("base"), alSym("done")},
							[]any{alSym("-"), alSym("rlen"), alSym("done")},
							[]any{alSym("+"), alSym("off"), alSym("done")},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj0"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("u8v")}, 5}},
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("done")}, 7}, -8},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								alSym("totb"),
								[]any{
									alSym("shr"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj0")}, 0},
									8,
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
									[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("pp"),
									0,
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
								},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("done")},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("done"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("u8v")}, 5}, 16},
											},
											alSym("done"),
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj0")}, 8, alSym("done")},
						[]any{alSym("ret"), alSym("u8v")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_pwrite_u8",
			[]any{
				[]any{alSym("fd_v"), alSym("val")},
				[]any{alSym("buf_v"), alSym("val")},
				[]any{alSym("boff_v"), alSym("val")},
				[]any{alSym("blen_v"), alSym("val")},
				[]any{alSym("foff_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("bw"), alSym("i64"), []any{alSym("val->i64"), alSym("buf_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("bw"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_u8v"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("boff_v")}, 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("blen_v")}, 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("foff_v")}, 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("bw"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							248,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_u8v"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("vlen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}},
							[]any{
								alSym("$x1"),
								37,
								[]any{
									[]any{alSym("fd"), alSym("fd_v")},
									[]any{alSym("boff"), alSym("boff_v")},
									[]any{alSym("blen"), alSym("blen_v")},
									[]any{alSym("foff"), alSym("foff_v")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("boff"), 0},
								[]any{alSym("<"), alSym("blen"), 0},
								[]any{alSym("u>"), []any{alSym("+"), alSym("boff"), alSym("blen")}, alSym("vlen")},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("fd"), 2147483647},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("foff"), 0},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -22, 3}}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("base"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), alSym("bw"), 5}, 16, alSym("boff")},
								},
								[]any{alSym("done"), alSym("i64"), 0},
							},
							[]any{
								alSym("$x0"),
								35,
								alSym("blen"),
								[]any{
									alSym("sys"),
									alSym("pwrite64"),
									alSym("fd"),
									[]any{alSym("+"), alSym("base"), alSym("done")},
									[]any{alSym("-"), alSym("blen"), alSym("done")},
									[]any{alSym("+"), alSym("foff"), alSym("done")},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("done"), 3}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_fdatasync",
			[]any{[]any{alSym("fd_v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
					},
					[]any{alSym("rc"), alSym("i64"), -4},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("fd"), 2147483647},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("rc"), -4},
					[]any{alSym("set!"), alSym("rc"), []any{alSym("sys"), alSym("fdatasync"), alSym("fd")}},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_ftruncate",
			[]any{[]any{alSym("fd_v"), alSym("val")}, []any{alSym("sz_v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("sz_v")}, 7}, 0},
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
					[]any{
						alSym("$x1"),
						37,
						[]any{[]any{alSym("fd"), alSym("fd_v")}, []any{alSym("sz"), alSym("sz_v")}},
					},
					[]any{alSym("rc"), alSym("i64"), -4},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("fd"), 2147483647},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("rc"), -4},
					[]any{
						alSym("set!"),
						alSym("rc"),
						[]any{alSym("sys"), alSym("ftruncate"), alSym("fd"), alSym("sz")},
					},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
			},
		},
	}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 2.
// local
func xaAirRtW1fPart02() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_fd_fsync_dir",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("path")}, 7}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("cpath"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
					},
					[]any{
						alSym("oflags"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 589824, 540672},
					},
					[]any{alSym("fd"), alSym("i64"), -4},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("fd"), -4},
					[]any{
						alSym("set!"),
						alSym("fd"),
						[]any{alSym("sys"), alSym("openat"), -100, alSym("cpath"), alSym("oflags"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("fd"), 0},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("fd"), 3}}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rc"), alSym("i64"), -4}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), alSym("rc"), -4},
						[]any{alSym("set!"), alSym("rc"), []any{alSym("sys"), alSym("fsync"), alSym("fd")}},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fd_flock",
			[]any{[]any{alSym("fd_v"), alSym("val")}, []any{alSym("op_v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("op_v")}, 7}, 0},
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
					[]any{
						alSym("$x1"),
						37,
						[]any{[]any{alSym("fd"), alSym("fd_v")}, []any{alSym("op"), alSym("op_v")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("fd"), 2147483647},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("op"), 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("op"), -16}, 0},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -22, 3}}},
				},
				[]any{
					alSym("let*"),
					[]any{[]any{alSym("kop"), alSym("i64"), 0}},
					[]any{
						alSym("$x1"),
						32,
						[]any{
							[]any{alSym("op"), 1, alSym("kop"), 1},
							[]any{alSym("op"), 2, alSym("kop"), 2},
							[]any{alSym("op"), 4, alSym("kop"), 4},
							[]any{alSym("op"), 8, alSym("kop"), 8},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rc"), alSym("i64"), -4}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("rc"), -4},
							[]any{
								alSym("set!"),
								alSym("rc"),
								[]any{alSym("sys"), alSym("flock"), alSym("fd"), alSym("kop")},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1f_fallocate",
			[]any{
				[]any{alSym("fd_v"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("len_v"), alSym("val")},
				[]any{alSym("mode"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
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
					[]any{
						alSym("$x1"),
						37,
						[]any{
							[]any{alSym("fd"), alSym("fd_v")},
							[]any{alSym("off"), alSym("off_v")},
							[]any{alSym("n"), alSym("len_v")},
						},
					},
					[]any{alSym("rc"), alSym("i64"), -4},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("fd"), 2147483647},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("off"), 0}, []any{alSym("<="), alSym("n"), 0}},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -22, 3}}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("rc"), -4},
					[]any{
						alSym("set!"),
						alSym("rc"),
						[]any{alSym("sys"), alSym("fallocate"), alSym("fd"), alSym("mode"), alSym("off"), alSym("n")},
					},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
			},
		},
		[]any{alSym("routine"), "rt_b_fd_fallocate", 11, 0},
		[]any{alSym("routine"), "rt_b_fd_fallocate_keep_size", 11, 1},
		[]any{
			alSym("routine"),
			"rt_crc32c_sw",
			[]any{
				[]any{alSym("seed"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("crc"),
						alSym("i64"),
						[]any{alSym("xor"), []any{alSym("and"), alSym("seed"), 4294967295}, 4294967295},
					},
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_crc32c_tab"}},
					},
					[]any{alSym("pos"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 4}, alSym("len")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("x"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									alSym("crc"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), alSym("pos")}},
											0,
										},
									},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("crc"),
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
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 3072}},
											[]any{alSym("shl"), []any{alSym("and"), alSym("x"), 255}, 2},
										},
									},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 2048}},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("x"), 8}, 255}, 2},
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
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 1024}},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("x"), 16}, 255}, 2},
										},
									},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("tab")},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("x"), 24}, 255}, 2},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("len")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), alSym("pos")}},
										0,
									},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("crc"),
							[]any{
								alSym("xor"),
								[]any{alSym("shr"), alSym("crc"), 8},
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("tab")},
										[]any{alSym("shl"), []any{alSym("and"), []any{alSym("xor"), alSym("crc"), alSym("b")}, 255}, 2},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("xor"), []any{alSym("and"), alSym("crc"), 4294967295}, 4294967295},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_crc32c_raw",
			[]any{
				[]any{alSym("seed"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("f"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sse42"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("f"), 3}, 0},
							[]any{alSym("set!"), alSym("f"), []any{alSym("call"), "rt_crc32c_hw", 0, 0, -1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("f"), 1}, 0},
							[]any{
								alSym("tailcall"),
								"rt_crc32c_hw",
								[]any{alSym("and"), alSym("seed"), 4294967295},
								alSym("base"),
								alSym("len"),
							},
						},
						[]any{alSym("tailcall"), "rt_crc32c_sw", alSym("seed"), alSym("base"), alSym("len")},
					},
				},
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("f"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sse42"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("f"), 3}, 0},
							[]any{alSym("set!"), alSym("f"), []any{alSym("call"), "rt_crc32c_hw", 0, 0, -1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("f"), 1}, 0},
							[]any{
								alSym("tailcall"),
								"rt_crc32c_hw",
								[]any{alSym("and"), alSym("seed"), 4294967295},
								alSym("base"),
								alSym("len"),
							},
						},
						[]any{alSym("tailcall"), "rt_crc32c_sw", alSym("seed"), alSym("base"), alSym("len")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("p"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sse42"}},
							},
							[]any{alSym("f"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("p"), 0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("f"), 3}, 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("p_ov"),
										alSym("i64"),
										[]any{
											alSym("call-ext-raw"),
											"getenv",
											0,
											[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_a64_crc32"}}, 14},
										},
									},
									[]any{
										alSym("dis"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("p_ov"), 0},
												[]any{
													alSym("=="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p_ov")}, 0},
													},
													48,
												},
												[]any{
													alSym("=="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p_ov")}, 1},
													},
													0,
												},
											},
											1,
											0,
										},
									},
									[]any{
										alSym("hw"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("dis"), 0},
											[]any{alSym("call-ext-raw"), "getauxval", 0, 16},
											0,
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("f"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("dis"), 0},
											[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 128}, 0},
										},
										1,
										2,
									},
								},
								[]any{alSym("store-rel"), alSym("i64"), alSym("p"), 0, alSym("f")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("f"), 1}, 0},
							[]any{
								alSym("tailcall"),
								"rt_crc32c_hw",
								[]any{alSym("and"), alSym("seed"), 4294967295},
								alSym("base"),
								alSym("len"),
							},
						},
						[]any{alSym("tailcall"), "rt_crc32c_sw", alSym("seed"), alSym("base"), alSym("len")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("f"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sse42"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("f"), 3}, 0},
							[]any{alSym("set!"), alSym("f"), []any{alSym("call"), "rt_crc32c_hw", 0, 0, -1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("f"), 1}, 0},
							[]any{
								alSym("tailcall"),
								"rt_crc32c_hw",
								[]any{alSym("and"), alSym("seed"), 4294967295},
								alSym("base"),
								alSym("len"),
							},
						},
						[]any{alSym("tailcall"), "rt_crc32c_sw", alSym("seed"), alSym("base"), alSym("len")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_crc32c_u8_vec",
			[]any{
				[]any{alSym("seed_v"), alSym("val")},
				[]any{alSym("buf_v"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("len_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("bw"), alSym("i64"), []any{alSym("val->i64"), alSym("buf_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("bw"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_u8v"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("seed_v")}, 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_err_not_num_val"},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("bw"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							248,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_u8v"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("vlen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}},
							[]any{
								alSym("$x1"),
								37,
								[]any{
									[]any{alSym("seed"), alSym("seed_v")},
									[]any{alSym("off"), alSym("off_v")},
									[]any{alSym("blen"), alSym("len_v")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("off"), 0},
								[]any{alSym("<"), alSym("blen"), 0},
								[]any{alSym("u>"), []any{alSym("+"), alSym("off"), alSym("blen")}, alSym("vlen")},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("base"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), alSym("bw"), 5}, 16, alSym("off")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("blen"), 0},
								[]any{
									alSym("ret"),
									[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("seed"), 4294967295}, 3}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("crc"),
										alSym("i64"),
										[]any{alSym("call"), "rt_crc32c_raw", alSym("seed"), alSym("base"), alSym("blen")},
									},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("crc"), 3}}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_crc32c_str",
			[]any{
				[]any{alSym("seed_v"), alSym("val")},
				[]any{alSym("s_v"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("len_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("s_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 2},
					[]any{alSym("tailcall"), "rt_err_not_str_val"},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("seed_v")}, 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
					},
					[]any{alSym("tailcall"), "rt_err_not_num_val"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 2}}},
						[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
						[]any{
							alSym("$x1"),
							37,
							[]any{
								[]any{alSym("seed"), alSym("seed_v")},
								[]any{alSym("off"), alSym("off_v")},
								[]any{alSym("blen"), alSym("len_v")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("off"), 0},
							[]any{alSym("<"), alSym("blen"), 0},
							[]any{alSym("u>"), []any{alSym("+"), alSym("off"), alSym("blen")}, alSym("slen")},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("base"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), alSym("sw"), 2}, 16, alSym("off")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("blen"), 0},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("seed"), 4294967295}, 3}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("crc"),
									alSym("i64"),
									[]any{alSym("call"), "rt_crc32c_raw", alSym("seed"), alSym("base"), alSym("blen")},
								},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("crc"), 3}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_media_hw_probe",
			[]any{[]any{alSym("envp"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("attrs"),
				alSym("noguard"),
				alSym("no-tc"),
				alSym("noinline"),
				alSym("x64-hw-leaf"),
				alSym("a64-media-hw"),
			},
			[]any{alSym("ret"), 1},
		},
		[]any{
			alSym("routine"),
			"rt_crc32_ieee_hw",
			[]any{
				[]any{alSym("seed"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
				[]any{alSym("mode"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("attrs"),
				alSym("noguard"),
				alSym("no-tc"),
				alSym("noinline"),
				alSym("x64-hw-leaf"),
				alSym("a64-media-hw"),
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_adler32_hw",
			[]any{
				[]any{alSym("state"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
				[]any{alSym("mode"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("attrs"),
				alSym("noguard"),
				alSym("noinline"),
				alSym("x64-hw-leaf"),
				alSym("a64-media-hw"),
			},
			[]any{alSym("ret"), 0},
		},
	}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 3.
// local
func xaAirRtW1fPart03() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1f_media_hw_flags",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("wasm32"), []any{alSym("ret"), []any{alSym("call"), "rt_media_hw_probe", 0}}},
				[]any{alSym("windows"), []any{alSym("ret"), 1}},
				[]any{alSym("freestanding"), []any{alSym("ret"), 1}},
				[]any{
					alSym("apple"),
					[]any{
						alSym("$x0"),
						47,
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("p_no"),
									alSym("i64"),
									[]any{
										alSym("call-ext-raw"),
										"getenv",
										0,
										[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_no_hw_media"}}, 14},
									},
								},
								[]any{
									alSym("dis"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("p_no"), 0},
											[]any{
												alSym("=="),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p_no")}, 0},
												},
												49,
											},
											[]any{
												alSym("=="),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p_no")}, 1},
												},
												0,
											},
										},
										1,
										0,
									},
								},
								[]any{
									alSym("v"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("dis"), 1},
										1,
										[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 7, 1},
									},
								},
							},
							[]any{alSym("store-rel"), alSym("i64"), alSym("p"), 0, alSym("v")},
							[]any{alSym("ret"), alSym("v")},
						},
					},
				},
				[]any{
					alSym("static"),
					[]any{
						alSym("$x0"),
						47,
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("v"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_media_hw_probe",
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
											0,
										},
									},
								},
							},
							[]any{alSym("store-rel"), alSym("i64"), alSym("p"), 0, alSym("v")},
							[]any{alSym("ret"), alSym("v")},
						},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("$x0"),
						47,
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("envp"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
										0,
									},
								},
								[]any{alSym("v"), alSym("i64"), 1},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("envp"), 0},
								[]any{alSym("set!"), alSym("v"), []any{alSym("call"), "rt_media_hw_probe", alSym("envp")}},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("p_no"),
											alSym("i64"),
											[]any{
												alSym("call-ext-raw"),
												"getenv",
												0,
												[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_no_hw_media"}}, 14},
											},
										},
										[]any{
											alSym("dis"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("!="), alSym("p_no"), 0},
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p_no")}, 0},
														},
														49,
													},
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p_no")}, 1},
														},
														0,
													},
												},
												1,
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("dis"), 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("call-ext-raw"), "getauxval", 0, 16}}},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("hw"), 0},
													[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 2}, 0},
												},
												[]any{
													alSym("set!"),
													alSym("v"),
													[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("hw"), 16}, 0}, 7, 5},
												},
											},
										},
									},
								},
							},
							[]any{alSym("store-rel"), alSym("i64"), alSym("p"), 0, alSym("v")},
							[]any{alSym("ret"), alSym("v")},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("$x0"),
						47,
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("envp"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
										0,
									},
								},
								[]any{alSym("v"), alSym("i64"), 1},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("envp"), 0},
								[]any{alSym("set!"), alSym("v"), []any{alSym("call"), "rt_media_hw_probe", alSym("envp")}},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("p_no"),
											alSym("i64"),
											[]any{
												alSym("call-ext-raw"),
												"getenv",
												0,
												[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_no_hw_media"}}, 14},
											},
										},
										[]any{
											alSym("c0"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("p_no"), 0},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p_no")}, 0},
												},
												0,
											},
										},
										[]any{
											alSym("c1"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 49}, []any{alSym("<="), alSym("c0"), 51}},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p_no")}, 1},
												},
												1,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 49}, []any{alSym("=="), alSym("c1"), 0}},
										[]any{alSym("set!"), alSym("v"), 1},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("call"), "rt_media_hw_probe", 0}}},
											[]any{
												alSym("if"),
												[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 50}, []any{alSym("=="), alSym("c1"), 0}},
												[]any{alSym("set!"), alSym("v"), []any{alSym("and"), alSym("hw"), -117}},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 51}, []any{alSym("=="), alSym("c1"), 0}},
													[]any{alSym("set!"), alSym("v"), []any{alSym("and"), alSym("hw"), -113}},
													[]any{alSym("set!"), alSym("v"), alSym("hw")},
												},
											},
										},
									},
								},
							},
							[]any{alSym("store-rel"), alSym("i64"), alSym("p"), 0, alSym("v")},
							[]any{alSym("ret"), alSym("v")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_crc32_ieee_sw",
			[]any{
				[]any{alSym("seed"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("crc"),
								alSym("i64"),
								[]any{alSym("xor"), []any{alSym("and"), alSym("seed"), 4294967295}, 4294967295},
							},
							[]any{
								alSym("tab"),
								alSym("i64"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_crc32_ieee_t0"}},
							},
							[]any{alSym("p"), alSym("i64"), alSym("base")},
							[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("base"), alSym("len")}},
							[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("end"), 3}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("p"), alSym("lim4")},
							[]any{
								alSym("set!"),
								alSym("crc"),
								[]any{
									alSym("xor"),
									alSym("crc"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 0},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("crc"),
								[]any{
									alSym("xor"),
									[]any{alSym("shr"), alSym("crc"), 8},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("tab")},
											[]any{alSym("shl"), []any{alSym("and"), alSym("crc"), 255}, 2},
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("crc"),
								[]any{
									alSym("xor"),
									[]any{alSym("shr"), alSym("crc"), 8},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("tab")},
											[]any{alSym("shl"), []any{alSym("and"), alSym("crc"), 255}, 2},
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("crc"),
								[]any{
									alSym("xor"),
									[]any{alSym("shr"), alSym("crc"), 8},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("tab")},
											[]any{alSym("shl"), []any{alSym("and"), alSym("crc"), 255}, 2},
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("crc"),
								[]any{
									alSym("xor"),
									[]any{alSym("shr"), alSym("crc"), 8},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("tab")},
											[]any{alSym("shl"), []any{alSym("and"), alSym("crc"), 255}, 2},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 4}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("p"), alSym("end")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("b"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("crc"),
									[]any{
										alSym("xor"),
										[]any{alSym("shr"), alSym("crc"), 8},
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("tab")},
												[]any{alSym("shl"), []any{alSym("and"), []any{alSym("xor"), alSym("crc"), alSym("b")}, 255}, 2},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("xor"), []any{alSym("and"), alSym("crc"), 4294967295}, 4294967295},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("crc"),
								alSym("i64"),
								[]any{alSym("xor"), []any{alSym("and"), alSym("seed"), 4294967295}, 4294967295},
							},
							[]any{
								alSym("tbase"),
								alSym("i64"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_crc32_ieee_s8"}},
							},
							[]any{alSym("p"), alSym("i64"), alSym("base")},
							[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("base"), alSym("len")}},
							[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("end"), 7}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("p"), alSym("lim8")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("w"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
									},
									[]any{
										alSym("lo"),
										alSym("i64"),
										[]any{alSym("xor"), alSym("crc"), []any{alSym("and"), alSym("w"), 4294967295}},
									},
									[]any{alSym("hi"), alSym("i64"), []any{alSym("shr"), alSym("w"), 32}},
									[]any{
										alSym("$x1"),
										31,
										[]any{
											[]any{alSym("c7"), alSym("lo"), 7168},
											[]any{alSym("c6"), []any{alSym("shr"), alSym("lo"), 8}, 6144},
											[]any{alSym("c5"), []any{alSym("shr"), alSym("lo"), 16}, 5120},
											[]any{alSym("c4"), []any{alSym("shr"), alSym("lo"), 24}, 4096},
											[]any{alSym("c3"), alSym("hi"), 3072},
											[]any{alSym("c2"), []any{alSym("shr"), alSym("hi"), 8}, 2048},
											[]any{alSym("c1"), []any{alSym("shr"), alSym("hi"), 16}, 1024},
											[]any{alSym("c0"), []any{alSym("shr"), alSym("hi"), 24}, 0},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("crc"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("xor"),
											[]any{alSym("xor"), alSym("c7"), alSym("c6")},
											[]any{alSym("xor"), alSym("c5"), alSym("c4")},
										},
										[]any{
											alSym("xor"),
											[]any{alSym("xor"), alSym("c3"), alSym("c2")},
											[]any{alSym("xor"), alSym("c1"), alSym("c0")},
										},
									},
								},
								[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 8}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("p"), alSym("end")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("b"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("crc"),
									[]any{
										alSym("xor"),
										[]any{alSym("shr"), alSym("crc"), 8},
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{
													alSym("i64->ptr"),
													[]any{
														alSym("+"),
														alSym("tbase"),
														[]any{alSym("shl"), []any{alSym("and"), []any{alSym("xor"), alSym("crc"), alSym("b")}, 255}, 2},
													},
												},
												0,
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("xor"), []any{alSym("and"), alSym("crc"), 4294967295}, 4294967295},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_crc32_ieee_raw_slow",
			[]any{
				[]any{alSym("seed"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
				[]any{alSym("f"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("f"), 0},
				[]any{alSym("set!"), alSym("f"), []any{alSym("call"), "rt_w1f_media_hw_flags"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("and"), alSym("f"), 10}, 10},
				[]any{
					alSym("tailcall"),
					"rt_crc32_ieee_hw",
					[]any{alSym("and"), alSym("seed"), 4294967295},
					alSym("base"),
					alSym("len"),
					alSym("f"),
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("f"), 2}, 0},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("n16"), alSym("i64"), []any{alSym("and"), alSym("len"), -16}},
						[]any{
							alSym("crc"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_crc32_ieee_hw",
								[]any{alSym("and"), alSym("seed"), 4294967295},
								alSym("base"),
								alSym("n16"),
								alSym("f"),
							},
						},
						[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("len"), alSym("n16")}},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("rem"), 0}, []any{alSym("ret"), alSym("crc")}},
					[]any{
						alSym("tailcall"),
						"rt_crc32_ieee_sw",
						alSym("crc"),
						[]any{alSym("+"), alSym("base"), alSym("n16")},
						alSym("rem"),
					},
				},
			},
			[]any{alSym("tailcall"), "rt_crc32_ieee_sw", alSym("seed"), alSym("base"), alSym("len")},
		},
		[]any{
			alSym("routine"),
			"rt_crc32_ieee_raw",
			[]any{
				[]any{alSym("seed"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{alSym("tailcall"), "rt_crc32_ieee_sw", alSym("seed"), alSym("base"), alSym("len")},
				},
				[]any{
					alSym("windows"),
					[]any{alSym("tailcall"), "rt_crc32_ieee_sw", alSym("seed"), alSym("base"), alSym("len")},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("len"), 16},
						[]any{alSym("tailcall"), "rt_crc32_ieee_sw", alSym("seed"), alSym("base"), alSym("len")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("f"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_media_hw_flags"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("f"), 10}, 10},
							[]any{
								alSym("tailcall"),
								"rt_crc32_ieee_hw",
								[]any{alSym("and"), alSym("seed"), 4294967295},
								alSym("base"),
								alSym("len"),
								alSym("f"),
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_crc32_ieee_raw_slow",
							alSym("seed"),
							alSym("base"),
							alSym("len"),
							alSym("f"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1f_crc32_ieee_sb",
			[]any{
				[]any{alSym("seed"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("blen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("call-void"),
				"rt_w1d_sb_charge",
				[]any{alSym("+"), 1, []any{alSym("shr"), alSym("blen"), 6}},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("fix-word"),
					[]any{
						alSym("shl"),
						[]any{alSym("call"), "rt_crc32_ieee_raw", alSym("seed"), alSym("base"), alSym("blen")},
						3,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_crc32_ieee_u8_vec",
			[]any{
				[]any{alSym("seed_v"), alSym("val")},
				[]any{alSym("buf_v"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("len_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("bw"), alSym("i64"), []any{alSym("val->i64"), alSym("buf_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("bw"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_u8v"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("bw"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							248,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_u8v"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{
										alSym("or"),
										[]any{alSym("val->i64"), alSym("seed_v")},
										[]any{alSym("val->i64"), alSym("off_v")},
									},
									[]any{alSym("val->i64"), alSym("len_v")},
								},
								7,
							},
							0,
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
							[]any{alSym("vlen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}},
							[]any{
								alSym("$x1"),
								37,
								[]any{
									[]any{alSym("seed"), alSym("seed_v")},
									[]any{alSym("off"), alSym("off_v")},
									[]any{alSym("blen"), alSym("len_v")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), []any{alSym("or"), alSym("off"), alSym("blen")}, 0},
								[]any{alSym("u>"), []any{alSym("+"), alSym("off"), alSym("blen")}, alSym("vlen")},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("blen"), 0},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("seed"), 4294967295}, 3}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("base"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), alSym("bw"), 5}, 16, alSym("off")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("tailcall"), "rt_w1f_crc32_ieee_sb", alSym("seed"), alSym("base"), alSym("blen")},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{
										alSym("shl"),
										[]any{alSym("call"), "rt_crc32_ieee_raw", alSym("seed"), alSym("base"), alSym("blen")},
										3,
									},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_crc32_ieee_str",
			[]any{
				[]any{alSym("seed_v"), alSym("val")},
				[]any{alSym("s_v"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("len_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("s_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 2},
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
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{
									alSym("or"),
									[]any{alSym("val->i64"), alSym("seed_v")},
									[]any{alSym("val->i64"), alSym("off_v")},
								},
								[]any{alSym("val->i64"), alSym("len_v")},
							},
							7,
						},
						0,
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
						[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 2}}},
						[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
						[]any{
							alSym("$x1"),
							37,
							[]any{
								[]any{alSym("seed"), alSym("seed_v")},
								[]any{alSym("off"), alSym("off_v")},
								[]any{alSym("blen"), alSym("len_v")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), []any{alSym("or"), alSym("off"), alSym("blen")}, 0},
							[]any{alSym("u>"), []any{alSym("+"), alSym("off"), alSym("blen")}, alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("blen"), 0},
						[]any{
							alSym("ret"),
							[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("seed"), 4294967295}, 3}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("base"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), alSym("sw"), 2}, 16, alSym("off")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("tailcall"), "rt_w1f_crc32_ieee_sb", alSym("seed"), alSym("base"), alSym("blen")},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("fix-word"),
								[]any{
									alSym("shl"),
									[]any{alSym("call"), "rt_crc32_ieee_raw", alSym("seed"), alSym("base"), alSym("blen")},
									3,
								},
							},
						},
					},
				},
			},
		},
	}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 4.
// local
func xaAirRtW1fPart04() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_adler32_sw",
			[]any{
				[]any{alSym("state"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("a"), alSym("i64"), []any{alSym("and"), alSym("state"), 65535}},
					[]any{alSym("b"), alSym("i64"), []any{alSym("shr"), alSym("state"), 16}},
					[]any{alSym("p"), alSym("i64"), alSym("base")},
					[]any{alSym("rem"), alSym("i64"), alSym("len")},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("rem"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("k"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("<"), alSym("rem"), 5552}, alSym("rem"), 5552},
							},
						},
						[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), alSym("k")}},
						[]any{
							alSym("while"),
							[]any{alSym(">="), alSym("k"), 16},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("q"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
								[]any{
									alSym("$x1"),
									20,
									[]any{
										[]any{0},
										[]any{1},
										[]any{2},
										[]any{3},
										[]any{4},
										[]any{5},
										[]any{6},
										[]any{7},
										[]any{8},
										[]any{9},
										[]any{10},
										[]any{11},
										[]any{12},
										[]any{13},
										[]any{14},
										[]any{15},
									},
								},
							},
							[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 16}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 16}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
									},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("a"), []any{alSym("urem"), alSym("a"), 65521}},
						[]any{alSym("set!"), alSym("b"), []any{alSym("urem"), alSym("b"), 65521}},
					},
				},
				[]any{alSym("ret"), []any{alSym("or"), []any{alSym("shl"), alSym("b"), 16}, alSym("a")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_adler32_raw",
			[]any{
				[]any{alSym("state"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
				},
				[]any{
					alSym("windows"),
					[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("len"), 16},
						[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("f"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("f"), 4}, 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("n16"), alSym("i64"), []any{alSym("and"), alSym("len"), -16}},
									[]any{
										alSym("st"),
										alSym("i64"),
										[]any{alSym("call"), "rt_adler32_hw", alSym("state"), alSym("base"), alSym("n16"), 1},
									},
									[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("len"), alSym("n16")}},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rem"), 0}, []any{alSym("ret"), alSym("st")}},
								[]any{
									alSym("tailcall"),
									"rt_adler32_sw",
									alSym("st"),
									[]any{alSym("+"), alSym("base"), alSym("n16")},
									alSym("rem"),
								},
							},
						},
						[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("len"), 16},
						[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("f"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("and"), alSym("f"), 4}, 0},
								[]any{alSym(">="), alSym("len"), 32},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("n32"), alSym("i64"), []any{alSym("and"), alSym("len"), -32}},
									[]any{
										alSym("st"),
										alSym("i64"),
										[]any{alSym("call"), "rt_adler32_hw", alSym("state"), alSym("base"), alSym("n32"), 2},
									},
									[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("len"), alSym("n32")}},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rem"), 0}, []any{alSym("ret"), alSym("st")}},
								[]any{
									alSym("tailcall"),
									"rt_adler32_sw",
									alSym("st"),
									[]any{alSym("+"), alSym("base"), alSym("n32")},
									alSym("rem"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("f"), 8}, 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("n16"), alSym("i64"), []any{alSym("and"), alSym("len"), -16}},
									[]any{
										alSym("st"),
										alSym("i64"),
										[]any{alSym("call"), "rt_adler32_hw", alSym("state"), alSym("base"), alSym("n16"), 1},
									},
									[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("len"), alSym("n16")}},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rem"), 0}, []any{alSym("ret"), alSym("st")}},
								[]any{
									alSym("tailcall"),
									"rt_adler32_sw",
									alSym("st"),
									[]any{alSym("+"), alSym("base"), alSym("n16")},
									alSym("rem"),
								},
							},
						},
						[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_adler32_update",
			[]any{
				[]any{alSym("adler_v"), alSym("val")},
				[]any{alSym("s_v"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("len_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("s_v")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("sw"), 7}},
					[]any{alSym("slen"), alSym("i64"), 0},
					[]any{alSym("poff"), alSym("i64"), 14},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{
						alSym("set!"),
						alSym("slen"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 2}},
							8,
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("tg"), 5},
							[]any{
								alSym("=="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 5}},
										0,
									},
									248,
								},
								248,
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("slen"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 5}},
									8,
								},
							},
							[]any{alSym("set!"), alSym("poff"), 11},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("adler_v")}, 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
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
						[]any{
							alSym("$x1"),
							37,
							[]any{
								[]any{alSym("state"), alSym("adler_v")},
								[]any{alSym("off"), alSym("off_v")},
								[]any{alSym("blen"), alSym("len_v")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("state"), 4294967295},
							[]any{alSym(">="), []any{alSym("and"), alSym("state"), 65535}, 65521},
							[]any{alSym(">="), []any{alSym("shr"), alSym("state"), 16}, 65521},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_adler_state"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("off"), 0},
							[]any{alSym("<"), alSym("blen"), 0},
							[]any{alSym("u>"), []any{alSym("+"), alSym("off"), alSym("blen")}, alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("blen"), 0}, []any{alSym("ret"), alSym("adler_v")}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("blen"), 6}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("base"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("val->i64"), alSym("s_v")}, alSym("poff")},
									alSym("off"),
								},
							},
							[]any{
								alSym("res"),
								alSym("i64"),
								[]any{alSym("call"), "rt_adler32_raw", alSym("state"), alSym("base"), alSym("blen")},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("res"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_adler32_combine",
			[]any{
				[]any{alSym("a1_v"), alSym("val")},
				[]any{alSym("a2_v"), alSym("val")},
				[]any{alSym("len2_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("a1_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("a2_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len2_v")}, 7}, 0},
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
					[]any{
						alSym("$x1"),
						37,
						[]any{
							[]any{alSym("s1"), alSym("a1_v")},
							[]any{alSym("s2"), alSym("a2_v")},
							[]any{alSym("len2"), alSym("len2_v")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("s1"), 4294967295},
						[]any{alSym(">="), []any{alSym("and"), alSym("s1"), 65535}, 65521},
						[]any{alSym(">="), []any{alSym("shr"), alSym("s1"), 16}, 65521},
						[]any{alSym("u>"), alSym("s2"), 4294967295},
						[]any{alSym(">="), []any{alSym("and"), alSym("s2"), 65535}, 65521},
						[]any{alSym(">="), []any{alSym("shr"), alSym("s2"), 16}, 65521},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_adler_state"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("len2"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_adler_len"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("rem"), alSym("i64"), []any{alSym("urem"), alSym("len2"), 65521}},
						[]any{alSym("a1"), alSym("i64"), []any{alSym("and"), alSym("s1"), 65535}},
						[]any{
							alSym("sum2"),
							alSym("i64"),
							[]any{alSym("urem"), []any{alSym("*"), alSym("rem"), alSym("a1")}, 65521},
						},
						[]any{
							alSym("sum1"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("a1"), []any{alSym("and"), alSym("s2"), 65535}},
								65520,
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("sum2"),
						[]any{
							alSym("-"),
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), alSym("sum2"), []any{alSym("shr"), alSym("s1"), 16}},
									[]any{alSym("shr"), alSym("s2"), 16},
								},
								65521,
							},
							alSym("rem"),
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("sum1"), 131042},
						[]any{alSym("set!"), alSym("sum1"), []any{alSym("-"), alSym("sum1"), 131042}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("sum1"), 65521},
						[]any{alSym("set!"), alSym("sum1"), []any{alSym("-"), alSym("sum1"), 65521}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("sum2"), 131042},
						[]any{alSym("set!"), alSym("sum2"), []any{alSym("-"), alSym("sum2"), 131042}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("sum2"), 65521},
						[]any{alSym("set!"), alSym("sum2"), []any{alSym("-"), alSym("sum2"), 65521}},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{alSym("or"), []any{alSym("shl"), alSym("sum2"), 16}, alSym("sum1")},
								3,
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_u16_at",
			0,
			2,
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
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("o")}},
								11,
							},
						},
						3,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_u32_at",
			0,
			4,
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
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("o")}},
								11,
							},
						},
						3,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_u56_at",
			0,
			7,
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("o")}},
					},
					[]any{
						alSym("lo"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 11}},
					},
					[]any{
						alSym("mid"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("p"), 15}},
					},
					[]any{
						alSym("hi"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 17}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("fix-word"),
						[]any{
							alSym("shl"),
							[]any{
								alSym("or"),
								[]any{alSym("or"), alSym("lo"), []any{alSym("shl"), alSym("mid"), 32}},
								[]any{alSym("shl"), alSym("hi"), 48},
							},
							3,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1f_u8_set_word",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("off"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
				[]any{alSym("width"), alSym("i64")},
				[]any{alSym("affine"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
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
						248,
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}}},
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
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 3},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("o"), alSym("n")},
								[]any{alSym("u>"), alSym("width"), []any{alSym("-"), alSym("n"), alSym("o")}},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 0},
								[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("raw"), alSym("i64"), []any{alSym("sar"), alSym("wv"), 3}},
									[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
									[]any{alSym("obj"), alSym("i64"), 0},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("affine"), 0},
										[]any{alSym("!="), alSym("sb"), 2},
										[]any{
											alSym("=="),
											[]any{
												alSym("call"),
												"rt_w1d_vec_writable",
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
											},
											1,
										},
									},
									[]any{alSym("set!"), alSym("obj"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("total"), alSym("i64"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 23}, -8}}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sb"), 2},
											[]any{
												alSym("call-void"),
												"rt_w1d_sb_charge",
												[]any{alSym("+"), 1, []any{alSym("shr"), alSym("total"), 6}},
											},
										},
										[]any{alSym("set!"), alSym("obj"), []any{alSym("call"), "rt_alloc", alSym("total")}},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("src"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}}},
											[]any{
												alSym("memcpy"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 8}},
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("src"), 8}},
												[]any{alSym("-"), alSym("total"), 8},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("obj")},
												0,
												[]any{alSym("or"), []any{alSym("shl"), alSym("total"), 8}, 248},
											},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("dp"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("obj"), 16}, alSym("o")}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("width"), 2},
										[]any{
											alSym("store"),
											alSym("i16"),
											alSym("dp"),
											0,
											[]any{alSym("trunc"), alSym("i16"), alSym("raw")},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("width"), 4},
											[]any{
												alSym("store"),
												alSym("i32"),
												alSym("dp"),
												0,
												[]any{alSym("trunc"), alSym("i32"), alSym("raw")},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i32"),
													alSym("dp"),
													0,
													[]any{alSym("trunc"), alSym("i32"), alSym("raw")},
												},
												[]any{
													alSym("store"),
													alSym("i16"),
													alSym("dp"),
													4,
													[]any{alSym("trunc"), alSym("i16"), []any{alSym("shr"), alSym("raw"), 32}},
												},
												[]any{
													alSym("store"),
													alSym("i8"),
													alSym("dp"),
													6,
													[]any{alSym("trunc"), alSym("i8"), []any{alSym("shr"), alSym("raw"), 48}},
												},
											},
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}},
							},
						},
					},
				},
			},
		},
		[]any{alSym("routine"), "rt_b_u8_vec_set_u16", 1, 2, 0},
		[]any{alSym("routine"), "rt_fbip_u8_vec_set_u16", 1, 2, 1},
		[]any{alSym("routine"), "rt_b_u8_vec_set_u32", 1, 4, 0},
		[]any{alSym("routine"), "rt_fbip_u8_vec_set_u32", 1, 4, 1},
		[]any{alSym("routine"), "rt_b_u8_vec_set_u56", 1, 7, 0},
		[]any{alSym("routine"), "rt_fbip_u8_vec_set_u56", 1, 7, 1},
	}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 5.
// local
func xaAirRtW1fPart05() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1f_u8_copy_avx",
			[]any{
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("s"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("d")},
							[]any{alSym("i64->ptr"), alSym("s")},
							alSym("n"),
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("dp_end"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), []any{alSym("-"), alSym("n"), 32}}},
									},
									[]any{
										alSym("sp_end"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("s"), []any{alSym("-"), alSym("n"), 32}}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("n"), 128},
									[]any{alSym("$x0"), 30, alSym("dp"), alSym("sp"), alSym("n"), alSym("dp_end"), alSym("sp_end")},
									[]any{alSym("$x0"), 29, alSym("dp"), alSym("sp"), alSym("n"), alSym("dp_end"), alSym("sp_end")},
								},
								[]any{alSym("vzeroupper")},
							},
						},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("d")}},
							[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("s")}},
							[]any{alSym("rem"), alSym("i64"), alSym("n")},
							[]any{
								alSym("dp_end"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), []any{alSym("-"), alSym("n"), 16}}},
							},
							[]any{
								alSym("sp_end"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("s"), []any{alSym("-"), alSym("n"), 16}}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u>="), alSym("rem"), 64},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("$x1"),
										24,
										[]any{
											[]any{alSym("v0"), alSym("sp"), 0},
											[]any{alSym("v1"), alSym("sp"), 16},
											[]any{alSym("v2"), alSym("sp"), 32},
											[]any{alSym("v3"), alSym("sp"), 48},
										},
									},
								},
								[]any{
									alSym("$x1"),
									25,
									[]any{
										[]any{alSym("dp"), 0, alSym("v0")},
										[]any{alSym("dp"), 16, alSym("v1")},
										[]any{alSym("dp"), 32, alSym("v2")},
										[]any{alSym("dp"), 48, alSym("v3")},
									},
								},
							},
							[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 64}},
							[]any{alSym("set!"), alSym("sp"), []any{alSym("ptr+"), alSym("sp"), 64}},
							[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 64}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u>="), alSym("rem"), 16},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("i32"), 4},
								alSym("dp"),
								0,
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("sp"), 0},
							},
							[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 16}},
							[]any{alSym("set!"), alSym("sp"), []any{alSym("ptr+"), alSym("sp"), 16}},
							[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 16}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("rem"), 0},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("i32"), 4},
								alSym("dp_end"),
								0,
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("sp_end"), 0},
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("d")},
						[]any{alSym("i64->ptr"), alSym("s")},
						alSym("n"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1f_u8_copy_avx_ret",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("s"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{alSym("call-void"), "rt_w1f_u8_copy_avx", alSym("d"), alSym("s"), alSym("n")},
			[]any{alSym("ret"), alSym("dst")},
		},
		[]any{
			alSym("routine"),
			"rt_w1f_u8_copy_short",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("s"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("d")}},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("s")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("n"), 16},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v0"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), 0},
							},
							[]any{
								alSym("v1"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{
									alSym("vload"),
									[]any{alSym("vec"), alSym("i8"), 16},
									alSym("sp"),
									[]any{alSym("-"), alSym("n"), 16},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("n"), 32},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("v2"),
										[]any{alSym("vec"), alSym("i8"), 16},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), 16},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("n"), 48},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("v3"),
												[]any{alSym("vec"), alSym("i8"), 16},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), 32},
											},
										},
										[]any{
											alSym("vstore"),
											[]any{alSym("vec"), alSym("i8"), 16},
											alSym("dp"),
											[]any{alSym("-"), alSym("n"), 16},
											alSym("v1"),
										},
										[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("dp"), 32, alSym("v3")},
										[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("dp"), 16, alSym("v2")},
										[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("dp"), 0, alSym("v0")},
										[]any{alSym("ret"), alSym("dst")},
									},
								},
								[]any{
									alSym("vstore"),
									[]any{alSym("vec"), alSym("i8"), 16},
									alSym("dp"),
									[]any{alSym("-"), alSym("n"), 16},
									alSym("v1"),
								},
								[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("dp"), 16, alSym("v2")},
								[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("dp"), 0, alSym("v0")},
								[]any{alSym("ret"), alSym("dst")},
							},
						},
						[]any{
							alSym("vstore"),
							[]any{alSym("vec"), alSym("i8"), 16},
							alSym("dp"),
							[]any{alSym("-"), alSym("n"), 16},
							alSym("v1"),
						},
						[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("dp"), 0, alSym("v0")},
						[]any{alSym("ret"), alSym("dst")},
					},
				},
				[]any{
					alSym("$x1"),
					41,
					[]any{[]any{8, alSym("i64")}, []any{4, alSym("i32")}, []any{2, alSym("i16")}},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("dp"),
					0,
					[]any{alSym("load"), alSym("i8"), alSym("sp"), 0},
				},
				[]any{alSym("ret"), alSym("dst")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1f_blit2d_rows_avx",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("dst"), alSym("i64")},
				[]any{alSym("sp"), alSym("i64")},
				[]any{alSym("sst"), alSym("i64")},
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("rows"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{alSym("if"), []any{alSym("<="), alSym("rows"), 0}, []any{alSym("ret")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("k"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("u<"), alSym("dst"), alSym("w")}, alSym("dst"), alSym("w")},
							},
							[]any{
								alSym("nmain"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("k"), alSym("w")},
									alSym("rows"),
									[]any{alSym("-"), alSym("rows"), 1},
								},
							},
							[]any{alSym("r"), alSym("i64"), alSym("nmain")},
							[]any{alSym("d"), alSym("i64"), alSym("dp")},
							[]any{alSym("s"), alSym("i64"), alSym("sp")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("k"), 128},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("r"), 0},
								[]any{
									alSym("$x0"),
									30,
									alSym("dp0"),
									alSym("sp0"),
									alSym("k"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), []any{alSym("-"), alSym("k"), 32}}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("s"), []any{alSym("-"), alSym("k"), 32}}},
								},
								[]any{alSym("set!"), alSym("d"), []any{alSym("+"), alSym("d"), alSym("dst")}},
								[]any{alSym("set!"), alSym("s"), []any{alSym("+"), alSym("s"), alSym("sst")}},
								[]any{alSym("set!"), alSym("r"), []any{alSym("-"), alSym("r"), 1}},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("r"), 0},
								[]any{
									alSym("$x0"),
									29,
									alSym("dp0"),
									alSym("sp0"),
									alSym("k"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), []any{alSym("-"), alSym("k"), 32}}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("s"), []any{alSym("-"), alSym("k"), 32}}},
								},
								[]any{alSym("set!"), alSym("d"), []any{alSym("+"), alSym("d"), alSym("dst")}},
								[]any{alSym("set!"), alSym("s"), []any{alSym("+"), alSym("s"), alSym("sst")}},
								[]any{alSym("set!"), alSym("r"), []any{alSym("-"), alSym("r"), 1}},
							},
						},
						[]any{alSym("vzeroupper")},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("k"), alSym("w")},
							[]any{alSym("tailcall"), "rt_w1f_u8_copy_avx", alSym("d"), alSym("s"), alSym("w")},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("k"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("u<"), alSym("dst"), alSym("w")}, alSym("dst"), alSym("w")},
							},
							[]any{alSym("r"), alSym("i64"), alSym("rows")},
							[]any{alSym("d"), alSym("i64"), alSym("dp")},
							[]any{alSym("s"), alSym("i64"), alSym("sp")},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("r"), 1},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), alSym("d")},
								[]any{alSym("i64->ptr"), alSym("s")},
								alSym("k"),
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("+"), alSym("d"), alSym("dst")}},
							[]any{alSym("set!"), alSym("s"), []any{alSym("+"), alSym("s"), alSym("sst")}},
							[]any{alSym("set!"), alSym("r"), []any{alSym("-"), alSym("r"), 1}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("d")},
							[]any{alSym("i64->ptr"), alSym("s")},
							alSym("w"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1f_u8_fill_avx",
			[]any{
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("bv"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("memset"),
							[]any{alSym("i64->ptr"), alSym("d")},
							[]any{alSym("trunc"), alSym("i8"), alSym("bv")},
							alSym("n"),
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("w64"),
									alSym("i64"),
									[]any{alSym("*"), []any{alSym("and"), alSym("bv"), 255}, 72340172838076673},
								},
								[]any{
									alSym("v"),
									[]any{alSym("vec"), alSym("i64"), 4},
									[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i64"), 4}, alSym("w64")},
								},
								[]any{
									alSym("dp_end"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), []any{alSym("-"), alSym("n"), 32}}},
								},
								[]any{alSym("adv"), alSym("i64"), []any{alSym("-"), 32, []any{alSym("and"), alSym("d"), 31}}},
								[]any{
									alSym("dp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("adv")}},
								},
								[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("n"), alSym("adv")}},
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("i64"), 4},
								[]any{alSym("i64->ptr"), alSym("d")},
								0,
								alSym("v"),
							},
							[]any{
								alSym("while"),
								[]any{alSym("u>="), alSym("rem"), 256},
								[]any{
									alSym("$x1"),
									28,
									[]any{
										[]any{4, 0},
										[]any{4, 32},
										[]any{4, 64},
										[]any{4, 96},
										[]any{4, 128},
										[]any{4, 160},
										[]any{4, 192},
										[]any{4, 224},
									},
								},
								[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 256}},
								[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 256}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u>="), alSym("rem"), 32},
								[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 4}, alSym("dp"), 0, alSym("v")},
								[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 32}},
								[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 32}},
							},
							[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 4}, alSym("dp_end"), 0, alSym("v")},
							[]any{alSym("vzeroupper")},
						},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("w64"),
								alSym("i64"),
								[]any{alSym("*"), []any{alSym("and"), alSym("bv"), 255}, 72340172838076673},
							},
							[]any{
								alSym("v"),
								[]any{alSym("vec"), alSym("i64"), 2},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i64"), 2}, alSym("w64")},
							},
							[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("d")}},
							[]any{alSym("rem"), alSym("i64"), alSym("n")},
							[]any{
								alSym("dp_end"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), []any{alSym("-"), alSym("n"), 16}}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u>="), alSym("rem"), 64},
							[]any{alSym("$x1"), 28, []any{[]any{2, 0}, []any{2, 16}, []any{2, 32}, []any{2, 48}}},
							[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 64}},
							[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 64}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u>="), alSym("rem"), 16},
							[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("dp"), 0, alSym("v")},
							[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 16}},
							[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 16}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("rem"), 0},
							[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("dp_end"), 0, alSym("v")},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("memset"),
						[]any{alSym("i64->ptr"), alSym("d")},
						[]any{alSym("trunc"), alSym("i8"), alSym("bv")},
						alSym("n"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1f_u8_fill_avx_ret",
			[]any{
				[]any{alSym("retv"), alSym("val")},
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("bv"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
			[]any{alSym("call-void"), "rt_w1f_u8_fill_avx", alSym("d"), alSym("bv"), alSym("n")},
			[]any{alSym("ret"), alSym("retv")},
		},
		[]any{
			alSym("routine"),
			"rt_w1f_u8_fill_short",
			[]any{
				[]any{alSym("retv"), alSym("val")},
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("bv"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("d")}},
					[]any{
						alSym("w64"),
						alSym("i64"),
						[]any{alSym("*"), []any{alSym("and"), alSym("bv"), 255}, 72340172838076673},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("n"), 16},
					[]any{
						alSym("impl"),
						[]any{
							alSym("x86-64"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("v"),
										[]any{alSym("vec"), alSym("i64"), 2},
										[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i64"), 2}, alSym("w64")},
									},
								},
								[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("dp"), 0, alSym("v")},
								[]any{
									alSym("vstore"),
									[]any{alSym("vec"), alSym("i64"), 2},
									alSym("dp"),
									[]any{alSym("-"), alSym("n"), 16},
									alSym("v"),
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("n"), 32},
									[]any{
										alSym("progn"),
										[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("dp"), 16, alSym("v")},
										[]any{
											alSym("vstore"),
											[]any{alSym("vec"), alSym("i64"), 2},
											alSym("dp"),
											[]any{alSym("-"), alSym("n"), 32},
											alSym("v"),
										},
										[]any{
											alSym("if"),
											[]any{alSym("u>"), alSym("n"), 64},
											[]any{
												alSym("progn"),
												[]any{
													alSym("$x1"),
													28,
													[]any{
														[]any{2, 32},
														[]any{2, 48},
														[]any{2, []any{alSym("-"), alSym("n"), 64}},
														[]any{2, []any{alSym("-"), alSym("n"), 48}},
													},
												},
											},
										},
									},
								},
								[]any{alSym("ret"), alSym("retv")},
							},
						},
						[]any{
							alSym("aarch64"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("v"),
										[]any{alSym("vec"), alSym("i64"), 2},
										[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i64"), 2}, alSym("w64")},
									},
								},
								[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("dp"), 0, alSym("v")},
								[]any{
									alSym("vstore"),
									[]any{alSym("vec"), alSym("i64"), 2},
									alSym("dp"),
									[]any{alSym("-"), alSym("n"), 16},
									alSym("v"),
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("n"), 32},
									[]any{
										alSym("progn"),
										[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("dp"), 16, alSym("v")},
										[]any{
											alSym("vstore"),
											[]any{alSym("vec"), alSym("i64"), 2},
											alSym("dp"),
											[]any{alSym("-"), alSym("n"), 32},
											alSym("v"),
										},
										[]any{
											alSym("if"),
											[]any{alSym("u>"), alSym("n"), 64},
											[]any{
												alSym("progn"),
												[]any{
													alSym("$x1"),
													28,
													[]any{
														[]any{2, 32},
														[]any{2, 48},
														[]any{2, []any{alSym("-"), alSym("n"), 64}},
														[]any{2, []any{alSym("-"), alSym("n"), 48}},
													},
												},
											},
										},
									},
								},
								[]any{alSym("ret"), alSym("retv")},
							},
						},
						[]any{
							alSym("portable"),
							[]any{
								alSym("progn"),
								[]any{alSym("memset"), alSym("dp"), []any{alSym("trunc"), alSym("i8"), alSym("bv")}, alSym("n")},
								[]any{alSym("ret"), alSym("retv")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("n"), 8},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("w64")},
						[]any{alSym("store"), alSym("i64"), alSym("dp"), []any{alSym("-"), alSym("n"), 8}, alSym("w64")},
						[]any{alSym("ret"), alSym("retv")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("n"), 4},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("w32"), alSym("i32"), []any{alSym("trunc"), alSym("i32"), alSym("w64")}}},
						[]any{alSym("store"), alSym("i32"), alSym("dp"), 0, alSym("w32")},
						[]any{alSym("store"), alSym("i32"), alSym("dp"), []any{alSym("-"), alSym("n"), 4}, alSym("w32")},
						[]any{alSym("ret"), alSym("retv")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("n"), 2},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("w16"), alSym("i16"), []any{alSym("trunc"), alSym("i16"), alSym("w64")}}},
						[]any{alSym("store"), alSym("i16"), alSym("dp"), 0, alSym("w16")},
						[]any{alSym("store"), alSym("i16"), alSym("dp"), []any{alSym("-"), alSym("n"), 2}, alSym("w16")},
						[]any{alSym("ret"), alSym("retv")},
					},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("dp"),
					0,
					[]any{alSym("trunc"), alSym("i8"), alSym("bv")},
				},
				[]any{alSym("ret"), alSym("retv")},
			},
		},
	}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 6.
// local
func xaAirRtW1fPart06() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1f_u8_copy_overlap",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("dp"), alSym("i64")},
			[]any{alSym("sp"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
		[]any{
			alSym("impl"),
			[]any{
				alSym("x86-64"),
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u<"), alSym("dp"), alSym("sp")},
						[]any{alSym("u>="), []any{alSym("-"), alSym("sp"), alSym("dp")}, 128},
						[]any{alSym("u>="), alSym("cnt"), 32},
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
						"rt_w1f_u8_copy_avx_ret",
						alSym("dst"),
						alSym("dp"),
						alSym("sp"),
						alSym("cnt"),
					},
				},
			},
			[]any{
				alSym("aarch64"),
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u<"), alSym("dp"), alSym("sp")},
						[]any{alSym("u>="), []any{alSym("-"), alSym("sp"), alSym("dp")}, 128},
						[]any{alSym("u>="), alSym("cnt"), 32},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1f_u8_copy_avx_ret",
						alSym("dst"),
						alSym("dp"),
						alSym("sp"),
						alSym("cnt"),
					},
				},
			},
			[]any{alSym("portable"), []any{alSym("progn")}},
		},
		[]any{alSym("call-void"), "rt_w1d_u8_move", alSym("dp"), alSym("sp"), alSym("cnt")},
		[]any{alSym("ret"), alSym("dst")},
	}, []any{
		alSym("routine"),
		"rt_w1f_u8_copy",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("doff"), alSym("i64")},
			[]any{alSym("src"), alSym("val")},
			[]any{alSym("soff"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
			[]any{alSym("affine"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("affine"), 0},
					[]any{alSym("!="), alSym("sb"), 2},
					[]any{
						alSym("=="),
						[]any{
							alSym("call"),
							"rt_w1d_vec_writable",
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5},
						},
						1,
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("dp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("dst")}, 11}, alSym("doff")},
						},
						[]any{
							alSym("sp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("src")}, 11}, alSym("soff")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{
								alSym("=="),
								[]any{alSym("val->i64"), alSym("dst")},
								[]any{alSym("val->i64"), alSym("src")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("doff"), alSym("soff")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("soff"), alSym("doff")}, alSym("cnt")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("doff"), alSym("soff")}, alSym("cnt")},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1f_u8_copy_overlap",
							alSym("dst"),
							alSym("dp"),
							alSym("sp"),
							alSym("cnt"),
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("cnt"), 32},
						[]any{
							alSym("tailcall"),
							"rt_w1f_u8_copy_avx_ret",
							alSym("dst"),
							alSym("dp"),
							alSym("sp"),
							alSym("cnt"),
						},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("dp")},
						[]any{alSym("i64->ptr"), alSym("sp")},
						alSym("cnt"),
					},
					[]any{alSym("ret"), alSym("dst")},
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
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("dst")}},
							3,
						},
					},
					[]any{
						alSym("total"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), alSym("dlen"), 23}, -8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{
							alSym("+"),
							1,
							[]any{alSym("+"), []any{alSym("shr"), alSym("total"), 6}, []any{alSym("shr"), alSym("cnt"), 6}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("obj"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("total")}},
						[]any{alSym("dsrc"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
					},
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
						[]any{alSym("or"), []any{alSym("shl"), alSym("total"), 8}, 248},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("obj"), 16}, alSym("doff")}},
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("src")}, 11}, alSym("soff")},
						},
						alSym("cnt"),
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_u8_vec_copy",
		9,
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("$x1"),
					37,
					[]any{
						[]any{alSym("doff"), alSym("doff_v")},
						[]any{alSym("soff"), alSym("soff_v")},
						[]any{alSym("cnt"), alSym("cnt_v")},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("dlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
						[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sw")}, 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("soff"), alSym("slen")},
						[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("slen"), alSym("soff")}},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), alSym("dw"), alSym("sw")},
					[]any{alSym("=="), alSym("doff"), alSym("soff")},
				},
				[]any{alSym("ret"), alSym("dst")},
			},
			[]any{
				alSym("tailcall"),
				"rt_w1f_u8_copy",
				alSym("dst"),
				alSym("doff"),
				alSym("src"),
				alSym("soff"),
				alSym("cnt"),
				0,
			},
		},
	}, []any{alSym("routine"), "rt_fbip_u8_vec_copy", 9, []any{alSym("let"), []any{
		[]any{
			alSym("$x1"),
			37,
			[]any{
				[]any{alSym("doff"), alSym("doff_v")},
				[]any{alSym("soff"), alSym("soff_v")},
				[]any{alSym("cnt"), alSym("cnt_v")},
			},
		},
	}, []any{
		alSym("let"),
		[]any{
			[]any{
				alSym("dlen"),
				alSym("i64"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
				[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
	}, []any{
		alSym("let"),
		[]any{
			[]any{
				alSym("slen"),
				alSym("i64"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sw")}, 3},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("u>"), alSym("soff"), alSym("slen")},
				[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("slen"), alSym("soff")}},
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("=="), alSym("cnt"), 0},
			[]any{
				alSym("and"),
				[]any{alSym("=="), alSym("dw"), alSym("sw")},
				[]any{alSym("=="), alSym("doff"), alSym("soff")},
			},
		},
		[]any{alSym("ret"), []any{alSym("i64->val"), alSym("dw")}},
	}, []any{
		alSym("let"),
		[]any{[]any{alSym("obj0"), alSym("i64"), []any{alSym("-"), alSym("dw"), 5}}},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("u<"), alSym("obj0"), []any{alSym("tc-load"), alSym("nursery-start")}},
				[]any{alSym("u<"), alSym("obj0"), []any{alSym("tc-load"), alSym("arena-base")}},
				[]any{alSym("u>="), alSym("obj0"), []any{alSym("tc-load"), alSym("nursery-end")}},
			},
			[]any{
				alSym("tailcall"),
				"rt_w1f_u8_copy",
				[]any{alSym("i64->val"), alSym("dw")},
				alSym("doff"),
				[]any{alSym("i64->val"), alSym("sw")},
				alSym("soff"),
				alSym("cnt"),
				1,
			},
		},
	}, []any{alSym("let"), []any{
		[]any{
			alSym("dp"),
			alSym("i64"),
			[]any{alSym("+"), []any{alSym("+"), alSym("dw"), 11}, alSym("doff")},
		},
		[]any{
			alSym("sp"),
			alSym("i64"),
			[]any{alSym("+"), []any{alSym("+"), alSym("sw"), 11}, alSym("soff")},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("dw"), alSym("sw")},
		[]any{
			alSym("if"),
			[]any{
				alSym("if"),
				[]any{alSym("u<"), alSym("doff"), alSym("soff")},
				[]any{alSym("u<"), []any{alSym("-"), alSym("soff"), alSym("doff")}, alSym("cnt")},
				[]any{alSym("u<"), []any{alSym("-"), alSym("doff"), alSym("soff")}, alSym("cnt")},
			},
			[]any{
				alSym("tailcall"),
				"rt_w1f_u8_copy_overlap",
				[]any{alSym("i64->val"), alSym("dw")},
				alSym("dp"),
				alSym("sp"),
				alSym("cnt"),
			},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("u>"), alSym("cnt"), 192},
		[]any{
			alSym("tailcall"),
			"rt_w1f_u8_copy_avx_ret",
			[]any{alSym("i64->val"), alSym("dw")},
			alSym("dp"),
			alSym("sp"),
			alSym("cnt"),
		},
	}, []any{alSym("let"), []any{
		[]any{alSym("dptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
		[]any{alSym("sptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sp")}},
	}, []any{alSym("if"), []any{alSym("u>="), alSym("cnt"), 16}, []any{
		alSym("impl"),
		[]any{
			alSym("x86-64"),
			[]any{
				alSym("if"),
				[]any{alSym("u>="), alSym("cnt"), 128},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("de"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp"), []any{alSym("-"), alSym("cnt"), 64}}},
						},
						[]any{
							alSym("se"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), []any{alSym("-"), alSym("cnt"), 64}}},
						},
						[]any{
							alSym("$x1"),
							24,
							[]any{
								[]any{alSym("v0"), alSym("sptr"), 0},
								[]any{alSym("v1"), alSym("sptr"), 16},
								[]any{alSym("v2"), alSym("sptr"), 32},
								[]any{alSym("v3"), alSym("sptr"), 48},
								[]any{alSym("v4"), alSym("sptr"), 64},
								[]any{alSym("v5"), alSym("sptr"), 80},
								[]any{alSym("v6"), alSym("sptr"), 96},
								[]any{alSym("v7"), alSym("sptr"), 112},
							},
						},
					},
					[]any{
						alSym("$x1"),
						25,
						[]any{
							[]any{alSym("dptr"), 0, alSym("v0")},
							[]any{alSym("dptr"), 16, alSym("v1")},
							[]any{alSym("dptr"), 32, alSym("v2")},
							[]any{alSym("dptr"), 48, alSym("v3")},
							[]any{alSym("dptr"), 64, alSym("v4")},
							[]any{alSym("dptr"), 80, alSym("v5")},
							[]any{alSym("dptr"), 96, alSym("v6")},
							[]any{alSym("dptr"), 112, alSym("v7")},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x1"),
								24,
								[]any{
									[]any{alSym("t0"), alSym("se"), 0},
									[]any{alSym("t1"), alSym("se"), 16},
									[]any{alSym("t2"), alSym("se"), 32},
									[]any{alSym("t3"), alSym("se"), 48},
								},
							},
						},
						[]any{
							alSym("$x1"),
							25,
							[]any{
								[]any{alSym("de"), 0, alSym("t0")},
								[]any{alSym("de"), 16, alSym("t1")},
								[]any{alSym("de"), 32, alSym("t2")},
								[]any{alSym("de"), 48, alSym("t3")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("cnt"), 64},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("de"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp"), []any{alSym("-"), alSym("cnt"), 64}}},
							},
							[]any{
								alSym("se"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), []any{alSym("-"), alSym("cnt"), 64}}},
							},
							[]any{
								alSym("$x1"),
								24,
								[]any{
									[]any{alSym("v0"), alSym("sptr"), 0},
									[]any{alSym("v1"), alSym("sptr"), 16},
									[]any{alSym("v2"), alSym("sptr"), 32},
									[]any{alSym("v3"), alSym("sptr"), 48},
									[]any{alSym("v4"), alSym("se"), 0},
									[]any{alSym("v5"), alSym("se"), 16},
									[]any{alSym("v6"), alSym("se"), 32},
									[]any{alSym("v7"), alSym("se"), 48},
								},
							},
						},
						[]any{
							alSym("$x1"),
							25,
							[]any{
								[]any{alSym("dptr"), 0, alSym("v0")},
								[]any{alSym("dptr"), 16, alSym("v1")},
								[]any{alSym("dptr"), 32, alSym("v2")},
								[]any{alSym("dptr"), 48, alSym("v3")},
								[]any{alSym("de"), 0, alSym("v4")},
								[]any{alSym("de"), 16, alSym("v5")},
								[]any{alSym("de"), 32, alSym("v6")},
								[]any{alSym("de"), 48, alSym("v7")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("cnt"), 32},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("de"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp"), []any{alSym("-"), alSym("cnt"), 32}}},
								},
								[]any{
									alSym("se"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), []any{alSym("-"), alSym("cnt"), 32}}},
								},
								[]any{
									alSym("$x1"),
									24,
									[]any{
										[]any{alSym("v0"), alSym("sptr"), 0},
										[]any{alSym("v1"), alSym("sptr"), 16},
										[]any{alSym("v2"), alSym("se"), 0},
										[]any{alSym("v3"), alSym("se"), 16},
									},
								},
							},
							[]any{
								alSym("$x1"),
								25,
								[]any{
									[]any{alSym("dptr"), 0, alSym("v0")},
									[]any{alSym("dptr"), 16, alSym("v1")},
									[]any{alSym("de"), 0, alSym("v2")},
									[]any{alSym("de"), 16, alSym("v3")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("de"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp"), []any{alSym("-"), alSym("cnt"), 16}}},
								},
								[]any{
									alSym("se"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), []any{alSym("-"), alSym("cnt"), 16}}},
								},
								[]any{
									alSym("$x1"),
									24,
									[]any{[]any{alSym("v0"), alSym("sptr"), 0}, []any{alSym("v1"), alSym("se"), 0}},
								},
							},
							[]any{
								alSym("$x1"),
								25,
								[]any{[]any{alSym("dptr"), 0, alSym("v0")}, []any{alSym("de"), 0, alSym("v1")}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("aarch64"),
			[]any{
				alSym("if"),
				[]any{alSym("u>="), alSym("cnt"), 128},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("de"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp"), []any{alSym("-"), alSym("cnt"), 64}}},
						},
						[]any{
							alSym("se"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), []any{alSym("-"), alSym("cnt"), 64}}},
						},
						[]any{
							alSym("$x1"),
							24,
							[]any{
								[]any{alSym("v0"), alSym("sptr"), 0},
								[]any{alSym("v1"), alSym("sptr"), 16},
								[]any{alSym("v2"), alSym("sptr"), 32},
								[]any{alSym("v3"), alSym("sptr"), 48},
								[]any{alSym("v4"), alSym("sptr"), 64},
								[]any{alSym("v5"), alSym("sptr"), 80},
								[]any{alSym("v6"), alSym("sptr"), 96},
								[]any{alSym("v7"), alSym("sptr"), 112},
							},
						},
					},
					[]any{
						alSym("$x1"),
						25,
						[]any{
							[]any{alSym("dptr"), 0, alSym("v0")},
							[]any{alSym("dptr"), 16, alSym("v1")},
							[]any{alSym("dptr"), 32, alSym("v2")},
							[]any{alSym("dptr"), 48, alSym("v3")},
							[]any{alSym("dptr"), 64, alSym("v4")},
							[]any{alSym("dptr"), 80, alSym("v5")},
							[]any{alSym("dptr"), 96, alSym("v6")},
							[]any{alSym("dptr"), 112, alSym("v7")},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x1"),
								24,
								[]any{
									[]any{alSym("t0"), alSym("se"), 0},
									[]any{alSym("t1"), alSym("se"), 16},
									[]any{alSym("t2"), alSym("se"), 32},
									[]any{alSym("t3"), alSym("se"), 48},
								},
							},
						},
						[]any{
							alSym("$x1"),
							25,
							[]any{
								[]any{alSym("de"), 0, alSym("t0")},
								[]any{alSym("de"), 16, alSym("t1")},
								[]any{alSym("de"), 32, alSym("t2")},
								[]any{alSym("de"), 48, alSym("t3")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("cnt"), 64},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("de"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp"), []any{alSym("-"), alSym("cnt"), 64}}},
							},
							[]any{
								alSym("se"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), []any{alSym("-"), alSym("cnt"), 64}}},
							},
							[]any{
								alSym("$x1"),
								24,
								[]any{
									[]any{alSym("v0"), alSym("sptr"), 0},
									[]any{alSym("v1"), alSym("sptr"), 16},
									[]any{alSym("v2"), alSym("sptr"), 32},
									[]any{alSym("v3"), alSym("sptr"), 48},
									[]any{alSym("v4"), alSym("se"), 0},
									[]any{alSym("v5"), alSym("se"), 16},
									[]any{alSym("v6"), alSym("se"), 32},
									[]any{alSym("v7"), alSym("se"), 48},
								},
							},
						},
						[]any{
							alSym("$x1"),
							25,
							[]any{
								[]any{alSym("dptr"), 0, alSym("v0")},
								[]any{alSym("dptr"), 16, alSym("v1")},
								[]any{alSym("dptr"), 32, alSym("v2")},
								[]any{alSym("dptr"), 48, alSym("v3")},
								[]any{alSym("de"), 0, alSym("v4")},
								[]any{alSym("de"), 16, alSym("v5")},
								[]any{alSym("de"), 32, alSym("v6")},
								[]any{alSym("de"), 48, alSym("v7")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("cnt"), 32},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("de"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp"), []any{alSym("-"), alSym("cnt"), 32}}},
								},
								[]any{
									alSym("se"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), []any{alSym("-"), alSym("cnt"), 32}}},
								},
								[]any{
									alSym("$x1"),
									24,
									[]any{
										[]any{alSym("v0"), alSym("sptr"), 0},
										[]any{alSym("v1"), alSym("sptr"), 16},
										[]any{alSym("v2"), alSym("se"), 0},
										[]any{alSym("v3"), alSym("se"), 16},
									},
								},
							},
							[]any{
								alSym("$x1"),
								25,
								[]any{
									[]any{alSym("dptr"), 0, alSym("v0")},
									[]any{alSym("dptr"), 16, alSym("v1")},
									[]any{alSym("de"), 0, alSym("v2")},
									[]any{alSym("de"), 16, alSym("v3")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("de"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp"), []any{alSym("-"), alSym("cnt"), 16}}},
								},
								[]any{
									alSym("se"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), []any{alSym("-"), alSym("cnt"), 16}}},
								},
								[]any{
									alSym("$x1"),
									24,
									[]any{[]any{alSym("v0"), alSym("sptr"), 0}, []any{alSym("v1"), alSym("se"), 0}},
								},
							},
							[]any{
								alSym("$x1"),
								25,
								[]any{[]any{alSym("dptr"), 0, alSym("v0")}, []any{alSym("de"), 0, alSym("v1")}},
							},
						},
					},
				},
			},
		},
		[]any{alSym("portable"), []any{alSym("memcpy"), alSym("dptr"), alSym("sptr"), alSym("cnt")}},
	}, []any{
		alSym("if"),
		[]any{alSym("u>="), alSym("cnt"), 8},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("t1"), alSym("i64"), []any{alSym("-"), alSym("cnt"), 8}}},
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("dptr"),
				0,
				[]any{alSym("load"), alSym("i64"), alSym("sptr"), 0},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				alSym("dptr"),
				alSym("t1"),
				[]any{alSym("load"), alSym("i64"), alSym("sptr"), alSym("t1")},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("u>="), alSym("cnt"), 4},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("t1"), alSym("i64"), []any{alSym("-"), alSym("cnt"), 4}}},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("dptr"),
					0,
					[]any{alSym("load"), alSym("i32"), alSym("sptr"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("dptr"),
					alSym("t1"),
					[]any{alSym("load"), alSym("i32"), alSym("sptr"), alSym("t1")},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>="), alSym("cnt"), 2},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("t1"), alSym("i64"), []any{alSym("-"), alSym("cnt"), 2}}},
					[]any{
						alSym("store"),
						alSym("i16"),
						alSym("dptr"),
						0,
						[]any{alSym("load"), alSym("i16"), alSym("sptr"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i16"),
						alSym("dptr"),
						alSym("t1"),
						[]any{alSym("load"), alSym("i16"), alSym("sptr"), alSym("t1")},
					},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("dptr"),
					0,
					[]any{alSym("load"), alSym("i8"), alSym("sptr"), 0},
				},
			},
		},
	}}}, []any{alSym("ret"), []any{alSym("i64->val"), alSym("dw")}}}}}}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 7.
// local
func xaAirRtW1fPart07() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1f_u8_fill",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("byte_v"), alSym("val")},
				[]any{alSym("affine"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("dw"), alSym("i64"), []any{alSym("val->i64"), alSym("dst")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("dw")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, -5},
							248,
						},
						248,
					},
					[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("dw")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{alSym("val->i64"), alSym("off_v")},
								[]any{alSym("val->i64"), alSym("cnt_v")},
							},
							7,
						},
						0,
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("$x1"),
							37,
							[]any{[]any{alSym("off"), alSym("off_v")}, []any{alSym("cnt"), alSym("cnt_v")}},
						},
						[]any{
							alSym("dlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("off"), alSym("dlen")},
							[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dlen"), alSym("off")}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("byte_v")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("bv"),
								alSym("i8"),
								[]any{
									alSym("trunc"),
									alSym("i8"),
									[]any{alSym("sar"), []any{alSym("val->i64"), alSym("byte_v")}, 3},
								},
							},
							[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
							[]any{alSym("obj"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("affine"), 0},
								[]any{alSym("!="), alSym("sb"), 2},
								[]any{
									alSym("=="),
									[]any{
										alSym("call"),
										"rt_w1d_vec_writable",
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5},
									},
									1,
								},
							},
							[]any{alSym("set!"), alSym("obj"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("total"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), alSym("dlen"), 23}, -8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sb"), 2},
									[]any{
										alSym("call-void"),
										"rt_w1d_sb_charge",
										[]any{
											alSym("+"),
											1,
											[]any{alSym("+"), []any{alSym("shr"), alSym("total"), 6}, []any{alSym("shr"), alSym("cnt"), 6}},
										},
									},
								},
								[]any{alSym("set!"), alSym("obj"), []any{alSym("call"), "rt_alloc", alSym("total")}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("dsrc"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}}},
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
										[]any{alSym("or"), []any{alSym("shl"), alSym("total"), 8}, 248},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("dp"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("+"), alSym("obj"), 16}, alSym("off")},
								},
								[]any{alSym("res"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("cnt"), 128},
								[]any{
									alSym("tailcall"),
									"rt_w1f_u8_fill_avx_ret",
									alSym("res"),
									alSym("dp"),
									[]any{alSym("zext"), alSym("i64"), alSym("bv")},
									alSym("cnt"),
								},
								[]any{
									alSym("tailcall"),
									"rt_w1f_u8_fill_short",
									alSym("res"),
									alSym("dp"),
									[]any{alSym("zext"), alSym("i64"), alSym("bv")},
									alSym("cnt"),
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_fill",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("off"), alSym("val")},
				[]any{alSym("cnt"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_w1f_u8_fill",
				alSym("dst"),
				alSym("off"),
				alSym("cnt"),
				alSym("b"),
				0,
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_u8_vec_fill",
			[]any{
				[]any{alSym("dst"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("byte_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("$x1"),
						44,
						[]any{
							[]any{alSym("dw"), alSym("dst")},
							[]any{alSym("wo"), alSym("off_v")},
							[]any{alSym("wc"), alSym("cnt_v")},
							[]any{alSym("wb"), alSym("byte_v")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, -5},
								248,
							},
							248,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("or"), alSym("wo"), alSym("wc")}, alSym("wb")},
								7,
							},
							0,
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1f_u8_fill",
						alSym("dst"),
						alSym("off_v"),
						alSym("cnt_v"),
						alSym("byte_v"),
						1,
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("off"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{alSym("cnt"), alSym("i64"), []any{alSym("sar"), alSym("wc"), 3}},
						[]any{
							alSym("dlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("off"), alSym("dlen")},
							[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dlen"), alSym("off")}},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1f_u8_fill",
							alSym("dst"),
							alSym("off_v"),
							alSym("cnt_v"),
							alSym("byte_v"),
							1,
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("obj0"), alSym("i64"), []any{alSym("-"), alSym("dw"), 5}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("u<"), alSym("obj0"), []any{alSym("tc-load"), alSym("nursery-start")}},
								[]any{alSym("u<"), alSym("obj0"), []any{alSym("tc-load"), alSym("arena-base")}},
								[]any{alSym("u>="), alSym("obj0"), []any{alSym("tc-load"), alSym("nursery-end")}},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1f_u8_fill",
								alSym("dst"),
								alSym("off_v"),
								alSym("cnt_v"),
								alSym("byte_v"),
								1,
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dp"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), alSym("dw"), 11}, alSym("off")},
							},
							[]any{alSym("bv"), alSym("i64"), []any{alSym("and"), []any{alSym("sar"), alSym("wb"), 3}, 255}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("cnt"), 128},
							[]any{
								alSym("tailcall"),
								"rt_w1f_u8_fill_avx_ret",
								alSym("dst"),
								alSym("dp"),
								alSym("bv"),
								alSym("cnt"),
							},
							[]any{
								alSym("tailcall"),
								"rt_w1f_u8_fill_short",
								alSym("dst"),
								alSym("dp"),
								alSym("bv"),
								alSym("cnt"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1f_u8_eq_range_sb",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("aoff"), alSym("i64")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("boff"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("call-void"),
				"rt_w1d_sb_charge",
				[]any{alSym("+"), 1, []any{alSym("shr"), alSym("cnt"), 6}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("cnt"), 0},
				[]any{alSym("ret"), []any{alSym("true")}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("aw"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("bw"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("aw"), alSym("bw")},
						[]any{alSym("=="), alSym("aoff"), alSym("boff")},
					},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_eq_bytes_val",
					[]any{alSym("+"), []any{alSym("+"), alSym("aw"), 11}, alSym("aoff")},
					alSym("cnt"),
					[]any{alSym("+"), []any{alSym("+"), alSym("bw"), 11}, alSym("boff")},
					alSym("cnt"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_eq_range",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("aoff_v"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("boff_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("aw"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("bw"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("or"),
							[]any{alSym("and"), alSym("aw"), 7},
							[]any{alSym("shl"), []any{alSym("and"), alSym("bw"), 7}, 3},
						},
						45,
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("aw"), 7}, 5},
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("aw")}, -5},
									248,
								},
								248,
							},
						},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("aw")},
						[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("bw")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("or"),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("aw")}, -5},
								248,
							},
							[]any{
								alSym("shl"),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bw")}, -5},
									248,
								},
								8,
							},
						},
						63736,
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_err_not_u8v_val",
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("aw")}, -5},
									248,
								},
								248,
							},
							alSym("aw"),
							alSym("bw"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{alSym("val->i64"), alSym("aoff_v")},
								[]any{
									alSym("or"),
									[]any{alSym("val->i64"), alSym("boff_v")},
									[]any{alSym("val->i64"), alSym("cnt_v")},
								},
							},
							7,
						},
						0,
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("$x1"),
							37,
							[]any{
								[]any{alSym("aoff"), alSym("aoff_v")},
								[]any{alSym("boff"), alSym("boff_v")},
								[]any{alSym("cnt"), alSym("cnt_v")},
							},
						},
						[]any{
							alSym("alen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("aw")}, 3},
						},
						[]any{
							alSym("blen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bw")}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("aoff"), alSym("alen")},
							[]any{alSym("u>"), alSym("boff"), alSym("blen")},
							[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("alen"), alSym("aoff")}},
							[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("blen"), alSym("boff")}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("tailcall"),
							"rt_w1f_u8_eq_range_sb",
							alSym("a"),
							alSym("aoff"),
							alSym("b"),
							alSym("boff"),
							alSym("cnt"),
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("cnt"), 0},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("aw"), alSym("bw")},
							[]any{alSym("=="), alSym("aoff"), alSym("boff")},
						},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("pa"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), alSym("aw"), 11}, alSym("aoff")},
							},
							[]any{
								alSym("pb"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), alSym("bw"), 11}, alSym("boff")},
							},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">="), alSym("cnt"), 64},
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
										"rt_w1x_eq_bytes_avx_val",
										[]any{alSym("i64->ptr"), alSym("pa")},
										[]any{alSym("i64->ptr"), alSym("pb")},
										alSym("cnt"),
									},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_eq_bytes_val",
									alSym("pa"),
									alSym("cnt"),
									alSym("pb"),
									alSym("cnt"),
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("tailcall"),
									"rt_w1d_eq_bytes_val",
									alSym("pa"),
									alSym("cnt"),
									alSym("pb"),
									alSym("cnt"),
								},
							},
						},
					},
				},
			},
		},
		[]any{alSym("routine"), "rt_w1f_clone_u8v", 12, alSym("dlen"), 248},
		[]any{alSym("routine"), "rt_w1f_clone_i32v", 12, []any{alSym("shl"), alSym("dlen"), 2}, 184},
		[]any{
			alSym("routine"),
			"rt_w1f_u8_byte_op_sw",
			[]any{
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("ap"), alSym("i64")},
				[]any{alSym("bp"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
				[]any{alSym("bwd"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("i"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("!="), alSym("bwd"), 0}, []any{alSym("-"), alSym("cnt"), 1}, 0},
					},
					[]any{
						alSym("step"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("!="), alSym("bwd"), 0}, -1, 1},
					},
					[]any{alSym("rem"), alSym("i64"), alSym("cnt")},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("rem"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("x"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ap")}, alSym("i")},
								},
							},
							[]any{
								alSym("y"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("bp")}, alSym("i")},
								},
							},
							[]any{
								alSym("r"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("op"), 0},
									[]any{alSym("+"), alSym("x"), alSym("y")},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("op"), 1},
										[]any{alSym("-"), alSym("x"), alSym("y")},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("op"), 2},
											[]any{alSym("shr"), []any{alSym("+"), alSym("x"), alSym("y")}, 1},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("op"), 3},
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("x"), alSym("y")},
													[]any{alSym("-"), alSym("x"), alSym("y")},
													[]any{alSym("-"), alSym("y"), alSym("x")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("op"), 4},
													[]any{alSym("if"), []any{alSym("<"), alSym("x"), alSym("y")}, alSym("x"), alSym("y")},
													[]any{alSym("if"), []any{alSym(">"), alSym("x"), alSym("y")}, alSym("x"), alSym("y")},
												},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("dp")},
							alSym("i"),
							[]any{alSym("trunc"), alSym("i8"), alSym("r")},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("step")}},
					[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 1}},
				},
			},
		},
	}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 8.
// local
func xaAirRtW1fPart08() any {
	return []any{[]any{alSym("routine"), "rt_w1f_u8_byte_op", []any{
		[]any{alSym("op_v"), alSym("val")},
		[]any{alSym("dst"), alSym("val")},
		[]any{alSym("doff_v"), alSym("val")},
		[]any{alSym("a"), alSym("val")},
		[]any{alSym("aoff_v"), alSym("val")},
		[]any{alSym("b"), alSym("val")},
		[]any{alSym("boff_v"), alSym("val")},
		[]any{alSym("cnt_v"), alSym("val")},
		[]any{alSym("affine"), alSym("i64")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("let"), []any{
		[]any{
			alSym("$x1"),
			44,
			[]any{
				[]any{alSym("dw"), alSym("dst")},
				[]any{alSym("aw"), alSym("a")},
				[]any{alSym("bw"), alSym("b")},
			},
		},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, -5},
					248,
				},
				248,
			},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("dw")},
	}, []any{alSym("let"), []any{
		[]any{alSym("atg"), alSym("i64"), []any{alSym("and"), alSym("aw"), 7}},
		[]any{alSym("btg"), alSym("i64"), []any{alSym("and"), alSym("bw"), 7}},
	}, []any{
		alSym("if"),
		[]any{
			alSym("and"),
			[]any{alSym("!="), alSym("atg"), 2},
			[]any{
				alSym("or"),
				[]any{alSym("!="), alSym("atg"), 5},
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("aw")}, -5},
						248,
					},
					248,
				},
			},
		},
		[]any{alSym("tailcall"), "rt_err_type_val"},
	}, []any{
		alSym("if"),
		[]any{
			alSym("and"),
			[]any{alSym("!="), alSym("btg"), 2},
			[]any{
				alSym("or"),
				[]any{alSym("!="), alSym("btg"), 5},
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bw")}, -5},
						248,
					},
					248,
				},
			},
		},
		[]any{alSym("tailcall"), "rt_err_type_val"},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("op_v")}, 7}, 0},
		[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
	}, []any{
		alSym("if"),
		[]any{
			alSym("!="),
			[]any{
				alSym("and"),
				[]any{
					alSym("or"),
					[]any{alSym("val->i64"), alSym("doff_v")},
					[]any{
						alSym("or"),
						[]any{alSym("val->i64"), alSym("aoff_v")},
						[]any{
							alSym("or"),
							[]any{alSym("val->i64"), alSym("boff_v")},
							[]any{alSym("val->i64"), alSym("cnt_v")},
						},
					},
				},
				7,
			},
			0,
		},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{
		alSym("let*"),
		[]any{
			[]any{
				alSym("$x1"),
				37,
				[]any{
					[]any{alSym("op"), alSym("op_v")},
					[]any{alSym("doff"), alSym("doff_v")},
					[]any{alSym("aoff"), alSym("aoff_v")},
					[]any{alSym("boff"), alSym("boff_v")},
					[]any{alSym("cnt"), alSym("cnt_v")},
				},
			},
			[]any{
				alSym("dlen"),
				alSym("i64"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
			},
			[]any{
				alSym("alen"),
				alSym("i64"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("atg"), 2},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("aw")}, 6},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("aw")}, 3},
				},
			},
			[]any{
				alSym("blen"),
				alSym("i64"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("btg"), 2},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bw")}, 6},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bw")}, 3},
				},
			},
			[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("u>"), alSym("op"), 5},
				[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
				[]any{alSym("u>"), alSym("aoff"), alSym("alen")},
				[]any{alSym("u>"), alSym("boff"), alSym("blen")},
				[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
				[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("alen"), alSym("aoff")}},
				[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("blen"), alSym("boff")}},
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
		[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("sb"), 2},
			[]any{
				alSym("call-void"),
				"rt_w1d_sb_charge",
				[]any{alSym("+"), 1, []any{alSym("shr"), alSym("cnt"), 6}},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("bwd_a"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("dw"), alSym("aw")},
							[]any{alSym("u<"), alSym("aoff"), alSym("doff")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("doff"), alSym("aoff")}, alSym("cnt")},
						},
						1,
						0,
					},
				},
				[]any{
					alSym("fwd_a"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("dw"), alSym("aw")},
							[]any{alSym("u<"), alSym("doff"), alSym("aoff")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("aoff"), alSym("doff")}, alSym("cnt")},
						},
						1,
						0,
					},
				},
				[]any{
					alSym("bwd_b"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("dw"), alSym("bw")},
							[]any{alSym("u<"), alSym("boff"), alSym("doff")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("doff"), alSym("boff")}, alSym("cnt")},
						},
						1,
						0,
					},
				},
				[]any{
					alSym("fwd_b"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("dw"), alSym("bw")},
							[]any{alSym("u<"), alSym("doff"), alSym("boff")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("boff"), alSym("doff")}, alSym("cnt")},
						},
						1,
						0,
					},
				},
				[]any{alSym("any_bwd"), alSym("i64"), []any{alSym("or"), alSym("bwd_a"), alSym("bwd_b")}},
				[]any{alSym("any_fwd"), alSym("i64"), []any{alSym("or"), alSym("fwd_a"), alSym("fwd_b")}},
				[]any{alSym("conflict"), alSym("i64"), []any{alSym("and"), alSym("any_bwd"), alSym("any_fwd")}},
				[]any{
					alSym("in_p"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("affine"), 0},
							[]any{alSym("!="), alSym("sb"), 2},
							[]any{alSym("=="), alSym("conflict"), 0},
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_w1d_vec_writable", []any{alSym("-"), alSym("dw"), 5}},
								1,
							},
						},
						1,
						0,
					},
				},
				[]any{
					alSym("out"),
					alSym("val"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("in_p"), 0},
						alSym("dst"),
						[]any{alSym("call"), "rt_w1f_clone_u8v", alSym("dst"), alSym("dlen"), alSym("sb")},
					},
				},
				[]any{
					alSym("dp"),
					alSym("i64"),
					[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 11}, alSym("doff")},
				},
				[]any{
					alSym("ap"),
					alSym("i64"),
					[]any{
						alSym("+"),
						[]any{
							alSym("+"),
							[]any{alSym("val->i64"), alSym("a")},
							[]any{alSym("if"), []any{alSym("=="), alSym("atg"), 2}, 14, 11},
						},
						alSym("aoff"),
					},
				},
				[]any{
					alSym("bp"),
					alSym("i64"),
					[]any{
						alSym("+"),
						[]any{
							alSym("+"),
							[]any{alSym("val->i64"), alSym("b")},
							[]any{alSym("if"), []any{alSym("=="), alSym("btg"), 2}, 14, 11},
						},
						alSym("boff"),
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("in_p"), 0},
					[]any{alSym("!="), alSym("any_bwd"), 0},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("call-void"),
						"rt_w1f_u8_byte_op_sw",
						alSym("op"),
						alSym("dp"),
						alSym("ap"),
						alSym("bp"),
						alSym("cnt"),
						1,
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("done"), alSym("i64"), 0}},
				[]any{
					alSym("impl"),
					[]any{
						alSym("wasm32"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("cnt"), 16},
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 1}, 0},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -16}},
								[]any{
									alSym("call"),
									"rt_r4_byte_op_hw",
									alSym("op"),
									alSym("dp"),
									alSym("ap"),
									alSym("bp"),
									alSym("done"),
									1,
								},
							},
						},
					},
					[]any{alSym("windows"), []any{alSym("progn")}},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("cnt"), 16},
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 4}, 0},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -16}},
								[]any{
									alSym("call"),
									"rt_r4_byte_op_hw",
									alSym("op"),
									alSym("dp"),
									alSym("ap"),
									alSym("bp"),
									alSym("done"),
									1,
								},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("cnt"), 16},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 4}, 0},
										[]any{alSym(">="), alSym("cnt"), 32},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -32}},
										[]any{
											alSym("call"),
											"rt_r4_byte_op_hw",
											alSym("op"),
											alSym("dp"),
											alSym("ap"),
											alSym("bp"),
											alSym("done"),
											2,
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 8}, 0},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -16}},
											[]any{
												alSym("call"),
												"rt_r4_byte_op_hw",
												alSym("op"),
												alSym("dp"),
												alSym("ap"),
												alSym("bp"),
												alSym("done"),
												1,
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
					[]any{alSym("<"), alSym("done"), alSym("cnt")},
					[]any{
						alSym("call-void"),
						"rt_w1f_u8_byte_op_sw",
						alSym("op"),
						[]any{alSym("+"), alSym("dp"), alSym("done")},
						[]any{alSym("+"), alSym("ap"), alSym("done")},
						[]any{alSym("+"), alSym("bp"), alSym("done")},
						[]any{alSym("-"), alSym("cnt"), alSym("done")},
						0,
					},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
	}}}}, []any{
		alSym("routine"),
		"rt_w1f_u8_lut256",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("doff_v"), alSym("val")},
			[]any{alSym("src"), alSym("val")},
			[]any{alSym("soff_v"), alSym("val")},
			[]any{alSym("lut"), alSym("val")},
			[]any{alSym("cnt_v"), alSym("val")},
			[]any{alSym("affine"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("$x1"),
					44,
					[]any{
						[]any{alSym("dw"), alSym("dst")},
						[]any{alSym("sw"), alSym("src")},
						[]any{alSym("lw"), alSym("lut")},
					},
				},
			},
			[]any{alSym("$x1"), 22, []any{[]any{alSym("dw")}, []any{alSym("sw")}, []any{alSym("lw")}}},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{
							alSym("or"),
							[]any{alSym("val->i64"), alSym("doff_v")},
							[]any{
								alSym("or"),
								[]any{alSym("val->i64"), alSym("soff_v")},
								[]any{alSym("val->i64"), alSym("cnt_v")},
							},
						},
						7,
					},
					0,
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x1"),
						37,
						[]any{
							[]any{alSym("doff"), alSym("doff_v")},
							[]any{alSym("soff"), alSym("soff_v")},
							[]any{alSym("cnt"), alSym("cnt_v")},
						},
					},
					[]any{
						alSym("$x1"),
						36,
						[]any{
							[]any{alSym("dlen"), alSym("dw"), 3},
							[]any{alSym("slen"), alSym("sw"), 3},
							[]any{alSym("llen"), alSym("lw"), 3},
						},
					},
					[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("llen"), 256},
						[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
						[]any{alSym("u>"), alSym("soff"), alSym("slen")},
						[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
						[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("slen"), alSym("soff")}},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("cnt"), 6}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("ov_lut"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("dw"), alSym("lw")},
									[]any{alSym("u<"), alSym("doff"), 256},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("ov_src"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("dw"), alSym("sw")},
									[]any{alSym("u<"), alSym("soff"), alSym("doff")},
									[]any{alSym("u<"), []any{alSym("-"), alSym("doff"), alSym("soff")}, alSym("cnt")},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("in_p"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("affine"), 0},
									[]any{alSym("!="), alSym("sb"), 2},
									[]any{alSym("=="), alSym("ov_lut"), 0},
									[]any{alSym("=="), alSym("ov_src"), 0},
									[]any{
										alSym("=="),
										[]any{alSym("call"), "rt_w1d_vec_writable", []any{alSym("-"), alSym("dw"), 5}},
										1,
									},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("in_p"), 0},
								alSym("dst"),
								[]any{alSym("call"), "rt_w1f_clone_u8v", alSym("dst"), alSym("dlen"), alSym("sb")},
							},
						},
						[]any{
							alSym("dp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 11}, alSym("doff")},
						},
						[]any{
							alSym("sp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("src")}, 11}, alSym("soff")},
						},
						[]any{alSym("lp"), alSym("i64"), []any{alSym("+"), []any{alSym("val->i64"), alSym("lut")}, 11}},
						[]any{alSym("i"), alSym("i64"), 0},
						[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("cnt"), -8}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("lim8")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sptr"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), alSym("i")}},
								},
								[]any{
									alSym("dptr"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp"), alSym("i")}},
								},
								[]any{alSym("lptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lp")}},
							},
							[]any{
								alSym("$x1"),
								21,
								[]any{[]any{0}, []any{1}, []any{2}, []any{3}, []any{4}, []any{5}, []any{6}, []any{7}},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cnt")},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("dp")},
							alSym("i"),
							[]any{
								alSym("load"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("lp")},
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp")}, alSym("i")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w1f_u8_swizzle4_sw",
		[]any{
			[]any{alSym("dp"), alSym("i64")},
			[]any{alSym("sp"), alSym("i64")},
			[]any{alSym("perm"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("s0"), alSym("i64"), []any{alSym("and"), alSym("perm"), 7}},
				[]any{alSym("s1"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("perm"), 3}, 7}},
				[]any{alSym("s2"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("perm"), 6}, 7}},
				[]any{alSym("s3"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("perm"), 9}, 7}},
				[]any{alSym("i"), alSym("i64"), 0},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("cnt")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), alSym("i"), 2}},
						[]any{
							alSym("sptr"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), alSym("off")}},
						},
						[]any{
							alSym("dptr"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp"), alSym("off")}},
						},
						[]any{
							alSym("$x1"),
							40,
							[]any{
								[]any{alSym("b0"), alSym("s0")},
								[]any{alSym("b1"), alSym("s1")},
								[]any{alSym("b2"), alSym("s2")},
								[]any{alSym("b3"), alSym("s3")},
							},
						},
					},
					[]any{alSym("store"), alSym("i8"), alSym("dptr"), 0, alSym("b0")},
					[]any{alSym("store"), alSym("i8"), alSym("dptr"), 1, alSym("b1")},
					[]any{alSym("store"), alSym("i8"), alSym("dptr"), 2, alSym("b2")},
					[]any{alSym("store"), alSym("i8"), alSym("dptr"), 3, alSym("b3")},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w1f_u8_swizzle4",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("doff_v"), alSym("val")},
			[]any{alSym("src"), alSym("val")},
			[]any{alSym("soff_v"), alSym("val")},
			[]any{alSym("perm_v"), alSym("val")},
			[]any{alSym("cnt_v"), alSym("val")},
			[]any{alSym("affine"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("dw"), alSym("i64"), []any{alSym("val->i64"), alSym("dst")}},
				[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("src")}},
			},
			[]any{alSym("$x1"), 22, []any{[]any{alSym("dw")}, []any{alSym("sw")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("perm_v")}, 7}, 0},
				[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{
							alSym("or"),
							[]any{alSym("val->i64"), alSym("doff_v")},
							[]any{
								alSym("or"),
								[]any{alSym("val->i64"), alSym("soff_v")},
								[]any{alSym("val->i64"), alSym("cnt_v")},
							},
						},
						7,
					},
					0,
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x1"),
						37,
						[]any{
							[]any{alSym("doff"), alSym("doff_v")},
							[]any{alSym("soff"), alSym("soff_v")},
							[]any{alSym("perm"), alSym("perm_v")},
							[]any{alSym("cnt"), alSym("cnt_v")},
						},
					},
					[]any{
						alSym("dlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
					},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sw")}, 3},
					},
					[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("shr"), alSym("perm"), 12}, 0},
						[]any{alSym("u>"), []any{alSym("and"), alSym("perm"), 7}, 5},
						[]any{alSym("u>"), []any{alSym("and"), []any{alSym("shr"), alSym("perm"), 3}, 7}, 5},
						[]any{alSym("u>"), []any{alSym("and"), []any{alSym("shr"), alSym("perm"), 6}, 7}, 5},
						[]any{alSym("u>"), []any{alSym("and"), []any{alSym("shr"), alSym("perm"), 9}, 7}, 5},
						[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
						[]any{alSym("u>"), alSym("soff"), alSym("slen")},
						[]any{
							alSym("u>"),
							alSym("cnt"),
							[]any{alSym("shr"), []any{alSym("-"), alSym("dlen"), alSym("doff")}, 2},
						},
						[]any{
							alSym("u>"),
							alSym("cnt"),
							[]any{alSym("shr"), []any{alSym("-"), alSym("slen"), alSym("soff")}, 2},
						},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("shl"), alSym("cnt"), 2}, 6}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("cnt"), 2}},
						[]any{
							alSym("ov"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("dw"), alSym("sw")},
									[]any{alSym("!="), alSym("doff"), alSym("soff")},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("doff"), alSym("soff")},
										[]any{alSym("u<"), []any{alSym("-"), alSym("soff"), alSym("doff")}, alSym("nb")},
										[]any{alSym("u<"), []any{alSym("-"), alSym("doff"), alSym("soff")}, alSym("nb")},
									},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("in_p"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("affine"), 0},
									[]any{alSym("!="), alSym("sb"), 2},
									[]any{alSym("=="), alSym("ov"), 0},
									[]any{
										alSym("=="),
										[]any{alSym("call"), "rt_w1d_vec_writable", []any{alSym("-"), alSym("dw"), 5}},
										1,
									},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("in_p"), 0},
								alSym("dst"),
								[]any{alSym("call"), "rt_w1f_clone_u8v", alSym("dst"), alSym("dlen"), alSym("sb")},
							},
						},
						[]any{
							alSym("dp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 11}, alSym("doff")},
						},
						[]any{
							alSym("sp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("src")}, 11}, alSym("soff")},
						},
						[]any{alSym("done"), alSym("i64"), 0},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("wasm32"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("cnt"), 4},
									[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 1}, 0},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -4}},
									[]any{
										alSym("call"),
										"rt_r4_swizzle4_hw",
										alSym("dp"),
										alSym("sp"),
										alSym("perm"),
										alSym("done"),
										1,
									},
								},
							},
						},
						[]any{alSym("windows"), []any{alSym("progn")}},
						[]any{
							alSym("aarch64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("cnt"), 4},
									[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 4}, 0},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -4}},
									[]any{
										alSym("call"),
										"rt_r4_swizzle4_hw",
										alSym("dp"),
										alSym("sp"),
										alSym("perm"),
										alSym("done"),
										1,
									},
								},
							},
						},
						[]any{
							alSym("portable"),
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("cnt"), 4},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 4}, 0},
											[]any{alSym(">="), alSym("cnt"), 8},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -8}},
											[]any{
												alSym("call"),
												"rt_r4_swizzle4_hw",
												alSym("dp"),
												alSym("sp"),
												alSym("perm"),
												alSym("done"),
												2,
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 8}, 0},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -4}},
												[]any{
													alSym("call"),
													"rt_r4_swizzle4_hw",
													alSym("dp"),
													alSym("sp"),
													alSym("perm"),
													alSym("done"),
													1,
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
						[]any{alSym("<"), alSym("done"), alSym("cnt")},
						[]any{
							alSym("call-void"),
							"rt_w1f_u8_swizzle4_sw",
							[]any{alSym("+"), alSym("dp"), []any{alSym("shl"), alSym("done"), 2}},
							[]any{alSym("+"), alSym("sp"), []any{alSym("shl"), alSym("done"), 2}},
							alSym("perm"),
							[]any{alSym("-"), alSym("cnt"), alSym("done")},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 9.
// local
func xaAirRtW1fPart09() any {
	return []any{[]any{
		alSym("routine"),
		"rt_mut_bytes_swizzle4",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("doff_v"), alSym("val")},
			[]any{alSym("src"), alSym("val")},
			[]any{alSym("soff_v"), alSym("val")},
			[]any{alSym("perm_v"), alSym("val")},
			[]any{alSym("cnt_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("perm_v")}, 7}, 0},
			[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{
						alSym("or"),
						[]any{alSym("val->i64"), alSym("doff_v")},
						[]any{
							alSym("or"),
							[]any{alSym("val->i64"), alSym("soff_v")},
							[]any{alSym("val->i64"), alSym("cnt_v")},
						},
					},
					7,
				},
				0,
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
		[]any{
			alSym("let-mv"),
			[]any{[]any{alSym("dbase"), alSym("i64")}, []any{alSym("dlen"), alSym("i64")}},
			[]any{alSym("call"), "rt_mut_bytes_resolve", alSym("dst")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("sbase"), alSym("i64")}, []any{alSym("slen"), alSym("i64")}},
				[]any{alSym("call"), "rt_mut_bytes_src_resolve", alSym("src")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x1"),
							37,
							[]any{
								[]any{alSym("doff"), alSym("doff_v")},
								[]any{alSym("soff"), alSym("soff_v")},
								[]any{alSym("perm"), alSym("perm_v")},
								[]any{alSym("cnt"), alSym("cnt_v")},
							},
						},
						[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("cnt"), 2}},
						[]any{alSym("dp"), alSym("i64"), []any{alSym("+"), alSym("dbase"), alSym("doff")}},
						[]any{alSym("sp"), alSym("i64"), []any{alSym("+"), alSym("sbase"), alSym("soff")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("shr"), alSym("perm"), 12}, 0},
							[]any{alSym("u>"), []any{alSym("and"), alSym("perm"), 7}, 5},
							[]any{alSym("u>"), []any{alSym("and"), []any{alSym("shr"), alSym("perm"), 3}, 7}, 5},
							[]any{alSym("u>"), []any{alSym("and"), []any{alSym("shr"), alSym("perm"), 6}, 7}, 5},
							[]any{alSym("u>"), []any{alSym("and"), []any{alSym("shr"), alSym("perm"), 9}, 7}, 5},
							[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
							[]any{alSym("u>"), alSym("soff"), alSym("slen")},
							[]any{
								alSym("u>"),
								alSym("cnt"),
								[]any{alSym("shr"), []any{alSym("-"), alSym("dlen"), alSym("doff")}, 2},
							},
							[]any{
								alSym("u>"),
								alSym("cnt"),
								[]any{alSym("shr"), []any{alSym("-"), alSym("slen"), alSym("soff")}, 2},
							},
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("dp"), alSym("sp")},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("dp"), alSym("sp")},
									[]any{alSym("u<"), []any{alSym("-"), alSym("sp"), alSym("dp")}, alSym("nb")},
									[]any{alSym("u<"), []any{alSym("-"), alSym("dp"), alSym("sp")}, alSym("nb")},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("done"), alSym("i64"), 0}},
						[]any{
							alSym("impl"),
							[]any{
								alSym("wasm32"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">="), alSym("cnt"), 4},
										[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 1}, 0},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -4}},
										[]any{
											alSym("call"),
											"rt_r4_swizzle4_hw",
											alSym("dp"),
											alSym("sp"),
											alSym("perm"),
											alSym("done"),
											1,
										},
									},
								},
							},
							[]any{alSym("windows"), []any{alSym("progn")}},
							[]any{
								alSym("aarch64"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">="), alSym("cnt"), 4},
										[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 4}, 0},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -4}},
										[]any{
											alSym("call"),
											"rt_r4_swizzle4_hw",
											alSym("dp"),
											alSym("sp"),
											alSym("perm"),
											alSym("done"),
											1,
										},
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("let"),
									[]any{[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">="), alSym("cnt"), 8},
											[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 4}, 0},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -8}},
											[]any{
												alSym("call"),
												"rt_r4_swizzle4_hw",
												alSym("dp"),
												alSym("sp"),
												alSym("perm"),
												alSym("done"),
												2,
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym(">="), alSym("cnt"), 4},
												[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 8}, 0},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("cnt"), -4}},
												[]any{
													alSym("call"),
													"rt_r4_swizzle4_hw",
													alSym("dp"),
													alSym("sp"),
													alSym("perm"),
													alSym("done"),
													1,
												},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("done"), alSym("cnt")},
							[]any{
								alSym("call-void"),
								"rt_w1f_u8_swizzle4_sw",
								[]any{alSym("+"), alSym("dp"), []any{alSym("shl"), alSym("done"), 2}},
								[]any{alSym("+"), alSym("sp"), []any{alSym("shl"), alSym("done"), 2}},
								alSym("perm"),
								[]any{alSym("-"), alSym("cnt"), alSym("done")},
							},
						},
						[]any{alSym("ret"), alSym("dst")},
					},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_mut_bytes_vp8_fancy_strip",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("dbase"), alSym("i64")},
			[]any{alSym("dlen"), alSym("i64")},
			[]any{alSym("doff"), alSym("i64")},
			[]any{alSym("rbase"), alSym("i64")},
			[]any{alSym("rlen"), alSym("i64")},
			[]any{alSym("roff"), alSym("i64")},
			[]any{alSym("pbase"), alSym("i64")},
			[]any{alSym("plen"), alSym("i64")},
			[]any{alSym("poff"), alSym("i64")},
			[]any{alSym("rb"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("slot"), alSym("i64"), []any{alSym("and"), alSym("roff"), 255}},
				[]any{
					alSym("rend"),
					alSym("i64"),
					[]any{alSym("and"), []any{alSym("shr"), alSym("roff"), 8}, 255},
				},
				[]any{
					alSym("hnext"),
					alSym("i64"),
					[]any{alSym("and"), []any{alSym("shr"), alSym("roff"), 16}, 1},
				},
				[]any{
					alSym("htop"),
					alSym("i64"),
					[]any{alSym("and"), []any{alSym("shr"), alSym("roff"), 17}, 1},
				},
				[]any{alSym("nf"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("roff"), 18}, 1}},
				[]any{alSym("yst"), alSym("i64"), []any{alSym("shr"), alSym("roff"), 24}},
				[]any{alSym("uvst"), alSym("i64"), alSym("poff")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("roff"), 0},
					[]any{alSym("<"), alSym("rb"), 1},
					[]any{alSym(">"), alSym("rb"), 16384},
					[]any{alSym("<"), alSym("yst"), alSym("rb")},
					[]any{alSym(">"), alSym("yst"), 32768},
					[]any{alSym("<"), alSym("uvst"), []any{alSym("shr"), []any{alSym("+"), alSym("rb"), 1}, 1}},
					[]any{alSym(">"), alSym("uvst"), 16384},
					[]any{alSym("<"), alSym("slot"), 0},
					[]any{alSym(">"), alSym("slot"), 1},
					[]any{alSym("<"), alSym("rend"), 1},
					[]any{alSym(">"), alSym("rend"), 16},
					[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("dreq"),
						alSym("i64"),
						[]any{alSym("*"), alSym("rend"), []any{alSym("shl"), alSym("rb"), 2}},
					},
					[]any{
						alSym("rreq"),
						alSym("i64"),
						[]any{
							alSym("*"),
							[]any{alSym("+"), []any{alSym("shl"), alSym("slot"), 4}, alSym("rend")},
							alSym("yst"),
						},
					},
					[]any{alSym("preq"), alSym("i64"), []any{alSym("*"), 20, alSym("uvst")}},
					[]any{alSym("dp_b"), alSym("i64"), []any{alSym("+"), alSym("dbase"), alSym("doff")}},
					[]any{
						alSym("yp_b"),
						alSym("i64"),
						[]any{
							alSym("+"),
							alSym("rbase"),
							[]any{alSym("*"), []any{alSym("shl"), alSym("slot"), 4}, alSym("yst")},
						},
					},
					[]any{alSym("uv_b"), alSym("i64"), alSym("pbase")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("dreq"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
						[]any{alSym("u>"), alSym("rreq"), alSym("rlen")},
						[]any{alSym("u>"), alSym("preq"), alSym("plen")},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("dp_b"), alSym("rbase")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("rbase"), alSym("dp_b")}, alSym("dreq")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("dp_b"), alSym("rbase")}, alSym("rreq")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("dp_b"), alSym("uv_b")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("uv_b"), alSym("dp_b")}, alSym("dreq")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("dp_b"), alSym("uv_b")}, alSym("preq")},
						},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("v_off"), alSym("i64"), []any{alSym("*"), 10, alSym("uvst")}},
						[]any{alSym("use_avx"), alSym("i64"), 0},
						[]any{alSym("r"), alSym("i64"), 0},
					},
					[]any{alSym("$x0"), 33, alSym("use_avx")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("r"), alSym("rend")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("dp_r"),
									alSym("i64"),
									[]any{
										alSym("+"),
										alSym("dp_b"),
										[]any{alSym("*"), alSym("r"), []any{alSym("shl"), alSym("rb"), 2}},
									},
								},
								[]any{
									alSym("yp_r"),
									alSym("i64"),
									[]any{alSym("+"), alSym("yp_b"), []any{alSym("*"), alSym("r"), alSym("yst")}},
								},
								[]any{
									alSym("u0p"),
									alSym("i64"),
									[]any{
										alSym("+"),
										alSym("uv_b"),
										[]any{alSym("*"), []any{alSym("+"), 1, []any{alSym("shr"), alSym("r"), 1}}, alSym("uvst")},
									},
								},
								[]any{
									alSym("dmode"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("nf"), 0},
										3,
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("r"), 1}, 0},
											[]any{
												alSym("if"),
												[]any{alSym("or"), []any{alSym(">"), alSym("r"), 0}, []any{alSym("!="), alSym("htop"), 0}},
												2,
												0,
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("<"), []any{alSym("+"), alSym("r"), 1}, alSym("rend")},
													[]any{alSym("!="), alSym("hnext"), 0},
												},
												1,
												0,
											},
										},
									},
								},
								[]any{
									alSym("u1p"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("dmode"), 1},
										[]any{alSym("+"), alSym("u0p"), alSym("uvst")},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("dmode"), 2},
											[]any{alSym("-"), alSym("u0p"), alSym("uvst")},
											alSym("u0p"),
										},
									},
								},
								[]any{alSym("v0p"), alSym("i64"), []any{alSym("+"), alSym("u0p"), alSym("v_off")}},
								[]any{alSym("v1p"), alSym("i64"), []any{alSym("+"), alSym("u1p"), alSym("v_off")}},
								[]any{alSym("done"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("use_avx"), 1},
								[]any{
									alSym("$x0"),
									34,
									[]any{
										alSym("or"),
										10,
										[]any{
											alSym("or"),
											[]any{alSym("shl"), 15, 4},
											[]any{
												alSym("or"),
												512,
												[]any{
													alSym("or"),
													[]any{alSym("shl"), alSym("dmode"), 12},
													[]any{alSym("shl"), alSym("uvst"), 16},
												},
											},
										},
									},
									alSym("u0p"),
									alSym("rb"),
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("done"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("d2"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym(">"), []any{alSym("+"), alSym("done"), 2}, alSym("rb")},
												[]any{alSym("-"), alSym("rb"), 2},
												alSym("done"),
											},
										},
									},
									[]any{
										alSym("call-void"),
										"rt_w1r5_vp8_fancy_dir_sw",
										alSym("dp_r"),
										alSym("yp_r"),
										alSym("u0p"),
										alSym("u1p"),
										alSym("v0p"),
										alSym("v1p"),
										alSym("rb"),
										0,
										2,
										alSym("nf"),
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), []any{alSym("+"), alSym("d2"), 2}, alSym("rb")},
										[]any{
											alSym("call-void"),
											"rt_w1r5_vp8_fancy_dir_sw",
											alSym("dp_r"),
											alSym("yp_r"),
											alSym("u0p"),
											alSym("u1p"),
											alSym("v0p"),
											alSym("v1p"),
											alSym("rb"),
											[]any{alSym("+"), alSym("d2"), 2},
											alSym("rb"),
											alSym("nf"),
										},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_w1r5_vp8_fancy_dir_sw",
									alSym("dp_r"),
									alSym("yp_r"),
									alSym("u0p"),
									alSym("u1p"),
									alSym("v0p"),
									alSym("v1p"),
									alSym("rb"),
									0,
									alSym("rb"),
									alSym("nf"),
								},
							},
						},
						[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), 1}},
					},
					[]any{alSym("ret"), alSym("dst")},
				},
			},
		},
	}, []any{alSym("routine"), "rt_mut_bytes_color_strip420", []any{
		[]any{alSym("dst"), alSym("val")},
		[]any{alSym("dbase"), alSym("i64")},
		[]any{alSym("dlen"), alSym("i64")},
		[]any{alSym("doff"), alSym("i64")},
		[]any{alSym("rbase"), alSym("i64")},
		[]any{alSym("rlen"), alSym("i64")},
		[]any{alSym("roff"), alSym("i64")},
		[]any{alSym("pbase"), alSym("i64")},
		[]any{alSym("plen"), alSym("i64")},
		[]any{alSym("poff"), alSym("i64")},
		[]any{alSym("rb"), alSym("i64")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("r0"), alSym("i64"), []any{alSym("and"), alSym("roff"), 255}},
			[]any{
				alSym("r1"),
				alSym("i64"),
				[]any{alSym("and"), []any{alSym("shr"), alSym("roff"), 8}, 255},
			},
			[]any{
				alSym("hprev"),
				alSym("i64"),
				[]any{alSym("and"), []any{alSym("shr"), alSym("roff"), 16}, 1},
			},
			[]any{alSym("pw_s"), alSym("i64"), []any{alSym("shr"), alSym("roff"), 24}},
			[]any{alSym("cw_s"), alSym("i64"), alSym("poff")},
			[]any{alSym("nr"), alSym("i64"), []any{alSym("-"), alSym("r1"), alSym("r0")}},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("<"), alSym("roff"), 0},
				[]any{alSym("<"), alSym("rb"), 1},
				[]any{alSym(">"), alSym("rb"), 65536},
				[]any{alSym("<"), alSym("pw_s"), alSym("rb")},
				[]any{alSym(">"), alSym("pw_s"), 65536},
				[]any{alSym("<"), alSym("cw_s"), []any{alSym("shr"), []any{alSym("+"), alSym("rb"), 1}, 1}},
				[]any{alSym(">"), alSym("cw_s"), 32768},
				[]any{alSym("<"), alSym("r0"), 0},
				[]any{alSym(">"), alSym("r1"), 16},
				[]any{alSym("<"), alSym("nr"), 0},
				[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("dreq"),
					alSym("i64"),
					[]any{alSym("*"), alSym("nr"), []any{alSym("*"), alSym("rb"), 3}},
				},
				[]any{
					alSym("rreq"),
					alSym("i64"),
					[]any{alSym("+"), []any{alSym("shl"), alSym("pw_s"), 4}, []any{alSym("shl"), alSym("cw_s"), 4}},
				},
				[]any{
					alSym("preq"),
					alSym("i64"),
					[]any{alSym("+"), alSym("pw_s"), []any{alSym("shl"), alSym("cw_s"), 1}},
				},
				[]any{alSym("dp_b"), alSym("i64"), []any{alSym("+"), alSym("dbase"), alSym("doff")}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("u>"), alSym("dreq"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
					[]any{alSym("u>"), alSym("rreq"), alSym("rlen")},
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("hprev"), 0},
						[]any{alSym("u>"), alSym("preq"), alSym("plen")},
					},
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("nr"), 0},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("dp_b"), alSym("rbase")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("rbase"), alSym("dp_b")}, alSym("dreq")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("dp_b"), alSym("rbase")}, alSym("rreq")},
						},
					},
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("nr"), 0},
						[]any{alSym("!="), alSym("hprev"), 0},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("dp_b"), alSym("pbase")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("pbase"), alSym("dp_b")}, alSym("dreq")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("dp_b"), alSym("pbase")}, alSym("preq")},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("nr"), 0}, []any{alSym("ret"), alSym("dst")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("cb_b"),
						alSym("i64"),
						[]any{alSym("+"), alSym("rbase"), []any{alSym("shl"), alSym("pw_s"), 4}},
					},
					[]any{
						alSym("cr_b"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("+"), alSym("rbase"), []any{alSym("shl"), alSym("pw_s"), 4}},
							[]any{alSym("shl"), alSym("cw_s"), 3},
						},
					},
					[]any{alSym("use_avx"), alSym("i64"), 0},
					[]any{alSym("r"), alSym("i64"), alSym("r0")},
				},
				[]any{alSym("$x0"), 33, alSym("use_avx")},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("r"), alSym("r1")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("dp_r"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("dp_b"),
									[]any{alSym("*"), []any{alSym("-"), alSym("r"), alSym("r0")}, []any{alSym("*"), alSym("rb"), 3}},
								},
							},
							[]any{
								alSym("yp_r"),
								alSym("i64"),
								[]any{alSym("+"), alSym("rbase"), []any{alSym("*"), alSym("r"), alSym("pw_s")}},
							},
							[]any{
								alSym("cb0p"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("cb_b"),
									[]any{alSym("*"), []any{alSym("shr"), alSym("r"), 1}, alSym("cw_s")},
								},
							},
							[]any{
								alSym("cr0p"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("cr_b"),
									[]any{alSym("*"), []any{alSym("shr"), alSym("r"), 1}, alSym("cw_s")},
								},
							},
							[]any{
								alSym("is_r0p"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("=="), alSym("r"), 0}, []any{alSym("!="), alSym("hprev"), 0}},
									1,
									0,
								},
							},
							[]any{
								alSym("dmode"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("is_r0p"), 0},
									3,
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("r"), 1}, 0},
										[]any{alSym("if"), []any{alSym(">"), alSym("r"), 0}, 2, 0},
										[]any{alSym("if"), []any{alSym("<"), []any{alSym("+"), alSym("r"), 1}, alSym("r1")}, 1, 0},
									},
								},
							},
							[]any{
								alSym("cb1p"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("is_r0p"), 1},
									[]any{alSym("+"), alSym("pbase"), alSym("pw_s")},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("dmode"), 1},
										[]any{alSym("+"), alSym("cb0p"), alSym("cw_s")},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("dmode"), 2},
											[]any{alSym("-"), alSym("cb0p"), alSym("cw_s")},
											alSym("cb0p"),
										},
									},
								},
							},
							[]any{
								alSym("cr1p"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("is_r0p"), 1},
									[]any{alSym("+"), []any{alSym("+"), alSym("pbase"), alSym("pw_s")}, alSym("cw_s")},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("dmode"), 1},
										[]any{alSym("+"), alSym("cr0p"), alSym("cw_s")},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("dmode"), 2},
											[]any{alSym("-"), alSym("cr0p"), alSym("cw_s")},
											alSym("cr0p"),
										},
									},
								},
							},
							[]any{alSym("done"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("use_avx"), 1},
								[]any{alSym("<"), alSym("dmode"), 3},
							},
							[]any{
								alSym("$x0"),
								34,
								[]any{
									alSym("or"),
									10,
									[]any{
										alSym("or"),
										[]any{alSym("shl"), 11, 4},
										[]any{
											alSym("or"),
											512,
											[]any{
												alSym("or"),
												[]any{alSym("shl"), alSym("dmode"), 12},
												[]any{alSym("shl"), alSym("cw_s"), 16},
											},
										},
									},
								},
								alSym("cb0p"),
								alSym("rb"),
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("done"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("d2"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym(">"), []any{alSym("+"), alSym("done"), 2}, alSym("rb")},
											[]any{alSym("-"), alSym("rb"), 2},
											alSym("done"),
										},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_w1r5_color420_dir_sw",
									alSym("dp_r"),
									alSym("yp_r"),
									alSym("cb0p"),
									alSym("cb1p"),
									alSym("cr0p"),
									alSym("cr1p"),
									alSym("rb"),
									0,
									2,
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("+"), alSym("d2"), 2}, alSym("rb")},
									[]any{
										alSym("call-void"),
										"rt_w1r5_color420_dir_sw",
										alSym("dp_r"),
										alSym("yp_r"),
										alSym("cb0p"),
										alSym("cb1p"),
										alSym("cr0p"),
										alSym("cr1p"),
										alSym("rb"),
										[]any{alSym("+"), alSym("d2"), 2},
										alSym("rb"),
									},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_w1r5_color420_dir_sw",
								alSym("dp_r"),
								alSym("yp_r"),
								alSym("cb0p"),
								alSym("cb1p"),
								alSym("cr0p"),
								alSym("cr1p"),
								alSym("rb"),
								0,
								alSym("rb"),
							},
						},
					},
					[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), 1}},
				},
				[]any{alSym("ret"), alSym("dst")},
			},
		},
	}}}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 10.
// local
func xaAirRtW1fPart10() any {
	return []any{[]any{alSym("routine"), "rt_mut_bytes_color_conv", 10, []any{
		alSym("let*"),
		[]any{
			[]any{
				alSym("$x1"),
				37,
				[]any{
					[]any{alSym("flt"), alSym("flt_v")},
					[]any{alSym("bpp"), alSym("bpp_v")},
					[]any{alSym("doff"), alSym("doff_v")},
					[]any{alSym("roff"), alSym("roff_v")},
					[]any{alSym("poff"), alSym("poff_v")},
					[]any{alSym("rb"), alSym("rb_v")},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("and"), []any{alSym("=="), alSym("flt"), 10}, []any{alSym("=="), alSym("bpp"), 11}},
			[]any{
				alSym("tailcall"),
				"rt_mut_bytes_color_strip420",
				alSym("dst"),
				alSym("dbase"),
				alSym("dlen"),
				alSym("doff"),
				alSym("rbase"),
				alSym("rlen"),
				alSym("roff"),
				alSym("pbase"),
				alSym("plen"),
				alSym("poff"),
				alSym("rb"),
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("and"), []any{alSym("=="), alSym("flt"), 10}, []any{alSym("=="), alSym("bpp"), 15}},
			[]any{
				alSym("tailcall"),
				"rt_mut_bytes_vp8_fancy_strip",
				alSym("dst"),
				alSym("dbase"),
				alSym("dlen"),
				alSym("doff"),
				alSym("rbase"),
				alSym("rlen"),
				alSym("roff"),
				alSym("pbase"),
				alSym("plen"),
				alSym("poff"),
				alSym("rb"),
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("<"), alSym("rb"), 0},
				[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
				[]any{alSym("u>"), alSym("roff"), alSym("rlen")},
				[]any{alSym("u>"), alSym("poff"), alSym("plen")},
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("dreq"), alSym("i64"), 0},
				[]any{alSym("rreq"), alSym("i64"), 0},
				[]any{alSym("preq"), alSym("i64"), 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("flt"), 9},
				[]any{
					alSym("progn"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("bpp"), 3},
							[]any{alSym("!="), alSym("bpp"), 4},
							[]any{alSym("!="), alSym("bpp"), 5},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("db"), alSym("i64"), []any{alSym("if"), []any{alSym("=="), alSym("bpp"), 3}, 3, 4}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("u>"),
									alSym("rb"),
									[]any{alSym("udiv"), []any{alSym("-"), alSym("dlen"), alSym("doff")}, alSym("db")},
								},
								[]any{alSym("u>"), alSym("rb"), []any{alSym("-"), alSym("rlen"), alSym("roff")}},
								[]any{
									alSym("u>"),
									alSym("rb"),
									[]any{alSym("shr"), []any{alSym("-"), alSym("plen"), alSym("poff")}, 1},
								},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{alSym("set!"), alSym("dreq"), []any{alSym("*"), alSym("rb"), alSym("db")}},
						[]any{alSym("set!"), alSym("rreq"), alSym("rb")},
						[]any{alSym("set!"), alSym("preq"), []any{alSym("shl"), alSym("rb"), 1}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("flt"), 10},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("bpp"), 3},
								[]any{alSym("!="), alSym("bpp"), 4},
								[]any{alSym("!="), alSym("bpp"), 5},
							},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("cw"), alSym("i64"), []any{alSym("shr"), []any{alSym("+"), alSym("rb"), 1}, 1}},
								[]any{alSym("db"), alSym("i64"), []any{alSym("if"), []any{alSym("=="), alSym("bpp"), 3}, 3, 4}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{
										alSym("u>"),
										alSym("rb"),
										[]any{alSym("udiv"), []any{alSym("-"), alSym("dlen"), alSym("doff")}, alSym("db")},
									},
									[]any{alSym("u>"), alSym("rb"), []any{alSym("-"), alSym("rlen"), alSym("roff")}},
									[]any{
										alSym("u>"),
										alSym("cw"),
										[]any{alSym("shr"), []any{alSym("-"), alSym("plen"), alSym("poff")}, 2},
									},
								},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{alSym("set!"), alSym("dreq"), []any{alSym("*"), alSym("rb"), alSym("db")}},
							[]any{alSym("set!"), alSym("rreq"), alSym("rb")},
							[]any{alSym("set!"), alSym("preq"), []any{alSym("shl"), alSym("cw"), 2}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("flt"), 11},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("bpp"), 3},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("w2"), alSym("i64"), []any{alSym("shr"), alSym("rb"), 1}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{
											alSym("u>"),
											alSym("rb"),
											[]any{alSym("udiv"), []any{alSym("-"), alSym("rlen"), alSym("roff")}, 3},
										},
										[]any{
											alSym("u>"),
											alSym("rb"),
											[]any{alSym("udiv"), []any{alSym("-"), alSym("plen"), alSym("poff")}, 3},
										},
										[]any{
											alSym("u>"),
											[]any{alSym("+"), []any{alSym("shl"), alSym("rb"), 1}, []any{alSym("shl"), alSym("w2"), 1}},
											[]any{alSym("-"), alSym("dlen"), alSym("doff")},
										},
									},
									[]any{alSym("tailcall"), "rt_prim_oob_val"},
								},
								[]any{
									alSym("set!"),
									alSym("dreq"),
									[]any{alSym("+"), []any{alSym("shl"), alSym("rb"), 1}, []any{alSym("shl"), alSym("w2"), 1}},
								},
								[]any{alSym("set!"), alSym("rreq"), []any{alSym("*"), alSym("rb"), 3}},
								[]any{alSym("set!"), alSym("preq"), []any{alSym("*"), alSym("rb"), 3}},
							},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
				},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("rb"), 0}, []any{alSym("ret"), alSym("dst")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("dp"), alSym("i64"), []any{alSym("+"), alSym("dbase"), alSym("doff")}},
					[]any{alSym("rp"), alSym("i64"), []any{alSym("+"), alSym("rbase"), alSym("roff")}},
					[]any{alSym("pp"), alSym("i64"), []any{alSym("+"), alSym("pbase"), alSym("poff")}},
					[]any{alSym("done"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("dp"), alSym("rp")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("rp"), alSym("dp")}, alSym("dreq")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("dp"), alSym("rp")}, alSym("rreq")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("dp"), alSym("pp")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("pp"), alSym("dp")}, alSym("dreq")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("dp"), alSym("pp")}, alSym("preq")},
						},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("impl"),
					[]any{alSym("wasm32"), []any{alSym("progn")}},
					[]any{alSym("windows"), []any{alSym("progn")}},
					[]any{alSym("aarch64"), []any{alSym("progn")}},
					[]any{
						alSym("portable"),
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 4}, 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("fbm"),
											alSym("i64"),
											[]any{alSym("or"), alSym("flt"), []any{alSym("or"), []any{alSym("shl"), alSym("bpp"), 4}, 512}},
										},
										[]any{
											alSym("hd"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_r5_png_unfilter_hw",
												alSym("fbm"),
												alSym("dp"),
												alSym("rp"),
												alSym("pp"),
												alSym("rb"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("hd"), 0},
										[]any{alSym("set!"), alSym("done"), alSym("hd")},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("=="), alSym("flt"), 10}, []any{alSym(">"), alSym("done"), 0}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("d2"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym(">"), []any{alSym("+"), alSym("done"), 2}, alSym("rb")},
									[]any{alSym("-"), alSym("rb"), 2},
									alSym("done"),
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1r5_color_sw",
							alSym("flt"),
							alSym("bpp"),
							alSym("dp"),
							alSym("rp"),
							alSym("pp"),
							alSym("rb"),
							0,
							2,
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("+"), alSym("d2"), 2}, alSym("rb")},
							[]any{
								alSym("call-void"),
								"rt_w1r5_color_sw",
								alSym("flt"),
								alSym("bpp"),
								alSym("dp"),
								alSym("rp"),
								alSym("pp"),
								alSym("rb"),
								[]any{alSym("+"), alSym("d2"), 2},
								alSym("rb"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("done"), alSym("rb")},
						[]any{
							alSym("call-void"),
							"rt_w1r5_color_sw",
							alSym("flt"),
							alSym("bpp"),
							alSym("dp"),
							alSym("rp"),
							alSym("pp"),
							alSym("rb"),
							alSym("done"),
							alSym("rb"),
						},
					},
				},
				[]any{alSym("ret"), alSym("dst")},
			},
		},
	}}, []any{
		alSym("routine"),
		"rt_mut_bytes_png_unfilter",
		10,
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x1"),
					37,
					[]any{
						[]any{alSym("flt"), alSym("flt_v")},
						[]any{alSym("bpp"), alSym("bpp_v")},
						[]any{alSym("doff"), alSym("doff_v")},
						[]any{alSym("roff"), alSym("roff_v")},
						[]any{alSym("poff"), alSym("poff_v")},
						[]any{alSym("rb"), alSym("rb_v")},
					},
				},
				[]any{
					alSym("bpp_ok"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("bpp"), 1},
							[]any{alSym("=="), alSym("bpp"), 2},
							[]any{alSym("=="), alSym("bpp"), 3},
							[]any{alSym("=="), alSym("bpp"), 4},
							[]any{alSym("=="), alSym("bpp"), 6},
							[]any{alSym("=="), alSym("bpp"), 8},
						},
						1,
						0,
					},
				},
				[]any{
					alSym("uprev"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym(">="), alSym("flt"), 2}, []any{alSym("<="), alSym("flt"), 4}},
						1,
						0,
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("u>"), alSym("flt"), 6},
					[]any{alSym("=="), alSym("bpp_ok"), 0},
					[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
					[]any{alSym("u>"), alSym("rb"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
					[]any{alSym("u>"), alSym("roff"), alSym("rlen")},
					[]any{alSym("u>"), alSym("rb"), []any{alSym("-"), alSym("rlen"), alSym("roff")}},
					[]any{alSym("u>"), alSym("poff"), alSym("plen")},
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("uprev"), 0},
						[]any{alSym("u>"), alSym("rb"), []any{alSym("-"), alSym("plen"), alSym("poff")}},
					},
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("rb"), 0}, []any{alSym("ret"), alSym("dst")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("dp"), alSym("i64"), []any{alSym("+"), alSym("dbase"), alSym("doff")}},
					[]any{alSym("rp"), alSym("i64"), []any{alSym("+"), alSym("rbase"), alSym("roff")}},
					[]any{alSym("pp"), alSym("i64"), []any{alSym("+"), alSym("pbase"), alSym("poff")}},
					[]any{alSym("done"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("uprev"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("dp"), alSym("pp")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("pp"), alSym("dp")}, alSym("rb")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("dp"), alSym("pp")}, alSym("rb")},
							},
						},
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("dp"), alSym("rp")},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("dp"), alSym("rp")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("rp"), alSym("dp")}, alSym("rb")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("dp"), alSym("rp")}, alSym("rb")},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("flt"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("dp"), alSym("rp")},
						[]any{alSym("set!"), alSym("done"), alSym("rb")},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u<="), []any{alSym("+"), alSym("dp"), alSym("rb")}, alSym("rp")},
								[]any{alSym("u<="), []any{alSym("+"), alSym("rp"), alSym("rb")}, alSym("dp")},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("dp")},
									[]any{alSym("i64->ptr"), alSym("rp")},
									alSym("rb"),
								},
								[]any{alSym("set!"), alSym("done"), alSym("rb")},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("disj"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u<="), []any{alSym("+"), alSym("dp"), alSym("rb")}, alSym("rp")},
										[]any{alSym("u<="), []any{alSym("+"), alSym("rp"), alSym("rb")}, alSym("dp")},
									},
									4096,
									0,
								},
							},
							[]any{
								alSym("fb"),
								alSym("i64"),
								[]any{
									alSym("or"),
									alSym("flt"),
									[]any{alSym("or"), []any{alSym("shl"), alSym("bpp"), 4}, alSym("disj")},
								},
							},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("wasm32"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 1}, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("hd"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_r5_png_unfilter_hw",
													[]any{alSym("or"), alSym("fb"), 256},
													alSym("dp"),
													alSym("rp"),
													alSym("pp"),
													alSym("rb"),
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("hd"), 0},
											[]any{alSym("set!"), alSym("done"), alSym("hd")},
										},
									},
								},
							},
							[]any{alSym("windows"), []any{alSym("progn")}},
							[]any{
								alSym("aarch64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 4}, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("hd"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_r5_png_unfilter_hw",
													[]any{alSym("or"), alSym("fb"), 256},
													alSym("dp"),
													alSym("rp"),
													alSym("pp"),
													alSym("rb"),
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("hd"), 0},
											[]any{alSym("set!"), alSym("done"), alSym("hd")},
										},
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("let"),
									[]any{[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 12}, 0},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("hm"),
													alSym("i64"),
													[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("fl"), 4}, 0}, 2, 1},
												},
												[]any{
													alSym("hd"),
													alSym("i64"),
													[]any{
														alSym("call"),
														"rt_r5_png_unfilter_hw",
														[]any{alSym("or"), alSym("fb"), []any{alSym("shl"), alSym("hm"), 8}},
														alSym("dp"),
														alSym("rp"),
														alSym("pp"),
														alSym("rb"),
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("hd"), 0},
												[]any{alSym("set!"), alSym("done"), alSym("hd")},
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
					[]any{alSym("<"), alSym("done"), alSym("rb")},
					[]any{
						alSym("call-void"),
						"rt_w1r5_png_unfilter_sw",
						alSym("flt"),
						alSym("bpp"),
						alSym("dp"),
						alSym("rp"),
						alSym("pp"),
						alSym("rb"),
						alSym("done"),
					},
				},
				[]any{alSym("ret"), alSym("dst")},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w1r5_nv12_sw",
		[]any{
			[]any{alSym("dp"), alSym("i64")},
			[]any{alSym("yp"), alSym("i64")},
			[]any{alSym("uvp"), alSym("i64")},
			[]any{alSym("x0"), alSym("i64")},
			[]any{alSym("x1"), alSym("i64")},
			[]any{alSym("subm"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("swap"),
					alSym("i64"),
					[]any{alSym("and"), []any{alSym("shr"), alSym("subm"), 1}, 1},
				},
				[]any{alSym("full"), alSym("i64"), []any{alSym("and"), alSym("subm"), 1}},
				[]any{alSym("x"), alSym("i64"), alSym("x0")},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("x"), alSym("x1")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("y"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("yp")}, alSym("x")},
							},
						},
						[]any{alSym("co"), alSym("i64"), []any{alSym("and"), alSym("x"), -2}},
						[]any{
							alSym("b0"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("uvp")}, alSym("co")},
							},
						},
						[]any{
							alSym("b1"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("uvp")},
									[]any{alSym("+"), alSym("co"), 1},
								},
							},
						},
						[]any{
							alSym("u"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("=="), alSym("swap"), 0}, alSym("b0"), alSym("b1")},
						},
						[]any{
							alSym("v"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("=="), alSym("swap"), 0}, alSym("b1"), alSym("b0")},
						},
						[]any{alSym("r"), alSym("i64"), 0},
						[]any{alSym("g"), alSym("i64"), 0},
						[]any{alSym("b"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("full"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ym"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), alSym("y"), 19077}, 8}}},
							[]any{
								alSym("set!"),
								alSym("r"),
								[]any{
									alSym("call"),
									"rt_w1r5_clamp255",
									[]any{
										alSym("sar"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), alSym("ym"), []any{alSym("shr"), []any{alSym("*"), alSym("v"), 26149}, 8}},
											-14234,
										},
										6,
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("g"),
								[]any{
									alSym("call"),
									"rt_w1r5_clamp255",
									[]any{
										alSym("sar"),
										[]any{
											alSym("+"),
											[]any{
												alSym("-"),
												[]any{alSym("-"), alSym("ym"), []any{alSym("shr"), []any{alSym("*"), alSym("u"), 6419}, 8}},
												[]any{alSym("shr"), []any{alSym("*"), alSym("v"), 13320}, 8},
											},
											8708,
										},
										6,
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("b"),
								[]any{
									alSym("call"),
									"rt_w1r5_clamp255",
									[]any{
										alSym("sar"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), alSym("ym"), []any{alSym("shr"), []any{alSym("*"), alSym("u"), 33050}, 8}},
											-17685,
										},
										6,
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("cb"), alSym("i64"), []any{alSym("-"), alSym("u"), 128}},
								[]any{alSym("cr"), alSym("i64"), []any{alSym("-"), alSym("v"), 128}},
							},
							[]any{
								alSym("set!"),
								alSym("r"),
								[]any{
									alSym("call"),
									"rt_w1r5_clamp255",
									[]any{
										alSym("+"),
										alSym("y"),
										[]any{alSym("sar"), []any{alSym("+"), []any{alSym("*"), 91881, alSym("cr")}, 32768}, 16},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("g"),
								[]any{
									alSym("call"),
									"rt_w1r5_clamp255",
									[]any{
										alSym("+"),
										alSym("y"),
										[]any{
											alSym("sar"),
											[]any{
												alSym("+"),
												[]any{
													alSym("+"),
													[]any{alSym("*"), -22554, alSym("cb")},
													[]any{alSym("*"), -46802, alSym("cr")},
												},
												32768,
											},
											16,
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("b"),
								[]any{
									alSym("call"),
									"rt_w1r5_clamp255",
									[]any{
										alSym("+"),
										alSym("y"),
										[]any{alSym("sar"), []any{alSym("+"), []any{alSym("*"), 116130, alSym("cb")}, 32768}, 16},
									},
								},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), alSym("dp")},
						[]any{alSym("shl"), alSym("x"), 2},
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("or"),
								alSym("r"),
								[]any{
									alSym("or"),
									[]any{alSym("shl"), alSym("g"), 8},
									[]any{alSym("or"), []any{alSym("shl"), alSym("b"), 16}, -16777216},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("x"), []any{alSym("+"), alSym("x"), 1}},
				},
			},
			[]any{alSym("ret")},
		},
	}}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 11.
// local
func xaAirRtW1fPart11() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1r5_nv12_rows",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("dp"), alSym("i64")},
			[]any{alSym("yp"), alSym("i64")},
			[]any{alSym("up"), alSym("i64")},
			[]any{alSym("dst_st"), alSym("i64")},
			[]any{alSym("yst"), alSym("i64")},
			[]any{alSym("uvst"), alSym("i64")},
			[]any{alSym("whm"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("w"), alSym("i64"), []any{alSym("and"), alSym("whm"), 65535}},
				[]any{
					alSym("h"),
					alSym("i64"),
					[]any{alSym("and"), []any{alSym("shr"), alSym("whm"), 16}, 65535},
				},
				[]any{alSym("subm"), alSym("i64"), []any{alSym("-"), []any{alSym("shr"), alSym("whm"), 32}, 3}},
				[]any{
					alSym("fbm"),
					alSym("i64"),
					[]any{
						alSym("or"),
						10,
						[]any{
							alSym("or"),
							[]any{alSym("shl"), 13, 4},
							[]any{alSym("or"), 512, []any{alSym("shl"), alSym("subm"), 12}},
						},
					},
				},
				[]any{alSym("use_hw"), alSym("i64"), 0},
				[]any{alSym("r"), alSym("i64"), 0},
			},
			[]any{alSym("$x0"), 33, alSym("use_hw")},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("r"), alSym("h")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("dp_r"),
							alSym("i64"),
							[]any{alSym("+"), alSym("dp"), []any{alSym("*"), alSym("r"), alSym("dst_st")}},
						},
						[]any{
							alSym("yp_r"),
							alSym("i64"),
							[]any{alSym("+"), alSym("yp"), []any{alSym("*"), alSym("r"), alSym("yst")}},
						},
						[]any{
							alSym("uvp"),
							alSym("i64"),
							[]any{
								alSym("+"),
								alSym("up"),
								[]any{alSym("*"), []any{alSym("shr"), alSym("r"), 1}, alSym("uvst")},
							},
						},
						[]any{alSym("done"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("use_hw"), 1}, []any{alSym(">="), alSym("w"), 16}},
						[]any{
							alSym("impl"),
							[]any{alSym("wasm32"), []any{alSym("progn")}},
							[]any{alSym("windows"), []any{alSym("progn")}},
							[]any{
								alSym("aarch64"),
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hd"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_r5_color_hw",
												alSym("fbm"),
												alSym("dp_r"),
												alSym("yp_r"),
												alSym("uvp"),
												alSym("w"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">"), alSym("hd"), 0},
											[]any{alSym("<="), alSym("hd"), alSym("w")},
										},
										[]any{alSym("set!"), alSym("done"), alSym("hd")},
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hd"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_r5_png_unfilter_hw",
												alSym("fbm"),
												alSym("dp_r"),
												alSym("yp_r"),
												alSym("uvp"),
												alSym("w"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">"), alSym("hd"), 0},
											[]any{alSym("<="), alSym("hd"), alSym("w")},
										},
										[]any{alSym("set!"), alSym("done"), alSym("hd")},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("done"), alSym("w")},
						[]any{
							alSym("call-void"),
							"rt_w1r5_nv12_sw",
							alSym("dp_r"),
							alSym("yp_r"),
							alSym("uvp"),
							alSym("done"),
							alSym("w"),
							alSym("subm"),
						},
					},
				},
				[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), 1}},
			},
			[]any{alSym("ret"), alSym("dst")},
		},
	}, []any{alSym("routine"), "rt_mut_bytes_yuv420_to_rgba", []any{
		[]any{alSym("dst"), alSym("val")},
		[]any{alSym("doff_v"), alSym("val")},
		[]any{alSym("y_v"), alSym("val")},
		[]any{alSym("u_v"), alSym("val")},
		[]any{alSym("v_v"), alSym("val")},
		[]any{alSym("yost_v"), alSym("val")},
		[]any{alSym("uost_v"), alSym("val")},
		[]any{alSym("vods_v"), alSym("val")},
		[]any{alSym("whm_v"), alSym("val")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("if"),
		[]any{
			alSym("!="),
			[]any{
				alSym("and"),
				[]any{
					alSym("or"),
					[]any{alSym("val->i64"), alSym("doff_v")},
					[]any{
						alSym("or"),
						[]any{alSym("val->i64"), alSym("yost_v")},
						[]any{
							alSym("or"),
							[]any{alSym("val->i64"), alSym("uost_v")},
							[]any{
								alSym("or"),
								[]any{alSym("val->i64"), alSym("vods_v")},
								[]any{alSym("val->i64"), alSym("whm_v")},
							},
						},
					},
				},
				7,
			},
			0,
		},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{alSym("let*"), []any{
		[]any{
			alSym("$x1"),
			37,
			[]any{
				[]any{alSym("doff"), alSym("doff_v")},
				[]any{alSym("yost"), alSym("yost_v")},
				[]any{alSym("uost"), alSym("uost_v")},
				[]any{alSym("vods"), alSym("vods_v")},
				[]any{alSym("whm"), alSym("whm_v")},
			},
		},
		[]any{alSym("w"), alSym("i64"), []any{alSym("and"), alSym("whm"), 65535}},
		[]any{
			alSym("h"),
			alSym("i64"),
			[]any{alSym("and"), []any{alSym("shr"), alSym("whm"), 16}, 65535},
		},
		[]any{alSym("mode"), alSym("i64"), []any{alSym("shr"), alSym("whm"), 32}},
		[]any{alSym("yoff"), alSym("i64"), []any{alSym("and"), alSym("yost"), 1073741823}},
		[]any{alSym("yst0"), alSym("i64"), []any{alSym("shr"), alSym("yost"), 30}},
		[]any{alSym("uoff"), alSym("i64"), []any{alSym("and"), alSym("uost"), 1073741823}},
		[]any{alSym("uvst0"), alSym("i64"), []any{alSym("shr"), alSym("uost"), 30}},
		[]any{alSym("voff"), alSym("i64"), []any{alSym("and"), alSym("vods"), 1073741823}},
		[]any{alSym("dst_st0"), alSym("i64"), []any{alSym("shr"), alSym("vods"), 30}},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("<"), alSym("doff"), 0},
			[]any{alSym("<"), alSym("yost"), 0},
			[]any{alSym("<"), alSym("uost"), 0},
			[]any{alSym("<"), alSym("vods"), 0},
			[]any{alSym("<"), alSym("whm"), 0},
			[]any{alSym("u>"), alSym("mode"), 6},
			[]any{alSym("<"), alSym("w"), 1},
			[]any{alSym(">"), alSym("w"), 16384},
			[]any{alSym("<"), alSym("h"), 1},
			[]any{alSym(">"), alSym("h"), 16384},
		},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{alSym("let*"), []any{
		[]any{
			alSym("semi"),
			alSym("i64"),
			[]any{alSym("if"), []any{alSym(">="), alSym("mode"), 3}, 1, 0},
		},
		[]any{
			alSym("dbpp"),
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("=="), alSym("mode"), 1}, 3, 4},
		},
		[]any{alSym("nf"), alSym("i64"), []any{alSym("if"), []any{alSym("=="), alSym("mode"), 2}, 1, 0}},
		[]any{alSym("cw"), alSym("i64"), []any{alSym("shr"), []any{alSym("+"), alSym("w"), 1}, 1}},
		[]any{alSym("ch"), alSym("i64"), []any{alSym("shr"), []any{alSym("+"), alSym("h"), 1}, 1}},
		[]any{
			alSym("uvrow"),
			alSym("i64"),
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("semi"), 0},
				[]any{alSym("shl"), alSym("cw"), 1},
				alSym("cw"),
			},
		},
		[]any{
			alSym("uvmax"),
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("!="), alSym("semi"), 0}, 65536, 32768},
		},
		[]any{
			alSym("yst"),
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("=="), alSym("yst0"), 0}, alSym("w"), alSym("yst0")},
		},
		[]any{
			alSym("uvst"),
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("=="), alSym("uvst0"), 0}, alSym("uvrow"), alSym("uvst0")},
		},
		[]any{
			alSym("dst_st"),
			alSym("i64"),
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("dst_st0"), 0},
				[]any{alSym("*"), alSym("w"), alSym("dbpp")},
				alSym("dst_st0"),
			},
		},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("<"), alSym("yst"), alSym("w")},
			[]any{alSym(">"), alSym("yst"), 65536},
			[]any{alSym("<"), alSym("uvst"), alSym("uvrow")},
			[]any{alSym(">"), alSym("uvst"), alSym("uvmax")},
			[]any{alSym("<"), alSym("dst_st"), []any{alSym("*"), alSym("w"), alSym("dbpp")}},
			[]any{alSym(">"), alSym("dst_st"), 262144},
		},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{alSym("let-mv"), []any{[]any{alSym("dbase"), alSym("i64")}, []any{alSym("dlen"), alSym("i64")}}, []any{alSym("call"), "rt_mut_bytes_resolve", alSym("dst")}, []any{alSym("let-mv"), []any{[]any{alSym("ybase"), alSym("i64")}, []any{alSym("ylen"), alSym("i64")}}, []any{alSym("call"), "rt_mut_bytes_src_resolve", alSym("y_v")}, []any{alSym("let-mv"), []any{[]any{alSym("ubase"), alSym("i64")}, []any{alSym("ulen"), alSym("i64")}}, []any{alSym("call"), "rt_mut_bytes_src_resolve", alSym("u_v")}, []any{
		alSym("let*"),
		[]any{
			[]any{
				alSym("dreq"),
				alSym("i64"),
				[]any{
					alSym("+"),
					[]any{alSym("*"), []any{alSym("-"), alSym("h"), 1}, alSym("dst_st")},
					[]any{alSym("*"), alSym("w"), alSym("dbpp")},
				},
			},
			[]any{
				alSym("yreq"),
				alSym("i64"),
				[]any{alSym("+"), []any{alSym("*"), []any{alSym("-"), alSym("h"), 1}, alSym("yst")}, alSym("w")},
			},
			[]any{
				alSym("uvreq"),
				alSym("i64"),
				[]any{
					alSym("+"),
					[]any{alSym("*"), []any{alSym("-"), alSym("ch"), 1}, alSym("uvst")},
					alSym("uvrow"),
				},
			},
			[]any{alSym("dp"), alSym("i64"), []any{alSym("+"), alSym("dbase"), alSym("doff")}},
			[]any{alSym("yp"), alSym("i64"), []any{alSym("+"), alSym("ybase"), alSym("yoff")}},
			[]any{alSym("up"), alSym("i64"), []any{alSym("+"), alSym("ubase"), alSym("uoff")}},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
				[]any{alSym("u>"), alSym("dreq"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
				[]any{alSym("u>"), alSym("yoff"), alSym("ylen")},
				[]any{alSym("u>"), alSym("yreq"), []any{alSym("-"), alSym("ylen"), alSym("yoff")}},
				[]any{alSym("u>"), alSym("uoff"), alSym("ulen")},
				[]any{alSym("u>"), alSym("uvreq"), []any{alSym("-"), alSym("ulen"), alSym("uoff")}},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("dp"), alSym("yp")},
					[]any{alSym("u<"), []any{alSym("-"), alSym("yp"), alSym("dp")}, alSym("dreq")},
					[]any{alSym("u<"), []any{alSym("-"), alSym("dp"), alSym("yp")}, alSym("yreq")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("dp"), alSym("up")},
					[]any{alSym("u<"), []any{alSym("-"), alSym("up"), alSym("dp")}, alSym("dreq")},
					[]any{alSym("u<"), []any{alSym("-"), alSym("dp"), alSym("up")}, alSym("uvreq")},
				},
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
		[]any{
			alSym("if"),
			[]any{alSym("!="), alSym("semi"), 0},
			[]any{
				alSym("tailcall"),
				"rt_w1r5_nv12_rows",
				alSym("dst"),
				alSym("dp"),
				alSym("yp"),
				alSym("up"),
				alSym("dst_st"),
				alSym("yst"),
				alSym("uvst"),
				alSym("whm"),
			},
		},
		[]any{
			alSym("let-mv"),
			[]any{[]any{alSym("vbase"), alSym("i64")}, []any{alSym("vlen"), alSym("i64")}},
			[]any{alSym("call"), "rt_mut_bytes_src_resolve", alSym("v_v")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("vp"), alSym("i64"), []any{alSym("+"), alSym("vbase"), alSym("voff")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("voff"), alSym("vlen")},
						[]any{alSym("u>"), alSym("uvreq"), []any{alSym("-"), alSym("vlen"), alSym("voff")}},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("dp"), alSym("vp")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("vp"), alSym("dp")}, alSym("dreq")},
							[]any{alSym("u<"), []any{alSym("-"), alSym("dp"), alSym("vp")}, alSym("uvreq")},
						},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ptrs"), alSym("ptr"), []any{alSym("alloca"), 32}},
						[]any{alSym("use_hw"), alSym("i64"), 0},
						[]any{
							alSym("fbm"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("mode"), 1},
								[]any{alSym("or"), 10, []any{alSym("or"), []any{alSym("shl"), 12, 4}, 512}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("mode"), 2},
									[]any{
										alSym("or"),
										10,
										[]any{alSym("or"), []any{alSym("shl"), 14, 4}, []any{alSym("or"), 512, []any{alSym("shl"), 3, 12}}},
									},
									[]any{alSym("or"), 10, []any{alSym("or"), []any{alSym("shl"), 14, 4}, 512}},
								},
							},
						},
						[]any{alSym("r"), alSym("i64"), 0},
					},
					[]any{alSym("$x0"), 33, alSym("use_hw")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("r"), alSym("h")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("cy"), alSym("i64"), []any{alSym("shr"), alSym("r"), 1}},
								[]any{
									alSym("cy1"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("r"), 1}, 0},
										[]any{alSym("if"), []any{alSym(">"), alSym("cy"), 0}, []any{alSym("-"), alSym("cy"), 1}, 0},
										[]any{alSym("if"), []any{alSym("<"), []any{alSym("+"), alSym("cy"), 1}, alSym("ch")}, []any{alSym("+"), alSym("cy"), 1}, alSym("cy")},
									},
								},
								[]any{
									alSym("dp_r"),
									alSym("i64"),
									[]any{alSym("+"), alSym("dp"), []any{alSym("*"), alSym("r"), alSym("dst_st")}},
								},
								[]any{
									alSym("yp_r"),
									alSym("i64"),
									[]any{alSym("+"), alSym("yp"), []any{alSym("*"), alSym("r"), alSym("yst")}},
								},
								[]any{
									alSym("u0p"),
									alSym("i64"),
									[]any{alSym("+"), alSym("up"), []any{alSym("*"), alSym("cy"), alSym("uvst")}},
								},
								[]any{
									alSym("u1p"),
									alSym("i64"),
									[]any{alSym("+"), alSym("up"), []any{alSym("*"), alSym("cy1"), alSym("uvst")}},
								},
								[]any{
									alSym("v0p"),
									alSym("i64"),
									[]any{alSym("+"), alSym("vp"), []any{alSym("*"), alSym("cy"), alSym("uvst")}},
								},
								[]any{
									alSym("v1p"),
									alSym("i64"),
									[]any{alSym("+"), alSym("vp"), []any{alSym("*"), alSym("cy1"), alSym("uvst")}},
								},
								[]any{alSym("done"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("use_hw"), 1},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i64"), alSym("ptrs"), 0, alSym("u0p")},
									[]any{alSym("store"), alSym("i64"), alSym("ptrs"), 8, alSym("u1p")},
									[]any{alSym("store"), alSym("i64"), alSym("ptrs"), 16, alSym("v0p")},
									[]any{alSym("store"), alSym("i64"), alSym("ptrs"), 24, alSym("v1p")},
									[]any{
										alSym("impl"),
										[]any{alSym("wasm32"), []any{alSym("progn")}},
										[]any{alSym("windows"), []any{alSym("progn")}},
										[]any{alSym("aarch64"), []any{alSym("let"), []any{[]any{alSym("hd"), alSym("i64"), []any{alSym("call"), "rt_r5_color_hw", alSym("fbm"), alSym("dp_r"), alSym("yp_r"), []any{alSym("ptr->i64"), alSym("ptrs")}, alSym("w")}}}, []any{alSym("if"), []any{alSym(">"), alSym("hd"), 0}, []any{alSym("set!"), alSym("done"), alSym("hd")}}}},
										[]any{alSym("portable"), []any{alSym("let"), []any{[]any{alSym("hd"), alSym("i64"), []any{alSym("call"), "rt_r5_png_unfilter_hw", alSym("fbm"), alSym("dp_r"), alSym("yp_r"), []any{alSym("ptr->i64"), alSym("ptrs")}, alSym("w")}}}, []any{alSym("if"), []any{alSym(">"), alSym("hd"), 0}, []any{alSym("set!"), alSym("done"), alSym("hd")}}}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("done"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("d2"), alSym("i64"), []any{alSym("if"), []any{alSym(">"), []any{alSym("+"), alSym("done"), 2}, alSym("w")}, []any{alSym("-"), alSym("w"), 2}, alSym("done")}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("mode"), 1},
										[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1r5_vp8_fancy_dir_sw", alSym("dp_r"), alSym("yp_r"), alSym("u0p"), alSym("u1p"), alSym("v0p"), alSym("v1p"), alSym("w"), 0, 2, alSym("nf")}, []any{alSym("if"), []any{alSym("<"), []any{alSym("+"), alSym("d2"), 2}, alSym("w")}, []any{alSym("call-void"), "rt_w1r5_vp8_fancy_dir_sw", alSym("dp_r"), alSym("yp_r"), alSym("u0p"), alSym("u1p"), alSym("v0p"), alSym("v1p"), alSym("w"), []any{alSym("+"), alSym("d2"), 2}, alSym("w"), alSym("nf")}}},
										[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1r5_color420_dir_sw", alSym("dp_r"), alSym("yp_r"), alSym("u0p"), alSym("u1p"), alSym("v0p"), alSym("v1p"), alSym("w"), 0, 2}, []any{alSym("if"), []any{alSym("<"), []any{alSym("+"), alSym("d2"), 2}, alSym("w")}, []any{alSym("call-void"), "rt_w1r5_color420_dir_sw", alSym("dp_r"), alSym("yp_r"), alSym("u0p"), alSym("u1p"), alSym("v0p"), alSym("v1p"), alSym("w"), []any{alSym("+"), alSym("d2"), 2}, alSym("w")}}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("mode"), 1},
									[]any{
										alSym("call-void"),
										"rt_w1r5_vp8_fancy_dir_sw",
										alSym("dp_r"),
										alSym("yp_r"),
										alSym("u0p"),
										alSym("u1p"),
										alSym("v0p"),
										alSym("v1p"),
										alSym("w"),
										0,
										alSym("w"),
										alSym("nf"),
									},
									[]any{
										alSym("call-void"),
										"rt_w1r5_color420_dir_sw",
										alSym("dp_r"),
										alSym("yp_r"),
										alSym("u0p"),
										alSym("u1p"),
										alSym("v0p"),
										alSym("v1p"),
										alSym("w"),
										0,
										alSym("w"),
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), 1}},
					},
					[]any{alSym("ret"), alSym("dst")},
				},
			},
		},
	}}}}}}}, []any{
		alSym("routine"),
		"rt_w1r5_jpeg_prog_safe_sw",
		[]any{
			[]any{alSym("dp"), alSym("i64")},
			[]any{alSym("rp"), alSym("i64")},
			[]any{alSym("pp"), alSym("i64")},
			[]any{alSym("nblks"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("bi"), alSym("i64"), 0}, []any{alSym("ok"), alSym("i64"), 1}},
			[]any{
				alSym("while"),
				[]any{
					alSym("and"),
					[]any{alSym("<"), alSym("bi"), alSym("nblks")},
					[]any{alSym("=="), alSym("ok"), 1},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("bp"),
							alSym("i64"),
							[]any{alSym("+"), alSym("rp"), []any{alSym("shl"), alSym("bi"), 7}},
						},
						[]any{
							alSym("ac_or"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("rp"), []any{alSym("shl"), alSym("bi"), 7}}},
									0,
								},
								16,
							},
						},
						[]any{alSym("wi"), alSym("i64"), 1},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("wi"), 16},
						[]any{
							alSym("set!"),
							alSym("ac_or"),
							[]any{
								alSym("or"),
								alSym("ac_or"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("bp")},
									[]any{alSym("shl"), alSym("wi"), 3},
								},
							},
						},
						[]any{alSym("set!"), alSym("wi"), []any{alSym("+"), alSym("wi"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("ac_or"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("k"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("and"), []any{alSym("<"), alSym("k"), 64}, []any{alSym("=="), alSym("ok"), 1}},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c"),
											alSym("i64"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), alSym("bp")},
													[]any{alSym("shl"), alSym("k"), 1},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("c"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("p"),
													alSym("i64"),
													[]any{
														alSym("*"),
														alSym("c"),
														[]any{
															alSym("sext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i16"),
																[]any{alSym("i64->ptr"), alSym("pp")},
																[]any{alSym("shl"), alSym("k"), 1},
															},
														},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("or"), []any{alSym("<"), alSym("p"), -1024}, []any{alSym(">"), alSym("p"), 1023}},
												[]any{alSym("set!"), alSym("ok"), 0},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
						},
					},
				},
				[]any{alSym("set!"), alSym("bi"), []any{alSym("+"), alSym("bi"), 1}},
			},
			[]any{
				alSym("store"),
				alSym("i8"),
				[]any{alSym("i64->ptr"), alSym("dp")},
				0,
				[]any{alSym("trunc"), alSym("i8"), []any{alSym("if"), []any{alSym("=="), alSym("ok"), 1}, 1, 2}},
			},
			[]any{alSym("ret")},
		},
	}}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 12.
// local
func xaAirRtW1fPart12() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1r5_jprog_refill",
		[]any{
			[]any{alSym("st"), alSym("ptr")},
			[]any{alSym("rp"), alSym("i64")},
			[]any{alSym("send"), alSym("i64")},
			[]any{alSym("minb"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("pos"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 0}},
				[]any{alSym("bb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 8}},
				[]any{alSym("bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 16}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("bc"), alSym("minb")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("go"), alSym("i64"), 1}},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("go"), 1},
							[]any{
								alSym("and"),
								[]any{alSym("<="), alSym("bc"), 56},
								[]any{alSym("<"), alSym("pos"), alSym("send")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("b"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("rp")}, alSym("pos")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("b"), 255},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("bb"),
										[]any{alSym("or"), []any{alSym("shl"), alSym("bb"), 8}, alSym("b")},
									},
									[]any{alSym("set!"), alSym("bc"), []any{alSym("+"), alSym("bc"), 8}},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), []any{alSym("+"), alSym("pos"), 1}, alSym("send")},
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), alSym("rp")},
													[]any{alSym("+"), alSym("pos"), 1},
												},
											},
											0,
										},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("bb"), []any{alSym("or"), []any{alSym("shl"), alSym("bb"), 8}, 255}},
										[]any{alSym("set!"), alSym("bc"), []any{alSym("+"), alSym("bc"), 8}},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 2}},
									},
									[]any{alSym("set!"), alSym("go"), 0},
								},
							},
						},
					},
				},
			},
			[]any{alSym("store"), alSym("i64"), alSym("st"), 0, alSym("pos")},
			[]any{alSym("store"), alSym("i64"), alSym("st"), 8, alSym("bb")},
			[]any{alSym("store"), alSym("i64"), alSym("st"), 16, alSym("bc")},
			[]any{alSym("ret")},
		},
	}, []any{alSym("routine"), "rt_w1r5_jpeg_prog_dc_sw", []any{
		[]any{alSym("dp"), alSym("i64")},
		[]any{alSym("rp"), alSym("i64")},
		[]any{alSym("pp"), alSym("i64")},
		[]any{alSym("st_off"), alSym("i64")},
	}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{alSym("let*"), []any{
		[]any{alSym("sp"), alSym("i64"), []any{alSym("+"), alSym("dp"), alSym("st_off")}},
		[]any{
			alSym("$x1"),
			36,
			[]any{
				[]any{alSym("ah"), alSym("sp"), 8},
				[]any{alSym("al"), alSym("sp"), 16},
				[]any{alSym("gm"), alSym("sp"), 24},
			},
		},
		[]any{alSym("mc"), alSym("i64"), []any{alSym("and"), alSym("gm"), 65535}},
		[]any{
			alSym("mr"),
			alSym("i64"),
			[]any{alSym("and"), []any{alSym("shr"), alSym("gm"), 16}, 65535},
		},
		[]any{
			alSym("bw0"),
			alSym("i64"),
			[]any{alSym("and"), []any{alSym("shr"), alSym("gm"), 32}, 65535},
		},
		[]any{
			alSym("bw1"),
			alSym("i64"),
			[]any{alSym("and"), []any{alSym("shr"), alSym("gm"), 48}, 65535},
		},
		[]any{
			alSym("$x1"),
			36,
			[]any{
				[]any{alSym("off1"), alSym("sp"), 32},
				[]any{alSym("off2"), alSym("sp"), 40},
				[]any{alSym("tds"), alSym("sp"), 48},
				[]any{alSym("send"), alSym("sp"), 56},
			},
		},
		[]any{alSym("br"), alSym("ptr"), []any{alSym("alloca"), 24}},
		[]any{alSym("pdc"), alSym("ptr"), []any{alSym("alloca"), 24}},
		[]any{alSym("ok"), alSym("i64"), 1},
		[]any{alSym("my"), alSym("i64"), 0},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("br"),
		0,
		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
	}, []any{alSym("store"), alSym("i64"), alSym("br"), 8, 0}, []any{alSym("store"), alSym("i64"), alSym("br"), 16, 0}, []any{alSym("store"), alSym("i64"), alSym("pdc"), 0, 0}, []any{alSym("store"), alSym("i64"), alSym("pdc"), 8, 0}, []any{alSym("store"), alSym("i64"), alSym("pdc"), 16, 0}, []any{alSym("while"), []any{
		alSym("and"),
		[]any{alSym("<"), alSym("my"), alSym("mr")},
		[]any{alSym("=="), alSym("ok"), 1},
	}, []any{alSym("let"), []any{[]any{alSym("mx"), alSym("i64"), 0}}, []any{alSym("while"), []any{
		alSym("and"),
		[]any{alSym("<"), alSym("mx"), alSym("mc")},
		[]any{alSym("=="), alSym("ok"), 1},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), alSym("ah"), 0},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_w1r5_jprog_refill", alSym("br"), alSym("rp"), alSym("send"), 6},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}}},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("bc"), 6},
					[]any{alSym("set!"), alSym("ok"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("bb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}},
							[]any{alSym("bc1"), alSym("i64"), []any{alSym("-"), alSym("bc"), 6}},
							[]any{alSym("bits"), alSym("i64"), []any{alSym("shr"), alSym("bb"), alSym("bc1")}},
							[]any{alSym("v"), alSym("i64"), []any{alSym("shl"), 1, alSym("al")}},
							[]any{
								alSym("yb"),
								alSym("i64"),
								[]any{
									alSym("shl"),
									[]any{
										alSym("+"),
										[]any{alSym("*"), []any{alSym("shl"), alSym("my"), 1}, alSym("bw0")},
										[]any{alSym("shl"), alSym("mx"), 1},
									},
									1,
								},
							},
							[]any{
								alSym("cb"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("off1"),
									[]any{
										alSym("shl"),
										[]any{alSym("+"), []any{alSym("*"), alSym("my"), alSym("bw1")}, alSym("mx")},
										1,
									},
								},
							},
							[]any{
								alSym("cr"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("off2"),
									[]any{
										alSym("shl"),
										[]any{alSym("+"), []any{alSym("*"), alSym("my"), alSym("bw1")}, alSym("mx")},
										1,
									},
								},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("br"), 16, alSym("bc1")},
						[]any{
							alSym("$x1"),
							42,
							[]any{
								[]any{alSym("yb"), 32},
								[]any{[]any{alSym("+"), alSym("yb"), 2}, 16},
								[]any{[]any{alSym("+"), alSym("yb"), []any{alSym("shl"), alSym("bw0"), 1}}, 8},
								[]any{
									[]any{alSym("+"), []any{alSym("+"), alSym("yb"), []any{alSym("shl"), alSym("bw0"), 1}}, 2},
									4,
								},
								[]any{alSym("cb"), 2},
								[]any{alSym("cr"), 1},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("b"), alSym("i64"), 0}},
			[]any{
				alSym("while"),
				[]any{alSym("and"), []any{alSym("<"), alSym("b"), 6}, []any{alSym("=="), alSym("ok"), 1}},
				[]any{alSym("call-void"), "rt_w1r5_jprog_refill", alSym("br"), alSym("rp"), alSym("send"), 31},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("c"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("<"), alSym("b"), 4}, 0, []any{alSym("-"), alSym("b"), 3}},
						},
						[]any{
							alSym("td"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("shr"), alSym("tds"), []any{alSym("shl"), alSym("c"), 3}}, 1},
						},
						[]any{
							alSym("ft"),
							alSym("i64"),
							[]any{alSym("+"), alSym("pp"), []any{alSym("shl"), alSym("td"), 12}},
						},
						[]any{
							alSym("st"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), alSym("pp"), 8192}, []any{alSym("shl"), alSym("td"), 9}},
						},
						[]any{alSym("bb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}},
						[]any{alSym("bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}},
						[]any{alSym("got"), alSym("i64"), 0},
						[]any{alSym("diff"), alSym("i64"), 0},
						[]any{alSym("sym"), alSym("i64"), -1},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("bc"), 10},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("e"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("ft")},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("bb"), []any{alSym("-"), alSym("bc"), 10}}, 1023}, 2},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("e"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("ln"), alSym("i64"), []any{alSym("and"), alSym("e"), 31}}},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("ln"), alSym("bc")},
										[]any{alSym("set!"), alSym("ok"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("bc"), []any{alSym("-"), alSym("bc"), alSym("ln")}},
											[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("e"), 32}, 0}, []any{alSym("progn"), []any{alSym("set!"), alSym("diff"), []any{alSym("-"), []any{alSym("shr"), alSym("e"), 10}, 2048}}, []any{alSym("set!"), alSym("got"), 1}}, []any{alSym("set!"), alSym("sym"), []any{alSym("shr"), alSym("e"), 6}}},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("ok"), 1},
							[]any{alSym("and"), []any{alSym("=="), alSym("got"), 0}, []any{alSym("<"), alSym("sym"), 0}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("l"), alSym("i64"), 1}},
							[]any{
								alSym("while"),
								[]any{alSym("and"), []any{alSym("<="), alSym("l"), 16}, []any{alSym("<"), alSym("sym"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("l"), alSym("bc")},
									[]any{alSym("set!"), alSym("l"), 17},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("cd"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("bb"), []any{alSym("-"), alSym("bc"), alSym("l")}}, []any{alSym("-"), []any{alSym("shl"), 1, alSym("l")}, 1}}},
											[]any{alSym("mc_l"), alSym("i64"), []any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("st")}, []any{alSym("shl"), []any{alSym("-"), alSym("l"), 1}, 2}}}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("cd"), alSym("mc_l")},
											[]any{alSym("let"), []any{[]any{alSym("idx"), alSym("i64"), []any{alSym("+"), alSym("cd"), []any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("st")}, []any{alSym("+"), 64, []any{alSym("shl"), []any{alSym("-"), alSym("l"), 1}, 2}}}}}}}, []any{alSym("if"), []any{alSym("or"), []any{alSym("<"), alSym("idx"), 0}, []any{alSym(">"), alSym("idx"), 255}}, []any{alSym("set!"), alSym("l"), 17}, []any{alSym("progn"), []any{alSym("set!"), alSym("bc"), []any{alSym("-"), alSym("bc"), alSym("l")}}, []any{alSym("set!"), alSym("sym"), []any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("st")}, []any{alSym("+"), 128, alSym("idx")}}}}}}},
											[]any{alSym("set!"), alSym("l"), []any{alSym("+"), alSym("l"), 1}},
										},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("<"), alSym("sym"), 0}, []any{alSym("set!"), alSym("ok"), 0}},
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("br"), 16, alSym("bc")},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("ok"), 1}, []any{alSym("=="), alSym("got"), 0}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("sym"), 11},
							[]any{alSym("set!"), alSym("ok"), 0},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("sym"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("call-void"),
										"rt_w1r5_jprog_refill",
										alSym("br"),
										alSym("rp"),
										alSym("send"),
										alSym("sym"),
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("bc2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}}},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("bc2"), alSym("sym")},
											[]any{alSym("set!"), alSym("ok"), 0},
											[]any{alSym("let*"), []any{[]any{alSym("bc3"), alSym("i64"), []any{alSym("-"), alSym("bc2"), alSym("sym")}}, []any{alSym("m"), alSym("i64"), []any{alSym("-"), []any{alSym("shl"), 1, alSym("sym")}, 1}}, []any{alSym("ex"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}, alSym("bc3")}, alSym("m")}}}, []any{alSym("store"), alSym("i64"), alSym("br"), 16, alSym("bc3")}, []any{alSym("set!"), alSym("diff"), []any{alSym("if"), []any{alSym("<"), alSym("ex"), []any{alSym("shl"), 1, []any{alSym("-"), alSym("sym"), 1}}}, []any{alSym("-"), alSym("ex"), alSym("m")}, alSym("ex")}}},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ok"), 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nv"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("load"), alSym("i64"), alSym("pdc"), []any{alSym("shl"), alSym("c"), 3}},
										alSym("diff"),
									},
								},
								[]any{alSym("sv"), alSym("i64"), []any{alSym("shl"), alSym("nv"), alSym("al")}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("pdc"),
								[]any{alSym("shl"), alSym("c"), 3},
								alSym("nv"),
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("b"), 4},
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), alSym("dp")},
									[]any{
										alSym("shl"),
										[]any{
											alSym("+"),
											[]any{alSym("*"), []any{alSym("+"), []any{alSym("shl"), alSym("my"), 1}, []any{alSym("shr"), alSym("b"), 1}}, alSym("bw0")},
											[]any{alSym("+"), []any{alSym("shl"), alSym("mx"), 1}, []any{alSym("and"), alSym("b"), 1}},
										},
										1,
									},
									[]any{alSym("trunc"), alSym("i16"), alSym("sv")},
								},
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), alSym("dp")},
									[]any{
										alSym("+"),
										[]any{alSym("if"), []any{alSym("=="), alSym("b"), 4}, alSym("off1"), alSym("off2")},
										[]any{
											alSym("shl"),
											[]any{alSym("+"), []any{alSym("*"), alSym("my"), alSym("bw1")}, alSym("mx")},
											1,
										},
									},
									[]any{alSym("trunc"), alSym("i16"), alSym("sv")},
								},
							},
						},
					},
				},
				[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), 1}},
			},
		},
	}, []any{alSym("set!"), alSym("mx"), []any{alSym("+"), alSym("mx"), 1}}}}, []any{alSym("set!"), alSym("my"), []any{alSym("+"), alSym("my"), 1}}}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), alSym("sp")},
		0,
		[]any{
			alSym("-"),
			[]any{alSym("load"), alSym("i64"), alSym("br"), 0},
			[]any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}, 3},
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), alSym("sp")},
		56,
		[]any{alSym("if"), []any{alSym("=="), alSym("ok"), 1}, 1, 2},
	}, []any{alSym("ret")}}}, []any{
		alSym("routine"),
		"rt_w1r5_jprog_achuff",
		[]any{
			[]any{alSym("br"), alSym("ptr")},
			[]any{alSym("rp"), alSym("i64")},
			[]any{alSym("pp"), alSym("i64")},
			[]any{alSym("send"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("call-void"), "rt_w1r5_jprog_refill", alSym("br"), alSym("rp"), alSym("send"), 31},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("bb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}},
				[]any{alSym("bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}},
				[]any{alSym("sym"), alSym("i64"), -1},
				[]any{alSym("bad"), alSym("i64"), 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">="), alSym("bc"), 10},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("e"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("pp")},
									[]any{
										alSym("shl"),
										[]any{alSym("and"), []any{alSym("shr"), alSym("bb"), []any{alSym("-"), alSym("bc"), 10}}, 1023},
										2,
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("e"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ln"), alSym("i64"), []any{alSym("and"), alSym("e"), 31}}},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("ln"), alSym("bc")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("br"),
										16,
										[]any{alSym("-"), alSym("bc"), alSym("ln")},
									},
									[]any{alSym("set!"), alSym("sym"), []any{alSym("shr"), alSym("e"), 6}},
								},
								[]any{alSym("set!"), alSym("bad"), 1},
							},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym("=="), alSym("bad"), 0}, []any{alSym("<"), alSym("sym"), 0}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("l"), alSym("i64"), 1}},
					[]any{
						alSym("while"),
						[]any{alSym("and"), []any{alSym("<="), alSym("l"), 16}, []any{alSym("<"), alSym("sym"), 0}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("l"), alSym("bc")},
							[]any{alSym("set!"), alSym("l"), 17},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("cd"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{alSym("shr"), alSym("bb"), []any{alSym("-"), alSym("bc"), alSym("l")}},
											[]any{alSym("-"), []any{alSym("shl"), 1, alSym("l")}, 1},
										},
									},
									[]any{
										alSym("mc_l"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("pp")},
												[]any{alSym("+"), 4096, []any{alSym("shl"), []any{alSym("-"), alSym("l"), 1}, 2}},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("cd"), alSym("mc_l")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("idx"),
												alSym("i64"),
												[]any{
													alSym("+"),
													alSym("cd"),
													[]any{
														alSym("sext"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i32"),
															[]any{alSym("i64->ptr"), alSym("pp")},
															[]any{alSym("+"), 4160, []any{alSym("shl"), []any{alSym("-"), alSym("l"), 1}, 2}},
														},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("<"), alSym("idx"), 0}, []any{alSym(">"), alSym("idx"), 255}},
											[]any{alSym("set!"), alSym("l"), 17},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), alSym("br"), 16, []any{alSym("-"), alSym("bc"), alSym("l")}},
												[]any{
													alSym("set!"),
													alSym("sym"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i8"),
															[]any{alSym("i64->ptr"), alSym("pp")},
															[]any{alSym("+"), 4224, alSym("idx")},
														},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("l"), []any{alSym("+"), alSym("l"), 1}},
								},
							},
						},
					},
				},
			},
			[]any{alSym("ret"), alSym("sym")},
		},
	}}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 13.
// local
func xaAirRtW1fPart13() any {
	return []any{[]any{alSym("routine"), "rt_w1r5_jpeg_prog_ac_sw", []any{
		[]any{alSym("mode"), alSym("i64")},
		[]any{alSym("dp"), alSym("i64")},
		[]any{alSym("rp"), alSym("i64")},
		[]any{alSym("pp"), alSym("i64")},
		[]any{alSym("st_off"), alSym("i64")},
		[]any{alSym("send"), alSym("i64")},
	}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{alSym("let*"), []any{
		[]any{alSym("sp"), alSym("i64"), []any{alSym("+"), alSym("dp"), alSym("st_off")}},
		[]any{
			alSym("$x1"),
			36,
			[]any{
				[]any{alSym("blk"), alSym("sp"), 24},
				[]any{alSym("nblks"), alSym("sp"), 32},
				[]any{alSym("eb"), alSym("sp"), 40},
				[]any{alSym("prm"), alSym("sp"), 48},
			},
		},
		[]any{alSym("ss"), alSym("i64"), []any{alSym("and"), alSym("prm"), 63}},
		[]any{alSym("se"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("prm"), 8}, 63}},
		[]any{alSym("al"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("prm"), 16}, 15}},
		[]any{alSym("p1v"), alSym("i64"), []any{alSym("shl"), 1, alSym("al")}},
		[]any{alSym("m1v"), alSym("i64"), []any{alSym("-"), 0, alSym("p1v")}},
		[]any{
			alSym("bw"),
			alSym("i64"),
			[]any{alSym("and"), []any{alSym("shr"), alSym("prm"), 24}, 65535},
		},
		[]any{
			alSym("cbw"),
			alSym("i64"),
			[]any{alSym("and"), []any{alSym("shr"), alSym("prm"), 40}, 65535},
		},
		[]any{alSym("by"), alSym("i64"), []any{alSym("udiv"), alSym("blk"), alSym("cbw")}},
		[]any{
			alSym("bx"),
			alSym("i64"),
			[]any{alSym("-"), alSym("blk"), []any{alSym("*"), alSym("by"), alSym("cbw")}},
		},
		[]any{alSym("br"), alSym("ptr"), []any{alSym("alloca"), 24}},
		[]any{alSym("snap"), alSym("ptr"), []any{alSym("alloca"), 128}},
		[]any{alSym("ok"), alSym("i64"), 1},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("br"),
		0,
		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("br"),
		8,
		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8},
	}, []any{
		alSym("store"),
		alSym("i64"),
		alSym("br"),
		16,
		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 16},
	}, []any{alSym("while"), []any{
		alSym("and"),
		[]any{alSym("<"), alSym("blk"), alSym("nblks")},
		[]any{alSym("=="), alSym("ok"), 1},
	}, []any{alSym("let"), []any{
		[]any{alSym("s_pos"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 0}},
		[]any{alSym("s_bb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}},
		[]any{alSym("s_bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}},
		[]any{alSym("s_eb"), alSym("i64"), alSym("eb")},
		[]any{
			alSym("bp"),
			alSym("i64"),
			[]any{
				alSym("+"),
				alSym("dp"),
				[]any{
					alSym("shl"),
					[]any{alSym("+"), []any{alSym("*"), alSym("by"), alSym("bw")}, alSym("bx")},
					7,
				},
			},
		},
		[]any{alSym("snapped"), alSym("i64"), 0},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("mode"), 0},
		[]any{
			alSym("if"),
			[]any{alSym(">"), alSym("eb"), 0},
			[]any{alSym("set!"), alSym("eb"), []any{alSym("-"), alSym("eb"), 1}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("k"), alSym("i64"), alSym("ss")}},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("<="), alSym("k"), alSym("se")},
						[]any{alSym("=="), alSym("ok"), 1},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sym"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_w1r5_jprog_achuff",
									alSym("br"),
									alSym("rp"),
									alSym("pp"),
									alSym("send"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("sym"), 0},
							[]any{alSym("set!"), alSym("ok"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("r"), alSym("i64"), []any{alSym("shr"), alSym("sym"), 4}},
									[]any{alSym("sz"), alSym("i64"), []any{alSym("and"), alSym("sym"), 15}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sz"), 0},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("r"), 15},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("k"), []any{alSym("+"), alSym("se"), 1}},
												[]any{alSym("set!"), alSym("ok"), 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("r"), 0},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("se"), 1}},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}}},
												[]any{alSym("if"), []any{alSym("<"), alSym("bc"), alSym("r")}, []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("let*"), []any{[]any{alSym("bc1"), alSym("i64"), []any{alSym("-"), alSym("bc"), alSym("r")}}, []any{alSym("ex"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}, alSym("bc1")}, []any{alSym("-"), []any{alSym("shl"), 1, alSym("r")}, 1}}}}, []any{alSym("store"), alSym("i64"), alSym("br"), 16, alSym("bc1")}, []any{alSym("set!"), alSym("eb"), []any{alSym("-"), []any{alSym("+"), []any{alSym("shl"), 1, alSym("r")}, alSym("ex")}, 1}}, []any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("se"), 1}}}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym(">"), alSym("sz"), 10},
											[]any{alSym(">"), []any{alSym("+"), alSym("k"), alSym("r")}, alSym("se")},
										},
										[]any{alSym("set!"), alSym("ok"), 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}}},
											[]any{
												alSym("if"),
												[]any{alSym("<"), alSym("bc"), alSym("sz")},
												[]any{alSym("set!"), alSym("ok"), 0},
												[]any{alSym("let*"), []any{[]any{alSym("bc1"), alSym("i64"), []any{alSym("-"), alSym("bc"), alSym("sz")}}, []any{alSym("m"), alSym("i64"), []any{alSym("-"), []any{alSym("shl"), 1, alSym("sz")}, 1}}, []any{alSym("ex"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}, alSym("bc1")}, alSym("m")}}, []any{alSym("v"), alSym("i64"), []any{alSym("shl"), []any{alSym("if"), []any{alSym("<"), alSym("ex"), []any{alSym("shl"), 1, []any{alSym("-"), alSym("sz"), 1}}}, []any{alSym("-"), alSym("ex"), alSym("m")}, alSym("ex")}, alSym("al")}}}, []any{alSym("store"), alSym("i64"), alSym("br"), 16, alSym("bc1")}, []any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), alSym("r")}}, []any{alSym("store"), alSym("i16"), []any{alSym("i64->ptr"), alSym("bp")}, []any{alSym("shl"), alSym("k"), 1}, []any{alSym("trunc"), alSym("i16"), alSym("v")}}, []any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}}},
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
			alSym("let"),
			[]any{[]any{alSym("k"), alSym("i64"), alSym("ss")}, []any{alSym("ci"), alSym("i64"), 0}},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("ci"), 16},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("snap"),
					[]any{alSym("shl"), alSym("ci"), 3},
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("bp")},
						[]any{alSym("shl"), alSym("ci"), 3},
					},
				},
				[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
			},
			[]any{alSym("set!"), alSym("snapped"), 1},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("eb"), 0},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("<="), alSym("k"), alSym("se")},
						[]any{alSym("and"), []any{alSym("=="), alSym("eb"), 0}, []any{alSym("=="), alSym("ok"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sym"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_w1r5_jprog_achuff",
									alSym("br"),
									alSym("rp"),
									alSym("pp"),
									alSym("send"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("sym"), 0},
							[]any{alSym("set!"), alSym("ok"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("r"), alSym("i64"), []any{alSym("shr"), alSym("sym"), 4}},
									[]any{alSym("sz"), alSym("i64"), []any{alSym("and"), alSym("sym"), 15}},
									[]any{alSym("nv"), alSym("i64"), 0},
									[]any{alSym("ins"), alSym("i64"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("sz"), 1},
									[]any{alSym("set!"), alSym("ok"), 0},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sz"), 1},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}}},
											[]any{
												alSym("if"),
												[]any{alSym("<"), alSym("bc"), 1},
												[]any{alSym("set!"), alSym("ok"), 0},
												[]any{alSym("let"), []any{[]any{alSym("bc1"), alSym("i64"), []any{alSym("-"), alSym("bc"), 1}}}, []any{alSym("store"), alSym("i64"), alSym("br"), 16, alSym("bc1")}, []any{alSym("set!"), alSym("nv"), []any{alSym("if"), []any{alSym("!="), []any{alSym("and"), []any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}, alSym("bc1")}, 1}, 0}, alSym("p1v"), alSym("m1v")}}, []any{alSym("set!"), alSym("ins"), 1}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("r"), 15},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("r"), 0},
												[]any{alSym("set!"), alSym("eb"), 1},
												[]any{alSym("let"), []any{[]any{alSym("bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}}}, []any{alSym("if"), []any{alSym("<"), alSym("bc"), alSym("r")}, []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("let*"), []any{[]any{alSym("bc1"), alSym("i64"), []any{alSym("-"), alSym("bc"), alSym("r")}}, []any{alSym("ex"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}, alSym("bc1")}, []any{alSym("-"), []any{alSym("shl"), 1, alSym("r")}, 1}}}}, []any{alSym("store"), alSym("i64"), alSym("br"), 16, alSym("bc1")}, []any{alSym("set!"), alSym("eb"), []any{alSym("+"), []any{alSym("shl"), 1, alSym("r")}, alSym("ex")}}}}},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("=="), alSym("ok"), 1}, []any{alSym("=="), alSym("eb"), 0}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("rem"), alSym("i64"), alSym("r")}, []any{alSym("done_sc"), alSym("i64"), 0}},
										[]any{
											alSym("while"),
											[]any{alSym("and"), []any{alSym("=="), alSym("done_sc"), 0}, []any{alSym("=="), alSym("ok"), 1}},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("k"), alSym("se")},
												[]any{alSym("set!"), alSym("ok"), 0},
												[]any{alSym("let"), []any{[]any{alSym("cv"), alSym("i64"), []any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("bp")}, []any{alSym("shl"), alSym("k"), 1}}}}}, []any{alSym("if"), []any{alSym("!="), alSym("cv"), 0}, []any{alSym("progn"), []any{alSym("call-void"), "rt_w1r5_jprog_refill", alSym("br"), alSym("rp"), alSym("send"), 1}, []any{alSym("let"), []any{[]any{alSym("bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}}}, []any{alSym("if"), []any{alSym("<"), alSym("bc"), 1}, []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("let"), []any{[]any{alSym("bc1"), alSym("i64"), []any{alSym("-"), alSym("bc"), 1}}}, []any{alSym("store"), alSym("i64"), alSym("br"), 16, alSym("bc1")}, []any{alSym("if"), []any{alSym("!="), []any{alSym("and"), []any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}, alSym("bc1")}, 1}, 0}, []any{alSym("store"), alSym("i16"), []any{alSym("i64->ptr"), alSym("bp")}, []any{alSym("shl"), alSym("k"), 1}, []any{alSym("trunc"), alSym("i16"), []any{alSym("+"), alSym("cv"), []any{alSym("if"), []any{alSym("<"), alSym("cv"), 0}, alSym("m1v"), alSym("p1v")}}}}}, []any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}}}}}}, []any{alSym("if"), []any{alSym(">"), alSym("rem"), 0}, []any{alSym("progn"), []any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 1}}, []any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}}}, []any{alSym("progn"), []any{alSym("if"), []any{alSym("!="), alSym("ins"), 0}, []any{alSym("store"), alSym("i16"), []any{alSym("i64->ptr"), alSym("bp")}, []any{alSym("shl"), alSym("k"), 1}, []any{alSym("trunc"), alSym("i16"), alSym("nv")}}}, []any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}}, []any{alSym("set!"), alSym("done_sc"), 1}}}}},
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
				[]any{alSym("and"), []any{alSym("=="), alSym("ok"), 1}, []any{alSym(">"), alSym("eb"), 0}},
				[]any{
					alSym("progn"),
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("<="), alSym("k"), alSym("se")},
							[]any{alSym("=="), alSym("ok"), 1},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cv"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i16"),
											[]any{alSym("i64->ptr"), alSym("bp")},
											[]any{alSym("shl"), alSym("k"), 1},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("cv"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1r5_jprog_refill", alSym("br"), alSym("rp"), alSym("send"), 1},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("bc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("br"), 16}}},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("bc"), 1},
											[]any{alSym("set!"), alSym("ok"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("bc1"), alSym("i64"), []any{alSym("-"), alSym("bc"), 1}}},
												[]any{alSym("store"), alSym("i64"), alSym("br"), 16, alSym("bc1")},
												[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), []any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("br"), 8}, alSym("bc1")}, 1}, 0}, []any{alSym("store"), alSym("i16"), []any{alSym("i64->ptr"), alSym("bp")}, []any{alSym("shl"), alSym("k"), 1}, []any{alSym("trunc"), alSym("i16"), []any{alSym("+"), alSym("cv"), []any{alSym("if"), []any{alSym("<"), alSym("cv"), 0}, alSym("m1v"), alSym("p1v")}}}}},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ok"), 1},
						[]any{alSym("set!"), alSym("eb"), []any{alSym("-"), alSym("eb"), 1}},
					},
				},
			},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("ok"), 0},
		[]any{
			alSym("progn"),
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("snapped"), 0},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ci"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("ci"), 16},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("bp")},
							[]any{alSym("shl"), alSym("ci"), 3},
							[]any{alSym("load"), alSym("i64"), alSym("snap"), []any{alSym("shl"), alSym("ci"), 3}},
						},
						[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
					},
				},
			},
			[]any{alSym("store"), alSym("i64"), alSym("br"), 0, alSym("s_pos")},
			[]any{alSym("store"), alSym("i64"), alSym("br"), 8, alSym("s_bb")},
			[]any{alSym("store"), alSym("i64"), alSym("br"), 16, alSym("s_bc")},
			[]any{alSym("set!"), alSym("eb"), alSym("s_eb")},
		},
		[]any{
			alSym("progn"),
			[]any{alSym("set!"), alSym("blk"), []any{alSym("+"), alSym("blk"), 1}},
			[]any{alSym("set!"), alSym("bx"), []any{alSym("+"), alSym("bx"), 1}},
			[]any{
				alSym("if"),
				[]any{alSym(">="), alSym("bx"), alSym("cbw")},
				[]any{
					alSym("progn"),
					[]any{alSym("set!"), alSym("bx"), 0},
					[]any{alSym("set!"), alSym("by"), []any{alSym("+"), alSym("by"), 1}},
				},
			},
		},
	}}}, []any{
		alSym("$x1"),
		38,
		[]any{
			[]any{alSym("sp"), 0, []any{alSym("load"), alSym("i64"), alSym("br"), 0}},
			[]any{alSym("sp"), 8, []any{alSym("load"), alSym("i64"), alSym("br"), 8}},
			[]any{alSym("sp"), 16, []any{alSym("load"), alSym("i64"), alSym("br"), 16}},
			[]any{alSym("sp"), 24, alSym("blk")},
			[]any{alSym("sp"), 40, alSym("eb")},
			[]any{alSym("sp"), 56, []any{alSym("if"), []any{alSym("=="), alSym("ok"), 1}, 1, 2}},
		},
	}, []any{alSym("ret")}}}}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 14.
// local
func xaAirRtW1fPart14() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1f_u8_deinterleave",
		2,
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("doff_v"), alSym("val")},
			[]any{alSym("dstr_v"), alSym("val")},
			[]any{alSym("src"), alSym("val")},
			[]any{alSym("soff_v"), alSym("val")},
			[]any{alSym("ch_v"), alSym("val")},
			[]any{alSym("cnt_v"), alSym("val")},
			[]any{alSym("affine"), alSym("i64")},
		},
		alSym("dstr_v"),
		alSym("soff_v"),
		[]any{
			alSym("dstr"),
			alSym("i64"),
			[]any{alSym("sar"), []any{alSym("val->i64"), alSym("dstr_v")}, 3},
		},
		[]any{
			alSym("soff"),
			alSym("i64"),
			[]any{alSym("sar"), []any{alSym("val->i64"), alSym("soff_v")}, 3},
		},
		alSym("dstr"),
		[]any{alSym("-"), alSym("slen"), alSym("soff")},
		[]any{alSym("-"), alSym("dlen"), alSym("doff")},
		[]any{
			alSym("+"),
			[]any{alSym("*"), []any{alSym("-"), alSym("ch"), 1}, alSym("dstr")},
			alSym("cnt"),
		},
		[]any{alSym("*"), alSym("ch"), alSym("cnt")},
		[]any{
			alSym("call"),
			"rt_r4_deinterleave_hw",
			alSym("dp"),
			alSym("dstr"),
			alSym("sp"),
			alSym("ch"),
			alSym("done"),
			1,
		},
		[]any{
			alSym("call-void"),
			"rt_w1f_u8_deinterleave_sw",
			[]any{alSym("+"), alSym("dp"), alSym("done")},
			alSym("dstr"),
			[]any{alSym("+"), alSym("sp"), []any{alSym("*"), alSym("done"), alSym("ch")}},
			alSym("ch"),
			[]any{alSym("-"), alSym("cnt"), alSym("done")},
		},
	}, []any{
		alSym("routine"),
		"rt_w1f_u8_interleave",
		2,
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("doff_v"), alSym("val")},
			[]any{alSym("src"), alSym("val")},
			[]any{alSym("soff_v"), alSym("val")},
			[]any{alSym("sstr_v"), alSym("val")},
			[]any{alSym("ch_v"), alSym("val")},
			[]any{alSym("cnt_v"), alSym("val")},
			[]any{alSym("affine"), alSym("i64")},
		},
		alSym("soff_v"),
		alSym("sstr_v"),
		[]any{
			alSym("soff"),
			alSym("i64"),
			[]any{alSym("sar"), []any{alSym("val->i64"), alSym("soff_v")}, 3},
		},
		[]any{
			alSym("sstr"),
			alSym("i64"),
			[]any{alSym("sar"), []any{alSym("val->i64"), alSym("sstr_v")}, 3},
		},
		alSym("sstr"),
		[]any{alSym("-"), alSym("dlen"), alSym("doff")},
		[]any{alSym("-"), alSym("slen"), alSym("soff")},
		[]any{alSym("*"), alSym("ch"), alSym("cnt")},
		[]any{
			alSym("+"),
			[]any{alSym("*"), []any{alSym("-"), alSym("ch"), 1}, alSym("sstr")},
			alSym("cnt"),
		},
		[]any{
			alSym("call"),
			"rt_r4_interleave_hw",
			alSym("dp"),
			alSym("sp"),
			alSym("sstr"),
			alSym("ch"),
			alSym("done"),
			1,
		},
		[]any{
			alSym("call-void"),
			"rt_w1f_u8_interleave_sw",
			[]any{alSym("+"), alSym("dp"), []any{alSym("*"), alSym("done"), alSym("ch")}},
			[]any{alSym("+"), alSym("sp"), alSym("done")},
			alSym("sstr"),
			alSym("ch"),
			[]any{alSym("-"), alSym("cnt"), alSym("done")},
		},
	}, []any{
		alSym("routine"),
		"rt_w1f_u8_macc_sw",
		[]any{
			[]any{alSym("dp"), alSym("i64")},
			[]any{alSym("ptrs"), alSym("i64")},
			[]any{alSym("spec"), alSym("i64")},
			[]any{alSym("start"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x1"),
					36,
					[]any{
						[]any{alSym("nl"), alSym("spec"), 0},
						[]any{alSym("bias"), alSym("spec"), 80},
						[]any{alSym("sh"), alSym("spec"), 88},
					},
				},
				[]any{alSym("i"), alSym("i64"), alSym("start")},
				[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("start"), alSym("cnt")}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("end")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("acc"), alSym("i64"), alSym("bias")}, []any{alSym("k"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("nl")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("$x1"),
									36,
									[]any{
										[]any{alSym("sp"), alSym("ptrs"), []any{alSym("shl"), alSym("k"), 3}},
										[]any{alSym("ck"), alSym("spec"), []any{alSym("shl"), []any{alSym("+"), 2, alSym("k")}, 3}},
										[]any{alSym("stk"), alSym("spec"), []any{alSym("shl"), []any{alSym("+"), 6, alSym("k")}, 3}},
									},
								},
								[]any{
									alSym("idx"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("stk"), 0},
										0,
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("stk"), 0},
											[]any{alSym("*"), alSym("stk"), alSym("i")},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("stk"), -2},
												[]any{alSym("shr"), alSym("i"), 1},
												[]any{alSym("shl"), []any{alSym("shr"), alSym("i"), 1}, 1},
											},
										},
									},
								},
								[]any{
									alSym("bv"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp")}, alSym("idx")},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{alSym("+"), alSym("acc"), []any{alSym("*"), alSym("ck"), alSym("bv")}},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("v"), alSym("i64"), []any{alSym("sar"), alSym("acc"), alSym("sh")}},
							[]any{
								alSym("cl"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("v"), 0},
									0,
									[]any{alSym("if"), []any{alSym(">"), alSym("v"), 255}, 255, alSym("v")},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("dp")},
							alSym("i"),
							[]any{alSym("trunc"), alSym("i8"), alSym("cl")},
						},
					},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w1f_u8_macc_lane_chk",
		[]any{
			[]any{alSym("ck"), alSym("i64")},
			[]any{alSym("stk"), alSym("i64")},
			[]any{alSym("ok"), alSym("i64")},
			[]any{alSym("slen"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("<"), alSym("ck"), -65535},
				[]any{alSym(">"), alSym("ck"), 65535},
				[]any{alSym("u>"), alSym("ok"), alSym("slen")},
			},
			[]any{alSym("ret"), -1},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{alSym("!="), alSym("stk"), 0},
				[]any{alSym("!="), alSym("stk"), 1},
				[]any{alSym("!="), alSym("stk"), 2},
				[]any{alSym("!="), alSym("stk"), 3},
				[]any{alSym("!="), alSym("stk"), 4},
				[]any{alSym("!="), alSym("stk"), -2},
				[]any{alSym("!="), alSym("stk"), -4},
			},
			[]any{alSym("ret"), -1},
		},
		[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), 0}},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("slen"), alSym("ok")}}},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("stk"), 0},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("u>="), alSym("rem"), 1}, 1, -1}},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("stk"), 0},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("rem"), 0},
						[]any{
							alSym("u>"),
							[]any{alSym("-"), alSym("cnt"), 1},
							[]any{alSym("udiv"), []any{alSym("-"), alSym("rem"), 1}, alSym("stk")},
						},
					},
					[]any{alSym("ret"), -1},
					[]any{
						alSym("ret"),
						[]any{alSym("+"), []any{alSym("*"), []any{alSym("-"), alSym("cnt"), 1}, alSym("stk")}, 1},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("req"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("stk"), -2},
							[]any{alSym("+"), []any{alSym("shr"), []any{alSym("-"), alSym("cnt"), 1}, 1}, 1},
							[]any{
								alSym("+"),
								[]any{alSym("shl"), []any{alSym("shr"), []any{alSym("-"), alSym("cnt"), 1}, 1}, 1},
								1,
							},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("if"), []any{alSym("u<="), alSym("req"), alSym("rem")}, alSym("req"), -1},
				},
			},
		},
	}, []any{alSym("routine"), "rt_w1f_u8_macc", []any{
		[]any{alSym("dst"), alSym("val")},
		[]any{alSym("doff_v"), alSym("val")},
		[]any{alSym("s0"), alSym("val")},
		[]any{alSym("s1"), alSym("val")},
		[]any{alSym("s2"), alSym("val")},
		[]any{alSym("s3"), alSym("val")},
		[]any{alSym("offs"), alSym("val")},
		[]any{alSym("spec"), alSym("val")},
		[]any{alSym("affine"), alSym("i64")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("let"), []any{
		[]any{
			alSym("$x1"),
			44,
			[]any{
				[]any{alSym("dw"), alSym("dst")},
				[]any{alSym("w0"), alSym("s0")},
				[]any{alSym("w1"), alSym("s1")},
				[]any{alSym("w2"), alSym("s2")},
				[]any{alSym("w3"), alSym("s3")},
				[]any{alSym("ow"), alSym("offs")},
				[]any{alSym("pw"), alSym("spec")},
			},
		},
	}, []any{
		alSym("$x1"),
		22,
		[]any{
			[]any{alSym("dw")},
			[]any{alSym("w0")},
			[]any{alSym("w1")},
			[]any{alSym("w2")},
			[]any{alSym("w3")},
		},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("ow"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ow")}, -5},
					248,
				},
				136,
			},
		},
		[]any{alSym("tailcall"), "rt_err_type_val"},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("pw"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pw")}, -5},
					248,
				},
				136,
			},
		},
		[]any{alSym("tailcall"), "rt_err_type_val"},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("doff_v")}, 7}, 0},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{
				alSym("!="),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ow")}, 3},
				4,
			},
			[]any{
				alSym("!="),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pw")}, 3},
				12,
			},
		},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{
		alSym("let*"),
		[]any{
			[]any{
				alSym("doff"),
				alSym("i64"),
				[]any{alSym("sar"), []any{alSym("val->i64"), alSym("doff_v")}, 3},
			},
			[]any{
				alSym("dlen"),
				alSym("i64"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
			},
			[]any{alSym("sp_p"), alSym("i64"), []any{alSym("+"), alSym("pw"), 11}},
			[]any{alSym("op_p"), alSym("i64"), []any{alSym("+"), alSym("ow"), 11}},
			[]any{
				alSym("$x1"),
				36,
				[]any{
					[]any{alSym("nl"), alSym("sp_p"), 0},
					[]any{alSym("cnt"), alSym("sp_p"), 8},
					[]any{alSym("bias"), alSym("sp_p"), 80},
					[]any{alSym("sh"), alSym("sp_p"), 88},
				},
			},
			[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("<"), alSym("nl"), 1},
				[]any{alSym(">"), alSym("nl"), 4},
				[]any{alSym("<"), alSym("cnt"), 0},
				[]any{alSym("<"), alSym("bias"), -536870912},
				[]any{alSym(">"), alSym("bias"), 536870912},
				[]any{alSym("<"), alSym("sh"), 0},
				[]any{alSym(">"), alSym("sh"), 31},
				[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
				[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("ov"), alSym("i64"), 0},
				[]any{alSym("wide"), alSym("i64"), 0},
				[]any{alSym("hw_done"), alSym("i64"), []any{alSym("and"), alSym("cnt"), -16}},
				[]any{alSym("k"), alSym("i64"), 0},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("k"), alSym("nl")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("skw"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("k"), 0},
								alSym("w0"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("k"), 1},
									alSym("w1"),
									[]any{alSym("if"), []any{alSym("=="), alSym("k"), 2}, alSym("w2"), alSym("w3")},
								},
							},
						},
						[]any{
							alSym("$x1"),
							36,
							[]any{
								[]any{alSym("ck"), alSym("sp_p"), []any{alSym("shl"), []any{alSym("+"), 2, alSym("k")}, 3}},
								[]any{alSym("stk"), alSym("sp_p"), []any{alSym("shl"), []any{alSym("+"), 6, alSym("k")}, 3}},
								[]any{alSym("ok"), alSym("op_p"), []any{alSym("shl"), alSym("k"), 3}},
								[]any{alSym("slen"), alSym("skw"), 3},
							},
						},
						[]any{
							alSym("req"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w1f_u8_macc_lane_chk",
								alSym("ck"),
								alSym("stk"),
								alSym("ok"),
								alSym("slen"),
								alSym("cnt"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("req"), 0},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("ck"), -32767},
							[]any{alSym(">"), alSym("ck"), 32767},
						},
						[]any{alSym("set!"), alSym("wide"), 1},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">"), alSym("hw_done"), 0},
							[]any{alSym("or"), []any{alSym("=="), alSym("stk"), -4}, []any{alSym(">="), alSym("stk"), 2}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("need"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("stk"), -4},
										alSym("hw_done"),
										[]any{alSym("*"), alSym("hw_done"), alSym("stk")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("slen"), alSym("ok")}, alSym("need")},
								[]any{
									alSym("set!"),
									alSym("hw_done"),
									[]any{alSym("and"), []any{alSym("-"), alSym("cnt"), 1}, -16},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("dw"), alSym("skw")},
							[]any{alSym(">"), alSym("cnt"), 0},
							[]any{
								alSym("or"),
								[]any{alSym("!="), alSym("stk"), 1},
								[]any{alSym("!="), alSym("doff"), alSym("ok")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("doff"), alSym("ok")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("ok"), alSym("doff")}, alSym("cnt")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("doff"), alSym("ok")}, alSym("req")},
							},
							[]any{alSym("set!"), alSym("ov"), 1},
						},
					},
				},
				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sb"), 2},
				[]any{
					alSym("call-void"),
					"rt_w1d_sb_charge",
					[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("*"), alSym("nl"), alSym("cnt")}, 6}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("in_p"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("affine"), 0},
								[]any{alSym("!="), alSym("sb"), 2},
								[]any{alSym("=="), alSym("ov"), 0},
								[]any{
									alSym("=="),
									[]any{alSym("call"), "rt_w1d_vec_writable", []any{alSym("-"), alSym("dw"), 5}},
									1,
								},
							},
							1,
							0,
						},
					},
					[]any{
						alSym("out"),
						alSym("val"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("in_p"), 0},
							alSym("dst"),
							[]any{alSym("call"), "rt_w1f_clone_u8v", alSym("dst"), alSym("dlen"), alSym("sb")},
						},
					},
					[]any{
						alSym("dp"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 11}, alSym("doff")},
					},
					[]any{alSym("o2"), alSym("i64"), []any{alSym("+"), []any{alSym("val->i64"), alSym("offs")}, 11}},
					[]any{alSym("p2"), alSym("i64"), []any{alSym("+"), []any{alSym("val->i64"), alSym("spec")}, 11}},
					[]any{alSym("ptrs"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
					[]any{alSym("done"), alSym("i64"), 0},
				},
				[]any{
					alSym("$x1"),
					39,
					[]any{
						[]any{0, alSym("s0")},
						[]any{8, alSym("s1")},
						[]any{16, alSym("s2")},
						[]any{24, alSym("s3")},
					},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("wasm32"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("hw_done"), 16},
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 1}, 0},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("done"), alSym("hw_done")},
								[]any{
									alSym("call"),
									"rt_r4_macc_u8_hw",
									alSym("dp"),
									alSym("ptrs"),
									alSym("p2"),
									alSym("done"),
									1,
								},
							},
						},
					},
					[]any{alSym("windows"), []any{alSym("progn")}},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("hw_done"), 16},
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 4}, 0},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("done"), alSym("hw_done")},
								[]any{
									alSym("call"),
									"rt_r4_macc_u8_hw",
									alSym("dp"),
									alSym("ptrs"),
									alSym("p2"),
									alSym("done"),
									1,
								},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("hw_done"), 16},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 4}, 0},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("done"), alSym("hw_done")},
										[]any{
											alSym("call"),
											"rt_r4_macc_u8_hw",
											alSym("dp"),
											alSym("ptrs"),
											alSym("p2"),
											alSym("done"),
											2,
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 8}, 0},
											[]any{alSym("=="), alSym("wide"), 0},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("done"), alSym("hw_done")},
											[]any{
												alSym("call"),
												"rt_r4_macc_u8_hw",
												alSym("dp"),
												alSym("ptrs"),
												alSym("p2"),
												alSym("done"),
												1,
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
					[]any{alSym("<"), alSym("done"), alSym("cnt")},
					[]any{
						alSym("call-void"),
						"rt_w1f_u8_macc_sw",
						alSym("dp"),
						alSym("ptrs"),
						alSym("p2"),
						alSym("done"),
						[]any{alSym("-"), alSym("cnt"), alSym("done")},
					},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
	}}}, []any{
		alSym("routine"),
		"rt_w1f_resample_h_sw",
		[]any{
			[]any{alSym("dp"), alSym("i64")},
			[]any{alSym("sp"), alSym("i64")},
			[]any{alSym("tidx"), alSym("i64")},
			[]any{alSym("tw"), alSym("i64")},
			[]any{alSym("toff"), alSym("i64")},
			[]any{alSym("pp"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x1"),
					36,
					[]any{
						[]any{alSym("ocnt"), alSym("pp"), 0},
						[]any{alSym("ch"), alSym("pp"), 8},
						[]any{alSym("mode"), alSym("pp"), 16},
						[]any{alSym("rbias"), alSym("pp"), 24},
						[]any{alSym("sdiv"), alSym("pp"), 32},
					},
				},
				[]any{alSym("d"), alSym("i64"), 0},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("d"), alSym("ocnt")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("t0"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("toff")},
								[]any{alSym("shl"), alSym("d"), 3},
							},
						},
						[]any{
							alSym("t1"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("toff")},
								[]any{alSym("shl"), []any{alSym("+"), alSym("d"), 1}, 3},
							},
						},
						[]any{alSym("c"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("c"), alSym("ch")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("sum"), alSym("i64"), 0}, []any{true, alSym("i64"), alSym("t0")}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), true, alSym("t1")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("ti"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("tidx")},
												[]any{alSym("shl"), true, 3},
											},
										},
										[]any{
											alSym("w"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("tw")},
												[]any{alSym("shl"), true, 3},
											},
										},
										[]any{
											alSym("px"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), alSym("sp")},
													[]any{alSym("+"), []any{alSym("*"), alSym("ti"), alSym("ch")}, alSym("c")},
												},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("sum"),
										[]any{alSym("+"), alSym("sum"), []any{alSym("*"), alSym("w"), alSym("px")}},
									},
								},
								[]any{alSym("set!"), true, []any{alSym("+"), true, 1}},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("res"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("mode"), 0},
											[]any{alSym("sar"), []any{alSym("+"), alSym("sum"), alSym("rbias")}, alSym("sdiv")},
											[]any{
												alSym("udiv"),
												[]any{alSym("+"), []any{alSym("shl"), alSym("sum"), 8}, alSym("rbias")},
												alSym("sdiv"),
											},
										},
									},
									[]any{
										alSym("cl"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("res"), -2147483648},
											-2147483648,
											[]any{alSym("if"), []any{alSym(">"), alSym("res"), 2147483647}, 2147483647, alSym("res")},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("dp")},
									[]any{
										alSym("shl"),
										[]any{alSym("+"), []any{alSym("*"), alSym("d"), alSym("ch")}, alSym("c")},
										2,
									},
									[]any{alSym("trunc"), alSym("i32"), alSym("cl")},
								},
							},
						},
						[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
					},
				},
				[]any{alSym("set!"), alSym("d"), []any{alSym("+"), alSym("d"), 1}},
			},
		},
	}}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 15.
// local
func xaAirRtW1fPart15() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1f_resample_h_chk",
		3,
		[]any{
			[]any{alSym("ocnt"), alSym("i64")},
			[]any{alSym("mode"), alSym("i64")},
			[]any{alSym("max_px"), alSym("i64")},
			[]any{alSym("tidx"), alSym("i64")},
			[]any{alSym("tw"), alSym("i64")},
			[]any{alSym("toff"), alSym("i64")},
			[]any{alSym("min_t"), alSym("i64")},
			[]any{alSym("sb"), alSym("i64")},
		},
		alSym("ocnt"),
		alSym("d"),
		0,
		[]any{alSym("shl"), []any{alSym("+"), alSym("d"), 1}, 3},
		[]any{alSym("shl"), alSym("d"), 3},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("ti"),
					alSym("i64"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("tidx")},
						[]any{alSym("shl"), true, 3},
					},
				},
				[]any{
					alSym("w"),
					alSym("i64"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("tw")},
						[]any{alSym("shl"), true, 3},
					},
				},
				[]any{
					alSym("aw"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("w"), 0},
						[]any{alSym("-"), 0, alSym("w")},
						alSym("w"),
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("ti"), 0},
					[]any{alSym("u>="), alSym("ti"), alSym("max_px")},
					[]any{alSym("u>"), alSym("aw"), 1048576},
					[]any{alSym("and"), []any{alSym("=="), alSym("mode"), 1}, []any{alSym("<"), alSym("w"), 0}},
				},
				[]any{alSym("ret"), -1},
			},
			[]any{alSym("set!"), alSym("saw"), []any{alSym("+"), alSym("saw"), alSym("aw")}},
			[]any{alSym("if"), []any{alSym("u>"), alSym("saw"), 1073741824}, []any{alSym("ret"), -1}},
		},
	}, []any{alSym("routine"), "rt_w1f_resample_h", []any{
		[]any{alSym("dst16"), alSym("val")},
		[]any{alSym("doff_v"), alSym("val")},
		[]any{alSym("src"), alSym("val")},
		[]any{alSym("soff_v"), alSym("val")},
		[]any{alSym("tidx"), alSym("val")},
		[]any{alSym("tw"), alSym("val")},
		[]any{alSym("toff"), alSym("val")},
		[]any{alSym("params"), alSym("val")},
		[]any{alSym("affine"), alSym("i64")},
	}, alSym("->"), []any{alSym("val")}, []any{
		alSym("let"),
		[]any{
			[]any{
				alSym("$x1"),
				44,
				[]any{
					[]any{alSym("dw"), alSym("dst16")},
					[]any{alSym("sw"), alSym("src")},
					[]any{alSym("iw"), alSym("tidx")},
					[]any{alSym("ww"), alSym("tw")},
					[]any{alSym("ow"), alSym("toff")},
					[]any{alSym("pw"), alSym("params")},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, -5},
						248,
					},
					184,
				},
			},
			[]any{alSym("tailcall"), "rt_err_type_val"},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 5},
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sw")}, -5},
						248,
					},
					248,
				},
			},
			[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("sw")},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{
					alSym("$x1"),
					23,
					[]any{
						[]any{alSym("iw"), 136},
						[]any{alSym("ww"), 136},
						[]any{alSym("ow"), 136},
						[]any{alSym("pw"), 136},
					},
				},
			},
			[]any{alSym("tailcall"), "rt_err_type_val"},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{
						alSym("or"),
						[]any{alSym("val->i64"), alSym("doff_v")},
						[]any{alSym("val->i64"), alSym("soff_v")},
					},
					7,
				},
				0,
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("!="),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pw")}, 3},
				5,
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x1"),
					37,
					[]any{[]any{alSym("doff"), alSym("doff_v")}, []any{alSym("soff"), alSym("soff_v")}},
				},
				[]any{
					alSym("dlen"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
				},
				[]any{
					alSym("slen"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sw")}, 3},
				},
				[]any{alSym("pp"), alSym("i64"), []any{alSym("+"), alSym("pw"), 11}},
				[]any{
					alSym("$x1"),
					36,
					[]any{
						[]any{alSym("ocnt"), alSym("pp"), 0},
						[]any{alSym("ch"), alSym("pp"), 8},
						[]any{alSym("mode"), alSym("pp"), 16},
						[]any{alSym("rbias"), alSym("pp"), 24},
						[]any{alSym("sdiv"), alSym("pp"), 32},
					},
				},
				[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("ch"), 1},
					[]any{alSym(">"), alSym("ch"), 4},
					[]any{alSym("<"), alSym("ocnt"), 0},
					[]any{alSym("<"), alSym("mode"), 0},
					[]any{alSym(">"), alSym("mode"), 1},
					[]any{alSym("u>"), alSym("soff"), alSym("slen")},
					[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
					[]any{
						alSym("u>"),
						alSym("ocnt"),
						[]any{alSym("udiv"), []any{alSym("-"), alSym("dlen"), alSym("doff")}, alSym("ch")},
					},
					[]any{alSym("<"), alSym("rbias"), -536870912},
					[]any{alSym(">"), alSym("rbias"), 536870912},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("mode"), 0},
						[]any{alSym("or"), []any{alSym("<"), alSym("sdiv"), 0}, []any{alSym(">"), alSym("sdiv"), 30}},
						[]any{alSym("or"), []any{alSym("<"), alSym("sdiv"), 1}, []any{alSym("<"), alSym("rbias"), 0}},
					},
					[]any{
						alSym("u>="),
						alSym("ocnt"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ow")}, 3},
					},
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("il"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("iw")}, 3},
					},
					[]any{
						alSym("wl"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ww")}, 3},
					},
					[]any{
						alSym("min_t"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("<"), alSym("il"), alSym("wl")}, alSym("il"), alSym("wl")},
					},
					[]any{
						alSym("tot"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_w1f_resample_h_chk",
							alSym("ocnt"),
							alSym("mode"),
							[]any{alSym("udiv"), []any{alSym("-"), alSym("slen"), alSym("soff")}, alSym("ch")},
							[]any{alSym("+"), alSym("iw"), 11},
							[]any{alSym("+"), alSym("ww"), 11},
							[]any{alSym("+"), alSym("ow"), 11},
							alSym("min_t"),
							alSym("sb"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("tot"), 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("ocnt"), 0}, []any{alSym("ret"), alSym("dst16")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("u>"), alSym("tot"), alSym("ocnt")}, alSym("tot"), alSym("ocnt")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("m"), []any{alSym("udiv"), 72057594037927935, alSym("ch")}},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", 72057594037927935},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("*"), alSym("ch"), alSym("m")}, 6}},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("in_p"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("affine"), 0},
									[]any{alSym("!="), alSym("sb"), 2},
									[]any{
										alSym("=="),
										[]any{
											alSym("call"),
											"rt_w1d_vec_writable",
											[]any{alSym("-"), []any{alSym("val->i64"), alSym("dst16")}, 5},
										},
										1,
									},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("in_p"), 0},
								alSym("dst16"),
								[]any{alSym("call"), "rt_w1f_clone_i32v", alSym("dst16"), alSym("dlen"), alSym("sb")},
							},
						},
						[]any{
							alSym("dp"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 11},
								[]any{alSym("shl"), alSym("doff"), 2},
							},
						},
						[]any{
							alSym("sp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("src")}, 11}, alSym("soff")},
						},
						[]any{
							alSym("$x1"),
							46,
							[]any{
								[]any{alSym("ip2"), alSym("tidx")},
								[]any{alSym("wp2"), alSym("tw")},
								[]any{alSym("op2"), alSym("toff")},
								[]any{alSym("pp2"), alSym("params")},
							},
						},
						[]any{alSym("ran_hw"), alSym("i64"), 0},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("wasm32"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("ch"), 4},
									[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 1}, 0},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("call"),
										"rt_r4_resample_h_hw",
										alSym("dp"),
										alSym("sp"),
										alSym("ip2"),
										alSym("wp2"),
										alSym("op2"),
										alSym("pp2"),
									},
									[]any{alSym("set!"), alSym("ran_hw"), 1},
								},
							},
						},
						[]any{alSym("windows"), []any{alSym("progn")}},
						[]any{
							alSym("portable"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("ch"), 4},
									[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 4}, 0},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("call"),
										"rt_r4_resample_h_hw",
										alSym("dp"),
										alSym("sp"),
										alSym("ip2"),
										alSym("wp2"),
										alSym("op2"),
										alSym("pp2"),
									},
									[]any{alSym("set!"), alSym("ran_hw"), 1},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ran_hw"), 0},
						[]any{
							alSym("call-void"),
							"rt_w1f_resample_h_sw",
							alSym("dp"),
							alSym("sp"),
							alSym("ip2"),
							alSym("wp2"),
							alSym("op2"),
							alSym("pp2"),
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}}, []any{
		alSym("routine"),
		"rt_w1f_resample_v16_sw",
		[]any{
			[]any{alSym("dp"), alSym("i64")},
			[]any{alSym("hp"), alSym("i64")},
			[]any{alSym("hstr"), alSym("i64")},
			[]any{alSym("tidx"), alSym("i64")},
			[]any{alSym("tw"), alSym("i64")},
			[]any{alSym("desc"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x1"),
					36,
					[]any{
						[]any{alSym("k0"), alSym("desc"), 0},
						[]any{alSym("re"), alSym("desc"), 8},
						[]any{alSym("t0"), alSym("desc"), 16},
						[]any{alSym("t1"), alSym("desc"), 24},
						[]any{alSym("sy0"), alSym("desc"), 32},
						[]any{alSym("mode"), alSym("desc"), 40},
						[]any{alSym("rbias"), alSym("desc"), 48},
						[]any{alSym("sdiv"), alSym("desc"), 56},
					},
				},
				[]any{alSym("k"), alSym("i64"), alSym("k0")},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("k"), alSym("re")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sum"), alSym("i64"), 0}, []any{true, alSym("i64"), alSym("t0")}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), true, alSym("t1")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("ty"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("tidx")},
											[]any{alSym("shl"), true, 3},
										},
										alSym("sy0"),
									},
								},
								[]any{
									alSym("w"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("tw")},
										[]any{alSym("shl"), true, 3},
									},
								},
								[]any{
									alSym("hv"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("hp")},
											[]any{
												alSym("shl"),
												[]any{alSym("+"), []any{alSym("*"), alSym("ty"), alSym("hstr")}, alSym("k")},
												2,
											},
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("sum"),
								[]any{alSym("+"), alSym("sum"), []any{alSym("*"), alSym("w"), alSym("hv")}},
							},
						},
						[]any{alSym("set!"), true, []any{alSym("+"), true, 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("num"), alSym("i64"), []any{alSym("+"), alSym("sum"), alSym("rbias")}},
							[]any{
								alSym("v"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("mode"), 0},
									[]any{alSym("sar"), alSym("num"), alSym("sdiv")},
									[]any{
										alSym("if"),
										[]any{alSym("<="), alSym("num"), 0},
										0,
										[]any{alSym("udiv"), alSym("num"), alSym("sdiv")},
									},
								},
							},
							[]any{
								alSym("cl"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("v"), 0},
									0,
									[]any{alSym("if"), []any{alSym(">"), alSym("v"), 255}, 255, alSym("v")},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("dp")},
							alSym("k"),
							[]any{alSym("trunc"), alSym("i8"), alSym("cl")},
						},
					},
				},
				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w1f_resample_v16_chk",
		3,
		[]any{
			[]any{alSym("dh"), alSym("i64")},
			[]any{alSym("dw_pos"), alSym("i64")},
			[]any{alSym("sy0"), alSym("i64")},
			[]any{alSym("y0"), alSym("i64")},
			[]any{alSym("h_rows"), alSym("i64")},
			[]any{alSym("tidx"), alSym("i64")},
			[]any{alSym("tw"), alSym("i64")},
			[]any{alSym("toff"), alSym("i64")},
			[]any{alSym("min_t"), alSym("i64")},
			[]any{alSym("sb"), alSym("i64")},
		},
		alSym("dh"),
		alSym("r"),
		[]any{alSym("shl"), alSym("y0"), 3},
		[]any{alSym("shl"), []any{alSym("+"), []any{alSym("+"), alSym("y0"), alSym("r")}, 1}, 3},
		[]any{alSym("shl"), []any{alSym("+"), alSym("y0"), alSym("r")}, 3},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("ti"),
					alSym("i64"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("tidx")},
						[]any{alSym("shl"), true, 3},
					},
				},
				[]any{
					alSym("w"),
					alSym("i64"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("tw")},
						[]any{alSym("shl"), true, 3},
					},
				},
				[]any{
					alSym("aw"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("w"), 0},
						[]any{alSym("-"), 0, alSym("w")},
						alSym("w"),
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("dw_pos"), 0},
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("ti"), alSym("sy0")},
						[]any{alSym("u>="), []any{alSym("-"), alSym("ti"), alSym("sy0")}, alSym("h_rows")},
					},
				},
				[]any{alSym("ret"), -1},
			},
			[]any{alSym("if"), []any{alSym("u>"), alSym("aw"), 1048576}, []any{alSym("ret"), -1}},
			[]any{alSym("set!"), alSym("saw"), []any{alSym("+"), alSym("saw"), alSym("aw")}},
			[]any{alSym("if"), []any{alSym("u>"), alSym("saw"), 1073741824}, []any{alSym("ret"), -1}},
		},
	}}
}

// Wave 1 fd/media/u8-vec AIR routine bundle part 16.
// local
func xaAirRtW1fPart16() any {
	return []any{[]any{alSym("routine"), "rt_w1f_resample_v16", []any{
		[]any{alSym("dst"), alSym("val")},
		[]any{alSym("doff_v"), alSym("val")},
		[]any{alSym("hbuf"), alSym("val")},
		[]any{alSym("hstr_v"), alSym("val")},
		[]any{alSym("tidx"), alSym("val")},
		[]any{alSym("tw"), alSym("val")},
		[]any{alSym("toff"), alSym("val")},
		[]any{alSym("params"), alSym("val")},
		[]any{alSym("affine"), alSym("i64")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("let"), []any{
		[]any{
			alSym("$x1"),
			44,
			[]any{
				[]any{alSym("dw"), alSym("dst")},
				[]any{alSym("hw"), alSym("hbuf")},
				[]any{alSym("iw"), alSym("tidx")},
				[]any{alSym("ww"), alSym("tw")},
				[]any{alSym("ow"), alSym("toff")},
				[]any{alSym("pw"), alSym("params")},
			},
		},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, -5},
					248,
				},
				248,
			},
		},
		[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("dw")},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hw")}, -5},
					248,
				},
				184,
			},
		},
		[]any{alSym("tailcall"), "rt_err_type_val"},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{
				alSym("$x1"),
				23,
				[]any{
					[]any{alSym("iw"), 136},
					[]any{alSym("ww"), 136},
					[]any{alSym("ow"), 136},
					[]any{alSym("pw"), 136},
				},
			},
		},
		[]any{alSym("tailcall"), "rt_err_type_val"},
	}, []any{
		alSym("if"),
		[]any{
			alSym("!="),
			[]any{
				alSym("and"),
				[]any{
					alSym("or"),
					[]any{alSym("val->i64"), alSym("doff_v")},
					[]any{alSym("val->i64"), alSym("hstr_v")},
				},
				7,
			},
			0,
		},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{
		alSym("if"),
		[]any{
			alSym("!="),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pw")}, 3},
			9,
		},
		[]any{alSym("tailcall"), "rt_prim_oob_val"},
	}, []any{
		alSym("let*"),
		[]any{
			[]any{
				alSym("$x1"),
				37,
				[]any{[]any{alSym("doff"), alSym("doff_v")}, []any{alSym("hstr"), alSym("hstr_v")}},
			},
			[]any{
				alSym("$x1"),
				36,
				[]any{
					[]any{alSym("dlen"), alSym("dw"), 3},
					[]any{alSym("hlen"), alSym("hw"), 3},
					[]any{alSym("olen"), alSym("ow"), 3},
				},
			},
			[]any{alSym("pp"), alSym("i64"), []any{alSym("+"), alSym("pw"), 11}},
			[]any{
				alSym("$x1"),
				36,
				[]any{
					[]any{alSym("dst_w"), alSym("pp"), 0},
					[]any{alSym("dst_h"), alSym("pp"), 8},
					[]any{alSym("ch"), alSym("pp"), 16},
					[]any{alSym("sy0"), alSym("pp"), 24},
					[]any{alSym("y0"), alSym("pp"), 32},
					[]any{alSym("dstr"), alSym("pp"), 40},
					[]any{alSym("mode"), alSym("pp"), 48},
					[]any{alSym("rbias"), alSym("pp"), 56},
					[]any{alSym("sdiv"), alSym("pp"), 64},
				},
			},
			[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("<"), alSym("ch"), 1},
				[]any{alSym(">"), alSym("ch"), 4},
				[]any{alSym("<"), alSym("dst_w"), 0},
				[]any{alSym("<"), alSym("dst_h"), 0},
				[]any{alSym("<"), alSym("sy0"), 0},
				[]any{alSym("<"), alSym("y0"), 0},
				[]any{alSym("<"), alSym("mode"), 0},
				[]any{alSym(">"), alSym("mode"), 1},
				[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
				[]any{alSym("<"), alSym("rbias"), -536870912},
				[]any{alSym(">"), alSym("rbias"), 536870912},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("mode"), 0},
					[]any{alSym("or"), []any{alSym("<"), alSym("sdiv"), 0}, []any{alSym(">"), alSym("sdiv"), 30}},
					[]any{alSym("<"), alSym("sdiv"), 1},
				},
				[]any{
					alSym("and"),
					[]any{alSym(">"), alSym("dst_w"), 0},
					[]any{alSym("u>"), alSym("dst_w"), []any{alSym("udiv"), 268435456, alSym("ch")}},
				},
				[]any{alSym("u>="), alSym("y0"), alSym("olen")},
				[]any{
					alSym("u>"),
					alSym("dst_h"),
					[]any{alSym("-"), []any{alSym("-"), alSym("olen"), 1}, alSym("y0")},
				},
			},
			[]any{alSym("tailcall"), "rt_prim_oob_val"},
		},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("re"), alSym("i64"), []any{alSym("*"), alSym("dst_w"), alSym("ch")}}},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("hstr"), alSym("re")},
					[]any{alSym("<"), alSym("dstr"), alSym("re")},
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym(">"), alSym("dst_h"), 0}, []any{alSym(">"), alSym("dst_w"), 0}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("re"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
						[]any{
							alSym("u>"),
							[]any{alSym("-"), alSym("dst_h"), 1},
							[]any{
								alSym("udiv"),
								[]any{alSym("-"), []any{alSym("-"), alSym("dlen"), alSym("doff")}, alSym("re")},
								alSym("dstr"),
							},
						},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("h_rows"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("dst_w"), 0},
								[]any{alSym("u<"), alSym("hlen"), alSym("re")},
							},
							0,
							[]any{
								alSym("+"),
								1,
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("hstr"), 0},
									0,
									[]any{alSym("udiv"), []any{alSym("-"), alSym("hlen"), alSym("re")}, alSym("hstr")},
								},
							},
						},
					},
					[]any{
						alSym("il"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("iw")}, 3},
					},
					[]any{
						alSym("wl"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ww")}, 3},
					},
					[]any{
						alSym("min_t"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("<"), alSym("il"), alSym("wl")}, alSym("il"), alSym("wl")},
					},
					[]any{
						alSym("tot"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_w1f_resample_v16_chk",
							alSym("dst_h"),
							[]any{alSym("if"), []any{alSym(">"), alSym("dst_w"), 0}, 1, 0},
							alSym("sy0"),
							alSym("y0"),
							alSym("h_rows"),
							[]any{alSym("+"), alSym("iw"), 11},
							[]any{alSym("+"), alSym("ww"), 11},
							[]any{alSym("+"), alSym("ow"), 11},
							alSym("min_t"),
							alSym("sb"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("tot"), 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("dst_h"), 0}, []any{alSym("=="), alSym("dst_w"), 0}},
					[]any{alSym("ret"), alSym("dst")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("tot"), alSym("dst_h")},
									alSym("tot"),
									alSym("dst_h"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("m"), []any{alSym("udiv"), 72057594037927935, alSym("re")}},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", 72057594037927935},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("*"), alSym("re"), alSym("m")}, 6}},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("in_p"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("affine"), 0},
									[]any{alSym("!="), alSym("sb"), 2},
									[]any{
										alSym("=="),
										[]any{
											alSym("call"),
											"rt_w1d_vec_writable",
											[]any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5},
										},
										1,
									},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("in_p"), 0},
								alSym("dst"),
								[]any{alSym("call"), "rt_w1f_clone_u8v", alSym("dst"), alSym("dlen"), alSym("sb")},
							},
						},
						[]any{
							alSym("dp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 11}, alSym("doff")},
						},
						[]any{
							alSym("$x1"),
							46,
							[]any{
								[]any{alSym("hp"), alSym("hbuf")},
								[]any{alSym("ip2"), alSym("tidx")},
								[]any{alSym("wp2"), alSym("tw")},
								[]any{alSym("op2"), alSym("toff")},
							},
						},
						[]any{alSym("desc"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 64}}},
						[]any{alSym("use_hw"), alSym("i64"), 0},
						[]any{alSym("r"), alSym("i64"), 0},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("wasm32"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("re"), 4},
									[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 1}, 0},
								},
								[]any{alSym("set!"), alSym("use_hw"), 1},
							},
						},
						[]any{alSym("windows"), []any{alSym("progn")}},
						[]any{
							alSym("portable"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("re"), 4},
									[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_w1f_media_hw_flags"}, 4}, 0},
								},
								[]any{alSym("set!"), alSym("use_hw"), 1},
							},
						},
					},
					[]any{
						alSym("$x1"),
						38,
						[]any{
							[]any{alSym("desc"), 32, alSym("sy0")},
							[]any{alSym("desc"), 40, alSym("mode")},
							[]any{alSym("desc"), 48, alSym("rbias")},
							[]any{alSym("desc"), 56, alSym("sdiv")},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("r"), alSym("dst_h")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("t0"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("op2")},
										[]any{alSym("shl"), []any{alSym("+"), alSym("y0"), alSym("r")}, 3},
									},
								},
								[]any{
									alSym("t1"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("op2")},
										[]any{alSym("shl"), []any{alSym("+"), []any{alSym("+"), alSym("y0"), alSym("r")}, 1}, 3},
									},
								},
								[]any{
									alSym("rdp"),
									alSym("i64"),
									[]any{alSym("+"), alSym("dp"), []any{alSym("*"), alSym("r"), alSym("dstr")}},
								},
								[]any{alSym("done"), alSym("i64"), 0},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("desc")}, 16, alSym("t0")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("desc")}, 24, alSym("t1")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("use_hw"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("done"), []any{alSym("and"), alSym("re"), -4}},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("desc")}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("desc")}, 8, alSym("done")},
									[]any{
										alSym("call"),
										"rt_r4_resample_v16_hw",
										alSym("rdp"),
										alSym("hp"),
										alSym("hstr"),
										alSym("ip2"),
										alSym("wp2"),
										alSym("desc"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("done"), alSym("re")},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("desc")}, 0, alSym("done")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("desc")}, 8, alSym("re")},
									[]any{
										alSym("call-void"),
										"rt_w1f_resample_v16_sw",
										alSym("rdp"),
										alSym("hp"),
										alSym("hstr"),
										alSym("ip2"),
										alSym("wp2"),
										alSym("desc"),
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), 1}},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}}}, []any{
		alSym("routine"),
		"rt_r4_byte_op_hw",
		[]any{
			[]any{alSym("op"), alSym("i64")},
			[]any{alSym("dst"), alSym("i64")},
			[]any{alSym("a"), alSym("i64")},
			[]any{alSym("b"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
			[]any{alSym("mode"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("attrs"),
			alSym("noguard"),
			alSym("noinline"),
			alSym("x64-hw-leaf"),
			alSym("a64-media-hw"),
		},
		[]any{alSym("ret"), 0},
	}, []any{
		alSym("routine"),
		"rt_r4_swizzle4_hw",
		[]any{
			[]any{alSym("dst"), alSym("i64")},
			[]any{alSym("src"), alSym("i64")},
			[]any{alSym("perm"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
			[]any{alSym("mode"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("attrs"),
			alSym("noguard"),
			alSym("noinline"),
			alSym("x64-hw-leaf"),
			alSym("a64-media-hw"),
		},
		[]any{alSym("ret"), 0},
	}, []any{
		alSym("routine"),
		"rt_r4_deinterleave_hw",
		[]any{
			[]any{alSym("dst"), alSym("i64")},
			[]any{alSym("dstr"), alSym("i64")},
			[]any{alSym("src"), alSym("i64")},
			[]any{alSym("ch"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
			[]any{alSym("mode"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("attrs"),
			alSym("noguard"),
			alSym("noinline"),
			alSym("x64-hw-leaf"),
			alSym("a64-media-hw"),
		},
		[]any{alSym("ret"), 0},
	}, []any{
		alSym("routine"),
		"rt_r4_interleave_hw",
		[]any{
			[]any{alSym("dst"), alSym("i64")},
			[]any{alSym("src"), alSym("i64")},
			[]any{alSym("sstr"), alSym("i64")},
			[]any{alSym("ch"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
			[]any{alSym("mode"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("attrs"),
			alSym("noguard"),
			alSym("noinline"),
			alSym("x64-hw-leaf"),
			alSym("a64-media-hw"),
		},
		[]any{alSym("ret"), 0},
	}, []any{
		alSym("routine"),
		"rt_r4_macc_u8_hw",
		[]any{
			[]any{alSym("dst"), alSym("i64")},
			[]any{alSym("ptrs"), alSym("i64")},
			[]any{alSym("spec"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
			[]any{alSym("mode"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("attrs"),
			alSym("noguard"),
			alSym("noinline"),
			alSym("x64-hw-leaf"),
			alSym("a64-media-hw"),
		},
		[]any{alSym("ret"), 0},
	}, []any{
		alSym("routine"),
		"rt_r4_resample_h_hw",
		[]any{
			[]any{alSym("dst16"), alSym("i64")},
			[]any{alSym("src"), alSym("i64")},
			[]any{alSym("tidx"), alSym("i64")},
			[]any{alSym("tw"), alSym("i64")},
			[]any{alSym("toff"), alSym("i64")},
			[]any{alSym("params"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("attrs"),
			alSym("noguard"),
			alSym("noinline"),
			alSym("x64-hw-leaf"),
			alSym("a64-media-hw"),
		},
		[]any{alSym("ret"), 0},
	}, []any{
		alSym("routine"),
		"rt_r4_resample_v16_hw",
		[]any{
			[]any{alSym("dst"), alSym("i64")},
			[]any{alSym("hbuf"), alSym("i64")},
			[]any{alSym("hstr"), alSym("i64")},
			[]any{alSym("tidx"), alSym("i64")},
			[]any{alSym("tw"), alSym("i64")},
			[]any{alSym("desc"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("attrs"),
			alSym("noguard"),
			alSym("noinline"),
			alSym("x64-hw-leaf"),
			alSym("a64-media-hw"),
		},
		[]any{alSym("ret"), 0},
	}, []any{
		alSym("routine"),
		"rt_w1f_u8_deinterleave_sw",
		[]any{
			[]any{alSym("dp"), alSym("i64")},
			[]any{alSym("dstr"), alSym("i64")},
			[]any{alSym("sp"), alSym("i64")},
			[]any{alSym("ch"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("i"), alSym("i64"), 0}},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("cnt")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("c"), alSym("i64"), 0},
						[]any{
							alSym("sb"),
							alSym("i64"),
							[]any{alSym("+"), alSym("sp"), []any{alSym("*"), alSym("i"), alSym("ch")}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("c"), alSym("ch")},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("dp"), []any{alSym("*"), alSym("c"), alSym("dstr")}},
							},
							alSym("i"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sb")}, alSym("c")},
						},
						[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
					},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w1f_u8_interleave_sw",
		[]any{
			[]any{alSym("dp"), alSym("i64")},
			[]any{alSym("sp"), alSym("i64")},
			[]any{alSym("sstr"), alSym("i64")},
			[]any{alSym("ch"), alSym("i64")},
			[]any{alSym("cnt"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("i"), alSym("i64"), 0}},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("cnt")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("c"), alSym("i64"), 0},
						[]any{
							alSym("db"),
							alSym("i64"),
							[]any{alSym("+"), alSym("dp"), []any{alSym("*"), alSym("i"), alSym("ch")}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("c"), alSym("ch")},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("db")},
							alSym("c"),
							[]any{
								alSym("load"),
								alSym("i8"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), alSym("sp"), []any{alSym("*"), alSym("c"), alSym("sstr")}},
								},
								alSym("i"),
							},
						},
						[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
					},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
		},
	}, []any{alSym("routine"), "rt_b_u8_vec_byte_op", 4, 0}, []any{alSym("routine"), "rt_fbip_u8_vec_byte_op", 4, 1}, []any{alSym("routine"), "rt_b_u8_vec_lut256", 5, alSym("lut"), "rt_w1f_u8_lut256", 0}, []any{alSym("routine"), "rt_fbip_u8_vec_lut256", 5, alSym("lut"), "rt_w1f_u8_lut256", 1}, []any{alSym("routine"), "rt_b_u8_vec_swizzle4", 5, alSym("perm"), "rt_w1f_u8_swizzle4", 0}, []any{alSym("routine"), "rt_fbip_u8_vec_swizzle4", 5, alSym("perm"), "rt_w1f_u8_swizzle4", 1}, []any{
		alSym("routine"),
		"rt_b_u8_vec_deinterleave",
		6,
		alSym("dstr"),
		alSym("src"),
		alSym("soff"),
		"rt_w1f_u8_deinterleave",
		0,
	}, []any{
		alSym("routine"),
		"rt_fbip_u8_vec_deinterleave",
		6,
		alSym("dstr"),
		alSym("src"),
		alSym("soff"),
		"rt_w1f_u8_deinterleave",
		1,
	}, []any{
		alSym("routine"),
		"rt_b_u8_vec_interleave",
		6,
		alSym("src"),
		alSym("soff"),
		alSym("sstr"),
		"rt_w1f_u8_interleave",
		0,
	}, []any{
		alSym("routine"),
		"rt_fbip_u8_vec_interleave",
		6,
		alSym("src"),
		alSym("soff"),
		alSym("sstr"),
		"rt_w1f_u8_interleave",
		1,
	}, []any{alSym("routine"), "rt_b_u8_vec_macc_u8", 7, 0}, []any{alSym("routine"), "rt_fbip_u8_vec_macc_u8", 7, 1}, []any{
		alSym("routine"),
		"rt_b_u8_vec_resample_h",
		8,
		alSym("dst16"),
		alSym("src"),
		alSym("soff"),
		"rt_w1f_resample_h",
		0,
	}, []any{
		alSym("routine"),
		"rt_fbip_u8_vec_resample_h",
		8,
		alSym("dst16"),
		alSym("src"),
		alSym("soff"),
		"rt_w1f_resample_h",
		1,
	}, []any{
		alSym("routine"),
		"rt_b_u8_vec_resample_v16",
		8,
		alSym("dst"),
		alSym("hbuf"),
		alSym("hstr"),
		"rt_w1f_resample_v16",
		0,
	}, []any{
		alSym("routine"),
		"rt_fbip_u8_vec_resample_v16",
		8,
		alSym("dst"),
		alSym("hbuf"),
		alSym("hstr"),
		"rt_w1f_resample_v16",
		1,
	}}
}

// Expand a single `w1_fd` routine item `it` on demand using `tmpls` (called by `'w1f` lazy tag expansion).
func xaAirRtW1fExpandOne(it any, tmpls any) any {
	r := func() any {
		if alEq(nth(3, it), alSym("->")) {
			return it
		} else {
			e := xaAirRtW1fFind(nth(2, it), tmpls)
			return alHead(xaAirRtSubRows(nth(2, e), nth(1, e), []any{alCons(nth(1, it), alTail(alTail(alTail(it))))}, nil))
		}
	}()
	return xaAirRtW1fWalk(r, nil, nil, tmpls)
}

// Public accessor returning the combined `w1_fd` template table for on-demand `'w1f` lazy expansion.
func xaAirRtW1fTmpls() any {
	return xaAppendFast(xaAirRtW1fTmpls1(), xaAirRtW1fTmpls2())
}

// Zero-body-walk lazy wrapper for `w1_fd` part lists: verbatim `(routine ... -> ...)` headers are wrapped with
// `(xa-lazy-rt w1f it)` without walking bodies; template-headed items expand only their 1-line routine header.
// local
func xaAirRtW1fLazyExpand(parts any, items any, tmpls any, acc any) any {
	if (!(items == nil)) {
		it := alHead(items)
		r := func() any {
			if alEq(nth(3, it), alSym("->")) {
				r5 := alTail(alTail(alTail(alTail(alTail(it)))))
				at := func() any { if (pairp(r5) && pairp(alHead(r5)) && alEq(alHead(alHead(r5)), alSym("attrs"))) { return alHead(r5) }; return nil }()
				ltag := []any{alSym("xa-lazy-rt"), alSym("w1f"), it}
				if (at == nil) {
					return []any{alSym("routine"), nth(1, it), nth(2, it), alSym("->"), nth(4, it), ltag}
				} else {
					return []any{alSym("routine"), nth(1, it), nth(2, it), alSym("->"), nth(4, it), at, ltag}
				}
			} else {
				return xaAirRtW1fExpandOne(it, tmpls)
			}
		}()
		return xaAirRtW1fLazyExpand(parts, alTail(items), tmpls, alCons(r, acc))
	} else if (parts == nil) {
		return reverse(acc)
	} else {
		return xaAirRtW1fLazyExpand(alTail(parts), alHead(parts), tmpls, acc)
	}
}

// Returns the 16 `w1_fd` part lists in canonical order.
// local
func xaAirRtW1fParts() any {
	return []any{
		xaAirRtW1fPart01(),
		xaAirRtW1fPart02(),
		xaAirRtW1fPart03(),
		xaAirRtW1fPart04(),
		xaAirRtW1fPart05(),
		xaAirRtW1fPart06(),
		xaAirRtW1fPart07(),
		xaAirRtW1fPart08(),
		xaAirRtW1fPart09(),
		xaAirRtW1fPart10(),
		xaAirRtW1fPart11(),
		xaAirRtW1fPart12(),
		xaAirRtW1fPart13(),
		xaAirRtW1fPart14(),
		xaAirRtW1fPart15(),
		xaAirRtW1fPart16(),
	}
}

// Assembles all fd I/O, CRC32C, IEEE CRC-32, Adler-32, u8-vec word/copy/fill, and R4 byte-lane routines into one flat list.
func xaAirRtW1fRoutines() any {
	tmpls := xaAirRtW1fTmpls()
	return xaAppendFast(xaAirRtW1fExpand(xaAirRtW1fParts(), nil, tmpls, nil), xaAirRtW1r5Routines())
}

// Lazy variant keeping verbatim `w1_fd` routine bodies unwalked until actually reachable.
func xaAirRtW1fRoutinesLazy() any {
	tmpls := xaAirRtW1fTmpls()
	return xaAppendFast(xaAirRtW1fLazyExpand(xaAirRtW1fParts(), nil, tmpls, nil), xaAirRtW1r5Routines())
}

