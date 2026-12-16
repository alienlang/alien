// [Alien pure view (go) | 83 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Returns the Ryu compressed 128-bit positive power-of-5 base table (26 u64 words) for f64 formatting.
func xaAirRtW1nRyuBspList() any {
	return []any{
		0,
		1152921504606846976,
		0,
		1490116119384765625,
		1032610780636961552,
		1925929944387235853,
		7910200175544436838,
		1244603055572228341,
		alBigInt("16941905809032713930"),
		1608611746708759036,
		alBigInt("13024893955298202172"),
		2079081953128979843,
		6607496772837067824,
		1343575221513417750,
		alBigInt("17332926989895652603"),
		1736530273035216783,
		alBigInt("13037379183483547984"),
		2244412773384604712,
		1605989338741628675,
		1450417759929778918,
		alBigInt("9630225068416591280"),
		1874621017369538693,
		665883850346957067,
		1211445438634777304,
		alBigInt("14931890668723713708"),
		1565756531257009982,
	}
}

// Returns the Ryu compressed 128-bit inverse power-of-5 base table (30 u64 words) for f64 formatting.
func xaAirRtW1nRyuBinvList() any {
	return []any{
		1,
		2305843009213693952,
		5955668970331000884,
		1784059615882449851,
		8982663654677661702,
		1380349269358112757,
		7286864317269821294,
		2135987035920910082,
		7005857020398200553,
		1652639921975621497,
		alBigInt("17965325103354776697"),
		1278668206209430417,
		8928596168509315048,
		1978643211784836272,
		alBigInt("10075671573058298858"),
		1530901034580419511,
		597001226353042382,
		1184477304306571148,
		1527430471115325346,
		1832889850782397517,
		alBigInt("12533209867169019542"),
		1418129833677084982,
		5577825024675947042,
		2194449627517475473,
		alBigInt("11006974540203867551"),
		1697873161311732311,
		alBigInt("10313493231639821582"),
		1313665730009899186,
		alBigInt("12701016819766672773"),
		2032799256770390445,
	}
}

// Returns the Ryu carry/correction words used to reconstruct full-precision positive power-of-5 factors.
func xaAirRtW1nRyuCspList() any {
	return []any{
		0,
		0,
		6442779239488946176,
		6220972010396472661,
		4635703820235900164,
		4922510535042617669,
		4611756388334785872,
		6149196236022088768,
		4617668810500292677,
		5854773340573897045,
		261,
	}
}

// Returns the Ryu carry/correction words used to reconstruct full-precision inverse power-of-5 factors.
func xaAirRtW1nRyuCinvList() any {
	return []any{
		289731507291178324,
		18018882724040704,
		4689748411610628096,
		281767034487892,
		4899916674825715712,
		6148821228368249936,
		4611756388537161044,
		286972551626753,
		384307163839943697,
		4612811919680673024,
		84148496,
	}
}

// Generates exact 64-bit powers of 5 (5^0..5^(n-1)) for Ryu scaling and Eisel-Lemire decimal parsing.
func xaAirRtW1nP5ListLoop(n any, cur any, acc any) any {
	if (n <= 0) {
		return reverse(acc)
	} else {
		return xaAirRtW1nP5ListLoop((n - 1), (cur * 5), alCons(cur, acc))
	}
}

// Cache the first 64 exact Ryu factors per direction. e is the leading power of two in 5^q.
// Larger exponents still use the compact tables; both paths return the same 125-bit factor.
func xaAirRtW1nRyuHot(q any, p any, e any, inv any, acc any) any {
	if (q >= 64) {
		return reverse(acc)
	} else {
		v := func() any { if alTruthy(inv) { return (alDiv((e * alBigInt("42535295865117307932921825928971026432")), p) + 1) }; return alDiv((p * alBigInt("21267647932558653966460912964485513216")), e) }()
		u := alBigInt("18446744073709551616")
		next := (p * 5)
		e4 := (e * 4)
		return xaAirRtW1nRyuHot(
			(q + 1),
			next,
			func() any { if (next >= (e4 * 2)) { return (e4 * 2) }; return e4 }(),
			inv,
			alCons(alDiv(v, u), alCons(alMod(v, u), acc)),
		)
	}
}

// Multiplicative-inverse divisibility pairs for 5^p, p = 0..23: (inv(5)^p mod 2^64, floor((2^64 - 1) / 5^p)). A u64 v is
// a multiple of 5^p exactly when (v * inv) mod 2^64 <= the bound, the O(1) form of Ryu's 5^q trailing-zero loops.
func xaAirRtW1nP5divList(p any, inv any, p5 any, acc any) any {
	if (p > 23) {
		return reverse(acc)
	} else {
		return xaAirRtW1nP5divList(
			(p + 1),
			alMod((inv * alBigInt("14757395258967641293")), alBigInt("18446744073709551616")),
			(p5 * 5),
			alCons(alDiv(alBigInt("18446744073709551615"), p5), alCons(inv, acc)),
		)
	}
}

// Returns IEEE-754 bit patterns for exact f64 powers of 10 (10^0..10^22) for fast float conversion.
func xaAirRtW1nF64Pow10List() any {
	return []any{
		4607182418800017408,
		4621819117588971520,
		4636737291354636288,
		4652007308841189376,
		4666723172467343360,
		4681608360884174848,
		4696837146684686336,
		4711630319722168320,
		4726483295884279808,
		4741671816366391296,
		4756540486875873280,
		4771362005757984768,
		4786511204640096256,
		4801453603149578240,
		4816244402031689728,
		4831355200913801216,
		4846369599423283200,
		4861130398305394688,
		4876203697187506176,
		4891288408196988160,
		4906019910204099648,
		4921056587992461136,
		4936209963552724370,
	}
}

// Returns the 20 unsigned 64-bit powers of ten (10^0..10^19) emitted into `rt_d_ryu_pow10_u64`: Ryu digit counts,
// fraction splits and the floor(log10) of any u64 interval width index it directly.
func xaAirRtW1nPow10U64List() any {
	return []any{
		1,
		10,
		100,
		1000,
		10000,
		100000,
		1000000,
		10000000,
		100000000,
		1000000000,
		10000000000,
		100000000000,
		1000000000000,
		10000000000000,
		100000000000000,
		1000000000000000,
		10000000000000000,
		100000000000000000,
		1000000000000000000,
		alBigInt("10000000000000000000"),
	}
}

// Builds the raw byte table of 100 pre-allocated 24-byte Alien string heap objects ("0".."99")
// so rt_b_number_to_string returns static immutable strings with zero nursery allocation for 0..99.
func xaAirRtW1nI100StrsRev(n any, acc any) any {
	if (n < 0) {
		return acc
	} else {
		two := (n >= 10)
		q := func() any { if alTruthy(two) { return alDiv(n, 10) }; return 0 }()
		b0 := (func() any { if alTruthy(two) { return q }; return n }() + 48)
		b1 := func() any { if alTruthy(two) { return ((n - (q * 10)) + 48) }; return 0 }()
		slen := func() any { if alTruthy(two) { return 2 }; return 1 }()
		__th_1 := acc
		__th_2 := alCons(0, __th_1)
		__th_3 := alCons(0, __th_2)
		__th_4 := alCons(0, __th_3)
		__th_5 := alCons(0, __th_4)
		__th_6 := alCons(0, __th_5)
		__th_7 := alCons(0, __th_6)
		__th_8 := alCons(b1, __th_7)
		__th_9 := alCons(b0, __th_8)
		__th_10 := alCons(0, __th_9)
		__th_11 := alCons(0, __th_10)
		__th_12 := alCons(0, __th_11)
		__th_13 := alCons(0, __th_12)
		__th_14 := alCons(0, __th_13)
		__th_15 := alCons(0, __th_14)
		__th_16 := alCons(0, __th_15)
		__th_17 := alCons(slen, __th_16)
		__th_18 := alCons(0, __th_17)
		__th_19 := alCons(0, __th_18)
		__th_20 := alCons(0, __th_19)
		__th_21 := alCons(0, __th_20)
		__th_22 := alCons(0, __th_21)
		__th_23 := alCons(0, __th_22)
		__th_24 := alCons(24, __th_23)
		__th_25 := alCons(16, __th_24)
		return xaAirRtW1nI100StrsRev((n - 1), __th_25)
	}
}

// Public export returning Wave 1 Numerics static (data ...) forms: special-float/error strings,
// cached 0..99 string table, 2-digit decimal pair table, exact f64 powers of 10, and compressed Ryu tables.
func xaAirRtW1nData() any {
	return []any{
		[]any{
			alSym("data"),
			"rt_d_msg_f64_int",
			"string",
			"f64->int: value is NaN, infinite, or outside the 64-bit integer range\n",
		},
		[]any{
			alSym("data"),
			"rt_d_msg_bits_f64",
			"string",
			"bits->f64 expects an integer from 0 to 18446744073709551615\n",
		},
		[]any{alSym("data"), "rt_d_nan", "string", "nan"},
		[]any{alSym("data"), "rt_d_inf", "string", "inf"},
		[]any{alSym("data"), "rt_d_neg_inf", "string", "-inf"},
		[]any{alSym("data"), "rt_d_pos_zero", "string", "0.0"},
		[]any{alSym("data"), "rt_d_neg_zero", "string", "-0.0"},
		[]any{alSym("data"), "rt_d_zero_str", "string", "0"},
		[]any{alSym("data"), "rt_d_w1n_sb_mem", "string", "Sandbox memory limit exceeded"},
		[]any{
			alSym("data"),
			"rt_d_digits100",
			"string",
			"00010203040506070809101112131415161718192021222324252627282930313233343536373839404142434445464748495051525354555657585960616263646566676869707172737475767778798081828384858687888990919293949596979899",
		},
		[]any{alSym("data"), "rt_d_w1n_i100_strs", "raw", xaAirRtW1nI100StrsRev(99, nil)},
		[]any{
			alSym("data"),
			"rt_d_f64_pow10",
			"raw",
			xaAirRtPalU64sBytes(xaAirRtW1nF64Pow10List(), nil),
		},
		[]any{
			alSym("data"),
			"rt_d_w1n_ryu_hot_pos",
			"raw",
			xaAirRtPalU64sBytes(xaAirRtW1nRyuHot(0, 1, 1, nil, nil), nil),
		},
		[]any{
			alSym("data"),
			"rt_d_w1n_ryu_hot_inv",
			"raw",
			xaAirRtPalU64sBytes(xaAirRtW1nRyuHot(0, 1, 1, true, nil), nil),
		},
		[]any{
			alSym("data"),
			"rt_d_ryu_pow10_u64",
			"raw",
			xaAirRtPalU64sBytes(xaAirRtW1nPow10U64List(), nil),
		},
		[]any{
			alSym("data"),
			"rt_d_w1n_p5div",
			"raw",
			xaAirRtPalU64sBytes(xaAirRtW1nP5divList(0, 1, 1, nil), nil),
		},
		[]any{
			alSym("data"),
			"rt_d_ryu_p5",
			"raw",
			xaAirRtPalU64sBytes(xaAirRtW1nP5ListLoop(26, 1, nil), nil),
		},
		[]any{alSym("data"), "rt_d_ryu_bsp", "raw", xaAirRtPalU64sBytes(xaAirRtW1nRyuBspList(), nil)},
		[]any{alSym("data"), "rt_d_ryu_binv", "raw", xaAirRtPalU64sBytes(xaAirRtW1nRyuBinvList(), nil)},
		[]any{alSym("data"), "rt_d_ryu_csp", "raw", xaAirRtPalU64sBytes(xaAirRtW1nRyuCspList(), nil)},
		[]any{alSym("data"), "rt_d_ryu_cinv", "raw", xaAirRtPalU64sBytes(xaAirRtW1nRyuCinvList(), nil)},
	}
}

// Scan a bounded byte span once (with 8-byte SWAR chunks for long fixnums). A non-fixnum result encodes the first digit's offset and the minus flag.
func xaAirRtW1nParseFixnumFastRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1n_parse_fixnum_fast",
		[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("if"), []any{alSym("<="), alSym("n"), 0}, []any{alSym("ret"), 0}},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("buf"), alSym("n")}},
				[]any{alSym("p"), alSym("i64"), alSym("buf")},
				[]any{
					alSym("c"),
					alSym("i64"),
					[]any{
						alSym("zext"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
					},
				},
				[]any{alSym("mask"), alSym("i64"), 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u<="), alSym("c"), 32},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("p"), alSym("end")},
					[]any{
						alSym("set!"),
						alSym("c"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
						},
					},
					[]any{alSym("if"), []any{alSym("u>"), alSym("c"), 32}, []any{alSym("break")}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("c"), 32},
							[]any{alSym("!="), alSym("c"), 10},
							[]any{alSym("!="), alSym("c"), 9},
							[]any{alSym("!="), alSym("c"), 13},
						},
						[]any{alSym("break")},
					},
					[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
				},
			},
			[]any{alSym("if"), []any{alSym("u>="), alSym("p"), alSym("end")}, []any{alSym("ret"), 0}},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("c"), 45},
				[]any{
					alSym("progn"),
					[]any{alSym("set!"), alSym("mask"), -1},
					[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("c"), 43},
					[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("-"), alSym("end"), alSym("p")}, 18},
				[]any{
					alSym("ret"),
					[]any{
						alSym("or"),
						[]any{alSym("shl"), []any{alSym("-"), alSym("p"), alSym("buf")}, 2},
						[]any{alSym("select"), []any{alSym("=="), alSym("mask"), 0}, 1, 3},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("acc"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("u<="), []any{alSym("+"), alSym("p"), 8}, alSym("end")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v0"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
									3472328296227680304,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{alSym("or"), alSym("v0"), []any{alSym("+"), alSym("v0"), 434041037028460038}},
									-1085102592571150096,
								},
								0,
							},
							[]any{alSym("break")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("v1"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{alSym("shr"), []any{alSym("*"), alSym("v0"), 2561}, 8},
										71777214294589695,
									},
								},
								[]any{
									alSym("v2"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{alSym("shr"), []any{alSym("*"), alSym("v1"), 6553601}, 16},
										281470681808895,
									},
								},
								[]any{
									alSym("d8"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("*"), alSym("v2"), 42949672960001}, 32},
								},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{alSym("+"), []any{alSym("*"), alSym("acc"), 100000000}, alSym("d8")},
							},
							[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 8}},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("p"), alSym("end")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("d"),
								alSym("i64"),
								[]any{
									alSym("-"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
									},
									48,
								},
							},
						},
						[]any{alSym("if"), []any{alSym("u>"), alSym("d"), 9}, []any{alSym("break")}},
						[]any{
							alSym("set!"),
							alSym("acc"),
							[]any{alSym("+"), []any{alSym("*"), alSym("acc"), 10}, alSym("d")},
						},
						[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("shl"),
						[]any{alSym("-"), []any{alSym("xor"), alSym("acc"), alSym("mask")}, alSym("mask")},
						3,
					},
				},
			},
		},
	}
}

// Typed Alien-S decimal exponent scanner leaf (`(slice u8) pos -> i64`, `noguard`, checked `at` proven in bounds).
// Shared by `rt_el_scan` and `rt_f64_parse_exact`; parses `e`/`E`, optional sign, and digits clamped once `e_val > 10^14`.
func xaAirRtW1nScanDecExpRoutine() any {
	return xaAirRtSExpand(
		[]any{
			alSym("def"),
			alSym("rt_w1n_scan_dec_exp"),
			[]any{[]any{alSym("s"), []any{alSym("slice"), alSym("u8")}}, []any{alSym("pos"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("n"), alSym("i64"), []any{alSym("len"), alSym("s")}},
					[]any{alSym("i"), alSym("i64"), alSym("pos")},
					[]any{alSym("e_val"), alSym("i64"), 0},
					[]any{alSym("e_neg"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
					[]any{alSym("return"), 0},
				},
				[]any{
					alSym("let*"),
					[]any{[]any{alSym("ce"), alSym("i64"), []any{alSym("at"), alSym("s"), alSym("i")}}},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("ce"), 101}, []any{alSym("!="), alSym("ce"), 69}},
						[]any{alSym("return"), 0},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{[]any{alSym("ce1"), alSym("i64"), []any{alSym("at"), alSym("s"), alSym("i")}}},
							[]any{
								alSym("if"),
								[]any{alSym("="), alSym("ce1"), 45},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("e_neg"), 1},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("="), alSym("ce1"), 43},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("d"),
									alSym("i64"),
									[]any{alSym("-"), []any{alSym("at"), alSym("s"), alSym("i")}, 48},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("d"), 9},
								[]any{
									alSym("return"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("e_neg"), 0},
										[]any{alSym("-"), 0, alSym("e_val")},
										alSym("e_val"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("e_val"), 100000000000000},
								[]any{
									alSym("set!"),
									alSym("e_val"),
									[]any{alSym("+"), []any{alSym("*"), alSym("e_val"), 10}, alSym("d")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("return"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("e_neg"), 0},
							[]any{alSym("-"), 0, alSym("e_val")},
							alSym("e_val"),
						},
					},
				},
			},
		},
	)
}

// Alien-S let* bindings converting r (< 10^8) into its eight ASCII digits as the i64 `out`, first digit in the low byte,
// with no table loads: 4+4 digits into 32-bit lanes, 2+2 into 16-bit lanes, then tens/ones bytes plus '0'. Lane
// products stay below their lane width, so no carry crosses lanes.
func xaAirRtW1nSwar8Binds(r any, out any) any {
	return []any{
		[]any{alSym("sw_h"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), r, 109951163}, 40}},
		[]any{
			alSym("sw_v"),
			alSym("i64"),
			[]any{
				alSym("or"),
				alSym("sw_h"),
				[]any{alSym("shl"), []any{alSym("-"), r, []any{alSym("*"), alSym("sw_h"), 10000}}, 32},
			},
		},
		[]any{
			alSym("sw_t"),
			alSym("i64"),
			[]any{
				alSym("and"),
				[]any{alSym("shr"), []any{alSym("*"), alSym("sw_v"), 10486}, 20},
				545460846719,
			},
		},
		[]any{
			alSym("sw_w"),
			alSym("i64"),
			[]any{
				alSym("+"),
				[]any{alSym("shl"), alSym("sw_v"), 16},
				[]any{alSym("*"), alSym("sw_t"), -6553599},
			},
		},
		[]any{
			alSym("sw_d"),
			alSym("i64"),
			[]any{
				alSym("and"),
				[]any{alSym("shr"), []any{alSym("*"), alSym("sw_w"), 103}, 10},
				4222189076152335,
			},
		},
		[]any{
			out,
			alSym("i64"),
			[]any{
				alSym("+"),
				[]any{
					alSym("+"),
					[]any{alSym("shl"), alSym("sw_w"), 8},
					[]any{alSym("*"), alSym("sw_d"), -2559},
				},
				3472328296227680304,
			},
		},
	}
}

// Alien-S expression for exact decimal digit count (`1..8`) of `x` (`0 <= x < 10^8`) in 3 comparisons.
func xaAirRtW1nDlen8(x any) any {
	return []any{
		alSym("if"),
		[]any{alSym("u<"), x, 10000},
		[]any{
			alSym("if"),
			[]any{alSym("u<"), x, 100},
			[]any{alSym("if"), []any{alSym("u<"), x, 10}, 1, 2},
			[]any{alSym("if"), []any{alSym("u<"), x, 1000}, 3, 4},
		},
		[]any{
			alSym("if"),
			[]any{alSym("u<"), x, 1000000},
			[]any{alSym("if"), []any{alSym("u<"), x, 100000}, 5, 6},
			[]any{alSym("if"), []any{alSym("u<"), x, 10000000}, 7, 8},
		},
	}
}

// Alien-S statement storing exact `d` (`1..8`) decimal digits of `x` (`0 <= x < 10^8`) at `dst[0..d)` via SWAR8.
func xaAirRtW1nPutD8(dst any, x any, d any) any {
	return []any{
		alSym("if"),
		[]any{alSym("=="), d, 1},
		[]any{
			alSym("store"),
			alSym("i8"),
			dst,
			0,
			[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), x, 48}},
		},
		[]any{
			alSym("let*"),
			append(
				xaAirRtW1nSwar8Binds(x, alSym("sw_o")),
				[]any{
					[]any{
						alSym("sw_r"),
						alSym("i64"),
						[]any{alSym("shr"), alSym("sw_o"), []any{alSym("shl"), []any{alSym("-"), 8, d}, 3}},
					},
				},
			),
			[]any{
				alSym("if"),
				[]any{alSym("=="), d, 8},
				[]any{alSym("store"), alSym("i64"), dst, 0, alSym("sw_r")},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), d, 4},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sh4"), alSym("i64"), []any{alSym("shl"), []any{alSym("-"), d, 4}, 3}}},
						[]any{alSym("store"), alSym("i32"), dst, 0, []any{alSym("trunc"), alSym("i32"), alSym("sw_r")}},
						[]any{
							alSym("store"),
							alSym("i32"),
							dst,
							[]any{alSym("-"), d, 4},
							[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("sw_r"), alSym("sh4")}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sh2"), alSym("i64"), []any{alSym("shl"), []any{alSym("-"), d, 2}, 3}}},
						[]any{alSym("store"), alSym("i16"), dst, 0, []any{alSym("trunc"), alSym("i16"), alSym("sw_r")}},
						[]any{
							alSym("store"),
							alSym("i16"),
							dst,
							[]any{alSym("-"), d, 2},
							[]any{alSym("trunc"), alSym("i16"), []any{alSym("shr"), alSym("sw_r"), alSym("sh2")}},
						},
					},
				},
			},
		},
	}
}

// Zip template keys and values into a (key . val) alist for xa-air-rt-pal-ffi-sub (fail-closed on arity mismatch).
// local
func xaAirRtW1nZip(keys any, vals any, acc any) any {
	if ((keys == nil) && (vals == nil)) {
		return reverse(acc)
	} else if ((keys == nil) || (vals == nil)) {
		panic("xa-air-rt-w1n-zip: arity mismatch")
	} else {
		return xaAirRtW1nZip(alTail(keys), alTail(vals), alCons(alCons(alHead(keys), alHead(vals)), acc))
	}
}

// Populate an O(1) hash map from a numeric template alist.
// local
func xaAirRtW1nFillNmap(tbl any, m any) any {
	if (tbl == nil) {
		return m
	} else {
		e := alHead(tbl)
		return xaAirRtW1nFillNmap(alTail(tbl), alPut(m, alHead(e), alTail(e)))
	}
}

// Look up an integer template id in the O(1) numeric template map (fail-closed on unknown id).
// local
func xaAirRtW1nNumLookup(tid any, nmap any) any {
	e := alGet(nmap, tid)
	if (e == nil) {
		panic("xa-air-rt-w1n: unknown numeric template")
	} else {
		return e
	}
}

// Populate a hash map from the symbol shorthand table plus built-in $x0..$x16 tags (O(1) lookup).
// local
func xaAirRtW1nFillSmap(tbl any, m any) any {
	if (tbl == nil) {
		return m
	} else {
		e := alHead(tbl)
		return xaAirRtW1nFillSmap(alTail(tbl), alPut(m, alHead(e), alTail(e)))
	}
}

// Build the combined O(1) symbol dispatch map (built-in $x* -> fixnum tag, stbl -> (keys body)).
// local
func xaAirRtW1nMakeSmap(stbl any) any {
	return xaAirRtW1nFillSmap(
		stbl,
		alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(map[any]any{}, alSym("$x0"), 0), alSym("$x1"), 1), alSym("$x2"), 2), alSym("$x3"), 3), alSym("$x7"), 7), alSym("$x8"), 8), alSym("$x9"), 9), alSym("$x10"), 10), alSym("$x11"), 11), alSym("$x12"), 12), alSym("$x13"), 13), alSym("$x16"), 16),
	)
}

// Prepend reversed acc onto tail in tail position.
// local
func xaAirRtW1nRevPrepend(acc any, tail any) any {
	if (acc == nil) {
		return tail
	} else {
		return xaAirRtW1nRevPrepend(alTail(acc), alCons(alHead(acc), tail))
	}
}

// Expand ($x2 k1 v1 ...) -> ((k1 i64 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
// local
func xaAirRtW1nExpI64Binds(xs any, acc any, rest any) any {
	if (xs == nil) {
		return xaAirRtW1nRevPrepend(acc, rest)
	} else if (alTail(xs) == nil) {
		panic("xa-air-rt-w1n-exp-i64-binds: odd arg count")
	} else {
		return xaAirRtW1nExpI64Binds(
			alTail(alTail(xs)),
			alCons([]any{alHead(xs), alSym("i64"), alHead(alTail(xs))}, acc),
			rest,
		)
	}
}

// Expand ($x3 pa o1 v1 ...) -> ((store i64 pa o1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
// local
func xaAirRtW1nExpStores(pa any, xs any, acc any, rest any) any {
	if (xs == nil) {
		return xaAirRtW1nRevPrepend(acc, rest)
	} else if (alTail(xs) == nil) {
		panic("xa-air-rt-w1n-exp-stores: odd arg count")
	} else {
		return xaAirRtW1nExpStores(
			pa,
			alTail(alTail(xs)),
			alCons([]any{alSym("store"), alSym("i64"), pa, alHead(xs), alHead(alTail(xs))}, acc),
			rest,
		)
	}
}

// Expand ($x7 x1 x2 ...) -> ((x1 i64) (x2 i64) ...) prepended onto rest (tail-recursive).
// local
func xaAirRtW1nExpParams(xs any, acc any, rest any) any {
	if (xs == nil) {
		return xaAirRtW1nRevPrepend(acc, rest)
	} else {
		return xaAirRtW1nExpParams(alTail(xs), alCons([]any{alHead(xs), alSym("i64")}, acc), rest)
	}
}

// Expand ($x10 k1 v1 ...) -> ((set! k1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
// local
func xaAirRtW1nExpSets(xs any, acc any, rest any) any {
	if (xs == nil) {
		return xaAirRtW1nRevPrepend(acc, rest)
	} else if (alTail(xs) == nil) {
		panic("xa-air-rt-w1n-exp-sets: odd arg count")
	} else {
		return xaAirRtW1nExpSets(
			alTail(alTail(xs)),
			alCons([]any{alSym("set!"), alHead(xs), alHead(alTail(xs))}, acc),
			rest,
		)
	}
}

// Splice rows through numeric template (keys body) onto rest (tail-recursive).
// local
func xaAirRtW1nExpRows(keys any, body any, rows any, acc any, rest any) any {
	if (rows == nil) {
		return xaAirRtW1nRevPrepend(acc, rest)
	} else {
		sub := xaAirRtPalFfiSub(body, xaAirRtW1nZip(keys, alHead(rows), nil))
		return xaAirRtW1nExpRows(keys, body, alTail(rows), xaAirRtW1nRevPrepend(sub, acc), rest)
	}
}

// Zip keys with the first (len keys) elements of args, returning (alist . remaining-args); fail-closed on short chunk.
// local
func xaAirRtW1nTakeZip(keys any, args any, acc any) any {
	if (keys == nil) {
		return alCons(reverse(acc), args)
	} else if (args == nil) {
		panic("xa-air-rt-w1n-take-zip: short chunk")
	} else {
		return xaAirRtW1nTakeZip(alTail(keys), alTail(args), alCons(alCons(alHead(keys), alHead(args)), acc))
	}
}

// Splice flat chunked args (arity = len keys) through numeric template (keys body) onto rest (tail-recursive).
// Rejects non-empty args against a 0-key template to prevent non-termination.
// local
func xaAirRtW1nExpChunks(keys any, body any, args any, acc any, rest any) any {
	if (args == nil) {
		return xaAirRtW1nRevPrepend(acc, rest)
	} else if (keys == nil) {
		panic("xa-air-rt-w1n-exp-chunks: zero-arity splice with args")
	} else {
		p := xaAirRtW1nTakeZip(keys, args, nil)
		sub := xaAirRtPalFfiSub(body, alHead(p))
		return xaAirRtW1nExpChunks(keys, body, alTail(p), xaAirRtW1nRevPrepend(sub, acc), rest)
	}
}

// Built-in compact AIR shorthands (reusing already-interned $x* symbols):
//   ($x0 tid a...) -> numeric template tid | ($x1 tid rows) -> splice rows through tid
//   ($x2 k v...) -> ((k i64 v)...) | ($x3 pa o v...) -> ((store i64 pa o v)...) | ($x7 x...) -> ((x i64)...)
//   ($x8 (k v...) body...) -> (let* (($x2 k v...)) body...) | ($x9 (k v...) body...) -> (let (($x2 k v...)) body...)
//   ($x10 k v...) -> ((set! k v)...) | ($x11 c b...) -> (if c (progn b...))
//   ($x12 x b...) -> (if (!= x 0) b...) | ($x13 x b...) -> (if (== x 0) b...) | ($x16 c a...) -> (if c (tailcall a...))
//   (tid a...) [tid > 0] -> numeric template tid | (-tid a...) [tid > 0] -> chunk-splice tid
//   (-101 x) -> w1n-dlen8 | (-102 dst x d) -> w1n-put-d8 | (-103 r out) -> w1n-swar8-binds
// Expand one numeric-headed form (hd . args) onto pend.
// local
func xaAirRtW1nExpandNum(hd any, args any, pend any, nvec any) any {
	if (hd == -101) {
		return alCons(xaAirRtW1nDlen8(alHead(args)), pend)
	} else if (hd == -102) {
		return alCons(xaAirRtW1nPutD8(alHead(args), alHead(alTail(args)), alHead(alTail(alTail(args)))), pend)
	} else if (hd == -103) {
		return alCons(xaAirRtW1nSwar8Binds(alHead(args), alHead(alTail(args))), pend)
	} else if (hd > 0) {
		e := xaAirRtW1nNumLookup(hd, nvec)
		return alCons(xaAirRtPalFfiSub(alHead(alTail(e)), xaAirRtW1nZip(alHead(e), args, nil)), pend)
	} else if (hd < 0) {
		e := xaAirRtW1nNumLookup(alWrap((0 - hd)), nvec)
		return xaAirRtW1nExpChunks(alHead(e), alHead(alTail(e)), args, nil, pend)
	} else {
		panic("xa-air-rt-w1n-expand-hd: template id 0 not allowed in body")
	}
}

// Expand one symbol-shorthand hit (fixnum tag for built-in $x* or (keys body) pair from stbl) onto pend.
// local
func xaAirRtW1nExpandSym(hit any, args any, pend any, nvec any) any {
	if pairp(hit) {
		return alCons(xaAirRtPalFfiSub(alHead(alTail(hit)), xaAirRtW1nZip(alHead(hit), args, nil)), pend)
	} else {
		if (hit == 0) {
			e := xaAirRtW1nNumLookup(alHead(args), nvec)
			return alCons(xaAirRtPalFfiSub(alHead(alTail(e)), xaAirRtW1nZip(alHead(e), alTail(args), nil)), pend)
		} else if (hit == 1) {
			e := xaAirRtW1nNumLookup(alHead(args), nvec)
			return xaAirRtW1nExpRows(alHead(e), alHead(alTail(e)), alHead(alTail(args)), nil, pend)
		} else if (hit == 2) {
			return xaAirRtW1nExpI64Binds(args, nil, pend)
		} else if (hit == 3) {
			return xaAirRtW1nExpStores(alHead(args), alTail(args), nil, pend)
		} else if (hit == 7) {
			return xaAirRtW1nExpParams(args, nil, pend)
		} else if (hit == 8) {
			return alCons(alCons(alSym("let*"), alCons([]any{alCons(alSym("$x2"), alHead(args))}, alTail(args))), pend)
		} else if (hit == 9) {
			return alCons(alCons(alSym("let"), alCons([]any{alCons(alSym("$x2"), alHead(args))}, alTail(args))), pend)
		} else if (hit == 10) {
			return xaAirRtW1nExpSets(args, nil, pend)
		} else if (hit == 11) {
			return alCons([]any{alSym("if"), alHead(args), alCons(alSym("progn"), alTail(args))}, pend)
		} else if (hit == 12) {
			return alCons(alCons(alSym("if"), alCons([]any{alSym("!="), alHead(args), 0}, alTail(args))), pend)
		} else if (hit == 13) {
			return alCons(alCons(alSym("if"), alCons([]any{alSym("=="), alHead(args), 0}, alTail(args))), pend)
		} else {
			return alCons([]any{alSym("if"), alHead(args), alCons(alSym("tailcall"), alTail(args))}, pend)
		}
	}
}

// Iterative tail-recursive S-expression walker expanding w1n template shorthands (O(1) dispatch).
// local
func xaAirRtW1nWalk(pend any, done any, stk any, nvec any, smap any) any {
	if (pend == nil) {
		res := reverse(done)
		if (stk == nil) {
			return res
		} else {
			fr := alHead(stk)
			return xaAirRtW1nWalk(alHead(fr), alCons(res, alTail(fr)), alTail(stk), nvec, smap)
		}
	} else {
		el := alHead(pend)
		rest := alTail(pend)
		if pairp(el) {
			hd := alHead(el)
			if numberp(hd) {
				return xaAirRtW1nWalk(xaAirRtW1nExpandNum(hd, alTail(el), rest, nvec), done, stk, nvec, smap)
			} else if symbolp(hd) {
				hit := alGet(smap, hd)
				if (hit == nil) {
					return xaAirRtW1nWalk(el, nil, alCons(alCons(rest, done), stk), nvec, smap)
				} else {
					return xaAirRtW1nWalk(xaAirRtW1nExpandSym(hit, alTail(el), rest, nvec), done, stk, nvec, smap)
				}
			} else {
				return xaAirRtW1nWalk(el, nil, alCons(alCons(rest, done), stk), nvec, smap)
			}
		} else {
			return xaAirRtW1nWalk(rest, alCons(el, done), stk, nvec, smap)
		}
	}
}

// Normalize a compact noguard routine header (routine name params ret body...) -> full AIR header.
// local
func xaAirRtW1nNormHdr(r any) any {
	r3 := alTail(alTail(alTail(r)))
	if (pairp(r3) && alEq(alHead(r3), alSym("->"))) {
		return r
	} else {
		return alCons(alSym("routine"), alCons(alHead(alTail(r)), alCons(alHead(alTail(alTail(r))), alCons(alSym("->"), alCons([]any{alHead(r3)}, alCons([]any{alSym("attrs"), alSym("noguard")}, alTail(r3)))))))
	}
}

// Expand one compact routine entry (full, numeric-template, or compact noguard) into full AIR.
// local
func xaAirRtW1nExpandOne(it any, nvec any, smap any) any {
	a2 := alHead(alTail(alTail(it)))
	a3 := alTail(alTail(alTail(it)))
	r := func() any {
		if (pairp(a3) && alEq(alHead(a3), alSym("->"))) {
			return it
		} else if numberp(a2) {
			e := xaAirRtW1nNumLookup(a2, nvec)
			return xaAirRtW1nNormHdr(
				xaAirRtPalFfiSub(
					alHead(alTail(e)),
					xaAirRtW1nZip(alHead(e), alCons(alHead(alTail(it)), a3), nil),
				),
			)
		} else {
			return xaAirRtW1nNormHdr(it)
		}
	}()
	return xaAirRtW1nWalk(r, nil, nil, nvec, smap)
}

// Tail-recursive inner loop over compact routine entries using prebuilt O(1) nvec and smap.
// local
func xaAirRtW1nExpandLoop(rs any, nvec any, smap any, acc any) any {
	if (rs == nil) {
		return reverse(acc)
	} else {
		return xaAirRtW1nExpandLoop(
			alTail(rs),
			nvec,
			smap,
			alCons(xaAirRtW1nExpandOne(alHead(rs), nvec, smap), acc),
		)
	}
}

// Public helper expanding a list of compact routine entries onto acc (reversed) in tail position.
func xaAirRtW1nExpandList(rs any, ntbl any, stbl any, acc any) any {
	nvec := xaAirRtW1nFillNmap(ntbl, map[any]any{})
	smap := xaAirRtW1nMakeSmap(stbl)
	return xaAirRtW1nExpandLoop(rs, nvec, smap, acc)
}

// Return t if any element of parameter list `ps` is a `($x7 ...)` shorthand (zero allocation).
// local
func xaAirRtW1nParamsHasX7P(ps any) any {
	if (ps == nil) {
		return nil
	} else {
		p := alHead(ps)
		if (pairp(p) && alEq(alHead(p), alSym("$x7"))) {
			return true
		} else {
			return xaAirRtW1nParamsHasX7P(alTail(ps))
		}
	}
}

// Expand any ($x7 x...) shorthand inside a routine parameter list without walking the body.
// local
func xaAirRtW1nExpParamList(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		if (pairp(p) && alEq(alHead(p), alSym("$x7"))) {
			return xaAirRtW1nExpParamList(
				alTail(ps),
				xaAirRtW1nRevPrepend(xaAirRtW1nExpParams(alTail(p), nil, nil), acc),
			)
		} else {
			return xaAirRtW1nExpParamList(alTail(ps), alCons(p, acc))
		}
	}
}

// Build a valid lazy AIR routine header form (routine name params -> rets [attrs] (xa-lazy-rt kind it)) with zero body walk.
// local
func xaAirRtW1nLazyOne(it any, kind any, nvec any) any {
	nm := alHead(alTail(it))
	a2 := alHead(alTail(alTail(it)))
	a3 := alTail(alTail(alTail(it)))
	if (pairp(a3) && alEq(alHead(a3), alSym("->"))) {
		rets := alHead(alTail(a3))
		r5 := alTail(alTail(a3))
		at := func() any { if (pairp(r5) && pairp(alHead(r5)) && alEq(alHead(alHead(r5)), alSym("attrs"))) { return alHead(r5) }; return nil }()
		ps := func() any { if alTruthy(xaAirRtW1nParamsHasX7P(a2)) { return xaAirRtW1nExpParamList(a2, nil) }; return a2 }()
		ltag := []any{alSym("xa-lazy-rt"), kind, it}
		if (at == nil) {
			return []any{alSym("routine"), nm, ps, alSym("->"), rets, ltag}
		} else {
			return []any{alSym("routine"), nm, ps, alSym("->"), rets, at, ltag}
		}
	} else {
		hdr3 := func() any {
			if numberp(a2) {
				e := xaAirRtW1nNumLookup(a2, func() any { if (nvec == nil) { return map[any]any{} }; return nvec }())
				b := alHead(alTail(e))
				b2 := alHead(alTail(alTail(b)))
				b3 := alTail(alTail(alTail(b)))
				raw3 := func() any {
					if (pairp(b3) && alEq(alHead(b3), alSym("->"))) {
						r5 := alTail(alTail(b3))
						at := func() any { if (pairp(r5) && pairp(alHead(r5)) && alEq(alHead(alHead(r5)), alSym("attrs"))) { return alHead(r5) }; return nil }()
						return []any{b2, alHead(alTail(b3)), at}
					} else {
						return []any{b2, []any{alHead(b3)}, []any{alSym("attrs"), alSym("noguard")}}
					}
				}()
				return xaAirRtPalFfiSub(raw3, xaAirRtW1nZip(alHead(e), alCons(nm, a3), nil))
			} else {
				return []any{a2, []any{alHead(a3)}, []any{alSym("attrs"), alSym("noguard")}}
			}
		}()
		p0 := alHead(hdr3)
		ps := func() any { if alTruthy(xaAirRtW1nParamsHasX7P(p0)) { return xaAirRtW1nExpParamList(p0, nil) }; return p0 }()
		rets := alHead(alTail(hdr3))
		at := alHead(alTail(alTail(hdr3)))
		ltag := []any{alSym("xa-lazy-rt"), kind, it}
		if (at == nil) {
			return []any{alSym("routine"), nm, ps, alSym("->"), rets, ltag}
		} else {
			return []any{alSym("routine"), nm, ps, alSym("->"), rets, at, ltag}
		}
	}
}

// Wrap a list of compact routine entries as zero-body-walk lazy AIR routine forms (tail-recursive).
// local
func xaAirRtW1nLazyLoop(rs any, kind any, nvec any, acc any) any {
	if (rs == nil) {
		return reverse(acc)
	} else {
		return xaAirRtW1nLazyLoop(
			alTail(rs),
			kind,
			nvec,
			alCons(xaAirRtW1nLazyOne(alHead(rs), kind, nvec), acc),
		)
	}
}

// Public helper wrapping compact routine entries as lazy AIR forms using O(1) nmap header lookup.
func xaAirRtW1nLazyList(rs any, kind any, ntbl any, acc any) any {
	nvec := func() any { if (ntbl == nil) { return nil }; return xaAirRtW1nFillNmap(ntbl, map[any]any{}) }()
	return xaAirRtW1nLazyLoop(rs, kind, nvec, acc)
}

// Index an alist of `(key ...)` template entries into an expected O(1) symbol-keyed map.
func xaAirRtW1nIndexTmpls(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		return xaAirRtW1nIndexTmpls(alTail(xs), alPut(m, alHead(alHead(xs)), alHead(xs)))
	}
}

// Build a lazy routine shell preserving exact `params`, `rets`, and optional `(attrs ...)`.
// local
func xaAirRtW1nMakeShell(nm any, params any, rets any, attrs any, kind any, it any) any {
	tag := []any{alSym("xa-lazy-rt"), kind, it}
	if (attrs == nil) {
		return []any{alSym("routine"), nm, params, alSym("->"), rets, tag}
	} else {
		return []any{alSym("routine"), nm, params, alSym("->"), rets, attrs, tag}
	}
}

// Public helper wrapping template-based routine parts (hamt-a, hamt-b, pvec) as lazy AIR shells
// with exact `(params -> rets)` and `(attrs ...)` preserved from `hdr-m` (or from `it` when `hdr-m` is nil).
func xaAirRtW1nLazyTmplParts(parts any, items any, kind any, hdrM any, acc any) any {
	if (!(items == nil)) {
		it := alHead(items)
		r := func() any {
			if alEq(nth(3, it), alSym("->")) {
				if (hdrM == nil) {
					r5 := alTail(alTail(alTail(alTail(alTail(it)))))
					at := func() any { if (pairp(r5) && pairp(alHead(r5)) && alEq(alHead(alHead(r5)), alSym("attrs"))) { return alHead(r5) }; return nil }()
					return xaAirRtW1nMakeShell(nth(1, it), nth(2, it), nth(4, it), at, kind, it)
				} else {
					return it
				}
			} else {
				h := alGet(hdrM, nth(2, it))
				_ = func() any { if (h == nil) { return func() any { panic("xa-air-rt-w1n-lazy-tmpl-parts: unknown template") }() }; return nil }()
				p0 := nth(1, h)
				ps := func() any {
					if alEq(p0, alSym("arg0")) {
						return nth(3, it)
					} else if (pairp(p0) && alEq(alHead(p0), alSym("app-p3"))) {
						return append(alTail(p0), []any{nth(3, it)})
					} else if (pairp(p0) && alEq(alHead(p0), alSym("app-ev"))) {
						return append(alTail(p0), []any{[]any{nth(3, it), alSym("val")}})
					} else {
						return p0
					}
				}()
				return xaAirRtW1nMakeShell(nth(1, it), ps, nth(2, h), nth(3, h), kind, it)
			}
		}()
		return xaAirRtW1nLazyTmplParts(parts, alTail(items), kind, hdrM, alCons(r, acc))
	} else if (parts == nil) {
		return reverse(acc)
	} else {
		return xaAirRtW1nLazyTmplParts(alTail(parts), alHead(parts), kind, hdrM, acc)
	}
}

// Expand a single `(xa-lazy-rt kind it)` for `$x*` / `ffi` kinds with expected O(1) map cache (zero hit pair allocs).
// local
func xaAirRtW1nExpandXCached(kind any, it any, cm any) any {
	s0 := alGet(cm, "smap")
	smap1 := func() any { if (s0 == nil) { return xaAirRtW1nMakeSmap(xaAirRtW1nStmpl()) }; return s0 }()
	cm1 := func() any { if (s0 == nil) { return alPut(cm, "smap", smap1) }; return cm }()
	src := func() any { if alEq(kind, alSym("ffi")) { return xaAirRtPalFfiExpand(it) }; return it }()
	if alEq(kind, alSym("w1n")) {
		v0 := alGet(cm1, "w1n")
		if (v0 == nil) {
			v1 := xaAirRtW1nFillNmap(xaAirRtW1nNtbl(), map[any]any{})
			return alCons(xaAirRtW1nExpandOne(src, v1, smap1), alPut(cm1, "w1n", v1))
		} else {
			return alCons(xaAirRtW1nExpandOne(src, v0, smap1), cm1)
		}
	} else if alEq(kind, alSym("w1d")) {
		v0 := alGet(cm1, "w1d")
		if (v0 == nil) {
			v1 := xaAirRtW1nFillNmap(xaAirRtW1dBytesNtbl(), map[any]any{})
			return alCons(xaAirRtW1nExpandOne(src, v1, smap1), alPut(cm1, "w1d", v1))
		} else {
			return alCons(xaAirRtW1nExpandOne(src, v0, smap1), cm1)
		}
	} else if (alEq(kind, alSym("w2p")) || alEq(kind, alSym("ffi"))) {
		v0 := alGet(cm1, "emp")
		if (v0 == nil) {
			v1 := map[any]any{}
			return alCons(xaAirRtW1nExpandOne(src, v1, smap1), alPut(cm1, "emp", v1))
		} else {
			return alCons(xaAirRtW1nExpandOne(src, v0, smap1), cm1)
		}
	} else {
		panic("xa-air-rt-w1n: unknown lazy routine kind")
	}
}

// Expand a single (xa-lazy-rt kind it) marker with an immutable map cache.
// Returns `(expanded-form . updated-cache)`, indexing each lookup table at most once (zero throwaway pairs on hits).
func xaAirRtW1nExpandLazyTagCached(ltag any, cache any) any {
	kind := alHead(alTail(ltag))
	it := alHead(alTail(alTail(ltag)))
	cm := func() any { if (cache == nil) { return map[any]any{} }; return cache }()
	if alEq(kind, alSym("w1f")) {
		v0 := alGet(cm, "w1f")
		if (v0 == nil) {
			v1 := xaAirRtW1fTmpls()
			return alCons(xaAirRtW1fExpandOne(it, v1), alPut(cm, "w1f", v1))
		} else {
			return alCons(xaAirRtW1fExpandOne(it, v0), cm)
		}
	} else if (alEq(kind, alSym("hamt-a")) || alEq(kind, alSym("hamt-a3"))) {
		v0 := alGet(cm, "hamt-a")
		p3 := alEq(kind, alSym("hamt-a3"))
		if (v0 == nil) {
			v1 := xaAirRtW1dHamtATmplsCtx()
			return alCons(xaAirRtW1dHamtAExpandOne(it, v1, p3), alPut(cm, "hamt-a", v1))
		} else {
			return alCons(xaAirRtW1dHamtAExpandOne(it, v0, p3), cm)
		}
	} else if alEq(kind, alSym("hamt-b")) {
		v0 := alGet(cm, "hamt-b")
		if (v0 == nil) {
			v1 := xaAirRtW1dHamtBTmpls()
			return alCons(xaAirRtW1dHamtBExpandOne(it, v1), alPut(cm, "hamt-b", v1))
		} else {
			return alCons(xaAirRtW1dHamtBExpandOne(it, v0), cm)
		}
	} else if alEq(kind, alSym("pvec")) {
		v0 := alGet(cm, "pvec")
		if (v0 == nil) {
			v1 := xaAirRtW1dPvecTmpls()
			return alCons(xaAirRtW1dPvecExpandOne(it, v1), alPut(cm, "pvec", v1))
		} else {
			return alCons(xaAirRtW1dPvecExpandOne(it, v0), cm)
		}
	} else if alEq(kind, alSym("parse-one")) {
		return alCons(alHead(xaStdParseLisp(it)), cm)
	} else if alEq(kind, alSym("x64-ew")) {
		return alCons(xaAirRtW1dX64EwExpandOne(it), cm)
	} else {
		return xaAirRtW1nExpandXCached(kind, it, cm)
	}
}

// Expand a single (xa-lazy-rt kind it) marker into its full AIR routine form.
func xaAirRtW1nExpandLazyTag(ltag any) any {
	return alHead(xaAirRtW1nExpandLazyTagCached(ltag, nil))
}

// Public helper extracting the lazy tag (xa-lazy-rt kind it) from a routine form, or nil if already expanded.
func xaAirRtW1nFormLazyTag(f any) any {
	if (pairp(f) && alEq(alHead(f), alSym("routine"))) {
		r5 := alTail(alTail(alTail(alTail(alTail(f)))))
		if (r5 == nil) {
			return nil
		} else {
			b0 := func() any { if (pairp(alHead(r5)) && alEq(alHead(alHead(r5)), alSym("attrs"))) { return func() any { if pairp(alTail(r5)) { return alHead(alTail(r5)) }; return nil }() }; return alHead(r5) }()
			if (pairp(b0) && alEq(alHead(b0), alSym("xa-lazy-rt"))) {
				return b0
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Cached variant of `xa-air-rt-w1n-expand-if-lazy`: returns `(expanded-form . updated-cache)`.
func xaAirRtW1nExpandIfLazyCached(f any, cache any) any {
	lt := xaAirRtW1nFormLazyTag(f)
	if (lt == nil) {
		return alCons(f, cache)
	} else {
		return xaAirRtW1nExpandLazyTagCached(lt, cache)
	}
}

// If `f` is a lazy compact routine form, expand it into full AIR; otherwise return `f` unchanged.
func xaAirRtW1nExpandIfLazy(f any) any {
	return alHead(xaAirRtW1nExpandIfLazyCached(f, nil))
}

// Cached variant of `xa-air-rt-w1n-expand-lazy-body`: returns `(expanded-body . updated-cache)`.
func xaAirRtW1nExpandLazyBodyCached(b any, cache any) any {
	if (pairp(b) && pairp(alHead(b)) && alEq(alHead(alHead(b)), alSym("xa-lazy-rt"))) {
		res := xaAirRtW1nExpandLazyTagCached(alHead(b), cache)
		full := alHead(res)
		r5 := alTail(alTail(alTail(alTail(alTail(full)))))
		return alCons(func() any { if (pairp(r5) && pairp(alHead(r5)) && alEq(alHead(alHead(r5)), alSym("attrs"))) { return alTail(r5) }; return r5 }(), alTail(res))
	} else {
		return alCons(b, cache)
	}
}

// If raw routine body `b` is a lazy marker `((xa-lazy-rt kind it))`, expand and return its full AIR body list.
func xaAirRtW1nExpandLazyBody(b any) any {
	return alHead(xaAirRtW1nExpandLazyBodyCached(b, nil))
}

// Tail loop expanding lazy routine forms in `fs` while building smap and nvecs at most once on demand.
// local
func xaAirRtW1nExpandLazyFormsLoop(fs any, acc any, cache any) any {
	if (fs == nil) {
		return reverse(acc)
	} else {
		f := alHead(fs)
		lt := xaAirRtW1nFormLazyTag(f)
		if (lt == nil) {
			return xaAirRtW1nExpandLazyFormsLoop(alTail(fs), alCons(f, acc), cache)
		} else {
			res := xaAirRtW1nExpandLazyTagCached(lt, cache)
			return xaAirRtW1nExpandLazyFormsLoop(alTail(fs), alCons(alHead(res), acc), alTail(res))
		}
	}
}

// Expand any lazy routine forms in `fs` onto `acc` (reversed) in tail position.
func xaAirRtW1nExpandLazyForms(fs any, acc any) any {
	return xaAirRtW1nExpandLazyFormsLoop(fs, acc, nil)
}

// Numeric AIR routine/sub-form templates (part 1).
// local
func xaAirRtW1nNtmpl1() any {
	return []any{
		[]any{
			0,
			[]any{alSym("__name__"), alSym("__slow__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("val"),
				[]any{
					alSym("$x9"),
					[]any{
						alSym("wa"),
						[]any{alSym("val->i64"), alSym("a")},
						alSym("wb"),
						[]any{alSym("val->i64"), alSym("b")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("fa"), alSym("f64"), []any{alSym("f"), 0.0}},
							[]any{alSym("fb"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("$x1"),
							20,
							[]any{
								[]any{alSym("wa"), alSym("fa"), alSym("__slow__")},
								[]any{alSym("wb"), alSym("fb"), alSym("__slow__")},
							},
						},
						alSym("__body__"),
					},
				},
			},
		},
		[]any{
			1,
			[]any{alSym("__name__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("val"),
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("fa"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("a")}},
						[]any{alSym("fb"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("b")}},
					},
					alSym("__body__"),
				},
			},
		},
		[]any{
			2,
			[]any{alSym("__name__"), alSym("__op__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("a"), alSym("val")}},
				alSym("val"),
				[]any{
					alSym("let"),
					[]any{[]any{alSym("fa"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("a")}}},
					[]any{alSym("$x27"), []any{alSym("__op__"), alSym("fa")}},
				},
			},
		},
		[]any{
			3,
			[]any{alSym("__name__"), alSym("__mode__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("x"), alSym("f64")}},
				alSym("f64"),
				[]any{alSym("tailcall"), "rt_soft_f64_round", alSym("x"), alSym("__mode__")},
			},
		},
		[]any{
			4,
			[]any{alSym("__name__"), alSym("__ty__"), alSym("__n__"), alSym("__c0__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{
					[]any{alSym("a"), alSym("__ty__")},
					[]any{alSym("b"), alSym("__ty__")},
					[]any{alSym("c"), alSym("__ty__")},
				},
				alSym("__ty__"),
				[]any{
					alSym("impl"),
					[]any{
						alSym("$x1"),
						alSym("__c0__"),
						[]any{
							[]any{alSym("x86-64"), alSym("__n__"), 0},
							[]any{alSym("wasm32"), alSym("__n__"), 2},
							[]any{alSym("portable"), alSym("__n__"), 1},
						},
					},
				},
			},
		},
		[]any{
			5,
			[]any{alSym("__name__"), alSym("__fn__"), alSym("__ty__"), alSym("__n__"), alSym("__w__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("$x7"), alSym("buf")}},
				alSym("i64"),
				[]any{
					alSym("$x9"),
					[]any{alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("__n__")},
						[]any{
							alSym("$x9"),
							[]any{alSym("off"), []any{alSym("*"), alSym("i"), alSym("__w__")}},
							[]any{
								alSym("store"),
								alSym("__ty__"),
								[]any{alSym("i64->ptr"), alSym("buf")},
								alSym("off"),
								[]any{
									alSym("call"),
									alSym("__fn__"),
									[]any{alSym("load"), alSym("__ty__"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("off")},
									[]any{
										alSym("load"),
										alSym("__ty__"),
										[]any{alSym("i64->ptr"), alSym("buf")},
										[]any{alSym("+"), alSym("off"), 16},
									},
									[]any{
										alSym("load"),
										alSym("__ty__"),
										[]any{alSym("i64->ptr"), alSym("buf")},
										[]any{alSym("+"), alSym("off"), 32},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
				},
				[]any{alSym("ret"), alSym("buf")},
			},
		},
		[]any{
			6,
			[]any{alSym("__name__"), alSym("__tg__"), alSym("__v__"), alSym("__ty__"), alSym("__fn__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
				alSym("val"),
				[]any{
					alSym("$x9"),
					[]any{
						alSym("ws"),
						[]any{alSym("val->i64"), alSym("s")},
						alSym("wi"),
						[]any{alSym("val->i64"), alSym("idx")},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{alSym("call-void"), "rt_err_type"},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("hdr"), []any{alSym("$x6"), []any{alSym("-"), alSym("ws"), 5}, 0}},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 248}, alSym("__tg__")},
							[]any{alSym("call-void"), "rt_err_type"},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("i"),
								[]any{alSym("sar"), alSym("wi"), 3},
								alSym("n"),
								[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
							},
							[]any{
								alSym("$x15"),
								[]any{alSym("<"), alSym("i"), 0},
								alSym("i"),
								[]any{alSym("+"), alSym("i"), alSym("n")},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
								[]any{alSym("call-void"), "rt_prim_oob"},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("$x13"),
								alSym("i"),
								[]any{
									alSym("ret"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
										8,
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("__v__"),
										alSym("__ty__"),
										[]any{
											alSym("load"),
											alSym("__ty__"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
											[]any{alSym("+"), 8, []any{alSym("*"), alSym("i"), 8}},
										},
									},
								},
								[]any{alSym("tailcall"), alSym("__fn__"), alSym("__v__")},
							},
						},
					},
				},
			},
		},
		[]any{
			7,
			[]any{alSym("__name__"), alSym("__params__"), alSym("__n__"), alSym("__fn__"), alSym("__a__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				alSym("__params__"),
				alSym("->"),
				[]any{alSym("f64")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("__n__"), 1}},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("has_avx"), []any{alSym("$x6"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}, 0}},
					[]any{
						alSym("$x16"),
						[]any{alSym("<"), alSym("__n__"), 16384},
						alSym("__fn__"),
						[]any{alSym("$x1"), 25, alSym("__a__")},
						0,
						alSym("__n__"),
						alSym("has_avx"),
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ch"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("shr"), alSym("__n__"), 2}, -8},
							},
							[]any{
								alSym("c0"),
								alSym("f64"),
								[]any{
									alSym("call"),
									alSym("__fn__"),
									[]any{alSym("$x1"), 25, alSym("__a__")},
									0,
									alSym("ch"),
									alSym("has_avx"),
								},
							},
							[]any{
								alSym("c1"),
								alSym("f64"),
								[]any{
									alSym("call"),
									alSym("__fn__"),
									[]any{alSym("$x1"), 25, alSym("__a__")},
									alSym("ch"),
									alSym("ch"),
									alSym("has_avx"),
								},
							},
							[]any{
								alSym("c2"),
								alSym("f64"),
								[]any{
									alSym("call"),
									alSym("__fn__"),
									[]any{alSym("$x1"), 25, alSym("__a__")},
									[]any{alSym("*"), alSym("ch"), 2},
									alSym("ch"),
									alSym("has_avx"),
								},
							},
							[]any{alSym("s3"), alSym("i64"), []any{alSym("*"), alSym("ch"), 3}},
							[]any{
								alSym("c3"),
								alSym("f64"),
								[]any{
									alSym("call"),
									alSym("__fn__"),
									[]any{alSym("$x1"), 25, alSym("__a__")},
									alSym("s3"),
									[]any{alSym("-"), alSym("__n__"), alSym("s3")},
									alSym("has_avx"),
								},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("fadd"),
								[]any{alSym("fadd"), alSym("c0"), alSym("c1")},
								[]any{alSym("fadd"), alSym("c2"), alSym("c3")},
							},
						},
					},
				},
			},
		},
		[]any{
			8,
			[]any{alSym("__name__"), alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				[]any{[]any{alSym("$x7"), alSym("w0"), alSym("q")}},
				alSym("i64"),
				[]any{alSym("$x1"), 25, alSym("__a__")},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("lz"),
						[]any{alSym("clz"), alSym("w0")},
						alSym("w"),
						[]any{alSym("shl"), alSym("w0"), alSym("lz")},
						alSym("exp2_base"),
						0,
						alSym("elo"),
						0,
						alSym("ehi"),
						0,
					},
					[]any{alSym("if"), []any{alSym(">="), alSym("q"), 0}, alSym("__b__"), alSym("__c0__")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("hi_w"),
							[]any{alSym("$x28"), alSym("ehi"), 3, []any{alSym("shr"), alSym("elo"), 61}},
							alSym("lo_w"),
							[]any{alSym("shl"), alSym("elo"), 3},
							alSym("p0_hi"),
							[]any{alSym("umulh"), alSym("w"), alSym("lo_w")},
							alSym("p1_lo"),
							[]any{alSym("*"), alSym("w"), alSym("hi_w")},
							alSym("p1_hi"),
							[]any{alSym("umulh"), alSym("w"), alSym("hi_w")},
							alSym("mid_sum"),
							[]any{alSym("+"), alSym("p1_lo"), alSym("p0_hi")},
							alSym("carry"),
							[]any{alSym("$x25"), []any{alSym("u<"), alSym("mid_sum"), alSym("p1_lo")}},
							alSym("upper"),
							[]any{alSym("+"), alSym("p1_hi"), alSym("carry")},
							alSym("u_low9"),
							[]any{alSym("and"), alSym("upper"), 511},
						},
						[]any{
							alSym("$x14"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("u_low9"), 511},
								[]any{alSym("u>="), alSym("mid_sum"), -16},
							},
							-1,
						},
						[]any{
							alSym("$x14"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("u_low9"), 0},
								[]any{alSym("u<"), alSym("mid_sum"), 16},
							},
							-1,
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("msb"),
								[]any{alSym("shr"), alSym("upper"), 63},
								alSym("bexp"),
								[]any{alSym("$x40"), alSym("exp2_base"), alSym("msb"), 1075},
							},
							[]any{alSym("$x14"), []any{alSym("<="), alSym("bexp"), 0}, -1},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("mant"),
									[]any{alSym("shr"), alSym("upper"), []any{alSym("+"), 9, alSym("msb")}},
									alSym("half_bit"),
									[]any{alSym("and"), alSym("mant"), 1},
								},
								[]any{
									alSym("set!"),
									alSym("mant"),
									[]any{alSym("shr"), []any{alSym("+"), alSym("mant"), alSym("half_bit")}, 1},
								},
								[]any{
									alSym("$x11"),
									[]any{alSym("!="), []any{alSym("shr"), alSym("mant"), 53}, 0},
									[]any{alSym("set!"), alSym("mant"), []any{alSym("shr"), alSym("mant"), 1}},
									[]any{alSym("$x23"), alSym("bexp"), 1},
								},
								[]any{alSym("$x14"), []any{alSym(">="), alSym("bexp"), 2047}, 9218868437227405312},
								[]any{
									alSym("ret"),
									[]any{alSym("$x28"), alSym("bexp"), 52, []any{alSym("and"), alSym("mant"), 4503599627370495}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			9,
			[]any{alSym("__name__"), alSym("__params__"), alSym("__ty__"), alSym("__a__"), alSym("__ret__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				alSym("__params__"),
				alSym("->"),
				[]any{alSym("__ty__")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
				alSym("__a__"),
				[]any{alSym("ret"), alSym("__ret__")},
			},
		},
		[]any{
			10,
			[]any{alSym("__name__"), alSym("__params__"), alSym("__n__"), alSym("__a__"), alSym("__body__")},
			[]any{
				alSym("routine"),
				alSym("__name__"),
				alSym("__params__"),
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("__n__"), 1}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("totb"),
							[]any{alSym("+"), 16, []any{alSym("*"), alSym("__n__"), 8}},
							alSym("p"),
							[]any{alSym("call"), "rt_alloc", alSym("totb")},
						},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("$x1"), 25, alSym("__a__")},
					},
					[]any{
						alSym("$x3"),
						alSym("pp"),
						0,
						[]any{alSym("$x28"), alSym("totb"), 8, 56},
						8,
						alSym("__n__"),
					},
					[]any{alSym("$x1"), 25, alSym("__body__")},
				},
			},
		},
	}
}

// Numeric AIR routine/sub-form templates (part 2).
// local
func xaAirRtW1nNtmpl2() any {
	return []any{
		[]any{
			20,
			[]any{alSym("__w__"), alSym("__f__"), alSym("__slow__")},
			[]any{
				[]any{
					alSym("$x13"),
					[]any{alSym("and"), alSym("__w__"), 7},
					[]any{
						alSym("set!"),
						alSym("__f__"),
						[]any{alSym("i64->f64"), []any{alSym("sar"), alSym("__w__"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), alSym("__w__"), 7}, 5},
							[]any{alSym("=="), []any{alSym("$x42"), alSym("__w__")}, 216},
						},
						[]any{
							alSym("set!"),
							alSym("__f__"),
							[]any{
								alSym("load"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("__w__"), 5}},
								8,
							},
						},
						[]any{alSym("tailcall"), alSym("__slow__"), alSym("a"), alSym("b")},
					},
				},
			},
		},
		[]any{
			21,
			[]any{alSym("__op__")},
			[]any{alSym("$x27"), []any{alSym("__op__"), alSym("fa"), alSym("fb")}},
		},
		[]any{
			22,
			[]any{alSym("__op__")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("__op__"), alSym("fa"), alSym("fb")},
					[]any{alSym("true")},
					[]any{nil},
				},
			},
		},
		[]any{
			23,
			[]any{alSym("__a__"), alSym("__n__"), alSym("__mode__")},
			[]any{
				[]any{
					alSym("__a__"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("bits->f64"),
							[]any{
								alSym("call"),
								"rt_fmx_soft_core",
								[]any{alSym("f64->bits"), alSym("a")},
								[]any{alSym("f64->bits"), alSym("b")},
								[]any{alSym("f64->bits"), alSym("c")},
								52,
								alSym("__n__"),
								alSym("__mode__"),
							},
						},
					},
				},
			},
		},
		[]any{
			24,
			[]any{alSym("__a__"), alSym("__n__"), alSym("__mode__")},
			[]any{
				[]any{
					alSym("__a__"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("bits->f32"),
							[]any{
								alSym("trunc"),
								alSym("i32"),
								[]any{
									alSym("call"),
									"rt_fmx_soft_core",
									[]any{alSym("zext"), alSym("i64"), []any{alSym("f32->bits"), alSym("a")}},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("f32->bits"), alSym("b")}},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("f32->bits"), alSym("c")}},
									23,
									alSym("__n__"),
									alSym("__mode__"),
								},
							},
						},
					},
				},
			},
		},
		[]any{25, []any{alSym("__v__")}, []any{alSym("__v__")}},
		[]any{
			26,
			[]any{
				alSym("__a__"),
				alSym("__r1__"),
				alSym("__r2__"),
				alSym("__r3__"),
				alSym("__p1__"),
				alSym("__p2__"),
				alSym("__v__"),
			},
			[]any{
				[]any{
					alSym("$x2"),
					alSym("__r1__"),
					[]any{alSym("$x19"), alSym("__a__"), 109951163, 40},
					alSym("__r2__"),
					[]any{
						alSym("$x20"),
						alSym("__r1__"),
						[]any{alSym("$x18"), alSym("__a__"), alSym("__r1__"), 10000},
						32,
					},
					alSym("__r3__"),
					[]any{alSym("and"), []any{alSym("$x19"), alSym("__r2__"), 10486, 20}, 545460846719},
					alSym("__p1__"),
					[]any{
						alSym("+"),
						[]any{alSym("shl"), alSym("__r2__"), 16},
						[]any{alSym("*"), alSym("__r3__"), -6553599},
					},
					alSym("__p2__"),
					[]any{alSym("and"), []any{alSym("$x19"), alSym("__p1__"), 103, 10}, 4222189076152335},
					alSym("__v__"),
					[]any{
						alSym("$x40"),
						[]any{alSym("shl"), alSym("__p1__"), 8},
						[]any{alSym("*"), alSym("__p2__"), -2559},
						3472328296227680304,
					},
				},
			},
		},
		[]any{
			27,
			[]any{alSym("__a__"), alSym("__v__")},
			[]any{
				[]any{
					alSym("$x1"),
					26,
					[]any{
						[]any{
							alSym("__a__"),
							alSym("sw_h"),
							alSym("sw_v"),
							alSym("sw_t"),
							alSym("sw_w"),
							alSym("sw_d"),
							alSym("__v__"),
						},
					},
				},
			},
		},
		[]any{
			33,
			[]any{alSym("__w__"), alSym("__fn__")},
			[]any{
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("__w__"), 7}, 5},
						[]any{alSym("!="), []any{alSym("$x42"), alSym("__w__")}, 56},
					},
					alSym("__fn__"),
					alSym("__w__"),
				},
			},
		},
		[]any{
			36,
			[]any{alSym("__a__"), alSym("__r2__"), alSym("__r1__"), alSym("__r__")},
			[]any{
				[]any{
					alSym("$x2"),
					alSym("__r2__"),
					[]any{alSym("*"), alSym("__a__"), alSym("ehi")},
					alSym("__r1__"),
					[]any{alSym("umulh"), alSym("__a__"), alSym("ehi")},
					alSym("__r__"),
					[]any{alSym("+"), alSym("__r2__"), []any{alSym("umulh"), alSym("__a__"), alSym("elo")}},
				},
			},
		},
		[]any{
			52,
			[]any{alSym("__a__"), alSym("__b__"), alSym("__n__")},
			[]any{
				[]any{
					alSym("$x9"),
					[]any{alSym("qvp"), alSym("__a__"), alSym("qvm"), alSym("__b__")},
					[]any{
						alSym("$x11"),
						[]any{alSym("u>"), alSym("qvp"), alSym("qvm")},
						[]any{alSym("$x10"), alSym("vp"), alSym("qvp"), alSym("vm"), alSym("qvm")},
						[]any{alSym("$x23"), alSym("jf"), alSym("__n__")},
					},
				},
			},
		},
		[]any{
			55,
			[]any{alSym("__fn__"), alSym("__tg__"), alSym("__len__"), alSym("__body__")},
			[]any{
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("end"), alSym("hp")},
						[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
					},
					alSym("__fn__"),
				},
				[]any{alSym("hp-set"), alSym("end")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}}},
					[]any{alSym("$x3"), alSym("p"), 0, alSym("__tg__"), 8, alSym("__len__")},
					[]any{alSym("$x1"), 25, alSym("__body__")},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
				},
			},
		},
		[]any{
			63,
			[]any{alSym("__a__")},
			[]any{
				[]any{alSym("store"), alSym("i8"), alSym("buf"), alSym("out"), alSym("__a__")},
				[]any{alSym("$x23"), alSym("out"), 1},
			},
		},
		[]any{
			65,
			[]any{alSym("__a__"), alSym("__b__")},
			[]any{
				[]any{
					alSym("$x14"),
					[]any{alSym("u>"), alSym("__a__"), alSym("inf")},
					[]any{alSym("or"), alSym("__b__"), alSym("quiet")},
				},
			},
		},
		[]any{
			66,
			[]any{alSym("__a__"), alSym("__b__")},
			[]any{
				[]any{
					alSym("$x14"),
					[]any{
						alSym("and"),
						[]any{alSym("u>"), alSym("__a__"), alSym("inf")},
						[]any{alSym("=="), []any{alSym("and"), alSym("__b__"), alSym("quiet")}, 0},
					},
					[]any{alSym("or"), alSym("__b__"), alSym("quiet")},
				},
			},
		},
		[]any{
			67,
			[]any{alSym("__a__"), alSym("__b__")},
			[]any{[]any{alSym("$x14"), []any{alSym("u>"), alSym("__a__"), alSym("inf")}, alSym("__b__")}},
		},
		[]any{
			80,
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__"), alSym("__c1__"), alSym("__op__")},
			[]any{
				[]any{
					alSym("while"),
					[]any{alSym("__a__"), alSym("k"), alSym("__b__")},
					[]any{alSym("set!"), alSym("x"), []any{alSym("__c0__"), alSym("x"), alSym("__c1__")}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("__op__"), alSym("k"), alSym("__b__")}},
				},
			},
		},
	}
}

// Symbol shorthand AIR templates (part 1).
// local
func xaAirRtW1nStmpl1() any {
	return []any{
		[]any{
			alSym("$x4"),
			[]any{alSym("__dp__"), alSym("__n__"), alSym("__v__")},
			[]any{
				alSym("store"),
				alSym("i8"),
				alSym("__dp__"),
				alSym("__n__"),
				[]any{alSym("trunc"), alSym("i8"), alSym("__v__")},
			},
		},
		[]any{
			alSym("$x5"),
			[]any{alSym("__p__"), alSym("__a__")},
			[]any{
				alSym("zext"),
				alSym("i64"),
				[]any{alSym("load"), alSym("i8"), alSym("__p__"), alSym("__a__")},
			},
		},
		[]any{
			alSym("$x6"),
			[]any{alSym("__p__"), alSym("__a__")},
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("__p__")}, alSym("__a__")},
		},
		[]any{
			alSym("$x14"),
			[]any{alSym("__a__"), alSym("__b__")},
			[]any{alSym("if"), alSym("__a__"), []any{alSym("ret"), alSym("__b__")}},
		},
		[]any{
			alSym("$x15"),
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{alSym("if"), alSym("__a__"), []any{alSym("set!"), alSym("__b__"), alSym("__c0__")}},
		},
		[]any{
			alSym("$x17"),
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{alSym("shr"), []any{alSym("umulh"), alSym("__a__"), alSym("__b__")}, alSym("__c0__")},
		},
		[]any{
			alSym("$x18"),
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{alSym("-"), alSym("__a__"), []any{alSym("*"), alSym("__b__"), alSym("__c0__")}},
		},
		[]any{
			alSym("$x19"),
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{alSym("shr"), []any{alSym("*"), alSym("__a__"), alSym("__b__")}, alSym("__c0__")},
		},
		[]any{
			alSym("$x20"),
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{alSym("or"), alSym("__a__"), []any{alSym("shl"), alSym("__b__"), alSym("__c0__")}},
		},
		[]any{
			alSym("$x21"),
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{alSym("and"), []any{alSym("shr"), alSym("__a__"), alSym("__b__")}, alSym("__c0__")},
		},
		[]any{
			alSym("$x22"),
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{alSym("+"), []any{alSym("*"), alSym("__a__"), alSym("__b__")}, alSym("__c0__")},
		},
		[]any{
			alSym("$x23"),
			[]any{alSym("__v__"), alSym("__a__")},
			[]any{alSym("set!"), alSym("__v__"), []any{alSym("+"), alSym("__v__"), alSym("__a__")}},
		},
		[]any{
			alSym("$x24"),
			[]any{alSym("__v__"), alSym("__a__")},
			[]any{alSym("set!"), alSym("__v__"), []any{alSym("-"), alSym("__v__"), alSym("__a__")}},
		},
		[]any{alSym("$x25"), []any{alSym("__a__")}, []any{alSym("select"), alSym("__a__"), 1, 0}},
		[]any{
			alSym("$x27"),
			[]any{alSym("__a__")},
			[]any{alSym("tailcall"), "rt_f64_box", alSym("__a__")},
		},
		[]any{
			alSym("$x28"),
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{alSym("or"), []any{alSym("shl"), alSym("__a__"), alSym("__b__")}, alSym("__c0__")},
		},
		[]any{
			alSym("$x29"),
			[]any{alSym("__p__"), alSym("__a__")},
			[]any{
				alSym("zext"),
				alSym("i64"),
				[]any{alSym("load"), alSym("i32"), alSym("__p__"), alSym("__a__")},
			},
		},
		[]any{
			alSym("$x30"),
			[]any{alSym("__a__")},
			[]any{
				alSym("load"),
				alSym("i16"),
				[]any{
					alSym("i64->ptr"),
					[]any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("__a__"), 1}},
				},
				0,
			},
		},
		[]any{
			alSym("$x31"),
			[]any{alSym("__a__"), alSym("__dp__"), alSym("__n__")},
			[]any{
				alSym("let*"),
				[]any{[]any{alSym("$x1"), 27, []any{[]any{alSym("__a__"), alSym("d8_w")}}}},
				[]any{alSym("store"), alSym("i64"), alSym("__dp__"), alSym("__n__"), alSym("d8_w")},
			},
		},
		[]any{
			alSym("$x32"),
			[]any{alSym("__a__"), alSym("__dp__")},
			[]any{
				alSym("if"),
				[]any{alSym("u<"), alSym("__a__"), 100},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("__a__"), 10},
					[]any{alSym("$x4"), alSym("__dp__"), 0, []any{alSym("+"), alSym("__a__"), 48}},
					[]any{alSym("store"), alSym("i16"), alSym("__dp__"), 0, []any{alSym("$x30"), alSym("__a__")}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("d4_h"),
						[]any{alSym("$x19"), alSym("__a__"), 5243, 19},
						alSym("d4_l"),
						[]any{alSym("$x18"), alSym("__a__"), alSym("d4_h"), 100},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("d4_h"), 10},
						[]any{
							alSym("progn"),
							[]any{alSym("$x4"), alSym("__dp__"), 0, []any{alSym("+"), alSym("d4_h"), 48}},
							[]any{alSym("store"), alSym("i16"), alSym("__dp__"), 1, []any{alSym("$x30"), alSym("d4_l")}},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i16"), alSym("__dp__"), 0, []any{alSym("$x30"), alSym("d4_h")}},
							[]any{alSym("store"), alSym("i16"), alSym("__dp__"), 2, []any{alSym("$x30"), alSym("d4_l")}},
						},
					},
				},
			},
		},
		[]any{
			alSym("$x33"),
			[]any{alSym("__a__"), alSym("__op__")},
			[]any{
				alSym("if"),
				[]any{alSym("u<"), alSym("__a__"), 10000},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("__a__"), 100},
					[]any{alSym("__op__"), []any{alSym("u<"), alSym("__a__"), 10}, 1, 2},
					[]any{alSym("__op__"), []any{alSym("u<"), alSym("__a__"), 1000}, 3, 4},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("__a__"), 1000000},
					[]any{alSym("__op__"), []any{alSym("u<"), alSym("__a__"), 100000}, 5, 6},
					[]any{alSym("__op__"), []any{alSym("u<"), alSym("__a__"), 10000000}, 7, 8},
				},
			},
		},
		[]any{
			alSym("$x34"),
			[]any{alSym("__a__")},
			[]any{
				alSym("if"),
				[]any{alSym("u<"), alSym("__a__"), 100},
				[]any{alSym("select"), []any{alSym("u<"), alSym("__a__"), 10}, 1, 2},
				[]any{alSym("select"), []any{alSym("u<"), alSym("__a__"), 1000}, 3, 4},
			},
		},
		[]any{
			alSym("$x35"),
			[]any{alSym("__r__"), alSym("__r1__"), alSym("__r2__")},
			[]any{
				alSym("or"),
				[]any{alSym("shr"), alSym("__r__"), alSym("jj")},
				[]any{
					alSym("shl"),
					[]any{
						alSym("+"),
						alSym("__r1__"),
						[]any{alSym("$x25"), []any{alSym("u<"), alSym("__r__"), alSym("__r2__")}},
					},
					alSym("sh"),
				},
			},
		},
		[]any{
			alSym("$x37"),
			[]any{alSym("__v__"), alSym("__w__")},
			[]any{
				alSym("while"),
				[]any{alSym("or"), []any{alSym(">"), alSym("__v__"), 0}, []any{alSym("=="), alSym("__w__"), 24}},
				[]any{
					alSym("$x9"),
					[]any{alSym("q"), []any{alSym("$x17"), alSym("__v__"), alSym("m10"), 3}},
					[]any{alSym("$x24"), alSym("__w__"), 1},
					[]any{
						alSym("$x4"),
						alSym("digs"),
						alSym("__w__"),
						[]any{alSym("+"), []any{alSym("$x18"), alSym("__v__"), alSym("q"), 10}, 48},
					},
					[]any{alSym("set!"), alSym("__v__"), alSym("q")},
				},
			},
		},
		[]any{
			alSym("$x39"),
			[]any{alSym("__fn__"), alSym("__n__"), alSym("__body__")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("cur"),
					[]any{alSym("hp-get")},
					alSym("nxt"),
					[]any{alSym("+"), alSym("cur"), alSym("totb")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
						[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
					},
					alSym("__fn__"),
				},
				[]any{alSym("hp-set"), alSym("nxt")},
				[]any{
					alSym("$x3"),
					[]any{alSym("i64->ptr"), alSym("cur")},
					0,
					[]any{alSym("$x28"), alSym("totb"), 8, 56},
					8,
					alSym("__n__"),
				},
				[]any{alSym("$x1"), 25, alSym("__body__")},
			},
		},
		[]any{
			alSym("$x40"),
			[]any{alSym("__a__"), alSym("__b__"), alSym("__c0__")},
			[]any{alSym("+"), []any{alSym("+"), alSym("__a__"), alSym("__b__")}, alSym("__c0__")},
		},
		[]any{
			alSym("$x42"),
			[]any{alSym("__w__")},
			[]any{alSym("and"), []any{alSym("$x6"), []any{alSym("-"), alSym("__w__"), 5}, 0}, 248},
		},
		[]any{
			alSym("$x45"),
			[]any{alSym("__p__"), alSym("__a__"), alSym("__v__")},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), alSym("__p__")},
				alSym("__a__"),
				alSym("__v__"),
			},
		},
		[]any{
			alSym("$x48"),
			[]any{alSym("__p__"), alSym("__a__"), alSym("__v__")},
			[]any{
				alSym("store-rel"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), alSym("__p__")},
				alSym("__a__"),
				alSym("__v__"),
			},
		},
		[]any{
			alSym("$x50"),
			[]any{alSym("__p__"), alSym("__a__"), alSym("__v__")},
			[]any{
				alSym("store"),
				alSym("val"),
				[]any{alSym("i64->ptr"), alSym("__p__")},
				alSym("__a__"),
				alSym("__v__"),
			},
		},
		[]any{
			alSym("$x51"),
			[]any{alSym("__p__"), alSym("__a__"), alSym("__v__")},
			[]any{
				alSym("store"),
				alSym("i32"),
				[]any{alSym("i64->ptr"), alSym("__p__")},
				alSym("__a__"),
				alSym("__v__"),
			},
		},
	}
}

// Compact f64 ops and u64 format routines (part 1).
// local
func xaAirRtW1nGrpa1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f64_add",
			0,
			"rt_w1n_f64_add_slow",
			[]any{alSym("$x0"), 21, alSym("fadd")},
		},
		[]any{alSym("routine"), "rt_w1n_f64_add_slow", 1, []any{alSym("$x0"), 21, alSym("fadd")}},
		[]any{
			alSym("routine"),
			"rt_b_f64_sub",
			0,
			"rt_w1n_f64_sub_slow",
			[]any{alSym("$x0"), 21, alSym("fsub")},
		},
		[]any{alSym("routine"), "rt_w1n_f64_sub_slow", 1, []any{alSym("$x0"), 21, alSym("fsub")}},
		[]any{
			alSym("routine"),
			"rt_b_f64_mul",
			0,
			"rt_w1n_f64_mul_slow",
			[]any{alSym("$x0"), 21, alSym("fmul")},
		},
		[]any{alSym("routine"), "rt_w1n_f64_mul_slow", 1, []any{alSym("$x0"), 21, alSym("fmul")}},
		[]any{
			alSym("routine"),
			"rt_b_f64_div",
			0,
			"rt_w1n_f64_div_slow",
			[]any{alSym("$x0"), 21, alSym("fdiv")},
		},
		[]any{alSym("routine"), "rt_w1n_f64_div_slow", 1, []any{alSym("$x0"), 21, alSym("fdiv")}},
		[]any{
			alSym("routine"),
			"rt_b_f64_lt",
			0,
			"rt_w1n_f64_lt_slow",
			[]any{alSym("$x0"), 22, alSym("f<")},
		},
		[]any{alSym("routine"), "rt_w1n_f64_lt_slow", 1, []any{alSym("$x0"), 22, alSym("f<")}},
		[]any{
			alSym("routine"),
			"rt_b_f64_gt",
			0,
			"rt_w1n_f64_gt_slow",
			[]any{alSym("$x0"), 22, alSym("f>")},
		},
		[]any{alSym("routine"), "rt_w1n_f64_gt_slow", 1, []any{alSym("$x0"), 22, alSym("f>")}},
		[]any{
			alSym("routine"),
			"rt_b_f64_eq",
			0,
			"rt_w1n_f64_eq_slow",
			[]any{alSym("$x0"), 22, alSym("f==")},
		},
		[]any{alSym("routine"), "rt_w1n_f64_eq_slow", 1, []any{alSym("$x0"), 22, alSym("f==")}},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_sum_u",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("f64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{alSym("$x1"), 33, []any{[]any{alSym("w"), "rt_w1n_err_not_f64v_f64"}}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym(">="), alSym("n"), 16384},
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						"rt_w1n_f64_sum_u_big",
						alSym("v"),
						alSym("n"),
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_f64_sum_chunk",
						alSym("v"),
						0,
						alSym("n"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
							0,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_f64_sum_u_big",
			7,
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
			alSym("n"),
			"rt_w1d_f64_sum_chunk",
			[]any{[]any{alSym("v")}},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_dot_u",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("f64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wa"),
					[]any{alSym("val->i64"), alSym("a")},
					alSym("wb"),
					[]any{alSym("val->i64"), alSym("b")},
				},
				[]any{
					alSym("$x1"),
					33,
					[]any{
						[]any{alSym("wa"), "rt_w1n_err_not_f64v_f64"},
						[]any{alSym("wb"), "rt_w1n_err_not_f64v_f64"},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("!="),
							alSym("na"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
						"rt_w1n_prim_oob_f64",
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym(">="), alSym("na"), 16384},
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						"rt_w1n_f64_dot_u_big",
						alSym("a"),
						alSym("b"),
						alSym("na"),
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_f64_dot_chunk",
						alSym("a"),
						alSym("b"),
						0,
						alSym("na"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
							0,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_f64_dot_u_big",
			7,
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("na"), alSym("i64")},
			},
			alSym("na"),
			"rt_w1d_f64_dot_chunk",
			[]any{[]any{alSym("a")}, []any{alSym("b")}},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_err_not_f64v_f64",
			9,
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("f64"),
			[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
			[]any{alSym("f"), 0.0},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_prim_oob_f64",
			9,
			nil,
			alSym("f64"),
			[]any{alSym("call-void"), "rt_prim_oob"},
			[]any{alSym("f"), 0.0},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_err_not_f64_val",
			9,
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("val"),
			[]any{alSym("call-void"), "rt_err_not_f64", alSym("w")},
			[]any{nil},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_axpy_u",
			[]any{
				[]any{alSym("sc"), alSym("f64")},
				[]any{alSym("x"), alSym("val")},
				[]any{alSym("y"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wx"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("wy"),
					[]any{alSym("val->i64"), alSym("y")},
				},
				[]any{
					alSym("$x1"),
					33,
					[]any{
						[]any{alSym("wx"), "rt_w1d_err_not_f64v_val"},
						[]any{alSym("wy"), "rt_w1d_err_not_f64v_val"},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("nx"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wx"), 5}},
							8,
						},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("!="), alSym("nx"), []any{alSym("$x6"), []any{alSym("-"), alSym("wy"), 5}, 8}},
						"rt_prim_oob_val",
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						"rt_w1n_f64_vec_axpy_u_slow",
						alSym("sc"),
						alSym("x"),
						alSym("y"),
						alSym("nx"),
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("totb"),
							[]any{alSym("+"), 16, []any{alSym("shl"), alSym("nx"), 3}},
							alSym("cur"),
							[]any{alSym("hp-get")},
							alSym("nxt"),
							[]any{alSym("+"), alSym("cur"), alSym("totb")},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), alSym("nxt"), alSym("cur")},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							},
							"rt_w1n_f64_vec_axpy_u_slow",
							alSym("sc"),
							alSym("x"),
							alSym("y"),
							alSym("nx"),
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("cur")},
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
							8,
							alSym("nx"),
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("has_avx"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
										0,
									},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_f64_axpy_lanes",
								[]any{alSym("+"), alSym("cur"), 16},
								[]any{alSym("+"), alSym("wx"), 11},
								[]any{alSym("+"), alSym("wy"), 11},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("has_avx"), 0},
									[]any{alSym("shr"), alSym("nx"), 2},
									0,
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("has_avx"), 0},
									[]any{alSym("and"), alSym("nx"), 3},
									alSym("nx"),
								},
								alSym("sc"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_f64_vec_axpy_u_slow",
			10,
			[]any{
				[]any{alSym("sc"), alSym("f64")},
				[]any{alSym("x"), alSym("val")},
				[]any{alSym("y"), alSym("val")},
				[]any{alSym("nx"), alSym("i64")},
			},
			alSym("nx"),
			[]any{
				[]any{
					[]any{
						alSym("has_avx"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
							0,
						},
					},
				},
			},
			[]any{
				[]any{
					[]any{
						alSym("tailcall"),
						"rt_w1d_f64_axpy_lanes",
						[]any{alSym("+"), alSym("p"), 16},
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("x")}, 11},
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("y")}, 11},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("has_avx"), 0},
							[]any{alSym("shr"), alSym("nx"), 2},
							0,
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("has_avx"), 0},
							[]any{alSym("and"), alSym("nx"), 3},
							alSym("nx"),
						},
						alSym("sc"),
						[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f64_vec_axpy_u",
			[]any{
				[]any{alSym("sc"), alSym("f64")},
				[]any{alSym("x"), alSym("val")},
				[]any{alSym("y"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				"rt_b_f64_vec_axpy_u",
				alSym("sc"),
				alSym("x"),
				alSym("y"),
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wx"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("wy"),
					[]any{alSym("val->i64"), alSym("y")},
				},
				[]any{
					alSym("$x1"),
					33,
					[]any{
						[]any{alSym("wx"), "rt_w1d_err_not_f64v_val"},
						[]any{alSym("wy"), "rt_w1d_err_not_f64v_val"},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("oy"),
						[]any{alSym("-"), alSym("wy"), 5},
						alSym("ns"),
						[]any{alSym("tc-load"), alSym("nursery-start")},
						alSym("ab"),
						[]any{alSym("tc-load"), alSym("arena-base")},
						alSym("ne"),
						[]any{alSym("tc-load"), alSym("nursery-end")},
						alSym("lo"),
						[]any{alSym("select"), []any{alSym("u<"), alSym("ns"), alSym("ab")}, alSym("ab"), alSym("ns")},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), alSym("oy"), alSym("lo")},
								[]any{alSym("u>="), alSym("oy"), alSym("ne")},
							},
							[]any{
								alSym("or"),
								[]any{alSym("!="), alSym("ab"), 0},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{
									alSym("and"),
									[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
									[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
								},
								[]any{alSym("u<"), alSym("oy"), []any{alSym("tc-load"), alSym("old-start")}},
								[]any{alSym("u>="), alSym("oy"), []any{alSym("tc-load"), alSym("old-bump")}},
							},
						},
						"rt_b_f64_vec_axpy_u",
						alSym("sc"),
						alSym("x"),
						alSym("y"),
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("nx"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wx"), 5}},
								8,
							},
							alSym("has_avx"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
						},
						[]any{
							alSym("$x16"),
							[]any{alSym("!="), alSym("nx"), []any{alSym("$x6"), alSym("oy"), 8}},
							"rt_prim_oob_val",
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_f64_axpy_lanes",
							[]any{alSym("+"), alSym("wy"), 11},
							[]any{alSym("+"), alSym("wx"), 11},
							[]any{alSym("+"), alSym("wy"), 11},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_avx"), 0},
								[]any{alSym("shr"), alSym("nx"), 2},
								0,
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_avx"), 0},
								[]any{alSym("and"), alSym("nx"), 3},
								alSym("nx"),
							},
							alSym("sc"),
							alSym("y"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_scale_u",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("sc"), alSym("f64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{alSym("$x1"), 33, []any{[]any{alSym("wv"), "rt_w1d_err_not_f64v_val"}}},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("n"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
							8,
						},
						alSym("totb"),
						[]any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						"rt_w1n_f64_vec_scale_u_slow",
						alSym("v"),
						alSym("sc"),
						alSym("n"),
					},
					[]any{
						alSym("$x39"),
						[]any{alSym("tailcall"), "rt_w1n_f64_vec_scale_u_slow", alSym("v"), alSym("sc"), alSym("n")},
						alSym("n"),
						[]any{
							[]any{
								[]any{
									alSym("call-void"),
									"rt_w1d_f64_scale_lanes",
									[]any{alSym("+"), alSym("cur"), 16},
									[]any{alSym("+"), alSym("wv"), 11},
									alSym("n"),
									alSym("sc"),
								},
							},
							[]any{[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}}},
						},
					},
				},
			},
		},
	}
}

// Compact f64 ops and u64 format routines (part 2).
// local
func xaAirRtW1nGrpa2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1n_f64_vec_scale_u_slow",
			10,
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("sc"), alSym("f64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("n"),
			nil,
			[]any{
				[]any{
					[]any{
						alSym("call-void"),
						"rt_w1d_f64_scale_lanes",
						[]any{alSym("+"), alSym("p"), 16},
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
						alSym("n"),
						alSym("sc"),
					},
				},
				[]any{[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_fmt_u64_d8",
			[]any{[]any{alSym("$x7"), alSym("u"), alSym("neg")}},
			alSym("val"),
			[]any{
				alSym("if"),
				[]any{alSym("u<"), alSym("u"), 1000000},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("tbl_i"),
						[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_digits100"}}, 14},
						alSym("q"),
						[]any{alSym("$x19"), alSym("u"), 109951163, 40},
						alSym("r"),
						[]any{alSym("$x18"), alSym("u"), alSym("q"), 10000},
						alSym("rhi"),
						[]any{alSym("$x19"), alSym("r"), 5243, 19},
						alSym("rlo"),
						[]any{alSym("$x18"), alSym("r"), alSym("rhi"), 100},
						alSym("lo4"),
						[]any{
							alSym("$x20"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("$x30"), alSym("rhi")}},
							[]any{alSym("zext"), alSym("i64"), []any{alSym("$x30"), alSym("rlo")}},
							16,
						},
						alSym("out_d"),
						0,
						alSym("slen"),
						0,
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("q"), 10},
						[]any{
							alSym("progn"),
							[]any{
								alSym("$x10"),
								alSym("out_d"),
								[]any{alSym("$x20"), []any{alSym("+"), alSym("q"), 48}, alSym("lo4"), 8},
								alSym("slen"),
								5,
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("$x10"),
								alSym("out_d"),
								[]any{
									alSym("$x20"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i16"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("q"), 1}}},
											0,
										},
									},
									alSym("lo4"),
									16,
								},
								alSym("slen"),
								6,
							},
						},
					},
					[]any{
						alSym("$x12"),
						alSym("neg"),
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("out_d"), []any{alSym("$x28"), alSym("out_d"), 8, 45}},
							[]any{alSym("$x23"), alSym("slen"), 1},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{alSym("hp"), []any{alSym("hp-get")}, alSym("end"), []any{alSym("+"), alSym("hp"), 24}},
						[]any{
							alSym("$x1"),
							55,
							[]any{
								[]any{
									[]any{alSym("tailcall"), "rt_w1n_fmt_short_slow", alSym("out_d"), alSym("slen")},
									6160,
									alSym("slen"),
									[]any{[]any{[]any{alSym("store"), alSym("i64"), alSym("p"), 16, alSym("out_d")}}},
								},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{[]any{alSym("$x1"), 27, []any{[]any{alSym("u"), alSym("sw_o")}}}},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("u"), 10000000},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("digits"),
								[]any{alSym("shr"), alSym("sw_o"), 8},
								alSym("hp"),
								[]any{alSym("hp-get")},
							},
							[]any{
								alSym("$x13"),
								alSym("neg"),
								[]any{
									alSym("let"),
									[]any{[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("hp"), 24}}},
									[]any{
										alSym("$x1"),
										55,
										[]any{
											[]any{
												[]any{alSym("tailcall"), "rt_w1n_fmt_short_slow", alSym("digits"), 7},
												6160,
												7,
												[]any{[]any{[]any{alSym("store"), alSym("i64"), alSym("p"), 16, alSym("digits")}}},
											},
										},
									},
								},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("out_d"),
										[]any{alSym("or"), []any{alSym("shl"), alSym("digits"), 8}, 45},
										alSym("end"),
										[]any{alSym("+"), alSym("hp"), 32},
									},
									[]any{
										alSym("$x1"),
										55,
										[]any{
											[]any{
												[]any{alSym("tailcall"), "rt_w1n_fmt_short_slow", alSym("out_d"), 8},
												8208,
												8,
												[]any{
													[]any{[]any{alSym("store"), alSym("i64"), alSym("p"), 16, alSym("out_d")}},
													[]any{[]any{alSym("store"), alSym("i64"), alSym("p"), 24, 0}},
												},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("$x8"),
							[]any{alSym("hp"), []any{alSym("hp-get")}, alSym("end"), []any{alSym("+"), alSym("hp"), 32}},
							[]any{
								alSym("$x13"),
								alSym("neg"),
								[]any{
									alSym("progn"),
									[]any{
										alSym("$x1"),
										55,
										[]any{
											[]any{
												[]any{alSym("tailcall"), "rt_w1n_fmt_short_slow", alSym("sw_o"), 8},
												8208,
												8,
												[]any{
													[]any{[]any{alSym("store"), alSym("i64"), alSym("p"), 16, alSym("sw_o")}},
													[]any{[]any{alSym("store"), alSym("i64"), alSym("p"), 24, 0}},
												},
											},
										},
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("$x1"),
										55,
										[]any{
											[]any{
												[]any{alSym("tailcall"), "rt_w1n_fmt_neg8_slow", alSym("sw_o")},
												8208,
												9,
												[]any{
													[]any{[]any{alSym("store"), alSym("i64"), alSym("p"), 24, 0}},
													[]any{[]any{alSym("store"), alSym("i8"), alSym("p"), 16, []any{alSym("trunc"), alSym("i8"), 45}}},
													[]any{[]any{alSym("store"), alSym("i64"), alSym("p"), 17, alSym("sw_o")}},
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
		},
		[]any{
			alSym("routine"),
			"rt_w1n_fmt_u64_long",
			[]any{[]any{alSym("$x7"), alSym("u"), alSym("neg")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("q1"),
					[]any{alSym("$x17"), alSym("u"), -6067343680855748867, 26},
					alSym("r0"),
					[]any{alSym("-"), alSym("u"), []any{alSym("*"), alSym("q1"), 100000000}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("q1"), 10000},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("q1"), 100000000},
						[]any{alSym("tailcall"), "rt_w1n_fmt_u64_d16", alSym("q1"), alSym("r0"), alSym("neg")},
						[]any{alSym("tailcall"), "rt_w1n_fmt_u64_d20", alSym("q1"), alSym("r0"), alSym("neg")},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("hi_len"),
						[]any{alSym("$x34"), alSym("q1")},
						alSym("tot_len"),
						[]any{alSym("$x40"), alSym("hi_len"), 8, alSym("neg")},
						alSym("hp"),
						[]any{alSym("hp-get")},
						alSym("end"),
						[]any{alSym("+"), alSym("hp"), 32},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("u<"), alSym("end"), alSym("hp")},
							[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
						},
						"rt_w1n_fmt_d16_slow",
						alSym("q1"),
						alSym("r0"),
						alSym("hi_len"),
						alSym("neg"),
					},
					[]any{alSym("hp-set"), alSym("end")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}},
							[]any{
								alSym("p0"),
								alSym("ptr"),
								[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), 16, alSym("neg")}},
							},
							[]any{alSym("dst"), alSym("ptr"), []any{alSym("ptr+"), alSym("p0"), alSym("hi_len")}},
							[]any{
								alSym("tbl_i"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_digits100"}}, 14},
							},
						},
						[]any{alSym("$x3"), alSym("p"), 0, 8208, 8, alSym("tot_len"), 24, 0},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("neg"), 0},
							[]any{alSym("store"), alSym("i8"), alSym("p"), 16, []any{alSym("trunc"), alSym("i8"), 45}},
						},
						[]any{alSym("$x32"), alSym("q1"), alSym("p0")},
						[]any{alSym("$x31"), alSym("r0"), alSym("dst"), 0},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_fmt_u64_d16",
			[]any{[]any{alSym("$x7"), alSym("q1"), alSym("r0"), alSym("neg")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("qa"),
					[]any{alSym("$x19"), alSym("q1"), 109951163, 40},
					alSym("qb"),
					[]any{alSym("$x18"), alSym("q1"), alSym("qa"), 10000},
					alSym("qal"),
					[]any{alSym("$x34"), alSym("qa")},
					alSym("tot_len"),
					[]any{alSym("$x40"), alSym("qal"), 12, alSym("neg")},
					alSym("totb"),
					[]any{alSym("select"), []any{alSym("u<="), alSym("tot_len"), 15}, 32, 40},
					alSym("hp"),
					[]any{alSym("hp-get")},
					alSym("end"),
					[]any{alSym("+"), alSym("hp"), alSym("totb")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("end"), alSym("hp")},
						[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
					},
					"rt_w1n_fmt_d16_slow",
					alSym("q1"),
					alSym("r0"),
					[]any{alSym("+"), alSym("qal"), 4},
					alSym("neg"),
				},
				[]any{alSym("hp-set"), alSym("end")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}},
						[]any{
							alSym("p0"),
							alSym("ptr"),
							[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), 16, alSym("neg")}},
						},
						[]any{alSym("pb"), alSym("ptr"), []any{alSym("ptr+"), alSym("p0"), alSym("qal")}},
						[]any{
							alSym("tbl_i"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_digits100"}}, 14},
						},
					},
					[]any{
						alSym("$x3"),
						alSym("p"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
						8,
						alSym("tot_len"),
						[]any{alSym("-"), alSym("totb"), 8},
						0,
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("neg"), 0},
						[]any{alSym("store"), alSym("i8"), alSym("p"), 16, []any{alSym("trunc"), alSym("i8"), 45}},
					},
					[]any{alSym("$x32"), alSym("qa"), alSym("p0")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("qbh"),
							[]any{alSym("$x19"), alSym("qb"), 5243, 19},
							alSym("qbl"),
							[]any{alSym("$x18"), alSym("qb"), alSym("qbh"), 100},
						},
						[]any{alSym("store"), alSym("i16"), alSym("pb"), 0, []any{alSym("$x30"), alSym("qbh")}},
						[]any{alSym("store"), alSym("i16"), alSym("pb"), 2, []any{alSym("$x30"), alSym("qbl")}},
					},
					[]any{alSym("$x31"), alSym("r0"), alSym("pb"), 4},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
				},
			},
		},
	}
}

// Compact f64 ops and u64 format routines (part 3).
// local
func xaAirRtW1nGrpa3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1n_fmt_u64_d20",
			[]any{[]any{alSym("$x7"), alSym("q1"), alSym("r0"), alSym("neg")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("q2"),
					[]any{alSym("shr"), []any{alSym("umulh"), alSym("q1"), -6067343680855748867}, 26},
					alSym("r1"),
					[]any{alSym("$x18"), alSym("q1"), alSym("q2"), 100000000},
					alSym("tlen"),
					[]any{alSym("$x34"), alSym("q2")},
					alSym("tot_len"),
					[]any{alSym("$x40"), alSym("tlen"), 16, alSym("neg")},
					alSym("hp"),
					[]any{alSym("hp-get")},
					alSym("end"),
					[]any{alSym("+"), alSym("hp"), 40},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("end"), alSym("hp")},
						[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
					},
					"rt_w1n_fmt_d20_slow",
					alSym("q2"),
					alSym("r1"),
					alSym("r0"),
					alSym("tlen"),
					alSym("neg"),
				},
				[]any{alSym("hp-set"), alSym("end")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}},
						[]any{
							alSym("p0"),
							alSym("ptr"),
							[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), 16, alSym("neg")}},
						},
						[]any{alSym("dst"), alSym("ptr"), []any{alSym("ptr+"), alSym("p0"), alSym("tlen")}},
					},
					[]any{alSym("$x3"), alSym("p"), 0, 10256, 8, alSym("tot_len"), 32, 0},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("neg"), 0},
						[]any{alSym("store"), alSym("i8"), alSym("p"), 16, []any{alSym("trunc"), alSym("i8"), 45}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("tbl_i"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_digits100"}}, 14},
							},
						},
						[]any{alSym("$x32"), alSym("q2"), alSym("p0")},
						[]any{alSym("$x31"), alSym("r1"), alSym("dst"), 0},
						[]any{alSym("$x31"), alSym("r0"), alSym("dst"), 8},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_fmt_d16_slow",
			[]any{[]any{alSym("$x7"), alSym("q1"), alSym("r0"), alSym("hi_len"), alSym("neg")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tot_len"), alSym("i64"), []any{alSym("$x40"), alSym("hi_len"), 8, alSym("neg")}},
					[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot_len")}},
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
					},
					[]any{
						alSym("p0"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), 16, alSym("neg")}},
					},
					[]any{
						alSym("tbl_i"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_digits100"}}, 14},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("neg"), 0},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 16, []any{alSym("trunc"), alSym("i8"), 45}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("q1"), 10000},
					[]any{alSym("$x32"), alSym("q1"), alSym("p0")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("qa"),
								[]any{alSym("$x19"), alSym("q1"), 109951163, 40},
								alSym("qb"),
								[]any{alSym("$x18"), alSym("q1"), alSym("qa"), 10000},
								alSym("qbh"),
								[]any{alSym("$x19"), alSym("qb"), 5243, 19},
								alSym("qbl"),
								[]any{alSym("$x18"), alSym("qb"), alSym("qbh"), 100},
							},
							[]any{
								alSym("pb"),
								alSym("ptr"),
								[]any{alSym("ptr+"), alSym("p0"), []any{alSym("-"), alSym("hi_len"), 4}},
							},
						},
						[]any{alSym("$x32"), alSym("qa"), alSym("p0")},
						[]any{alSym("store"), alSym("i16"), alSym("pb"), 0, []any{alSym("$x30"), alSym("qbh")}},
						[]any{alSym("store"), alSym("i16"), alSym("pb"), 2, []any{alSym("$x30"), alSym("qbl")}},
					},
				},
				[]any{alSym("$x31"), alSym("r0"), []any{alSym("ptr+"), alSym("p0"), alSym("hi_len")}, 0},
				[]any{alSym("ret"), alSym("s")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_fmt_d20_slow",
			[]any{[]any{alSym("$x7"), alSym("q2"), alSym("r1"), alSym("r0"), alSym("tlen"), alSym("neg")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tot_len"), alSym("i64"), []any{alSym("$x40"), alSym("tlen"), 16, alSym("neg")}},
					[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot_len")}},
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
					},
					[]any{
						alSym("p0"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), 16, alSym("neg")}},
					},
					[]any{alSym("dst"), alSym("ptr"), []any{alSym("ptr+"), alSym("p0"), alSym("tlen")}},
					[]any{
						alSym("tbl_i"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_digits100"}}, 14},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("neg"), 0},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 16, []any{alSym("trunc"), alSym("i8"), 45}},
				},
				[]any{alSym("$x32"), alSym("q2"), alSym("p0")},
				[]any{alSym("$x31"), alSym("r1"), alSym("dst"), 0},
				[]any{alSym("$x31"), alSym("r0"), alSym("dst"), 8},
				[]any{alSym("ret"), alSym("s")},
			},
		},
	}
}

// Compact Ryu formatting routines (part 1).
// local
func xaAirRtW1nGrpb1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_ryu_format",
			[]any{[]any{alSym("$x7"), alSym("abs_bits"), alSym("sign")}, []any{alSym("buf"), alSym("ptr")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("ieee_exp"), []any{alSym("shr"), alSym("abs_bits"), 52}},
				[]any{
					alSym("$x16"),
					[]any{alSym("u>="), []any{alSym("-"), alSym("ieee_exp"), 872}, 421},
					"rt_ryu",
					alSym("abs_bits"),
					alSym("sign"),
					alSym("buf"),
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("ieee_mant"),
						[]any{alSym("and"), alSym("abs_bits"), 4503599627370495},
						alSym("m2"),
						[]any{alSym("or"), alSym("ieee_mant"), 4503599627370496},
						alSym("e2"),
						[]any{alSym("-"), alSym("ieee_exp"), 1077},
						alSym("mm_shift"),
						[]any{alSym("select"), []any{alSym("!="), alSym("ieee_mant"), 0}, 1, 0},
						alSym("even"),
						[]any{alSym("xor"), []any{alSym("and"), alSym("ieee_mant"), 1}, 1},
						alSym("mv"),
						[]any{alSym("shl"), alSym("m2"), 2},
						alSym("ix"),
						0,
						alSym("tbl"),
						0,
						alSym("jf"),
						[]any{
							alSym("$x28"),
							alSym("sign"),
							8,
							[]any{alSym("$x20"), []any{alSym("shl"), alSym("even"), 9}, alSym("mm_shift"), 13},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("e2"), 0},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("q"),
								[]any{
									alSym("-"),
									[]any{alSym("$x19"), alSym("e2"), 78913, 18},
									[]any{alSym("select"), []any{alSym(">"), alSym("e2"), 3}, 1, 0},
								},
							},
							[]any{
								alSym("$x10"),
								alSym("ix"),
								alSym("q"),
								alSym("tbl"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_ryu_hot_inv"}},
								alSym("jf"),
								[]any{
									alSym("or"),
									alSym("jf"),
									[]any{
										alSym("$x20"),
										[]any{
											alSym("+"),
											[]any{
												alSym("-"),
												[]any{alSym("+"), []any{alSym("$x19"), alSym("q"), 1217359, 19}, alSym("q")},
												alSym("e2"),
											},
											61,
										},
										alSym("q"),
										16,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("q"), 21},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("dp"),
											alSym("ptr"),
											[]any{
												alSym("ptr+"),
												[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_p5div"}}},
												[]any{alSym("shl"), alSym("q"), 4},
											},
										},
										[]any{
											alSym("$x2"),
											alSym("inv"),
											[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
											alSym("lim"),
											[]any{alSym("load"), alSym("i64"), alSym("dp"), 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u<="), []any{alSym("*"), alSym("mv"), -3689348814741910323}, 3689348814741910323},
										[]any{
											alSym("$x15"),
											[]any{alSym("u<="), []any{alSym("*"), alSym("mv"), alSym("inv")}, alSym("lim")},
											alSym("jf"),
											[]any{alSym("or"), alSym("jf"), 1024},
										},
										[]any{
											alSym("$x12"),
											alSym("even"),
											[]any{
												alSym("$x15"),
												[]any{
													alSym("u<="),
													[]any{
														alSym("*"),
														[]any{alSym("-"), alSym("mv"), []any{alSym("+"), 1, alSym("mm_shift")}},
														alSym("inv"),
													},
													alSym("lim"),
												},
												alSym("jf"),
												[]any{alSym("or"), alSym("jf"), 2048},
											},
											[]any{
												alSym("$x15"),
												[]any{
													alSym("u<="),
													[]any{alSym("*"), []any{alSym("+"), alSym("mv"), 2}, alSym("inv")},
													alSym("lim"),
												},
												alSym("jf"),
												[]any{alSym("or"), alSym("jf"), 4096},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("ae2"),
								[]any{alSym("-"), 0, alSym("e2")},
								alSym("q"),
								[]any{
									alSym("-"),
									[]any{alSym("$x19"), alSym("ae2"), 732923, 20},
									[]any{alSym("select"), []any{alSym(">"), alSym("ae2"), 1}, 1, 0},
								},
								alSym("ii"),
								[]any{alSym("-"), alSym("ae2"), alSym("q")},
							},
							[]any{
								alSym("$x10"),
								alSym("ix"),
								alSym("ii"),
								alSym("tbl"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_ryu_hot_pos"}},
								alSym("jf"),
								[]any{
									alSym("or"),
									alSym("jf"),
									[]any{
										alSym("$x20"),
										[]any{
											alSym("+"),
											[]any{alSym("-"), alSym("q"), []any{alSym("$x19"), alSym("ii"), 1217359, 19}},
											60,
										},
										[]any{alSym("+"), alSym("q"), alSym("e2")},
										16,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("q"), 1},
								[]any{
									alSym("set!"),
									alSym("jf"),
									[]any{
										alSym("or"),
										alSym("jf"),
										[]any{alSym("select"), []any{alSym("!="), alSym("even"), 0}, 3072, 5120},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("q"), 63},
									[]any{
										alSym("$x13"),
										[]any{alSym("and"), alSym("mv"), []any{alSym("-"), []any{alSym("shl"), 1, alSym("q")}, 1}},
										[]any{alSym("set!"), alSym("jf"), []any{alSym("or"), alSym("jf"), 1024}},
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
								alSym("ptr"),
								[]any{
									alSym("ptr+"),
									[]any{alSym("i64->ptr"), alSym("tbl")},
									[]any{alSym("shl"), alSym("ix"), 4},
								},
							},
							[]any{
								alSym("$x2"),
								alSym("elo"),
								[]any{alSym("load"), alSym("i64"), alSym("ep"), 0},
								alSym("ehi"),
								[]any{alSym("load"), alSym("i64"), alSym("ep"), 8},
								alSym("jj"),
								[]any{alSym("and"), alSym("jf"), 63},
								alSym("sh"),
								[]any{alSym("-"), 64, alSym("jj")},
							},
							[]any{alSym("$x1"), 36, []any{[]any{alSym("mv"), alSym("rl"), alSym("rh"), alSym("rm")}}},
							[]any{
								alSym("$x2"),
								alSym("vr"),
								[]any{alSym("$x35"), alSym("rm"), alSym("rh"), alSym("rl")},
								alSym("mp"),
								[]any{alSym("+"), alSym("mv"), 2},
							},
							[]any{alSym("$x1"), 36, []any{[]any{alSym("mp"), alSym("pl"), alSym("ph"), alSym("pm")}}},
							[]any{
								alSym("$x2"),
								alSym("vp"),
								[]any{
									alSym("-"),
									[]any{alSym("$x35"), alSym("pm"), alSym("ph"), alSym("pl")},
									[]any{alSym("$x21"), alSym("jf"), 12, 1},
								},
								alSym("mn"),
								[]any{alSym("-"), alSym("mv"), []any{alSym("+"), 1, []any{alSym("$x21"), alSym("jf"), 13, 1}}},
							},
							[]any{alSym("$x1"), 36, []any{[]any{alSym("mn"), alSym("nl"), alSym("nh"), alSym("nm")}}},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1n_ryu_shorten",
							alSym("vr"),
							alSym("vp"),
							[]any{alSym("$x35"), alSym("nm"), alSym("nh"), alSym("nl")},
							alSym("jf"),
							alSym("buf"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ryu",
			[]any{[]any{alSym("$x7"), alSym("abs_bits"), alSym("sign")}, []any{alSym("buf"), alSym("ptr")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ieee_exp"),
					[]any{alSym("shr"), alSym("abs_bits"), 52},
					alSym("ieee_mant"),
					[]any{alSym("and"), alSym("abs_bits"), 4503599627370495},
					alSym("m2"),
					[]any{
						alSym("select"),
						[]any{alSym("=="), alSym("ieee_exp"), 0},
						alSym("ieee_mant"),
						[]any{alSym("or"), alSym("ieee_mant"), 4503599627370496},
					},
					alSym("e2"),
					[]any{
						alSym("-"),
						[]any{alSym("select"), []any{alSym("=="), alSym("ieee_exp"), 0}, 1, alSym("ieee_exp")},
						1077,
					},
					alSym("mm_shift"),
					[]any{
						alSym("select"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), alSym("ieee_mant"), 0},
							[]any{alSym("u<="), alSym("ieee_exp"), 1},
						},
						1,
						0,
					},
					alSym("even"),
					[]any{alSym("xor"), []any{alSym("and"), alSym("ieee_mant"), 1}, 1},
					alSym("mv"),
					[]any{alSym("shl"), alSym("m2"), 2},
					alSym("ix"),
					0,
					alSym("jf"),
					[]any{
						alSym("$x28"),
						alSym("sign"),
						8,
						[]any{alSym("$x20"), []any{alSym("shl"), alSym("even"), 9}, alSym("mm_shift"), 13},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("e2"), 0},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("q"),
							[]any{
								alSym("-"),
								[]any{alSym("$x19"), alSym("e2"), 78913, 18},
								[]any{alSym("select"), []any{alSym(">"), alSym("e2"), 3}, 1, 0},
							},
						},
						[]any{
							alSym("$x10"),
							alSym("ix"),
							alSym("q"),
							alSym("jf"),
							[]any{
								alSym("or"),
								alSym("jf"),
								[]any{
									alSym("$x20"),
									[]any{
										alSym("+"),
										[]any{
											alSym("-"),
											[]any{alSym("+"), []any{alSym("$x19"), alSym("q"), 1217359, 19}, alSym("q")},
											alSym("e2"),
										},
										61,
									},
									alSym("q"),
									16,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("q"), 21},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("dp"),
										alSym("ptr"),
										[]any{
											alSym("ptr+"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_p5div"}}},
											[]any{alSym("shl"), alSym("q"), 4},
										},
									},
									[]any{
										alSym("$x2"),
										alSym("inv"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
										alSym("lim"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), []any{alSym("*"), alSym("mv"), -3689348814741910323}, 3689348814741910323},
									[]any{
										alSym("$x15"),
										[]any{alSym("u<="), []any{alSym("*"), alSym("mv"), alSym("inv")}, alSym("lim")},
										alSym("jf"),
										[]any{alSym("or"), alSym("jf"), 1024},
									},
									[]any{
										alSym("$x12"),
										alSym("even"),
										[]any{
											alSym("$x15"),
											[]any{
												alSym("u<="),
												[]any{
													alSym("*"),
													[]any{alSym("-"), alSym("mv"), []any{alSym("+"), 1, alSym("mm_shift")}},
													alSym("inv"),
												},
												alSym("lim"),
											},
											alSym("jf"),
											[]any{alSym("or"), alSym("jf"), 2048},
										},
										[]any{
											alSym("$x15"),
											[]any{
												alSym("u<="),
												[]any{alSym("*"), []any{alSym("+"), alSym("mv"), 2}, alSym("inv")},
												alSym("lim"),
											},
											alSym("jf"),
											[]any{alSym("or"), alSym("jf"), 4096},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ae2"),
							[]any{alSym("-"), 0, alSym("e2")},
							alSym("q"),
							[]any{
								alSym("-"),
								[]any{alSym("$x19"), alSym("ae2"), 732923, 20},
								[]any{alSym("select"), []any{alSym(">"), alSym("ae2"), 1}, 1, 0},
							},
							alSym("ii"),
							[]any{alSym("-"), alSym("ae2"), alSym("q")},
						},
						[]any{
							alSym("$x10"),
							alSym("ix"),
							alSym("ii"),
							alSym("jf"),
							[]any{
								alSym("or"),
								alSym("jf"),
								[]any{
									alSym("$x20"),
									[]any{
										alSym("+"),
										[]any{alSym("-"), alSym("q"), []any{alSym("$x19"), alSym("ii"), 1217359, 19}},
										60,
									},
									[]any{alSym("+"), alSym("q"), alSym("e2")},
									16,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("q"), 1},
							[]any{
								alSym("set!"),
								alSym("jf"),
								[]any{
									alSym("or"),
									alSym("jf"),
									[]any{alSym("select"), []any{alSym("!="), alSym("even"), 0}, 3072, 5120},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("q"), 63},
								[]any{
									alSym("$x13"),
									[]any{alSym("and"), alSym("mv"), []any{alSym("-"), []any{alSym("shl"), 1, alSym("q")}, 1}},
									[]any{alSym("set!"), alSym("jf"), []any{alSym("or"), alSym("jf"), 1024}},
								},
							},
						},
					},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("elo"), alSym("i64")}, []any{alSym("ehi"), alSym("i64")}},
					[]any{
						alSym("call"),
						"rt_ryu_ent_mv",
						alSym("ix"),
						[]any{alSym("select"), []any{alSym(">="), alSym("e2"), 0}, 1, 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("jj"),
								[]any{alSym("and"), alSym("jf"), 63},
								alSym("sh"),
								[]any{alSym("-"), 64, alSym("jj")},
							},
							[]any{alSym("$x1"), 36, []any{[]any{alSym("mv"), alSym("rl"), alSym("rh"), alSym("rm")}}},
							[]any{
								alSym("$x2"),
								alSym("vr"),
								[]any{alSym("$x35"), alSym("rm"), alSym("rh"), alSym("rl")},
								alSym("mp"),
								[]any{alSym("+"), alSym("mv"), 2},
							},
							[]any{alSym("$x1"), 36, []any{[]any{alSym("mp"), alSym("pl"), alSym("ph"), alSym("pm")}}},
							[]any{
								alSym("$x2"),
								alSym("vp"),
								[]any{
									alSym("-"),
									[]any{alSym("$x35"), alSym("pm"), alSym("ph"), alSym("pl")},
									[]any{alSym("$x21"), alSym("jf"), 12, 1},
								},
								alSym("mn"),
								[]any{alSym("-"), alSym("mv"), []any{alSym("+"), 1, []any{alSym("$x21"), alSym("jf"), 13, 1}}},
							},
							[]any{alSym("$x1"), 36, []any{[]any{alSym("mn"), alSym("nl"), alSym("nh"), alSym("nm")}}},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1n_ryu_shorten",
							alSym("vr"),
							alSym("vp"),
							[]any{alSym("$x35"), alSym("nm"), alSym("nh"), alSym("nl")},
							alSym("jf"),
							alSym("buf"),
						},
					},
				},
			},
		},
	}
}

// Compact Ryu formatting routines (part 2).
// local
func xaAirRtW1nGrpb2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_ryu_emit_digits",
			[]any{
				[]any{alSym("$x7"), alSym("vr"), alSym("e10_tot"), alSym("sign")},
				[]any{alSym("buf"), alSym("ptr")},
			},
			alSym("i64"),
			[]any{
				alSym("$x16"),
				[]any{alSym("u>="), alSym("vr"), 100000000},
				"rt_w1n_ryu_emit_long",
				alSym("vr"),
				alSym("e10_tot"),
				alSym("sign"),
				alSym("buf"),
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("olen"),
					[]any{alSym("$x33"), alSym("vr"), alSym("select")},
					alSym("exp"),
					[]any{alSym("-"), []any{alSym("+"), alSym("e10_tot"), alSym("olen")}, 1},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("u>="), []any{alSym("+"), alSym("exp"), 4}, 19},
					"rt_w1n_ryu_emit_sci",
					alSym("vr"),
					alSym("olen"),
					alSym("exp"),
					alSym("sign"),
					alSym("buf"),
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("ptr"), []any{alSym("ptr+"), alSym("buf"), alSym("sign")}},
						[]any{alSym("$x1"), 27, []any{[]any{alSym("vr"), alSym("sw_o")}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("exp"), 15},
						[]any{
							alSym("$x9"),
							[]any{alSym("int_d"), []any{alSym("+"), alSym("exp"), 1}},
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("olen"), alSym("int_d")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("$x3"),
										alSym("p"),
										[]any{alSym("-"), alSym("olen"), 8},
										alSym("sw_o"),
										alSym("olen"),
										3472328296227680304,
										[]any{alSym("+"), alSym("olen"), 8},
										3472328296227680304,
									},
									[]any{
										alSym("store"),
										alSym("i16"),
										alSym("p"),
										alSym("int_d"),
										[]any{alSym("trunc"), alSym("i16"), 12334},
									},
									[]any{
										alSym("$x12"),
										alSym("sign"),
										[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
									},
									[]any{alSym("ret"), []any{alSym("$x40"), alSym("sign"), alSym("int_d"), 2}},
								},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("d0"),
										[]any{alSym("shr"), alSym("sw_o"), []any{alSym("shl"), []any{alSym("-"), 8, alSym("olen")}, 3}},
									},
									[]any{
										alSym("$x3"),
										alSym("p"),
										0,
										alSym("d0"),
										[]any{alSym("+"), alSym("int_d"), 1},
										[]any{alSym("shr"), alSym("d0"), []any{alSym("shl"), alSym("int_d"), 3}},
									},
									[]any{alSym("$x4"), alSym("p"), alSym("int_d"), 46},
									[]any{
										alSym("$x12"),
										alSym("sign"),
										[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
									},
									[]any{alSym("ret"), []any{alSym("$x40"), alSym("sign"), alSym("olen"), 1}},
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("$x3"),
								alSym("p"),
								0,
								3472328296227680304,
								[]any{alSym("-"), []any{alSym("-"), []any{alSym("+"), alSym("olen"), 1}, alSym("exp")}, 8},
								alSym("sw_o"),
							},
							[]any{alSym("store"), alSym("i16"), alSym("p"), 0, []any{alSym("trunc"), alSym("i16"), 11824}},
							[]any{
								alSym("$x12"),
								alSym("sign"),
								[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), []any{alSym("$x40"), alSym("sign"), alSym("olen"), 1}, alSym("exp")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_ryu_emit_sci",
			[]any{
				[]any{alSym("$x7"), alSym("vr"), alSym("olen"), alSym("exp"), alSym("sign")},
				[]any{alSym("buf"), alSym("ptr")},
			},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("ptr+"), alSym("buf"), alSym("sign")}},
					[]any{
						alSym("$x2"),
						alSym("kk"),
						[]any{alSym("select"), []any{alSym("=="), alSym("olen"), 1}, 2, alSym("olen")},
						alSym("xx"),
						[]any{
							alSym("select"),
							[]any{alSym("=="), alSym("olen"), 1},
							[]any{alSym("*"), alSym("vr"), 10},
							alSym("vr"),
						},
						alSym("aexp"),
						[]any{
							alSym("select"),
							[]any{alSym("<"), alSym("exp"), 0},
							[]any{alSym("-"), 0, alSym("exp")},
							alSym("exp"),
						},
						alSym("ew"),
						[]any{alSym("$x20"), 101, []any{alSym("select"), []any{alSym("<"), alSym("exp"), 0}, 45, 43}, 8},
						alSym("el"),
						3,
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("aexp"), 10},
					[]any{
						alSym("set!"),
						alSym("ew"),
						[]any{alSym("$x20"), alSym("ew"), []any{alSym("+"), alSym("aexp"), 48}, 16},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("aexp"), 100},
						[]any{
							alSym("$x9"),
							[]any{true, []any{alSym("$x19"), alSym("aexp"), 103, 10}},
							[]any{
								alSym("$x10"),
								alSym("ew"),
								[]any{
									alSym("or"),
									alSym("ew"),
									[]any{
										alSym("$x20"),
										[]any{alSym("shl"), []any{alSym("+"), true, 48}, 16},
										[]any{alSym("+"), []any{alSym("$x18"), alSym("aexp"), true, 10}, 48},
										24,
									},
								},
								alSym("el"),
								4,
							},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("h"),
								[]any{alSym("$x19"), alSym("aexp"), 5243, 19},
								alSym("r"),
								[]any{alSym("$x18"), alSym("aexp"), alSym("h"), 100},
								true,
								[]any{alSym("$x19"), alSym("r"), 103, 10},
							},
							[]any{
								alSym("$x10"),
								alSym("ew"),
								[]any{
									alSym("or"),
									alSym("ew"),
									[]any{
										alSym("$x28"),
										[]any{alSym("+"), alSym("h"), 48},
										16,
										[]any{
											alSym("$x20"),
											[]any{alSym("shl"), []any{alSym("+"), true, 48}, 24},
											[]any{alSym("+"), []any{alSym("$x18"), alSym("r"), true, 10}, 48},
											32,
										},
									},
								},
								alSym("el"),
								5,
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("$x2"), alSym("rx"), alSym("xx"), alSym("rk"), alSym("kk")},
						[]any{
							alSym("re"),
							alSym("ptr"),
							[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("kk"), 1}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("rk"), 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("$x2"),
									alSym("q"),
									[]any{alSym("$x17"), alSym("rx"), -6067343680855748867, 26},
									alSym("rr"),
									[]any{alSym("$x18"), alSym("rx"), alSym("q"), 100000000},
								},
								[]any{alSym("$x1"), 27, []any{[]any{alSym("rr"), alSym("dw")}}},
							},
							[]any{alSym("store"), alSym("i64"), alSym("re"), -8, alSym("dw")},
							[]any{
								alSym("$x10"),
								alSym("rx"),
								alSym("q"),
								alSym("re"),
								[]any{alSym("ptr+"), alSym("re"), -8},
							},
							[]any{alSym("$x24"), alSym("rk"), 8},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i16"),
					alSym("p"),
					0,
					[]any{
						alSym("trunc"),
						alSym("i16"),
						[]any{
							alSym("or"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 1}},
							11776,
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("p"), []any{alSym("+"), alSym("kk"), 1}, alSym("ew")},
				[]any{
					alSym("$x12"),
					alSym("sign"),
					[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("$x40"), []any{alSym("+"), alSym("sign"), alSym("kk")}, 1, alSym("el")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_ryu_emit_long",
			[]any{
				[]any{alSym("$x7"), alSym("vr"), alSym("e10_tot"), alSym("sign")},
				[]any{alSym("buf"), alSym("ptr")},
			},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("hi"),
					[]any{alSym("$x17"), alSym("vr"), -6067343680855748867, 26},
					alSym("lo"),
					[]any{alSym("-"), alSym("vr"), []any{alSym("*"), alSym("hi"), 100000000}},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("u>="), alSym("hi"), 100000000},
					"rt_w1n_ryu_emit_d17",
					alSym("vr"),
					alSym("hi"),
					alSym("lo"),
					alSym("e10_tot"),
					alSym("sign"),
					alSym("buf"),
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("hi_len"),
						[]any{alSym("$x33"), alSym("hi"), alSym("select")},
						alSym("olen"),
						[]any{alSym("+"), alSym("hi_len"), 8},
						alSym("exp"),
						[]any{alSym("-"), []any{alSym("+"), alSym("e10_tot"), alSym("olen")}, 1},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("u>="), []any{alSym("+"), alSym("exp"), 4}, 19},
						"rt_w1n_ryu_emit_sci",
						alSym("vr"),
						alSym("olen"),
						alSym("exp"),
						alSym("sign"),
						alSym("buf"),
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("ptr"), []any{alSym("ptr+"), alSym("buf"), alSym("sign")}},
							[]any{
								alSym("$x1"),
								26,
								[]any{
									[]any{
										alSym("hi"),
										alSym("h1"),
										alSym("hv"),
										alSym("ht"),
										alSym("hw"),
										alSym("hd"),
										alSym("sw_hi"),
									},
								},
							},
							[]any{
								alSym("d_hi"),
								alSym("i64"),
								[]any{
									alSym("shr"),
									alSym("sw_hi"),
									[]any{alSym("shl"), []any{alSym("-"), 8, alSym("hi_len")}, 3},
								},
							},
							[]any{
								alSym("$x1"),
								26,
								[]any{
									[]any{
										alSym("lo"),
										alSym("l1"),
										alSym("lv"),
										alSym("lt"),
										alSym("lw"),
										alSym("ld"),
										alSym("sw_lo"),
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("exp"), 15},
							[]any{
								alSym("$x9"),
								[]any{alSym("int_d"), []any{alSym("+"), alSym("exp"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("olen"), alSym("int_d")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("$x3"),
											alSym("p"),
											0,
											alSym("d_hi"),
											alSym("hi_len"),
											alSym("sw_lo"),
											alSym("olen"),
											3472328296227680304,
										},
										[]any{
											alSym("store"),
											alSym("i16"),
											alSym("p"),
											alSym("int_d"),
											[]any{alSym("trunc"), alSym("i16"), 12334},
										},
										[]any{
											alSym("$x12"),
											alSym("sign"),
											[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
										},
										[]any{alSym("ret"), []any{alSym("$x40"), alSym("sign"), alSym("int_d"), 2}},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("i64"), alSym("p"), 0, alSym("d_hi")},
										[]any{
											alSym("if"),
											[]any{alSym("u<="), alSym("int_d"), alSym("hi_len")},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("u<"), alSym("int_d"), alSym("hi_len")},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("p"),
														[]any{alSym("+"), alSym("int_d"), 1},
														[]any{alSym("shr"), alSym("d_hi"), []any{alSym("shl"), alSym("int_d"), 3}},
													},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("p"),
													[]any{alSym("+"), alSym("hi_len"), 1},
													alSym("sw_lo"),
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("$x3"),
													alSym("p"),
													alSym("hi_len"),
													alSym("sw_lo"),
													[]any{alSym("+"), alSym("int_d"), 1},
													[]any{
														alSym("shr"),
														alSym("sw_lo"),
														[]any{alSym("shl"), []any{alSym("-"), alSym("int_d"), alSym("hi_len")}, 3},
													},
												},
											},
										},
										[]any{alSym("$x4"), alSym("p"), alSym("int_d"), 46},
										[]any{
											alSym("$x12"),
											alSym("sign"),
											[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
										},
										[]any{alSym("ret"), []any{alSym("$x40"), alSym("sign"), alSym("olen"), 1}},
									},
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("$x3"),
									alSym("p"),
									0,
									3472328296227680304,
									[]any{alSym("-"), 1, alSym("exp")},
									alSym("d_hi"),
									[]any{alSym("+"), []any{alSym("-"), 1, alSym("exp")}, alSym("hi_len")},
									alSym("sw_lo"),
								},
								[]any{alSym("store"), alSym("i16"), alSym("p"), 0, []any{alSym("trunc"), alSym("i16"), 11824}},
								[]any{
									alSym("$x12"),
									alSym("sign"),
									[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
								},
								[]any{
									alSym("ret"),
									[]any{alSym("-"), []any{alSym("$x40"), alSym("sign"), alSym("olen"), 1}, alSym("exp")},
								},
							},
						},
					},
				},
			},
		},
	}
}

// Compact Ryu formatting routines (part 3).
// local
func xaAirRtW1nGrpb3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1n_ryu_emit_d17",
			[]any{
				[]any{alSym("$x7"), alSym("vr"), alSym("q1"), alSym("r0"), alSym("e10_tot"), alSym("sign")},
				[]any{alSym("buf"), alSym("ptr")},
			},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("exp"), []any{alSym("+"), alSym("e10_tot"), 16}},
				[]any{
					alSym("$x16"),
					[]any{alSym("u>="), []any{alSym("+"), alSym("exp"), 4}, 19},
					"rt_w1n_ryu_emit_sci",
					alSym("vr"),
					17,
					alSym("exp"),
					alSym("sign"),
					alSym("buf"),
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("ptr"), []any{alSym("ptr+"), alSym("buf"), alSym("sign")}},
						[]any{
							alSym("$x2"),
							alSym("d0"),
							[]any{alSym("shr"), []any{alSym("umulh"), alSym("q1"), -6067343680855748867}, 26},
							alSym("r1"),
							[]any{alSym("$x18"), alSym("q1"), alSym("d0"), 100000000},
						},
						[]any{
							alSym("$x1"),
							26,
							[]any{
								[]any{
									alSym("r1"),
									alSym("m1"),
									alSym("mv"),
									alSym("mt"),
									alSym("mw"),
									alSym("md"),
									alSym("sw_mid"),
								},
							},
						},
						[]any{
							alSym("$x1"),
							26,
							[]any{
								[]any{
									alSym("r0"),
									alSym("l1"),
									alSym("lv"),
									alSym("lt"),
									alSym("lw"),
									alSym("ld"),
									alSym("sw_lo"),
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("exp"), 15},
						[]any{
							alSym("$x9"),
							[]any{alSym("int_d"), []any{alSym("+"), alSym("exp"), 1}},
							[]any{alSym("$x4"), alSym("p"), 0, []any{alSym("+"), alSym("d0"), 48}},
							[]any{alSym("store"), alSym("i64"), alSym("p"), 1, alSym("sw_mid")},
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("int_d"), 9},
								[]any{
									alSym("$x9"),
									[]any{alSym("mid_k"), []any{alSym("-"), alSym("int_d"), 1}},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("mid_k"), 8},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("p"),
											[]any{alSym("+"), alSym("int_d"), 1},
											[]any{alSym("shr"), alSym("sw_mid"), []any{alSym("shl"), alSym("mid_k"), 3}},
										},
									},
									[]any{alSym("store"), alSym("i64"), alSym("p"), 10, alSym("sw_lo")},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("$x3"),
										alSym("p"),
										9,
										alSym("sw_lo"),
										[]any{alSym("+"), alSym("int_d"), 1},
										[]any{
											alSym("shr"),
											alSym("sw_lo"),
											[]any{alSym("shl"), []any{alSym("-"), alSym("int_d"), 9}, 3},
										},
									},
								},
							},
							[]any{alSym("$x4"), alSym("p"), alSym("int_d"), 46},
							[]any{
								alSym("$x12"),
								alSym("sign"),
								[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
							},
							[]any{alSym("ret"), []any{alSym("+"), alSym("sign"), 18}},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), alSym("p"), 0, 3472328296227680304},
							[]any{
								alSym("$x4"),
								alSym("p"),
								[]any{alSym("-"), 1, alSym("exp")},
								[]any{alSym("+"), alSym("d0"), 48},
							},
							[]any{
								alSym("$x3"),
								alSym("p"),
								[]any{alSym("-"), 2, alSym("exp")},
								alSym("sw_mid"),
								[]any{alSym("-"), 10, alSym("exp")},
								alSym("sw_lo"),
							},
							[]any{alSym("store"), alSym("i16"), alSym("p"), 0, []any{alSym("trunc"), alSym("i16"), 11824}},
							[]any{
								alSym("$x12"),
								alSym("sign"),
								[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
							},
							[]any{alSym("ret"), []any{alSym("-"), []any{alSym("+"), alSym("sign"), 18}, alSym("exp")}},
						},
					},
				},
			},
		},
	}
}

// Compact float, vector reduction, BLAS, and diet routines (part 1).
// local
func xaAirRtW1nGrpc1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_f64_unbox",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("f64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("ret"), []any{alSym("i64->f64"), []any{alSym("sar"), alSym("w"), 3}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							216,
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_w1n_f64_unbox_slow", alSym("x")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_f64_unbox_slow",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("f64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 6},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{alSym("bits->f64"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("obj"),
							[]any{alSym("-"), alSym("w"), 6},
							alSym("sign"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
							alSym("nl"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
						},
						[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 24}}},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("nl"), 0},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										alSym("lp"),
										[]any{alSym("*"), []any{alSym("-"), alSym("nl"), 1}, 4},
									},
								},
								0,
							},
							[]any{alSym("break")},
							[]any{alSym("set!"), alSym("nl"), []any{alSym("-"), alSym("nl"), 1}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("nl"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("zbits"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("<"), alSym("sign"), 0}, -9223372036854775808, 0},
								},
							},
							[]any{alSym("ret"), []any{alSym("bits->f64"), alSym("zbits")}},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("top_idx"),
							[]any{alSym("-"), alSym("nl"), 1},
							alSym("l0"),
							[]any{alSym("$x29"), alSym("lp"), []any{alSym("*"), alSym("top_idx"), 4}},
							alSym("hi64"),
							[]any{alSym("shl"), alSym("l0"), 32},
							alSym("lo32"),
							0,
							alSym("sticky"),
							0,
						},
						[]any{
							alSym("$x15"),
							[]any{alSym(">="), alSym("top_idx"), 1},
							alSym("hi64"),
							[]any{
								alSym("or"),
								alSym("hi64"),
								[]any{alSym("$x29"), alSym("lp"), []any{alSym("*"), []any{alSym("-"), alSym("top_idx"), 1}, 4}},
							},
						},
						[]any{
							alSym("$x15"),
							[]any{alSym(">="), alSym("top_idx"), 2},
							alSym("lo32"),
							[]any{alSym("$x29"), alSym("lp"), []any{alSym("*"), []any{alSym("-"), alSym("top_idx"), 2}, 4}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("si"), alSym("i64"), []any{alSym("-"), alSym("top_idx"), 2}}},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("si"), 0},
								[]any{alSym("set!"), alSym("si"), []any{alSym("-"), alSym("si"), 1}},
								[]any{
									alSym("set!"),
									alSym("sticky"),
									[]any{
										alSym("or"),
										alSym("sticky"),
										[]any{alSym("$x29"), alSym("lp"), []any{alSym("*"), alSym("si"), 4}},
									},
								},
							},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("lz"),
								[]any{alSym("clz"), alSym("hi64")},
								alSym("norm64"),
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("lz"), 0},
									[]any{
										alSym("or"),
										[]any{alSym("shl"), alSym("hi64"), alSym("lz")},
										[]any{alSym("shr"), alSym("lo32"), []any{alSym("-"), 32, alSym("lz")}},
									},
									alSym("hi64"),
								},
								alSym("rem_lo32"),
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("lz"), 0},
									[]any{alSym("and"), []any{alSym("shl"), alSym("lo32"), alSym("lz")}, 4294967295},
									alSym("lo32"),
								},
								alSym("exp"),
								[]any{alSym("-"), []any{alSym("+"), []any{alSym("shl"), alSym("top_idx"), 5}, 31}, alSym("lz")},
								alSym("mant"),
								[]any{alSym("shr"), alSym("norm64"), 11},
								alSym("rem11"),
								[]any{alSym("and"), alSym("norm64"), 2047},
								alSym("rnd"),
								[]any{alSym("shr"), alSym("rem11"), 10},
								alSym("stk"),
								[]any{
									alSym("or"),
									[]any{alSym("and"), alSym("rem11"), 1023},
									[]any{alSym("or"), alSym("rem_lo32"), alSym("sticky")},
								},
							},
							[]any{
								alSym("$x12"),
								alSym("rnd"),
								[]any{
									alSym("$x11"),
									[]any{
										alSym("or"),
										[]any{alSym("!="), alSym("stk"), 0},
										[]any{alSym("!="), []any{alSym("and"), alSym("mant"), 1}, 0},
									},
									[]any{alSym("set!"), alSym("mant"), []any{alSym("+"), alSym("mant"), 1}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("shr"), alSym("mant"), 53}, 0},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("mant"), []any{alSym("shr"), alSym("mant"), 1}},
											[]any{alSym("set!"), alSym("exp"), []any{alSym("+"), alSym("exp"), 1}},
										},
									},
								},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("bexp"),
									[]any{alSym("+"), alSym("exp"), 1023},
									alSym("fbits"),
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("bexp"), 2047},
										9218868437227405312,
										[]any{alSym("$x28"), alSym("bexp"), 52, []any{alSym("and"), alSym("mant"), 4503599627370495}},
									},
								},
								[]any{
									alSym("$x15"),
									[]any{alSym("<"), alSym("sign"), 0},
									alSym("fbits"),
									[]any{alSym("xor"), alSym("fbits"), -9223372036854775808},
								},
								[]any{alSym("ret"), []any{alSym("bits->f64"), alSym("fbits")}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64p",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						216,
					},
					[]any{alSym("ret"), []any{alSym("true")}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{alSym("routine"), "rt_b_f64_sqrt", 2, alSym("fsqrt")},
		[]any{alSym("routine"), "rt_b_f64_floor", 2, alSym("ffloor")},
		[]any{alSym("routine"), "rt_b_f64_ceil", 2, alSym("fceil")},
		[]any{alSym("routine"), "rt_b_f64_trunc", 2, alSym("ftrunc")},
		[]any{
			alSym("routine"),
			"rt_b_f64_to_int",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("f"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("x")}},
					[]any{
						alSym("$x2"),
						alSym("bits"),
						[]any{alSym("f64->bits"), alSym("f")},
						alSym("abs_bits"),
						[]any{alSym("and"), alSym("bits"), 9223372036854775807},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("u>="), alSym("abs_bits"), 4890909195324358656},
					[]any{
						alSym("$x16"),
						[]any{alSym("=="), alSym("bits"), -4332462841530417152},
						"rt_i64_to_val",
						-9223372036854775808,
					},
					[]any{alSym("call-void"), "rt_err_f64_int"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{alSym("tailcall"), "rt_i64_to_val", []any{alSym("f64->i64"), alSym("f")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f64_pow10",
			[]any{[]any{alSym("e"), alSym("i64")}},
			alSym("f64"),
			[]any{
				alSym("$x14"),
				[]any{alSym("u<="), alSym("e"), 22},
				[]any{
					alSym("loadx"),
					alSym("f64"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_f64_pow10"}}},
					alSym("e"),
					8,
					0,
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("res"), alSym("f64"), []any{alSym("bits->f64"), 4607182418800017408}},
					[]any{alSym("cur"), alSym("f64"), []any{alSym("bits->f64"), 4621819117588971520}},
					[]any{alSym("n"), alSym("i64"), alSym("e")},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{
						alSym("$x15"),
						[]any{alSym("!="), []any{alSym("and"), alSym("n"), 1}, 0},
						alSym("res"),
						[]any{alSym("fmul"), alSym("res"), alSym("cur")},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("shr"), alSym("n"), 1}},
					[]any{
						alSym("$x15"),
						[]any{alSym(">"), alSym("n"), 0},
						alSym("cur"),
						[]any{alSym("fmul"), alSym("cur"), alSym("cur")},
					},
				},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{
						alSym("tailcall"),
						"rt_f64_box",
						[]any{alSym("i64->f64"), []any{alSym("sar"), alSym("w"), 3}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
								216,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_num"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("ret"), alSym("x")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("f"), alSym("f64"), []any{alSym("call"), "rt_w1d_big_to_f64", alSym("x")}}},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("f")},
					},
				},
				[]any{alSym("$x16"), []any{alSym("=="), alSym("tg"), 2}, "rt_f64_parse_str", alSym("x")},
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f64_from_i64_u",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("f64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("ret"), []any{alSym("i64->f64"), []any{alSym("sar"), alSym("w"), 3}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{alSym("tailcall"), "rt_w1d_big_to_f64", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							216,
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{alSym("bits->f64"), 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_i64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{
						alSym("tailcall"),
						"rt_f64_box",
						[]any{alSym("i64->f64"), []any{alSym("sar"), alSym("w"), 3}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("f"), alSym("f64"), []any{alSym("call"), "rt_w1d_big_to_f64", alSym("x")}}},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("f")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
								216,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_num"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("ret"), alSym("x")},
					},
				},
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ryu_ent_mv",
			[]any{[]any{alSym("$x7"), alSym("q"), alSym("is_inv")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u<"), alSym("q"), 64},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("base"),
							alSym("i64"),
							[]any{
								alSym("$x13"),
								alSym("is_inv"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_ryu_hot_pos"}},
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_ryu_hot_inv"}},
							},
						},
						[]any{
							alSym("p"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), []any{alSym("shl"), alSym("q"), 4}}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("load"), alSym("i64"), alSym("p"), 0},
						[]any{alSym("load"), alSym("i64"), alSym("p"), 8},
					},
				},
			},
			[]any{alSym("tailcall"), "rt_w1n_ryu_ent_cold", alSym("q"), alSym("is_inv")},
		},
	}
}

// Compact float, vector reduction, BLAS, and diet routines (part 2).
// local
func xaAirRtW1nGrpc2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1n_ryu_ent_cold",
			[]any{[]any{alSym("$x7"), alSym("q"), alSym("is_inv")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{alSym("rem"), 0, alSym("blo"), 0, alSym("bhi"), 0, alSym("delta"), 0, alSym("corr"), 0},
				[]any{
					alSym("$x13"),
					alSym("is_inv"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("bsp_a"),
								alSym("i64"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_bsp"}},
							},
							[]any{alSym("bsp_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("bsp_a")}},
							[]any{
								alSym("$x2"),
								alSym("bi"),
								[]any{alSym("$x19"), alSym("q"), 2521, 16},
								alSym("bq"),
								[]any{alSym("*"), alSym("bi"), 26},
							},
						},
						[]any{
							alSym("$x10"),
							alSym("rem"),
							[]any{alSym("-"), alSym("q"), alSym("bq")},
							alSym("blo"),
							[]any{alSym("load"), alSym("i64"), alSym("bsp_p"), []any{alSym("*"), alSym("bi"), 16}},
							alSym("bhi"),
							[]any{alSym("load"), alSym("i64"), alSym("bsp_p"), []any{alSym("$x22"), alSym("bi"), 16, 8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rem"), 0},
							[]any{alSym("ret"), alSym("blo"), alSym("bhi")},
						},
						[]any{
							alSym("set!"),
							alSym("delta"),
							[]any{
								alSym("-"),
								[]any{alSym("$x19"), alSym("q"), 1217359, 19},
								[]any{alSym("$x19"), alSym("bq"), 1217359, 19},
							},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("csp_a"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_csp"}},
								alSym("cw"),
								[]any{alSym("$x6"), alSym("csp_a"), []any{alSym("*"), []any{alSym("shr"), alSym("q"), 5}, 8}},
								alSym("sh"),
								[]any{alSym("shl"), []any{alSym("and"), alSym("q"), 31}, 1},
							},
							[]any{alSym("set!"), alSym("corr"), []any{alSym("$x21"), alSym("cw"), alSym("sh"), 3}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("binv_a"),
								alSym("i64"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_binv"}},
							},
							[]any{alSym("binv_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("binv_a")}},
							[]any{
								alSym("$x2"),
								alSym("bi"),
								[]any{alSym("$x19"), []any{alSym("+"), alSym("q"), 25}, 2521, 16},
								alSym("bq"),
								[]any{alSym("*"), alSym("bi"), 26},
							},
						},
						[]any{
							alSym("$x10"),
							alSym("rem"),
							[]any{alSym("-"), alSym("bq"), alSym("q")},
							alSym("blo"),
							[]any{alSym("load"), alSym("i64"), alSym("binv_p"), []any{alSym("*"), alSym("bi"), 16}},
							alSym("bhi"),
							[]any{alSym("load"), alSym("i64"), alSym("binv_p"), []any{alSym("$x22"), alSym("bi"), 16, 8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rem"), 0},
							[]any{alSym("ret"), alSym("blo"), alSym("bhi")},
						},
						[]any{
							alSym("set!"),
							alSym("delta"),
							[]any{
								alSym("-"),
								[]any{alSym("$x19"), alSym("bq"), 1217359, 19},
								[]any{alSym("$x19"), alSym("q"), 1217359, 19},
							},
						},
						[]any{alSym("$x13"), alSym("blo"), []any{alSym("$x24"), alSym("bhi"), 1}},
						[]any{alSym("$x24"), alSym("blo"), 1},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("cinv_a"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_cinv"}},
								alSym("cw"),
								[]any{alSym("$x6"), alSym("cinv_a"), []any{alSym("*"), []any{alSym("shr"), alSym("q"), 5}, 8}},
								alSym("sh"),
								[]any{alSym("shl"), []any{alSym("and"), alSym("q"), 31}, 1},
							},
							[]any{
								alSym("set!"),
								alSym("corr"),
								[]any{alSym("+"), []any{alSym("$x21"), alSym("cw"), alSym("sh"), 3}, 1},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("p5_p"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_p5"}}},
						},
						[]any{
							alSym("$x2"),
							alSym("p5"),
							[]any{alSym("loadx"), alSym("i64"), alSym("p5_p"), alSym("rem"), 8, 0},
							alSym("p0_lo"),
							[]any{alSym("*"), alSym("blo"), alSym("p5")},
							alSym("p0_hi"),
							[]any{alSym("umulh"), alSym("blo"), alSym("p5")},
							alSym("p1_lo"),
							[]any{alSym("*"), alSym("bhi"), alSym("p5")},
							alSym("p1_hi"),
							[]any{alSym("umulh"), alSym("bhi"), alSym("p5")},
							alSym("mid"),
							[]any{alSym("+"), alSym("p0_hi"), alSym("p1_lo")},
							alSym("carry"),
							[]any{alSym("if"), []any{alSym("u<"), alSym("mid"), alSym("p0_hi")}, 1, 0},
							alSym("top"),
							[]any{alSym("+"), alSym("p1_hi"), alSym("carry")},
							alSym("sh_inv"),
							[]any{alSym("-"), 64, alSym("delta")},
							alSym("r_lo"),
							[]any{
								alSym("$x20"),
								[]any{alSym("shr"), alSym("p0_lo"), alSym("delta")},
								alSym("mid"),
								alSym("sh_inv"),
							},
							alSym("r_hi"),
							[]any{
								alSym("$x20"),
								[]any{alSym("shr"), alSym("mid"), alSym("delta")},
								alSym("top"),
								alSym("sh_inv"),
							},
							alSym("f_lo"),
							[]any{alSym("+"), alSym("r_lo"), alSym("corr")},
							alSym("f_hi"),
							[]any{
								alSym("+"),
								alSym("r_hi"),
								[]any{alSym("if"), []any{alSym("u<"), alSym("f_lo"), alSym("r_lo")}, 1, 0},
							},
						},
					},
					[]any{alSym("ret"), alSym("f_lo"), alSym("f_hi")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_ryu_shorten",
			[]any{
				[]any{alSym("$x7"), alSym("vr"), alSym("vp"), alSym("vm"), alSym("jf")},
				[]any{alSym("buf"), alSym("ptr")},
			},
			alSym("i64"),
			[]any{
				alSym("$x12"),
				[]any{alSym("and"), alSym("jf"), 3072},
				[]any{
					alSym("tailcall"),
					"rt_ryu_shorten_slow",
					alSym("vr"),
					alSym("vp"),
					alSym("vm"),
					alSym("jf"),
					alSym("buf"),
				},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("qvp0"),
					[]any{alSym("$x17"), alSym("vp"), -3689348814741910323, 3},
					alSym("qvm0"),
					[]any{alSym("$x17"), alSym("vm"), -3689348814741910323, 3},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("u<="), alSym("qvp0"), alSym("qvm0")},
					"rt_ryu_emit_digits",
					[]any{
						alSym("+"),
						alSym("vr"),
						[]any{alSym("select"), []any{alSym("=="), alSym("vr"), alSym("vm")}, 1, 0},
					},
					[]any{alSym("sar"), alSym("jf"), 16},
					[]any{alSym("$x21"), alSym("jf"), 8, 1},
					alSym("buf"),
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("qvp1"),
						[]any{alSym("$x17"), alSym("qvp0"), -3689348814741910323, 3},
						alSym("qvm1"),
						[]any{alSym("$x17"), alSym("qvm0"), -3689348814741910323, 3},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<="), alSym("qvp1"), alSym("qvm1")},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("qvr0"),
								[]any{alSym("$x17"), alSym("vr"), -3689348814741910323, 3},
								alSym("ru0"),
								[]any{
									alSym("$x25"),
									[]any{alSym("u>="), []any{alSym("$x18"), alSym("vr"), alSym("qvr0"), 10}, 5},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_ryu_emit_digits",
								[]any{
									alSym("+"),
									alSym("qvr0"),
									[]any{alSym("select"), []any{alSym("=="), alSym("qvr0"), alSym("qvm0")}, 1, alSym("ru0")},
								},
								[]any{alSym("+"), []any{alSym("sar"), alSym("jf"), 16}, 1},
								[]any{alSym("$x21"), alSym("jf"), 8, 1},
								alSym("buf"),
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("qvp2"),
							[]any{alSym("$x17"), alSym("qvp1"), -3689348814741910323, 3},
							alSym("qvm2"),
							[]any{alSym("$x17"), alSym("qvm1"), -3689348814741910323, 3},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("qvp2"), alSym("qvm2")},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("qvr1"),
									[]any{alSym("$x17"), []any{alSym("shr"), alSym("vr"), 2}, 2951479051793528259, 2},
									alSym("ru1"),
									[]any{
										alSym("$x25"),
										[]any{alSym("u>="), []any{alSym("$x18"), alSym("vr"), alSym("qvr1"), 100}, 50},
									},
								},
								[]any{
									alSym("tailcall"),
									"rt_ryu_emit_digits",
									[]any{
										alSym("+"),
										alSym("qvr1"),
										[]any{alSym("select"), []any{alSym("=="), alSym("qvr1"), alSym("qvm1")}, 1, alSym("ru1")},
									},
									[]any{alSym("+"), []any{alSym("sar"), alSym("jf"), 16}, 2},
									[]any{alSym("$x21"), alSym("jf"), 8, 1},
									alSym("buf"),
								},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1n_ryu_shorten_long",
							alSym("vr"),
							alSym("qvp2"),
							alSym("qvm2"),
							[]any{alSym("+"), []any{alSym("and"), alSym("jf"), -16}, 196608},
							alSym("buf"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_ryu_shorten_long",
			[]any{
				[]any{alSym("$x7"), alSym("vr_in"), alSym("vp_in"), alSym("vm_in"), alSym("jf_in")},
				[]any{alSym("buf"), alSym("ptr")},
			},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("vp"), alSym("vp_in"), alSym("vm"), alSym("vm_in"), alSym("jf"), alSym("jf_in")},
				[]any{
					alSym("$x1"),
					52,
					[]any{
						[]any{
							[]any{alSym("$x17"), alSym("vp"), -6067343680855748867, 26},
							[]any{alSym("$x17"), alSym("vm"), -6067343680855748867, 26},
							524296,
						},
						[]any{
							[]any{alSym("$x17"), alSym("vp"), 3777893186295716171, 11},
							[]any{alSym("$x17"), alSym("vm"), 3777893186295716171, 11},
							262148,
						},
						[]any{
							[]any{alSym("$x17"), []any{alSym("shr"), alSym("vp"), 2}, 2951479051793528259, 2},
							[]any{alSym("$x17"), []any{alSym("shr"), alSym("vm"), 2}, 2951479051793528259, 2},
							131074,
						},
						[]any{
							[]any{alSym("$x17"), alSym("vp"), -3689348814741910323, 3},
							[]any{alSym("$x17"), alSym("vm"), -3689348814741910323, 3},
							65537,
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("vr"),
						[]any{alSym("$x17"), []any{alSym("shr"), alSym("vr_in"), 3}, 2361183241434822607, 4},
						alSym("rem"),
						[]any{alSym("and"), alSym("jf"), 15},
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("and"), alSym("rem"), 8},
						[]any{alSym("set!"), alSym("vr"), []any{alSym("$x17"), alSym("vr"), -6067343680855748867, 26}},
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("and"), alSym("rem"), 4},
						[]any{alSym("set!"), alSym("vr"), []any{alSym("$x17"), alSym("vr"), 3777893186295716171, 11}},
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("and"), alSym("rem"), 2},
						[]any{
							alSym("set!"),
							alSym("vr"),
							[]any{alSym("$x17"), []any{alSym("shr"), alSym("vr"), 2}, 2951479051793528259, 2},
						},
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("and"), alSym("rem"), 1},
						[]any{alSym("set!"), alSym("vr"), []any{alSym("$x17"), alSym("vr"), -3689348814741910323, 3}},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("p10"),
							[]any{
								alSym("loadx"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_pow10_u64"}}},
								[]any{alSym("+"), alSym("rem"), 3},
								8,
								0,
							},
							alSym("ru"),
							[]any{
								alSym("$x25"),
								[]any{
									alSym("u>="),
									[]any{alSym("$x18"), alSym("vr_in"), alSym("vr"), alSym("p10")},
									[]any{alSym("shr"), alSym("p10"), 1},
								},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_ryu_emit_digits",
							[]any{
								alSym("+"),
								alSym("vr"),
								[]any{alSym("select"), []any{alSym("=="), alSym("vr"), alSym("vm")}, 1, alSym("ru")},
							},
							[]any{alSym("sar"), alSym("jf"), 16},
							[]any{alSym("$x21"), alSym("jf"), 8, 1},
							alSym("buf"),
						},
					},
				},
			},
		},
	}
}

// Compact float, vector reduction, BLAS, and diet routines (part 3).
// local
func xaAirRtW1nGrpc3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_ryu_shorten_slow",
			[]any{
				[]any{alSym("$x7"), alSym("vr_in"), alSym("vp_in"), alSym("vm_in"), alSym("jf")},
				[]any{alSym("buf"), alSym("ptr")},
			},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("vr"),
					alSym("vr_in"),
					alSym("vp"),
					alSym("vp_in"),
					alSym("vm"),
					alSym("vm_in"),
					alSym("even"),
					[]any{alSym("$x21"), alSym("jf"), 9, 1},
					alSym("vr_tz"),
					[]any{alSym("$x21"), alSym("jf"), 10, 1},
					alSym("vm_tz"),
					[]any{alSym("$x21"), alSym("jf"), 11, 1},
					alSym("removed"),
					0,
					alSym("last_rem"),
					0,
					alSym("m10"),
					-3689348814741910323,
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("qvp"),
							[]any{alSym("$x17"), alSym("vp"), -6067343680855748867, 26},
							alSym("qvm"),
							[]any{alSym("$x17"), alSym("vm"), -6067343680855748867, 26},
						},
						[]any{alSym("if"), []any{alSym("u<="), alSym("qvp"), alSym("qvm")}, []any{alSym("break")}},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("qvr"),
								[]any{alSym("$x17"), alSym("vr"), -6067343680855748867, 26},
								alSym("rvr"),
								[]any{alSym("$x18"), alSym("vr"), alSym("qvr"), 100000000},
								alSym("top"),
								[]any{alSym("$x19"), alSym("rvr"), 112589991, 50},
							},
							[]any{
								alSym("$x10"),
								alSym("vm_tz"),
								[]any{
									alSym("select"),
									[]any{alSym("=="), alSym("vm"), []any{alSym("*"), alSym("qvm"), 100000000}},
									alSym("vm_tz"),
									0,
								},
								alSym("vr_tz"),
								[]any{
									alSym("select"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("last_rem"), 0},
										[]any{alSym("=="), alSym("rvr"), []any{alSym("*"), alSym("top"), 10000000}},
									},
									alSym("vr_tz"),
									0,
								},
								alSym("last_rem"),
								alSym("top"),
								alSym("vr"),
								alSym("qvr"),
								alSym("vp"),
								alSym("qvp"),
								alSym("vm"),
								alSym("qvm"),
							},
							[]any{alSym("$x23"), alSym("removed"), 8},
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("qvp4"),
						[]any{alSym("$x17"), alSym("vp"), 3777893186295716171, 11},
						alSym("qvm4"),
						[]any{alSym("$x17"), alSym("vm"), 3777893186295716171, 11},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("qvp4"), alSym("qvm4")},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("qvr4"),
								[]any{alSym("$x17"), alSym("vr"), 3777893186295716171, 11},
								alSym("rvr4"),
								[]any{alSym("$x18"), alSym("vr"), alSym("qvr4"), 10000},
								alSym("top4"),
								[]any{alSym("$x19"), alSym("rvr4"), 67109, 26},
							},
							[]any{
								alSym("$x10"),
								alSym("vm_tz"),
								[]any{
									alSym("select"),
									[]any{alSym("=="), alSym("vm"), []any{alSym("*"), alSym("qvm4"), 10000}},
									alSym("vm_tz"),
									0,
								},
								alSym("vr_tz"),
								[]any{
									alSym("select"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("last_rem"), 0},
										[]any{alSym("=="), alSym("rvr4"), []any{alSym("*"), alSym("top4"), 1000}},
									},
									alSym("vr_tz"),
									0,
								},
								alSym("last_rem"),
								alSym("top4"),
								alSym("vr"),
								alSym("qvr4"),
								alSym("vp"),
								alSym("qvp4"),
								alSym("vm"),
								alSym("qvm4"),
							},
							[]any{alSym("$x23"), alSym("removed"), 4},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("qvp"),
							[]any{alSym("$x17"), alSym("vp"), alSym("m10"), 3},
							alSym("qvm"),
							[]any{alSym("$x17"), alSym("vm"), alSym("m10"), 3},
						},
						[]any{alSym("if"), []any{alSym("u<="), alSym("qvp"), alSym("qvm")}, []any{alSym("break")}},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("vm_rem"),
								[]any{alSym("$x18"), alSym("vm"), alSym("qvm"), 10},
								alSym("qvr"),
								[]any{alSym("$x17"), alSym("vr"), alSym("m10"), 3},
								alSym("vr_rem"),
								[]any{alSym("$x18"), alSym("vr"), alSym("qvr"), 10},
							},
							[]any{
								alSym("$x10"),
								alSym("vm_tz"),
								[]any{alSym("select"), []any{alSym("=="), alSym("vm_rem"), 0}, alSym("vm_tz"), 0},
								alSym("vr_tz"),
								[]any{alSym("select"), []any{alSym("=="), alSym("last_rem"), 0}, alSym("vr_tz"), 0},
								alSym("last_rem"),
								alSym("vr_rem"),
								alSym("vr"),
								alSym("qvr"),
								alSym("vp"),
								alSym("qvp"),
								alSym("vm"),
								alSym("qvm"),
							},
							[]any{alSym("set!"), alSym("removed"), []any{alSym("+"), alSym("removed"), 1}},
						},
					},
				},
				[]any{
					alSym("$x12"),
					alSym("vm_tz"),
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("qvm"),
								[]any{alSym("$x17"), alSym("vm"), alSym("m10"), 3},
								alSym("vm_rem"),
								[]any{alSym("$x18"), alSym("vm"), alSym("qvm"), 10},
							},
							[]any{alSym("$x12"), alSym("vm_rem"), []any{alSym("break")}},
							[]any{
								alSym("set!"),
								alSym("vr_tz"),
								[]any{alSym("select"), []any{alSym("=="), alSym("last_rem"), 0}, alSym("vr_tz"), 0},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("qvr"),
									[]any{alSym("$x17"), alSym("vr"), alSym("m10"), 3},
									alSym("vr_rem"),
									[]any{alSym("$x18"), alSym("vr"), alSym("qvr"), 10},
									alSym("qvp"),
									[]any{alSym("$x17"), alSym("vp"), alSym("m10"), 3},
								},
								[]any{
									alSym("$x10"),
									alSym("last_rem"),
									alSym("vr_rem"),
									alSym("vr"),
									alSym("qvr"),
									alSym("vp"),
									alSym("qvp"),
									alSym("vm"),
									alSym("qvm"),
								},
								[]any{alSym("set!"), alSym("removed"), []any{alSym("+"), alSym("removed"), 1}},
							},
						},
					},
				},
				[]any{
					alSym("$x15"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("vr_tz"), 0},
						[]any{alSym("=="), alSym("last_rem"), 5},
						[]any{alSym("=="), []any{alSym("and"), alSym("vr"), 1}, 0},
					},
					alSym("last_rem"),
					4,
				},
				[]any{
					alSym("$x15"),
					[]any{
						alSym("or"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("vr"), alSym("vm")},
							[]any{alSym("or"), []any{alSym("=="), alSym("even"), 0}, []any{alSym("=="), alSym("vm_tz"), 0}},
						},
						[]any{alSym("u>="), alSym("last_rem"), 5},
					},
					alSym("vr"),
					[]any{alSym("+"), alSym("vr"), 1},
				},
				[]any{
					alSym("tailcall"),
					"rt_ryu_emit_digits",
					alSym("vr"),
					[]any{alSym("+"), []any{alSym("sar"), alSym("jf"), 16}, alSym("removed")},
					[]any{alSym("$x21"), alSym("jf"), 8, 1},
					alSym("buf"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f64_to_str_raw",
			[]any{[]any{alSym("f"), alSym("f64")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("bits"),
					[]any{alSym("f64->bits"), alSym("f")},
					alSym("sign"),
					[]any{alSym("shr"), alSym("bits"), 63},
					alSym("abs_bits"),
					[]any{alSym("and"), alSym("bits"), 9223372036854775807},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("u>="), []any{alSym("-"), alSym("abs_bits"), 1}, 9218868437227405311},
					"rt_w1n_f64_str_special",
					alSym("abs_bits"),
					alSym("sign"),
				},
				[]any{
					alSym("$x8"),
					[]any{alSym("cur"), []any{alSym("hp-get")}, alSym("chk"), []any{alSym("+"), alSym("cur"), 48}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("u>="), alSym("chk"), alSym("cur")},
							[]any{alSym("u<="), alSym("chk"), []any{alSym("hl-get")}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("$x2"),
									alSym("len"),
									[]any{
										alSym("call"),
										"rt_ryu_format",
										alSym("abs_bits"),
										alSym("sign"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}},
									},
									alSym("totb"),
									[]any{alSym("and"), []any{alSym("+"), alSym("len"), 24}, -8},
								},
								[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
							},
							[]any{alSym("hp-set"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
							[]any{
								alSym("$x3"),
								alSym("pp"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
								8,
								alSym("len"),
								[]any{alSym("+"), 16, alSym("len")},
								0,
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_w1n_f64_str_slow", alSym("abs_bits"), alSym("sign")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_f64_str_special",
			[]any{[]any{alSym("$x7"), alSym("abs_bits"), alSym("sign")}},
			alSym("val"),
			[]any{
				alSym("$x14"),
				[]any{alSym("u>"), alSym("abs_bits"), 9218868437227405312},
				[]any{alSym("data"), "rt_d_nan"},
			},
			[]any{
				alSym("$x14"),
				[]any{alSym("=="), alSym("abs_bits"), 9218868437227405312},
				[]any{
					alSym("$x12"),
					alSym("sign"),
					[]any{alSym("data"), "rt_d_neg_inf"},
					[]any{alSym("data"), "rt_d_inf"},
				},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("$x12"),
					alSym("sign"),
					[]any{alSym("data"), "rt_d_neg_zero"},
					[]any{alSym("data"), "rt_d_pos_zero"},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_f64_str_slow",
			[]any{[]any{alSym("$x7"), alSym("abs_bits"), alSym("sign")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("ptr+"), []any{alSym("alloca"), 48}, 8}},
					[]any{
						alSym("$x2"),
						alSym("buf_i"),
						[]any{alSym("ptr->i64"), alSym("buf")},
						alSym("len"),
						[]any{alSym("call"), "rt_ryu_format", alSym("abs_bits"), alSym("sign"), alSym("buf")},
					},
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("len")}},
					[]any{alSym("src"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf_i")}},
				},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 14}},
					alSym("src"),
					alSym("len"),
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
	}
}

// Compact float, vector reduction, BLAS, and diet routines (part 4).
// local
func xaAirRtW1nGrpc4() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_f64_to_str",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("=="),
								[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}, 248},
								216,
							},
							"rt_f64_to_str_raw",
							[]any{alSym("load"), alSym("f64"), alSym("p"), 8},
						},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("=="), alSym("tg"), 0},
					"rt_f64_to_str_raw",
					[]any{alSym("i64->f64"), []any{alSym("sar"), alSym("w"), 3}},
				},
				[]any{alSym("$x16"), []any{alSym("=="), alSym("tg"), 6}, "rt_w1n_f64_str_big", alSym("x")},
				[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_f64_str_big",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_f64_to_str_raw", []any{alSym("call"), "rt_f64_unbox", alSym("x")}},
		},
		[]any{
			alSym("routine"),
			"rt_el_core",
			8,
			[]any{
				[]any{
					[]any{
						alSym("$x16"),
						[]any{alSym("u>="), []any{alSym("+"), alSym("q"), 63}, 127},
						"rt_w1n_el_core_cold",
						alSym("w0"),
						alSym("q"),
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("k"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("$x19"), alSym("q"), 1217359, 19}, 1},
					},
					[]any{
						alSym("ep"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_ryu_hot_pos"}},
								[]any{alSym("shl"), alSym("q"), 4},
							},
						},
					},
				},
				[]any{
					alSym("$x10"),
					alSym("exp2_base"),
					[]any{alSym("+"), []any{alSym("-"), []any{alSym("+"), alSym("k"), alSym("q")}, alSym("lz")}, 10},
					alSym("elo"),
					[]any{alSym("load"), alSym("i64"), alSym("ep"), 0},
					alSym("ehi"),
					[]any{alSym("load"), alSym("i64"), alSym("ep"), 8},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("ae"),
						[]any{alSym("-"), 0, alSym("q")},
						alSym("k"),
						[]any{alSym("+"), []any{alSym("$x19"), alSym("ae"), 1217359, 19}, 1},
					},
					[]any{
						alSym("ep"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_ryu_hot_inv"}},
								[]any{alSym("shl"), alSym("ae"), 4},
							},
						},
					},
				},
				[]any{
					alSym("$x10"),
					alSym("exp2_base"),
					[]any{
						alSym("-"),
						[]any{alSym("-"), []any{alSym("-"), 11, alSym("lz")}, alSym("ae")},
						alSym("k"),
					},
					alSym("elo"),
					[]any{alSym("load"), alSym("i64"), alSym("ep"), 0},
					alSym("ehi"),
					[]any{alSym("load"), alSym("i64"), alSym("ep"), 8},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_el_scan",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("os"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
						alSym("slen"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
					},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}},
					[]any{alSym("$x2"), alSym("i"), 0, alSym("neg"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("slen")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("c"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("c"), 32},
								[]any{alSym("=="), alSym("c"), 10},
								[]any{alSym("=="), alSym("c"), 9},
								[]any{alSym("=="), alSym("c"), 13},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							[]any{alSym("break")},
						},
					},
				},
				[]any{alSym("if"), []any{alSym(">="), alSym("i"), alSym("slen")}, []any{alSym("ret"), -1}},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("c0"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("c0"), 45},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("neg"), 1},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("c0"), 43},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("w"), 0, alSym("nd"), 0, alSym("exp_adj"), 0, alSym("trunc_f"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("d"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
										48,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
								[]any{alSym("break")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("!="), alSym("nd"), 0}, []any{alSym("!="), alSym("d"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("nd"), 19},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("w"), []any{alSym("$x22"), alSym("w"), 10, alSym("d")}},
										[]any{alSym("set!"), alSym("nd"), []any{alSym("+"), alSym("nd"), 1}},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("$x23"), alSym("exp_adj"), 1},
										[]any{alSym("$x15"), []any{alSym("!="), alSym("d"), 0}, alSym("trunc_f"), 1},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
								46,
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("d"),
										alSym("i64"),
										[]any{
											alSym("-"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
											48,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
									[]any{alSym("break")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("!="), alSym("nd"), 0}, []any{alSym("!="), alSym("d"), 0}},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("nd"), 19},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("w"), []any{alSym("$x22"), alSym("w"), 10, alSym("d")}},
											[]any{alSym("set!"), alSym("nd"), []any{alSym("+"), alSym("nd"), 1}},
											[]any{alSym("$x24"), alSym("exp_adj"), 1},
										},
										[]any{alSym("$x15"), []any{alSym("!="), alSym("d"), 0}, alSym("trunc_f"), 1},
									},
									[]any{alSym("$x24"), alSym("exp_adj"), 1},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("e_val"),
							[]any{
								alSym("call"),
								"rt_w1n_scan_dec_exp",
								[]any{alSym("+"), alSym("os"), 16},
								alSym("slen"),
								alSym("i"),
							},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("q"), []any{alSym("+"), alSym("exp_adj"), alSym("e_val")}},
							[]any{alSym("if"), []any{alSym("=="), alSym("w"), 0}, []any{alSym("ret"), -1}},
							[]any{
								alSym("$x14"),
								[]any{alSym(">"), alSym("q"), 308},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("neg"), 0},
									[]any{alSym("xor"), 9218868437227405312, -9223372036854775808},
									9218868437227405312,
								},
							},
							[]any{
								alSym("$x14"),
								[]any{alSym("<"), alSym("q"), -342},
								[]any{alSym("if"), []any{alSym("!="), alSym("neg"), 0}, -9223372036854775808, 0},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("res"), []any{alSym("call"), "rt_el_core", alSym("w"), alSym("q")}},
								[]any{alSym("if"), []any{alSym("=="), alSym("res"), -1}, []any{alSym("ret"), -1}},
								[]any{
									alSym("$x12"),
									alSym("trunc_f"),
									[]any{
										alSym("$x9"),
										[]any{
											alSym("res2"),
											[]any{alSym("call"), "rt_el_core", []any{alSym("+"), alSym("w"), 1}, alSym("q")},
										},
										[]any{alSym("if"), []any{alSym("!="), alSym("res"), alSym("res2")}, []any{alSym("ret"), -1}},
									},
								},
								[]any{
									alSym("$x15"),
									[]any{alSym("!="), alSym("neg"), 0},
									alSym("res"),
									[]any{alSym("xor"), alSym("res"), -9223372036854775808},
								},
								[]any{alSym("ret"), alSym("res")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_big_bitlen",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("v"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}}},
						[]any{alSym("if"), []any{alSym("<="), alSym("v"), 0}, []any{alSym("ret"), 0}},
						[]any{alSym("ret"), []any{alSym("-"), 64, []any{alSym("clz"), alSym("v")}}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("obj"),
							[]any{alSym("-"), alSym("w"), 6},
							alSym("nl"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
						},
						[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 24}}},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("nl"), 0},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("top"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										alSym("lp"),
										[]any{alSym("*"), []any{alSym("-"), alSym("nl"), 1}, 4},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("top"), 0},
								[]any{
									alSym("ret"),
									[]any{
										alSym("+"),
										[]any{alSym("shl"), []any{alSym("-"), alSym("nl"), 1}, 5},
										[]any{alSym("-"), 64, []any{alSym("clz"), alSym("top")}},
									},
								},
								[]any{alSym("set!"), alSym("nl"), []any{alSym("-"), alSym("nl"), 1}},
							},
						},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_big_shl",
			[]any{[]any{alSym("x"), alSym("val")}, []any{alSym("shift"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<="), alSym("shift"), 0},
					[]any{alSym("=="), []any{alSym("val->i64"), alSym("x")}, 0},
				},
				[]any{alSym("ret"), alSym("x")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("bx"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("x")}},
					[]any{
						alSym("$x2"),
						alSym("ob0"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("bx")}, 6},
						alSym("nx"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob0")}, 16},
						alSym("sx"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob0")}, 8},
						alSym("ws"),
						[]any{alSym("shr"), alSym("shift"), 5},
						alSym("bs"),
						[]any{alSym("and"), alSym("shift"), 31},
						alSym("out_n"),
						[]any{alSym("+"), alSym("nx"), []any{alSym("+"), alSym("ws"), 1}},
					},
					[]any{
						alSym("out"),
						alSym("val"),
						[]any{alSym("call"), "rt_alloc_big", alSym("out_n"), alSym("sx")},
					},
					[]any{
						alSym("lx"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bx")}, 6}, 24},
						},
					},
					[]any{
						alSym("lo"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 6}, 24},
						},
					},
					[]any{alSym("$x2"), alSym("i"), 0, alSym("carry"), 0},
				},
				[]any{
					alSym("$x13"),
					alSym("bs"),
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("i"), alSym("nx")},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("lo"),
							[]any{alSym("*"), []any{alSym("+"), alSym("i"), alSym("ws")}, 4},
							[]any{alSym("load"), alSym("i32"), alSym("lx"), []any{alSym("*"), alSym("i"), 4}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("i"), alSym("nx")},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("v"),
									[]any{alSym("$x29"), alSym("lx"), []any{alSym("*"), alSym("i"), 4}},
									alSym("nv"),
									[]any{alSym("$x28"), alSym("v"), alSym("bs"), alSym("carry")},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("lo"),
									[]any{alSym("*"), []any{alSym("+"), alSym("i"), alSym("ws")}, 4},
									[]any{alSym("trunc"), alSym("i32"), alSym("nv")},
								},
								[]any{
									alSym("set!"),
									alSym("carry"),
									[]any{alSym("shr"), alSym("v"), []any{alSym("-"), 32, alSym("bs")}},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("lo"),
							[]any{alSym("*"), []any{alSym("+"), alSym("nx"), alSym("ws")}, 4},
							[]any{alSym("trunc"), alSym("i32"), alSym("carry")},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
			},
		},
	}
}

// Compact float, vector reduction, BLAS, and diet routines (part 5).
// local
func xaAirRtW1nGrpc5() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_big_pow",
			[]any{[]any{alSym("$x7"), alSym("base"), alSym("exp")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("acc"), alSym("val"), []any{alSym("i64->val"), 8}},
					[]any{alSym("b"), alSym("val"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("base"), 3}}},
					[]any{alSym("n"), alSym("i64"), alSym("exp")},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{alSym("call-void"), "rt_w1n_sb_charge", 1},
					[]any{
						alSym("$x15"),
						[]any{alSym("!="), []any{alSym("and"), alSym("n"), 1}, 0},
						alSym("acc"),
						[]any{alSym("call"), "rt_mul2", alSym("acc"), alSym("b")},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("shr"), alSym("n"), 1}},
					[]any{
						alSym("$x15"),
						[]any{alSym(">"), alSym("n"), 0},
						alSym("b"),
						[]any{alSym("call"), "rt_mul2", alSym("b"), alSym("b")},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_el_core_cold",
			8,
			nil,
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("k"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("$x19"), alSym("q"), 1217359, 19}, 1},
					},
				},
				[]any{
					alSym("set!"),
					alSym("exp2_base"),
					[]any{alSym("+"), []any{alSym("-"), []any{alSym("+"), alSym("k"), alSym("q")}, alSym("lz")}, 10},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("rlo"), alSym("i64")}, []any{alSym("rhi"), alSym("i64")}},
					[]any{alSym("call"), "rt_w1n_ryu_ent_cold", alSym("q"), 0},
					[]any{alSym("$x10"), alSym("elo"), alSym("rlo"), alSym("ehi"), alSym("rhi")},
				},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ae"),
					[]any{alSym("-"), 0, alSym("q")},
					alSym("k"),
					[]any{alSym("+"), []any{alSym("$x19"), alSym("ae"), 1217359, 19}, 1},
				},
				[]any{
					alSym("set!"),
					alSym("exp2_base"),
					[]any{
						alSym("-"),
						[]any{alSym("-"), []any{alSym("-"), 11, alSym("lz")}, alSym("ae")},
						alSym("k"),
					},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("rlo"), alSym("i64")}, []any{alSym("rhi"), alSym("i64")}},
					[]any{alSym("call"), "rt_w1n_ryu_ent_cold", alSym("ae"), 1},
					[]any{alSym("$x10"), alSym("elo"), alSym("rlo"), alSym("ehi"), alSym("rhi")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f64_ldexp",
			[]any{[]any{alSym("x_in"), alSym("f64")}, []any{alSym("k_in"), alSym("i64")}},
			alSym("f64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("x"), alSym("f64"), alSym("x_in")},
					[]any{alSym("k"), alSym("i64"), alSym("k_in")},
					[]any{alSym("two64"), alSym("f64"), []any{alSym("bits->f64"), 4895412794951729152}},
					[]any{alSym("two"), alSym("f64"), []any{alSym("bits->f64"), 4611686018427387904}},
				},
				[]any{
					alSym("$x1"),
					80,
					[]any{
						[]any{alSym(">="), 64, alSym("fdiv"), alSym("two64"), alSym("-")},
						[]any{alSym(">="), 1, alSym("fdiv"), alSym("two"), alSym("-")},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), alSym("k"), -64},
					[]any{alSym("set!"), alSym("x"), []any{alSym("fmul"), alSym("x"), alSym("two64")}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 64}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), alSym("k"), -1},
					[]any{alSym("set!"), alSym("x"), []any{alSym("fmul"), alSym("x"), alSym("two")}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{alSym("ret"), alSym("x")},
			},
		},
	}
}

// Compact float, vector reduction, BLAS, and diet routines (part 6).
// local
func xaAirRtW1nGrpc6() any {
	return []any{[]any{alSym("routine"), "rt_f64_parse_exact", []any{[]any{alSym("s"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{alSym("let*"), []any{
		[]any{
			alSym("$x2"),
			alSym("os0"),
			[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
			alSym("slen"),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os0")}, 8},
		},
		[]any{alSym("sp0"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os0"), 16}}},
		[]any{alSym("$x2"), alSym("i"), 0, alSym("neg"), 0},
	}, []any{
		alSym("while"),
		[]any{alSym("<"), alSym("i"), alSym("slen")},
		[]any{
			alSym("$x9"),
			[]any{alSym("c"), []any{alSym("$x5"), alSym("sp0"), alSym("i")}},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("c"), 32},
					[]any{alSym("=="), alSym("c"), 10},
					[]any{alSym("=="), alSym("c"), 9},
					[]any{alSym("=="), alSym("c"), 13},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				[]any{alSym("break")},
			},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("<"), alSym("i"), alSym("slen")},
		[]any{
			alSym("$x9"),
			[]any{alSym("c0"), []any{alSym("$x5"), alSym("sp0"), alSym("i")}},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("c0"), 45},
				[]any{
					alSym("progn"),
					[]any{alSym("set!"), alSym("neg"), 1},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("c0"), 43},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
	}, []any{alSym("$x9"), []any{
		alSym("sig"),
		0,
		alSym("frac_len"),
		0,
		alSym("saw_nz"),
		0,
		alSym("saw_digit"),
		0,
		alSym("sticky_800"),
		0,
		alSym("j"),
		alSym("i"),
	}, []any{
		alSym("while"),
		[]any{alSym("<"), alSym("j"), alSym("slen")},
		[]any{
			alSym("$x9"),
			[]any{alSym("d"), []any{alSym("-"), []any{alSym("$x5"), alSym("sp0"), alSym("j")}, 48}},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
				[]any{alSym("break")},
			},
			[]any{alSym("set!"), alSym("saw_digit"), 1},
			[]any{
				alSym("$x11"),
				[]any{alSym("or"), []any{alSym("!="), alSym("saw_nz"), 0}, []any{alSym("!="), alSym("d"), 0}},
				[]any{alSym("set!"), alSym("saw_nz"), 1},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("sig"), 800},
					[]any{alSym("$x15"), []any{alSym("!="), alSym("d"), 0}, alSym("sticky_800"), 1},
				},
				[]any{alSym("set!"), alSym("sig"), []any{alSym("+"), alSym("sig"), 1}},
			},
			[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
		},
	}, []any{
		alSym("$x11"),
		[]any{
			alSym("and"),
			[]any{alSym("<"), alSym("j"), alSym("slen")},
			[]any{alSym("=="), []any{alSym("$x5"), alSym("sp0"), alSym("j")}, 46},
		},
		[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("j"), alSym("slen")},
			[]any{
				alSym("$x9"),
				[]any{alSym("d"), []any{alSym("-"), []any{alSym("$x5"), alSym("sp0"), alSym("j")}, 48}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
					[]any{alSym("break")},
				},
				[]any{alSym("set!"), alSym("saw_digit"), 1},
				[]any{alSym("$x23"), alSym("frac_len"), 1},
				[]any{
					alSym("$x11"),
					[]any{alSym("or"), []any{alSym("!="), alSym("saw_nz"), 0}, []any{alSym("!="), alSym("d"), 0}},
					[]any{alSym("set!"), alSym("saw_nz"), 1},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("sig"), 800},
						[]any{alSym("$x15"), []any{alSym("!="), alSym("d"), 0}, alSym("sticky_800"), 1},
					},
					[]any{alSym("set!"), alSym("sig"), []any{alSym("+"), alSym("sig"), 1}},
				},
				[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
			},
		},
	}, []any{alSym("$x9"), []any{
		alSym("e_val"),
		[]any{
			alSym("call"),
			"rt_w1n_scan_dec_exp",
			[]any{alSym("+"), alSym("os0"), 16},
			alSym("slen"),
			alSym("j"),
		},
	}, []any{
		alSym("$x13"),
		alSym("saw_nz"),
		[]any{
			alSym("$x9"),
			[]any{
				alSym("z_neg"),
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("neg"), 0},
						[]any{alSym("!="), alSym("saw_digit"), 0},
					},
					1,
					0,
				},
			},
			[]any{
				alSym("$x27"),
				[]any{alSym("bits->f64"), []any{alSym("$x12"), alSym("z_neg"), -9223372036854775808, 0}},
			},
		},
	}, []any{
		alSym("$x8"),
		[]any{
			alSym("keep_sig"),
			[]any{alSym("if"), []any{alSym(">"), alSym("sig"), 800}, 801, alSym("sig")},
			alSym("e"),
			[]any{alSym("-"), alSym("e_val"), alSym("frac_len")},
			alSym("e_adj"),
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("sig"), 800},
				[]any{alSym("+"), alSym("e"), []any{alSym("-"), alSym("sig"), 801}},
				alSym("e"),
			},
		},
		[]any{
			alSym("$x16"),
			[]any{
				alSym(">="),
				[]any{alSym("+"), []any{alSym("-"), alSym("keep_sig"), 1}, alSym("e_adj")},
				309,
			},
			"rt_f64_box",
			[]any{
				alSym("bits->f64"),
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("neg"), 0},
					[]any{alSym("xor"), 9218868437227405312, -9223372036854775808},
					9218868437227405312,
				},
			},
		},
		[]any{
			alSym("$x16"),
			[]any{alSym("<="), []any{alSym("+"), alSym("keep_sig"), alSym("e_adj")}, -326},
			"rt_f64_box",
			[]any{
				alSym("bits->f64"),
				[]any{alSym("if"), []any{alSym("!="), alSym("neg"), 0}, -9223372036854775808, 0},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("digbuf"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("keep_sig")}},
				[]any{
					alSym("sp"),
					alSym("ptr"),
					[]any{
						alSym("i64->ptr"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
					},
				},
				[]any{
					alSym("dp"),
					alSym("ptr"),
					[]any{
						alSym("i64->ptr"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("digbuf")}, 2}, 16},
					},
				},
				[]any{
					alSym("$x2"),
					alSym("k"),
					alSym("i"),
					alSym("wp"),
					0,
					alSym("nz2"),
					0,
					alSym("max_fill"),
					[]any{alSym("if"), []any{alSym(">"), alSym("sig"), 800}, 800, alSym("sig")},
				},
			},
			[]any{
				alSym("while"),
				[]any{
					alSym("and"),
					[]any{alSym("<"), alSym("k"), alSym("slen")},
					[]any{alSym("<"), alSym("wp"), alSym("max_fill")},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("d"), []any{alSym("-"), []any{alSym("$x5"), alSym("sp"), alSym("k")}, 48}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
						[]any{alSym("break")},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("or"), []any{alSym("!="), alSym("nz2"), 0}, []any{alSym("!="), alSym("d"), 0}},
						[]any{alSym("set!"), alSym("nz2"), 1},
						[]any{alSym("$x4"), alSym("dp"), alSym("wp"), []any{alSym("+"), alSym("d"), 48}},
						[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
			},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("and"),
					[]any{alSym("<"), alSym("k"), alSym("slen")},
					[]any{alSym("=="), []any{alSym("$x5"), alSym("sp"), alSym("k")}, 46},
					[]any{alSym("<"), alSym("wp"), alSym("max_fill")},
				},
				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("k"), alSym("slen")},
						[]any{alSym("<"), alSym("wp"), alSym("max_fill")},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("d"), []any{alSym("-"), []any{alSym("$x5"), alSym("sp"), alSym("k")}, 48}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
							[]any{alSym("break")},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("or"), []any{alSym("!="), alSym("nz2"), 0}, []any{alSym("!="), alSym("d"), 0}},
							[]any{alSym("set!"), alSym("nz2"), 1},
							[]any{alSym("$x4"), alSym("dp"), alSym("wp"), []any{alSym("+"), alSym("d"), 48}},
							[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("sig"), 800},
				[]any{alSym("$x4"), alSym("dp"), 800, []any{alSym("$x12"), alSym("sticky_800"), 49, 48}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("dval"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_number", alSym("digbuf")},
					},
					[]any{alSym("num"), alSym("val"), alSym("dval")},
					[]any{alSym("den"), alSym("val"), []any{alSym("i64->val"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("e_adj"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("p10"), alSym("val"), []any{alSym("call"), "rt_big_pow", 10, alSym("e_adj")}}},
						[]any{alSym("set!"), alSym("num"), []any{alSym("call"), "rt_mul2", alSym("dval"), alSym("p10")}},
					},
					[]any{
						alSym("set!"),
						alSym("den"),
						[]any{alSym("call"), "rt_big_pow", 10, []any{alSym("-"), 0, alSym("e_adj")}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("bl_n"),
							[]any{alSym("call"), "rt_big_bitlen", alSym("num")},
							alSym("bl_d"),
							[]any{alSym("call"), "rt_big_bitlen", alSym("den")},
							alSym("k0"),
							[]any{alSym("-"), 52, []any{alSym("-"), alSym("bl_n"), alSym("bl_d")}},
						},
						[]any{alSym("nn"), alSym("val"), alSym("num")},
						[]any{alSym("dd"), alSym("val"), alSym("den")},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("k0"), 0},
						[]any{
							alSym("$x10"),
							alSym("nn"),
							[]any{alSym("call"), "rt_big_shl", alSym("num"), alSym("k0")},
							alSym("dd"),
							[]any{alSym("call"), "rt_big_shl", alSym("den"), []any{alSym("-"), 0, alSym("k0")}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("k1"),
								[]any{
									alSym("if"),
									[]any{
										alSym("<"),
										[]any{alSym("call"), "rt_cmp", alSym("nn"), []any{alSym("call"), "rt_big_shl", alSym("dd"), 52}},
										0,
									},
									[]any{alSym("+"), alSym("k0"), 1},
									alSym("k0"),
								},
								alSym("kf"),
								[]any{alSym("if"), []any{alSym(">"), alSym("k1"), 1074}, 1074, alSym("k1")},
							},
							[]any{alSym("nn2"), alSym("val"), alSym("num")},
							[]any{alSym("dd2"), alSym("val"), alSym("den")},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("kf"), 0},
							[]any{
								alSym("$x10"),
								alSym("nn2"),
								[]any{alSym("call"), "rt_big_shl", alSym("num"), alSym("kf")},
								alSym("dd2"),
								[]any{alSym("call"), "rt_big_shl", alSym("den"), []any{alSym("-"), 0, alSym("kf")}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("$x2"),
									alSym("bl2_n"),
									[]any{alSym("call"), "rt_big_bitlen", alSym("nn2")},
									alSym("bl2_d"),
									[]any{alSym("call"), "rt_big_bitlen", alSym("dd2")},
									alSym("nb"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("bl2_n"), alSym("bl2_d")},
										[]any{alSym("-"), alSym("bl2_n"), alSym("bl2_d")},
										0,
									},
								},
								[]any{
									alSym("d_sh"),
									alSym("val"),
									[]any{alSym("call"), "rt_big_shl", alSym("dd2"), alSym("nb")},
								},
								[]any{alSym("r"), alSym("val"), alSym("nn2")},
								[]any{alSym("$x2"), alSym("qi"), 0, alSym("bi"), alSym("nb")},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">="), alSym("bi"), 0},
								[]any{alSym("set!"), alSym("qi"), []any{alSym("shl"), alSym("qi"), 1}},
								[]any{
									alSym("$x11"),
									[]any{alSym(">="), []any{alSym("call"), "rt_cmp", alSym("r"), alSym("d_sh")}, 0},
									[]any{
										alSym("$x10"),
										alSym("r"),
										[]any{alSym("call"), "rt_sub2", alSym("r"), alSym("d_sh")},
										alSym("qi"),
										[]any{alSym("or"), alSym("qi"), 1},
									},
								},
								[]any{
									alSym("$x15"),
									[]any{alSym(">"), alSym("bi"), 0},
									alSym("r"),
									[]any{alSym("call"), "rt_add2", alSym("r"), alSym("r")},
								},
								[]any{alSym("$x24"), alSym("bi"), 1},
							},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("c"),
									[]any{
										alSym("call"),
										"rt_cmp",
										[]any{alSym("call"), "rt_add2", alSym("r"), alSym("r")},
										alSym("d_sh"),
									},
								},
								[]any{
									alSym("$x15"),
									[]any{
										alSym("or"),
										[]any{alSym(">"), alSym("c"), 0},
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("c"), 0},
											[]any{alSym("!="), []any{alSym("and"), alSym("qi"), 1}, 0},
										},
									},
									alSym("qi"),
									[]any{alSym("+"), alSym("qi"), 1},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("bl_q"), alSym("i64"), []any{alSym("-"), 64, []any{alSym("clz"), alSym("qi")}}},
									[]any{
										alSym("res"),
										alSym("f64"),
										[]any{
											alSym("if"),
											[]any{alSym(">"), []any{alSym("-"), alSym("bl_q"), alSym("kf")}, 1024},
											[]any{alSym("bits->f64"), 9218868437227405312},
											[]any{alSym("call"), "rt_f64_ldexp", []any{alSym("i64->f64"), alSym("qi")}, alSym("kf")},
										},
									},
									[]any{alSym("rbits"), alSym("i64"), []any{alSym("f64->bits"), alSym("res")}},
								},
								[]any{
									alSym("$x15"),
									[]any{alSym("!="), alSym("neg"), 0},
									alSym("rbits"),
									[]any{alSym("xor"), alSym("rbits"), -9223372036854775808},
								},
								[]any{alSym("$x27"), []any{alSym("bits->f64"), alSym("rbits")}},
							},
						},
					},
				},
			},
		},
	}}}}}}
}

// Compact float, vector reduction, BLAS, and diet routines (part 7).
// local
func xaAirRtW1nGrpc7() any {
	return []any{[]any{alSym("routine"), "rt_f64_parse_fast_raw", []any{[]any{alSym("s"), alSym("val")}, []any{alSym("slen"), alSym("i64")}}, alSym("val"), []any{
		alSym("if"),
		[]any{alSym("or"), []any{alSym("<="), alSym("slen"), 0}, []any{alSym(">"), alSym("slen"), 32}},
		[]any{alSym("tailcall"), "rt_w1n_f64_parse_general", alSym("s"), alSym("slen")},
	}, []any{alSym("let*"), []any{
		[]any{
			alSym("p"),
			alSym("ptr"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
		},
		[]any{
			alSym("$x2"),
			alSym("first"),
			[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 0}},
			alSym("is_d0"),
			[]any{alSym("select"), []any{alSym("u<"), []any{alSym("-"), alSym("first"), 48}, 10}, 1, 0},
		},
	}, []any{alSym("if"), []any{
		alSym("or"),
		[]any{alSym("!="), alSym("is_d0"), 0},
		[]any{alSym("=="), alSym("first"), 45},
		[]any{alSym("=="), alSym("first"), 43},
	}, []any{alSym("$x9"), []any{
		alSym("i"),
		[]any{alSym("select"), []any{alSym("!="), alSym("is_d0"), 0}, 0, 1},
		alSym("w"),
		0,
		alSym("sig"),
		0,
		alSym("saw_digit"),
		0,
		alSym("exp"),
		0,
		alSym("in_frac"),
		0,
	}, []any{
		alSym("$x11"),
		[]any{alSym("<"), alSym("i"), alSym("slen")},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("d0"),
				[]any{
					alSym("-"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
					48,
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("u<"), alSym("d0"), 10},
					[]any{alSym("<"), []any{alSym("+"), alSym("i"), 1}, alSym("slen")},
					[]any{
						alSym("=="),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), alSym("p"), []any{alSym("+"), alSym("i"), 1}},
						},
						46,
					},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("$x10"),
						alSym("saw_digit"),
						1,
						alSym("w"),
						alSym("d0"),
						alSym("sig"),
						[]any{alSym("select"), []any{alSym("!="), alSym("d0"), 0}, 1, 0},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 2}},
					[]any{alSym("set!"), alSym("in_frac"), 1},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
								48,
							},
						},
						[]any{alSym("set!"), alSym("saw_digit"), 1},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("slen")},
							[]any{alSym("<="), alSym("sig"), 11},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("v0"),
								[]any{
									alSym("xor"),
									[]any{alSym("load"), alSym("i64"), alSym("p"), alSym("i")},
									3472328296227680304,
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{alSym("or"), alSym("v0"), []any{alSym("+"), alSym("v0"), 434041037028460038}},
										-1085102592571150096,
									},
									0,
								},
								[]any{alSym("break")},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("v1"),
									[]any{
										alSym("and"),
										[]any{alSym("shr"), []any{alSym("*"), alSym("v0"), 2561}, 8},
										71777214294589695,
									},
									alSym("v2"),
									[]any{
										alSym("and"),
										[]any{alSym("shr"), []any{alSym("*"), alSym("v1"), 6553601}, 16},
										281470681808895,
									},
									alSym("d8"),
									[]any{alSym("shr"), []any{alSym("*"), alSym("v2"), 42949672960001}, 32},
								},
								[]any{
									alSym("$x10"),
									alSym("saw_digit"),
									1,
									alSym("w"),
									[]any{alSym("$x22"), alSym("w"), 100000000, alSym("d8")},
								},
								[]any{alSym("$x23"), alSym("sig"), 8},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("d"),
								[]any{
									alSym("-"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
									48,
								},
							},
							[]any{alSym("if"), []any{alSym("u>="), alSym("d"), 10}, []any{alSym("break")}},
							[]any{alSym("set!"), alSym("saw_digit"), 1},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("sig"), 19},
								[]any{alSym("tailcall"), "rt_w1n_f64_parse_general", alSym("s"), alSym("slen")},
							},
							[]any{alSym("set!"), alSym("w"), []any{alSym("$x22"), alSym("w"), 10, alSym("d")}},
							[]any{alSym("set!"), alSym("sig"), []any{alSym("+"), alSym("sig"), 1}},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
								46,
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						[]any{alSym("set!"), alSym("in_frac"), 1},
					},
				},
			},
		},
		[]any{
			alSym("$x12"),
			alSym("in_frac"),
			[]any{
				alSym("$x9"),
				[]any{alSym("frac_start"), alSym("i")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sig"), 0},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
								48,
							},
						},
						[]any{alSym("set!"), alSym("saw_digit"), 1},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("sig_rem"), []any{alSym("-"), 19, alSym("sig")}},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("slen")},
							[]any{alSym(">="), alSym("sig_rem"), 8},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("v0"),
								[]any{
									alSym("xor"),
									[]any{alSym("load"), alSym("i64"), alSym("p"), alSym("i")},
									3472328296227680304,
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{alSym("or"), alSym("v0"), []any{alSym("+"), alSym("v0"), 434041037028460038}},
										-1085102592571150096,
									},
									0,
								},
								[]any{alSym("break")},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("v1"),
									[]any{
										alSym("and"),
										[]any{alSym("shr"), []any{alSym("*"), alSym("v0"), 2561}, 8},
										71777214294589695,
									},
									alSym("v2"),
									[]any{
										alSym("and"),
										[]any{alSym("shr"), []any{alSym("*"), alSym("v1"), 6553601}, 16},
										281470681808895,
									},
									alSym("d8"),
									[]any{alSym("shr"), []any{alSym("*"), alSym("v2"), 42949672960001}, 32},
								},
								[]any{
									alSym("$x10"),
									alSym("saw_digit"),
									1,
									alSym("w"),
									[]any{alSym("$x22"), alSym("w"), 100000000, alSym("d8")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
								[]any{alSym("$x24"), alSym("sig_rem"), 8},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("<="), []any{alSym("+"), alSym("i"), 4}, alSym("slen")},
							[]any{alSym(">="), alSym("sig_rem"), 4},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("ch4"),
								[]any{alSym("$x29"), alSym("p"), alSym("i")},
								alSym("mask4"),
								4042322160,
								alSym("ascii4"),
								808464432,
							},
							[]any{
								alSym("$x13"),
								[]any{
									alSym("or"),
									[]any{alSym("xor"), []any{alSym("and"), alSym("ch4"), alSym("mask4")}, alSym("ascii4")},
									[]any{
										alSym("xor"),
										[]any{alSym("and"), []any{alSym("+"), alSym("ch4"), 101058054}, alSym("mask4")},
										alSym("ascii4"),
									},
								},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("v0"),
										[]any{alSym("and"), alSym("ch4"), 252645135},
										alSym("v1"),
										[]any{
											alSym("$x22"),
											[]any{alSym("and"), alSym("v0"), 16711935},
											10,
											[]any{alSym("$x21"), alSym("v0"), 8, 16711935},
										},
										alSym("d4"),
										[]any{
											alSym("$x22"),
											[]any{alSym("and"), alSym("v1"), 65535},
											100,
											[]any{alSym("shr"), alSym("v1"), 16},
										},
									},
									[]any{
										alSym("$x10"),
										alSym("saw_digit"),
										1,
										alSym("w"),
										[]any{alSym("$x22"), alSym("w"), 10000, alSym("d4")},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
									[]any{alSym("$x24"), alSym("sig_rem"), 4},
								},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("d"),
								[]any{
									alSym("-"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
									48,
								},
							},
							[]any{alSym("if"), []any{alSym("u>="), alSym("d"), 10}, []any{alSym("break")}},
							[]any{alSym("set!"), alSym("saw_digit"), 1},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("sig_rem"), 0},
								[]any{alSym("tailcall"), "rt_w1n_f64_parse_general", alSym("s"), alSym("slen")},
							},
							[]any{alSym("set!"), alSym("w"), []any{alSym("$x22"), alSym("w"), 10, alSym("d")}},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							[]any{alSym("$x24"), alSym("sig_rem"), 1},
						},
					},
					[]any{alSym("set!"), alSym("exp"), []any{alSym("-"), alSym("frac_start"), alSym("i")}},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("<"), alSym("i"), alSym("slen")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("or"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
						32,
					},
					101,
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("e_neg"), 0, alSym("e_val"), 0, alSym("e_dig"), 0},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("ce1"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ce1"), 45},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("e_neg"), 1},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("ce1"), 43},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("d"),
								[]any{
									alSym("-"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
									48,
								},
							},
							[]any{alSym("if"), []any{alSym("u>="), alSym("d"), 10}, []any{alSym("break")}},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("e_dig"), 4},
								[]any{alSym("tailcall"), "rt_w1n_f64_parse_general", alSym("s"), alSym("slen")},
							},
							[]any{
								alSym("set!"),
								alSym("e_val"),
								[]any{alSym("+"), []any{alSym("*"), alSym("e_val"), 10}, alSym("d")},
							},
							[]any{alSym("$x23"), alSym("e_dig"), 1},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("$x13"),
						alSym("e_dig"),
						[]any{alSym("tailcall"), "rt_w1n_f64_parse_general", alSym("s"), alSym("slen")},
						[]any{
							alSym("$x23"),
							alSym("exp"),
							[]any{
								alSym("select"),
								[]any{alSym("!="), alSym("e_neg"), 0},
								[]any{alSym("-"), 0, alSym("e_val")},
								alSym("e_val"),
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
				[]any{alSym("=="), alSym("i"), alSym("slen")},
				[]any{alSym("!="), alSym("saw_digit"), 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("neg"),
					[]any{
						alSym("select"),
						[]any{
							alSym("=="),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 0}},
							45,
						},
						-9223372036854775808,
						0,
					},
				},
				[]any{alSym("$x13"), alSym("w"), []any{alSym("$x27"), []any{alSym("bits->f64"), alSym("neg")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u<="), alSym("w"), 9007199254740992},
						[]any{alSym("u<="), []any{alSym("+"), alSym("exp"), 22}, 44},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("f"), alSym("f64"), []any{alSym("i64->f64"), alSym("w")}}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("exp"), 0},
							[]any{
								alSym("set!"),
								alSym("f"),
								[]any{
									alSym("fmul"),
									alSym("f"),
									[]any{
										alSym("loadx"),
										alSym("f64"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_f64_pow10"}}},
										alSym("exp"),
										8,
										0,
									},
								},
							},
							[]any{
								alSym("$x15"),
								[]any{alSym("<"), alSym("exp"), 0},
								alSym("f"),
								[]any{
									alSym("fdiv"),
									alSym("f"),
									[]any{
										alSym("loadx"),
										alSym("f64"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_f64_pow10"}}},
										[]any{alSym("-"), 0, alSym("exp")},
										8,
										0,
									},
								},
							},
						},
						[]any{
							alSym("$x27"),
							[]any{
								alSym("bits->f64"),
								[]any{alSym("or"), []any{alSym("f64->bits"), alSym("f")}, alSym("neg")},
							},
						},
					},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("exp"), -342},
						[]any{alSym("<="), alSym("exp"), 308},
					},
					"rt_w1n_f64_parse_el",
					alSym("s"),
					alSym("w"),
					alSym("exp"),
					alSym("neg"),
				},
			},
		},
	}}}}, []any{alSym("tailcall"), "rt_w1n_f64_parse_general", alSym("s"), alSym("slen")}}}
}

// Compact float, vector reduction, BLAS, and diet routines (part 8).
// local
func xaAirRtW1nGrpc8() any {
	return []any{[]any{alSym("routine"), "rt_w1n_f64_parse_general", []any{[]any{alSym("s"), alSym("val")}, []any{alSym("slen"), alSym("i64")}}, alSym("val"), []any{alSym("let"), []any{
		[]any{
			alSym("sp"),
			alSym("ptr"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
		},
		[]any{alSym("$x2"), alSym("i"), 0, alSym("neg"), 0, alSym("saw_digit"), 0},
	}, []any{
		alSym("while"),
		[]any{alSym("<"), alSym("i"), alSym("slen")},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("c"),
				[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
			},
			[]any{alSym("if"), []any{alSym(">"), alSym("c"), 32}, []any{alSym("break")}},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("c"), 32},
					[]any{alSym("=="), alSym("c"), 10},
					[]any{alSym("=="), alSym("c"), 9},
					[]any{alSym("=="), alSym("c"), 13},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				[]any{alSym("break")},
			},
		},
	}, []any{
		alSym("$x16"),
		[]any{alSym(">="), alSym("i"), alSym("slen")},
		"rt_f64_box",
		[]any{alSym("bits->f64"), 0},
	}, []any{
		alSym("$x9"),
		[]any{
			alSym("c0"),
			[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("c0"), 45},
			[]any{
				alSym("progn"),
				[]any{alSym("set!"), alSym("neg"), 1},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("c0"), 43},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
		},
	}, []any{
		alSym("if"),
		[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("i")}, 3},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("c0n"),
				[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("u>="), []any{alSym("-"), alSym("c0n"), 48}, 10},
					[]any{alSym("!="), alSym("c0n"), 46},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("c1"),
						[]any{alSym("or"), alSym("c0n"), 32},
						alSym("c2"),
						[]any{alSym("or"), []any{alSym("$x5"), alSym("sp"), []any{alSym("+"), alSym("i"), 1}}, 32},
						alSym("c3"),
						[]any{alSym("or"), []any{alSym("$x5"), alSym("sp"), []any{alSym("+"), alSym("i"), 2}}, 32},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("c1"), 110},
							[]any{alSym("=="), alSym("c2"), 97},
							[]any{alSym("=="), alSym("c3"), 110},
						},
						"rt_f64_box",
						[]any{alSym("bits->f64"), 9221120237041090560},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("c1"), 105},
							[]any{alSym("=="), alSym("c2"), 110},
							[]any{alSym("=="), alSym("c3"), 102},
						},
						"rt_f64_box",
						[]any{
							alSym("bits->f64"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("neg"), 0},
								[]any{alSym("xor"), 9218868437227405312, -9223372036854775808},
								9218868437227405312,
							},
						},
					},
				},
			},
		},
	}, []any{
		alSym("$x9"),
		[]any{alSym("mant"), 0, alSym("sig_cnt"), 0, alSym("dec_exp"), 0, alSym("trunc_f"), 0},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("i"), alSym("slen")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym(">"), alSym("sig_cnt"), 0},
					[]any{alSym("<="), alSym("sig_cnt"), 11},
					[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("slen")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("v0"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("i")},
								3472328296227680304,
							},
						},
					},
					[]any{
						alSym("$x13"),
						[]any{
							alSym("and"),
							[]any{alSym("or"), alSym("v0"), []any{alSym("+"), alSym("v0"), 434041037028460038}},
							-1085102592571150096,
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("v1"),
								[]any{
									alSym("and"),
									[]any{alSym("shr"), []any{alSym("*"), alSym("v0"), 2561}, 8},
									71777214294589695,
								},
								alSym("v2"),
								[]any{
									alSym("and"),
									[]any{alSym("shr"), []any{alSym("*"), alSym("v1"), 6553601}, 16},
									281470681808895,
								},
								alSym("d8"),
								[]any{alSym("shr"), []any{alSym("*"), alSym("v2"), 42949672960001}, 32},
							},
							[]any{alSym("set!"), alSym("mant"), []any{alSym("$x22"), alSym("mant"), 100000000, alSym("d8")}},
							[]any{alSym("$x23"), alSym("sig_cnt"), 8},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
							[]any{alSym("continue")},
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("d"),
						alSym("i64"),
						[]any{
							alSym("-"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
							48,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("u>="), alSym("d"), 10}, []any{alSym("break")}},
				[]any{alSym("set!"), alSym("saw_digit"), 1},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("!="), alSym("sig_cnt"), 0}, []any{alSym("!="), alSym("d"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("sig_cnt"), 19},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("mant"), []any{alSym("$x22"), alSym("mant"), 10, alSym("d")}},
							[]any{alSym("$x23"), alSym("sig_cnt"), 1},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("$x23"), alSym("dec_exp"), 1},
							[]any{alSym("$x15"), []any{alSym("!="), alSym("d"), 0}, alSym("trunc_f"), 1},
						},
					},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{
				alSym("and"),
				[]any{alSym("<"), alSym("i"), alSym("slen")},
				[]any{
					alSym("=="),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
					46,
				},
			},
			[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("slen")},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("sig_cnt"), 0},
						[]any{alSym("<="), alSym("sig_cnt"), 11},
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("slen")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v0"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("i")},
									3472328296227680304,
								},
							},
						},
						[]any{
							alSym("$x13"),
							[]any{
								alSym("and"),
								[]any{alSym("or"), alSym("v0"), []any{alSym("+"), alSym("v0"), 434041037028460038}},
								-1085102592571150096,
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("v1"),
									[]any{
										alSym("and"),
										[]any{alSym("shr"), []any{alSym("*"), alSym("v0"), 2561}, 8},
										71777214294589695,
									},
									alSym("v2"),
									[]any{
										alSym("and"),
										[]any{alSym("shr"), []any{alSym("*"), alSym("v1"), 6553601}, 16},
										281470681808895,
									},
									alSym("d8"),
									[]any{alSym("shr"), []any{alSym("*"), alSym("v2"), 42949672960001}, 32},
								},
								[]any{
									alSym("$x10"),
									alSym("saw_digit"),
									1,
									alSym("mant"),
									[]any{alSym("$x22"), alSym("mant"), 100000000, alSym("d8")},
								},
								[]any{alSym("$x23"), alSym("sig_cnt"), 8},
								[]any{alSym("$x24"), alSym("dec_exp"), 8},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
								[]any{alSym("continue")},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("d"),
							alSym("i64"),
							[]any{
								alSym("-"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
								48,
							},
						},
					},
					[]any{alSym("if"), []any{alSym("u>="), alSym("d"), 10}, []any{alSym("break")}},
					[]any{alSym("set!"), alSym("saw_digit"), 1},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("!="), alSym("sig_cnt"), 0}, []any{alSym("!="), alSym("d"), 0}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("sig_cnt"), 19},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("mant"), []any{alSym("$x22"), alSym("mant"), 10, alSym("d")}},
								[]any{alSym("$x23"), alSym("sig_cnt"), 1},
								[]any{alSym("$x24"), alSym("dec_exp"), 1},
							},
							[]any{alSym("$x15"), []any{alSym("!="), alSym("d"), 0}, alSym("trunc_f"), 1},
						},
						[]any{alSym("$x24"), alSym("dec_exp"), 1},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("<"), alSym("i"), alSym("slen")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ce"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("ce"), 101}, []any{alSym("=="), alSym("ce"), 69}},
					[]any{
						alSym("$x9"),
						[]any{alSym("e_neg"), 0, alSym("e_val"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("ce1"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("ce1"), 45},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("e_neg"), 1},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("ce1"), 43},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("d"),
										alSym("i64"),
										[]any{
											alSym("-"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
											48,
										},
									},
								},
								[]any{alSym("if"), []any{alSym("u>="), alSym("d"), 10}, []any{alSym("break")}},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("e_val"), 100000000000000},
									[]any{
										alSym("set!"),
										alSym("e_val"),
										[]any{alSym("+"), []any{alSym("*"), alSym("e_val"), 10}, alSym("d")},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("$x15"),
							[]any{alSym("!="), alSym("e_neg"), 0},
							alSym("e_val"),
							[]any{alSym("-"), 0, alSym("e_val")},
						},
						[]any{alSym("$x23"), alSym("dec_exp"), alSym("e_val")},
					},
				},
			},
		},
		[]any{
			alSym("$x13"),
			alSym("mant"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("z_neg"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("neg"), 0},
							[]any{alSym("!="), alSym("saw_digit"), 0},
						},
						1,
						0,
					},
				},
				[]any{
					alSym("$x27"),
					[]any{alSym("bits->f64"), []any{alSym("$x12"), alSym("z_neg"), -9223372036854775808, 0}},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{alSym("<="), alSym("sig_cnt"), 15},
				[]any{alSym("<="), alSym("dec_exp"), 22},
				[]any{alSym(">="), alSym("dec_exp"), -22},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("f"), alSym("f64"), []any{alSym("i64->f64"), alSym("mant")}}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("dec_exp"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("p"),
								alSym("f64"),
								[]any{
									alSym("loadx"),
									alSym("f64"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_f64_pow10"}}},
									alSym("dec_exp"),
									8,
									0,
								},
							},
						},
						[]any{alSym("set!"), alSym("f"), []any{alSym("fmul"), alSym("f"), alSym("p")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("dec_exp"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("p"),
									alSym("f64"),
									[]any{
										alSym("loadx"),
										alSym("f64"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_f64_pow10"}}},
										[]any{alSym("-"), 0, alSym("dec_exp")},
										8,
										0,
									},
								},
							},
							[]any{alSym("set!"), alSym("f"), []any{alSym("fdiv"), alSym("f"), alSym("p")}},
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("fb"), []any{alSym("f64->bits"), alSym("f")}},
					[]any{
						alSym("$x15"),
						[]any{alSym("!="), alSym("neg"), 0},
						alSym("fb"),
						[]any{alSym("xor"), alSym("fb"), -9223372036854775808},
					},
					[]any{alSym("$x27"), []any{alSym("bits->f64"), alSym("fb")}},
				},
			},
		},
		[]any{
			alSym("$x16"),
			[]any{alSym(">"), alSym("dec_exp"), 308},
			"rt_f64_box",
			[]any{
				alSym("bits->f64"),
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("neg"), 0},
					[]any{alSym("xor"), 9218868437227405312, -9223372036854775808},
					9218868437227405312,
				},
			},
		},
		[]any{
			alSym("$x16"),
			[]any{alSym("<"), alSym("dec_exp"), -342},
			"rt_f64_box",
			[]any{
				alSym("bits->f64"),
				[]any{alSym("if"), []any{alSym("!="), alSym("neg"), 0}, -9223372036854775808, 0},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("res"), []any{alSym("call"), "rt_el_core", alSym("mant"), alSym("dec_exp")}},
			[]any{alSym("$x16"), []any{alSym("=="), alSym("res"), -1}, "rt_f64_parse_exact", alSym("s")},
			[]any{
				alSym("$x12"),
				alSym("trunc_f"),
				[]any{
					alSym("$x9"),
					[]any{
						alSym("res2"),
						[]any{alSym("call"), "rt_el_core", []any{alSym("+"), alSym("mant"), 1}, alSym("dec_exp")},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("!="), alSym("res"), alSym("res2")},
						"rt_f64_parse_exact",
						alSym("s"),
					},
				},
			},
			[]any{
				alSym("$x15"),
				[]any{alSym("!="), alSym("neg"), 0},
				alSym("res"),
				[]any{alSym("xor"), alSym("res"), -9223372036854775808},
			},
			[]any{alSym("$x27"), []any{alSym("bits->f64"), alSym("res")}},
		},
	}}}}
}

// Compact float, vector reduction, BLAS, and diet routines (part 9).
// local
func xaAirRtW1nGrpc9() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1n_f64_parse_el",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("$x7"), alSym("w"), alSym("exp"), alSym("neg")},
			},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("res"), []any{alSym("call"), "rt_el_core", alSym("w"), alSym("exp")}},
				[]any{alSym("$x16"), []any{alSym("=="), alSym("res"), -1}, "rt_f64_parse_exact", alSym("s")},
				[]any{alSym("$x27"), []any{alSym("bits->f64"), []any{alSym("or"), alSym("res"), alSym("neg")}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_f64_parse_sb",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("slen"), alSym("i64")}},
			alSym("val"),
			[]any{
				alSym("call-void"),
				"rt_w1n_sb_charge",
				[]any{alSym("+"), []any{alSym("shr"), alSym("slen"), 4}, 1},
			},
			[]any{alSym("tailcall"), "rt_f64_parse_fast_raw", alSym("s"), alSym("slen")},
		},
		[]any{
			alSym("routine"),
			"rt_f64_parse_str",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("val"),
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
					alSym("$x16"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					"rt_w1n_f64_parse_sb",
					alSym("s"),
					alSym("slen"),
				},
				[]any{alSym("tailcall"), "rt_f64_parse_fast_raw", alSym("s"), alSym("slen")},
			},
		},
		[]any{alSym("routine"), "rt_vref_f64s", 6, 120, alSym("f"), alSym("f64"), "rt_f64_box"},
		[]any{alSym("routine"), "rt_vref_i64s", 6, 152, alSym("v"), alSym("i64"), "rt_i64_to_val"},
		[]any{
			alSym("routine"),
			"rt_b_f64_to_bits",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("call-void"), "rt_err_not_f64", alSym("w")},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						216,
					},
					[]any{alSym("call-void"), "rt_err_not_f64", alSym("w")},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("u"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							8,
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
		[]any{
			alSym("routine"),
			"rt_b_bits_to_f64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("$x13"),
					alSym("tg"),
					[]any{
						alSym("progn"),
						[]any{alSym("$x16"), []any{alSym("<"), alSym("w"), 0}, "rt_w1n_err_bits_f64"},
						[]any{alSym("$x27"), []any{alSym("bits->f64"), []any{alSym("sar"), alSym("w"), 3}}},
					},
				},
				[]any{alSym("$x16"), []any{alSym("=="), alSym("tg"), 6}, "rt_w1n_bits_f64_big", alSym("x")},
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_bits_f64_big",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("obj"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 6},
						alSym("sign"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
						alSym("nl"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
					},
					[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 24}}},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("nl"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i32"),
									alSym("lp"),
									[]any{alSym("*"), []any{alSym("-"), alSym("nl"), 1}, 4},
								},
							},
							0,
						},
						[]any{alSym("break")},
						[]any{alSym("set!"), alSym("nl"), []any{alSym("-"), alSym("nl"), 1}},
					},
				},
				[]any{alSym("$x16"), []any{alSym(">"), alSym("nl"), 2}, "rt_w1n_err_bits_f64"},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("sign"), 0},
					[]any{alSym("$x16"), []any{alSym(">"), alSym("nl"), 0}, "rt_w1n_err_bits_f64"},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("lo"),
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("nl"), 1},
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("lp"), 0}},
							0,
						},
						alSym("hi"),
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("nl"), 2},
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("lp"), 4}},
							0,
						},
					},
					[]any{
						alSym("$x27"),
						[]any{alSym("bits->f64"), []any{alSym("or"), alSym("lo"), []any{alSym("shl"), alSym("hi"), 32}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_err_bits_f64",
			9,
			nil,
			alSym("val"),
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_bits_f64"}},
			[]any{nil},
		},
		[]any{
			alSym("routine"),
			"rt_f16_widen_bits",
			[]any{[]any{alSym("bits"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("sign"),
					[]any{alSym("shl"), []any{alSym("and"), alSym("bits"), 32768}, 16},
					alSym("exp"),
					[]any{alSym("$x21"), alSym("bits"), 10, 31},
					alSym("frac"),
					[]any{alSym("and"), alSym("bits"), 1023},
				},
				[]any{
					alSym("$x13"),
					alSym("exp"),
					[]any{
						alSym("progn"),
						[]any{alSym("$x13"), alSym("frac"), []any{alSym("ret"), alSym("sign")}},
						[]any{
							alSym("$x9"),
							[]any{alSym("shift"), []any{alSym("-"), []any{alSym("clz"), alSym("frac")}, 53}},
							[]any{
								alSym("ret"),
								[]any{
									alSym("or"),
									alSym("sign"),
									[]any{
										alSym("$x20"),
										[]any{alSym("shl"), []any{alSym("-"), 113, alSym("shift")}, 23},
										[]any{alSym("and"), []any{alSym("shl"), alSym("frac"), alSym("shift")}, 1023},
										13,
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("=="), alSym("exp"), 31},
					[]any{
						alSym("or"),
						alSym("sign"),
						[]any{
							alSym("or"),
							2139095040,
							[]any{alSym("$x13"), alSym("frac"), 0, []any{alSym("$x28"), alSym("frac"), 13, 4194304}},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("or"),
						alSym("sign"),
						[]any{
							alSym("$x20"),
							[]any{alSym("shl"), []any{alSym("+"), alSym("exp"), 112}, 23},
							alSym("frac"),
							13,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f16_narrow_bits",
			[]any{[]any{alSym("bits"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("sign"),
					[]any{alSym("and"), []any{alSym("shr"), alSym("bits"), 16}, 32768},
					alSym("exp"),
					[]any{alSym("$x21"), alSym("bits"), 23, 255},
					alSym("frac"),
					[]any{alSym("and"), alSym("bits"), 8388607},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("and"), []any{alSym("=="), alSym("exp"), 255}, []any{alSym("!="), alSym("frac"), 0}},
					32256,
				},
				[]any{
					alSym("$x14"),
					[]any{alSym(">="), alSym("exp"), 143},
					[]any{alSym("or"), alSym("sign"), 31744},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("exp"), 102}, []any{alSym("ret"), alSym("sign")}},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("he"),
						[]any{alSym("-"), alSym("exp"), 112},
						alSym("shift"),
						[]any{alSym("if"), []any{alSym(">"), alSym("he"), 0}, 13, []any{alSym("-"), 14, alSym("he")}},
						alSym("sig"),
						[]any{alSym("or"), alSym("frac"), 8388608},
						alSym("q"),
						[]any{alSym("shr"), alSym("sig"), alSym("shift")},
						alSym("half"),
						[]any{alSym("shl"), 1, []any{alSym("-"), alSym("shift"), 1}},
						alSym("rem"),
						[]any{alSym("and"), alSym("sig"), []any{alSym("-"), []any{alSym("shl"), alSym("half"), 1}, 1}},
						alSym("inc"),
						[]any{
							alSym("select"),
							[]any{
								alSym("or"),
								[]any{alSym(">"), alSym("rem"), alSym("half")},
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("rem"), alSym("half")},
									[]any{alSym("!="), []any{alSym("and"), alSym("q"), 1}, 0},
								},
							},
							1,
							0,
						},
						alSym("base"),
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("he"), 0},
							[]any{alSym("shl"), []any{alSym("-"), alSym("he"), 1}, 10},
							0,
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("or"),
							alSym("sign"),
							[]any{alSym("+"), alSym("base"), []any{alSym("+"), alSym("q"), alSym("inc")}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f16_to_f32",
			[]any{[]any{alSym("bits"), alSym("i64")}},
			alSym("f32"),
			[]any{
				alSym("ret"),
				[]any{
					alSym("bits->f32"),
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("call"), "rt_f16_widen_bits", alSym("bits")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f32_to_f16",
			[]any{[]any{alSym("x"), alSym("f32")}},
			alSym("i64"),
			[]any{
				alSym("tailcall"),
				"rt_f16_narrow_bits",
				[]any{alSym("zext"), alSym("i64"), []any{alSym("f32->bits"), alSym("x")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f16_widen_v",
			[]any{[]any{alSym("$x7"), alSym("buf"), alSym("half")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("n"), 4},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("i"),
							[]any{alSym("$x13"), alSym("half"), []any{alSym("-"), 3, alSym("n")}, alSym("n")},
							alSym("src"),
							[]any{alSym("+"), []any{alSym("shl"), alSym("half"), 3}, []any{alSym("shl"), alSym("i"), 1}},
							alSym("h"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("src")},
							},
							alSym("f"),
							[]any{alSym("call"), "rt_f16_widen_bits", alSym("h")},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("buf")},
							[]any{alSym("shl"), alSym("i"), 2},
							[]any{alSym("trunc"), alSym("i32"), alSym("f")},
						},
						[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					},
				},
			},
			[]any{alSym("ret"), alSym("buf")},
		},
		[]any{
			alSym("routine"),
			"rt_f16_narrow_v",
			[]any{[]any{alSym("buf"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 8},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("f"),
							[]any{alSym("$x29"), []any{alSym("i64->ptr"), alSym("buf")}, []any{alSym("shl"), alSym("i"), 2}},
							alSym("h"),
							[]any{alSym("call"), "rt_f16_narrow_bits", alSym("f")},
						},
						[]any{
							alSym("store"),
							alSym("i16"),
							[]any{alSym("i64->ptr"), alSym("buf")},
							[]any{alSym("shl"), alSym("i"), 1},
							[]any{alSym("trunc"), alSym("i16"), alSym("h")},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
			[]any{alSym("ret"), alSym("buf")},
		},
		[]any{
			alSym("routine"),
			"rt_fmx_src_word",
			[]any{[]any{alSym("$x7"), alSym("lo"), alSym("hi"), alSym("i")}},
			alSym("i64"),
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("i"), 0},
					alSym("lo"),
					[]any{alSym("if"), []any{alSym("=="), alSym("i"), 1}, alSym("hi"), 0},
				},
			},
		},
	}
}

// Compact float, vector reduction, BLAS, and diet routines (part 10).
// local
func xaAirRtW1nGrpc10() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_fmx_align",
			[]any{
				[]any{alSym("dst"), alSym("ptr")},
				[]any{alSym("$x7"), alSym("lo"), alSym("hi"), alSym("shift")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("words"),
					[]any{alSym("sar"), alSym("shift"), 6},
					alSym("bits"),
					[]any{alSym("and"), alSym("shift"), 63},
					alSym("i"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 3},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("k"),
							[]any{alSym("-"), alSym("i"), alSym("words")},
							alSym("here"),
							[]any{
								alSym("shl"),
								[]any{alSym("call"), "rt_fmx_src_word", alSym("lo"), alSym("hi"), alSym("k")},
								alSym("bits"),
							},
							alSym("prev"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("bits"), 0},
								0,
								[]any{
									alSym("shr"),
									[]any{
										alSym("call"),
										"rt_fmx_src_word",
										alSym("lo"),
										alSym("hi"),
										[]any{alSym("-"), alSym("k"), 1},
									},
									[]any{alSym("-"), 64, alSym("bits")},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("dst"),
							[]any{alSym("shl"), alSym("i"), 3},
							[]any{alSym("or"), alSym("here"), alSym("prev")},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("shift"), 0},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("d"),
						[]any{alSym("-"), 0, alSym("shift")},
						alSym("lost"),
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("d"), 128},
							[]any{alSym("or"), alSym("lo"), alSym("hi")},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("d"), 64},
								[]any{alSym("$x20"), alSym("lo"), alSym("hi"), []any{alSym("-"), 128, alSym("d")}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("d"), 64},
									alSym("lo"),
									[]any{alSym("shl"), alSym("lo"), []any{alSym("-"), 64, alSym("d")}},
								},
							},
						},
					},
					[]any{
						alSym("$x12"),
						alSym("lost"),
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("dst"),
							0,
							[]any{alSym("or"), []any{alSym("load"), alSym("i64"), alSym("dst"), 0}, 1},
						},
					},
				},
			},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_fmx_combine",
			[]any{
				[]any{alSym("x"), alSym("ptr")},
				[]any{alSym("y"), alSym("ptr")},
				[]any{alSym("sub"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("$x2"), alSym("i"), 0, alSym("carry"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 24},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("a"),
							[]any{alSym("load"), alSym("i64"), alSym("x"), alSym("i")},
							alSym("b"),
							[]any{alSym("load"), alSym("i64"), alSym("y"), alSym("i")},
							alSym("mid"),
							[]any{
								alSym("$x13"),
								alSym("sub"),
								[]any{alSym("+"), alSym("a"), alSym("b")},
								[]any{alSym("-"), alSym("a"), alSym("b")},
							},
							alSym("out"),
							[]any{
								alSym("$x13"),
								alSym("sub"),
								[]any{alSym("+"), alSym("mid"), alSym("carry")},
								[]any{alSym("-"), alSym("mid"), alSym("carry")},
							},
							alSym("wrap"),
							[]any{
								alSym("$x13"),
								alSym("sub"),
								[]any{
									alSym("select"),
									[]any{
										alSym("or"),
										[]any{alSym("u<"), alSym("mid"), alSym("a")},
										[]any{alSym("u<"), alSym("out"), alSym("mid")},
									},
									1,
									0,
								},
								[]any{
									alSym("select"),
									[]any{
										alSym("or"),
										[]any{alSym("u<"), alSym("a"), alSym("b")},
										[]any{alSym("u<"), alSym("mid"), alSym("carry")},
									},
									1,
									0,
								},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("x"), alSym("i"), alSym("out")},
						[]any{alSym("set!"), alSym("carry"), alSym("wrap")},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
					},
				},
			},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_fmx_round",
			[]any{
				[]any{alSym("x"), alSym("ptr")},
				[]any{alSym("$x7"), alSym("top_exp"), alSym("frac"), alSym("bias"), alSym("sign")},
			},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("lo"),
					[]any{alSym("load"), alSym("i64"), alSym("x"), 0},
					alSym("mid"),
					[]any{alSym("load"), alSym("i64"), alSym("x"), 8},
					alSym("hi"),
					[]any{alSym("load"), alSym("i64"), alSym("x"), 16},
					alSym("lead"),
					[]any{
						alSym("$x12"),
						alSym("hi"),
						[]any{alSym("-"), 191, []any{alSym("clz"), alSym("hi")}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("mid"), 0},
							[]any{alSym("-"), 127, []any{alSym("clz"), alSym("mid")}},
							[]any{alSym("-"), 63, []any{alSym("clz"), alSym("lo")}},
						},
					},
					alSym("exp"),
					[]any{alSym("+"), alSym("top_exp"), []any{alSym("-"), alSym("lead"), 190}},
					alSym("emin"),
					[]any{alSym("-"), 1, alSym("bias")},
					alSym("e"),
					[]any{alSym("if"), []any{alSym("<"), alSym("exp"), alSym("emin")}, alSym("emin"), alSym("exp")},
					alSym("shift"),
					[]any{
						alSym("-"),
						[]any{alSym("+"), 190, []any{alSym("-"), alSym("e"), alSym("top_exp")}},
						alSym("frac"),
					},
					alSym("hidden"),
					[]any{alSym("shl"), 1, alSym("frac")},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym(">"), alSym("exp"), alSym("bias")},
					[]any{alSym("$x20"), alSym("sign"), []any{alSym("$x22"), alSym("bias"), 2, 1}, alSym("frac")},
				},
				[]any{alSym("if"), []any{alSym(">"), alSym("shift"), 192}, []any{alSym("ret"), alSym("sign")}},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("gidx"),
						[]any{alSym("-"), alSym("shift"), 1},
						alSym("word"),
						[]any{alSym("sar"), alSym("gidx"), 6},
						alSym("k"),
						[]any{alSym("and"), alSym("gidx"), 63},
						alSym("cur"),
						[]any{alSym("load"), alSym("i64"), alSym("x"), []any{alSym("shl"), alSym("word"), 3}},
						alSym("above"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("word"), 2},
							[]any{
								alSym("load"),
								alSym("i64"),
								alSym("x"),
								[]any{alSym("shl"), []any{alSym("+"), alSym("word"), 1}, 3},
							},
							0,
						},
						alSym("q"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("k"), 63},
							alSym("above"),
							[]any{
								alSym("$x20"),
								[]any{alSym("shr"), alSym("cur"), []any{alSym("+"), alSym("k"), 1}},
								alSym("above"),
								[]any{alSym("-"), 63, alSym("k")},
							},
						},
						alSym("guard"),
						[]any{alSym("$x21"), alSym("cur"), alSym("k"), 1},
						alSym("sticky"),
						[]any{
							alSym("or"),
							[]any{alSym("and"), alSym("cur"), []any{alSym("-"), []any{alSym("shl"), 1, alSym("k")}, 1}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("word"), 2},
								[]any{alSym("or"), alSym("lo"), alSym("mid")},
								[]any{alSym("if"), []any{alSym("=="), alSym("word"), 1}, alSym("lo"), 0},
							},
						},
						alSym("r"),
						[]any{
							alSym("+"),
							alSym("q"),
							[]any{
								alSym("and"),
								alSym("guard"),
								[]any{
									alSym("select"),
									[]any{
										alSym("or"),
										[]any{alSym("!="), alSym("sticky"), 0},
										[]any{alSym("!="), []any{alSym("and"), alSym("q"), 1}, 0},
									},
									1,
									0,
								},
							},
						},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("u>="), alSym("r"), []any{alSym("shl"), alSym("hidden"), 1}},
						[]any{alSym("set!"), alSym("r"), []any{alSym("shr"), alSym("r"), 1}},
						[]any{alSym("set!"), alSym("e"), []any{alSym("+"), alSym("e"), 1}},
					},
					[]any{
						alSym("$x14"),
						[]any{alSym(">"), alSym("e"), alSym("bias")},
						[]any{alSym("$x20"), alSym("sign"), []any{alSym("$x22"), alSym("bias"), 2, 1}, alSym("frac")},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("or"),
							alSym("sign"),
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("r"), alSym("hidden")},
								alSym("r"),
								[]any{
									alSym("$x28"),
									[]any{alSym("+"), alSym("e"), alSym("bias")},
									alSym("frac"),
									[]any{alSym("and"), alSym("r"), []any{alSym("-"), alSym("hidden"), 1}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fmx_nan",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("a"),
					alSym("b"),
					alSym("c"),
					alSym("inf"),
					alSym("quiet"),
					alSym("mode"),
				},
			},
			alSym("i64"),
			[]any{
				alSym("$x14"),
				[]any{alSym("=="), alSym("mode"), 2},
				[]any{alSym("or"), alSym("inf"), alSym("quiet")},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("sign"),
					[]any{alSym("+"), alSym("inf"), []any{alSym("shl"), alSym("quiet"), 1}},
					alSym("abs"),
					[]any{alSym("-"), alSym("sign"), 1},
					alSym("aa"),
					[]any{alSym("and"), alSym("a"), alSym("abs")},
					alSym("bb"),
					[]any{alSym("and"), alSym("b"), alSym("abs")},
					alSym("cc"),
					[]any{alSym("and"), alSym("c"), alSym("abs")},
				},
				[]any{
					alSym("$x13"),
					alSym("mode"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x1"),
							65,
							[]any{
								[]any{alSym("aa"), alSym("a")},
								[]any{alSym("bb"), alSym("b")},
								[]any{alSym("cc"), alSym("c")},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("or"), alSym("sign"), []any{alSym("or"), alSym("inf"), alSym("quiet")}},
						},
					},
				},
				[]any{
					alSym("$x1"),
					66,
					[]any{
						[]any{alSym("cc"), alSym("c")},
						[]any{alSym("aa"), alSym("a")},
						[]any{alSym("bb"), alSym("b")},
					},
				},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("or"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("aa"), alSym("inf")},
							[]any{alSym("=="), alSym("bb"), 0},
						},
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("aa"), 0},
							[]any{alSym("=="), alSym("bb"), alSym("inf")},
						},
					},
					[]any{alSym("or"), alSym("inf"), alSym("quiet")},
				},
				[]any{
					alSym("$x1"),
					67,
					[]any{
						[]any{alSym("cc"), alSym("c")},
						[]any{alSym("aa"), alSym("a")},
						[]any{alSym("bb"), alSym("b")},
					},
				},
				[]any{alSym("ret"), []any{alSym("or"), alSym("inf"), alSym("quiet")}},
			},
		},
	}
}

// Compact float, vector reduction, BLAS, and diet routines (part 11).
// local
func xaAirRtW1nGrpc11() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_fmx_soft_core",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("a"),
					alSym("b"),
					alSym("c"),
					alSym("frac"),
					alSym("neg"),
					alSym("mode"),
				},
			},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("bias"),
					[]any{alSym("if"), []any{alSym("=="), alSym("frac"), 52}, 1023, 127},
					alSym("expmask"),
					[]any{alSym("$x22"), alSym("bias"), 2, 1},
					alSym("one"),
					[]any{alSym("shl"), 1, alSym("frac")},
					alSym("fm"),
					[]any{alSym("-"), alSym("one"), 1},
					alSym("inf"),
					[]any{alSym("shl"), alSym("expmask"), alSym("frac")},
					alSym("signbit"),
					[]any{alSym("+"), alSym("inf"), alSym("one")},
					alSym("aa"),
					[]any{alSym("and"), alSym("a"), []any{alSym("-"), alSym("signbit"), 1}},
					alSym("bb"),
					[]any{alSym("and"), alSym("b"), []any{alSym("-"), alSym("signbit"), 1}},
					alSym("cc"),
					[]any{alSym("and"), alSym("c"), []any{alSym("-"), alSym("signbit"), 1}},
					alSym("ps"),
					[]any{
						alSym("xor"),
						[]any{alSym("and"), []any{alSym("xor"), alSym("a"), alSym("b")}, alSym("signbit")},
						[]any{alSym("$x13"), alSym("neg"), 0, alSym("signbit")},
					},
					alSym("cs"),
					[]any{alSym("and"), alSym("c"), alSym("signbit")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("aa"), alSym("inf")},
						[]any{alSym("u>"), alSym("bb"), alSym("inf")},
						[]any{alSym("u>"), alSym("cc"), alSym("inf")},
					},
					"rt_fmx_nan",
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("mode"), 1}, []any{alSym("!="), alSym("neg"), 0}},
						[]any{alSym("xor"), alSym("a"), alSym("signbit")},
						alSym("a"),
					},
					alSym("b"),
					alSym("c"),
					alSym("inf"),
					[]any{alSym("shr"), alSym("one"), 1},
					alSym("mode"),
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("aa"), alSym("inf")},
						[]any{alSym("=="), alSym("bb"), alSym("inf")},
					},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("aa"), 0},
							[]any{alSym("=="), alSym("bb"), 0},
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("cc"), alSym("inf")},
								[]any{alSym("!="), alSym("ps"), alSym("cs")},
							},
						},
						"rt_fmx_nan",
						alSym("a"),
						alSym("b"),
						alSym("c"),
						alSym("inf"),
						[]any{alSym("shr"), alSym("one"), 1},
						alSym("mode"),
					},
					[]any{alSym("ret"), []any{alSym("or"), alSym("ps"), alSym("inf")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cc"), alSym("inf")},
					[]any{alSym("ret"), alSym("c")},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("or"), []any{alSym("=="), alSym("aa"), 0}, []any{alSym("=="), alSym("bb"), 0}},
					[]any{alSym("$x13"), alSym("cc"), []any{alSym("and"), alSym("ps"), alSym("cs")}, alSym("c")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("ae"),
							[]any{alSym("shr"), alSym("aa"), alSym("frac")},
							alSym("be"),
							[]any{alSym("shr"), alSym("bb"), alSym("frac")},
							alSym("ce"),
							[]any{alSym("shr"), alSym("cc"), alSym("frac")},
							alSym("as"),
							[]any{
								alSym("$x13"),
								alSym("ae"),
								alSym("aa"),
								[]any{alSym("or"), alSym("one"), []any{alSym("and"), alSym("aa"), alSym("fm")}},
							},
							alSym("bs"),
							[]any{
								alSym("$x13"),
								alSym("be"),
								alSym("bb"),
								[]any{alSym("or"), alSym("one"), []any{alSym("and"), alSym("bb"), alSym("fm")}},
							},
							alSym("cm"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ce"), 0},
								alSym("cc"),
								[]any{alSym("or"), alSym("one"), []any{alSym("and"), alSym("cc"), alSym("fm")}},
							},
							alSym("plo"),
							[]any{alSym("*"), alSym("as"), alSym("bs")},
							alSym("phi"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("frac"), 52},
								[]any{alSym("umulh"), alSym("as"), alSym("bs")},
								0,
							},
							alSym("pbit"),
							[]any{
								alSym("$x13"),
								alSym("phi"),
								[]any{alSym("-"), 63, []any{alSym("clz"), alSym("plo")}},
								[]any{alSym("-"), 127, []any{alSym("clz"), alSym("phi")}},
							},
							alSym("cbit"),
							[]any{alSym("$x13"), alSym("cm"), 0, []any{alSym("-"), 63, []any{alSym("clz"), alSym("cm")}}},
							alSym("pe"),
							[]any{
								alSym("$x18"),
								[]any{
									alSym("+"),
									[]any{alSym("$x13"), alSym("ae"), 1, alSym("ae")},
									[]any{alSym("$x13"), alSym("be"), 1, alSym("be")},
								},
								2,
								[]any{alSym("+"), alSym("bias"), alSym("frac")},
							},
							alSym("qe"),
							[]any{
								alSym("-"),
								[]any{alSym("if"), []any{alSym("=="), alSym("ce"), 0}, 1, alSym("ce")},
								[]any{alSym("+"), alSym("bias"), alSym("frac")},
							},
							alSym("pt"),
							[]any{alSym("+"), alSym("pe"), alSym("pbit")},
							alSym("ct"),
							[]any{alSym("+"), alSym("qe"), alSym("cbit")},
							alSym("top_exp"),
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("cm"), 0},
									[]any{alSym(">="), alSym("pt"), alSym("ct")},
								},
								alSym("pt"),
								alSym("ct"),
							},
						},
						[]any{alSym("x"), alSym("ptr"), []any{alSym("alloca"), 24}},
						[]any{alSym("y"), alSym("ptr"), []any{alSym("alloca"), 24}},
					},
					[]any{
						alSym("call-void"),
						"rt_fmx_align",
						alSym("x"),
						alSym("plo"),
						alSym("phi"),
						[]any{alSym("+"), 190, []any{alSym("-"), alSym("pe"), alSym("top_exp")}},
					},
					[]any{
						alSym("call-void"),
						"rt_fmx_align",
						alSym("y"),
						alSym("cm"),
						0,
						[]any{alSym("+"), 190, []any{alSym("-"), alSym("qe"), alSym("top_exp")}},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("xh"),
							[]any{alSym("load"), alSym("i64"), alSym("x"), 16},
							alSym("yh"),
							[]any{alSym("load"), alSym("i64"), alSym("y"), 16},
							alSym("xm"),
							[]any{alSym("load"), alSym("i64"), alSym("x"), 8},
							alSym("ym"),
							[]any{alSym("load"), alSym("i64"), alSym("y"), 8},
							alSym("xl"),
							[]any{alSym("load"), alSym("i64"), alSym("x"), 0},
							alSym("yl"),
							[]any{alSym("load"), alSym("i64"), alSym("y"), 0},
							alSym("other"),
							[]any{alSym("select"), []any{alSym("!="), alSym("ps"), alSym("cs")}, 1, 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("other"), 0},
								[]any{alSym("=="), alSym("xh"), alSym("yh")},
								[]any{alSym("=="), alSym("xm"), alSym("ym")},
								[]any{alSym("=="), alSym("xl"), alSym("yl")},
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("other"), 0},
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("xh"), alSym("yh")},
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("xh"), alSym("yh")},
										[]any{
											alSym("or"),
											[]any{alSym("u<"), alSym("xm"), alSym("ym")},
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("xm"), alSym("ym")},
												[]any{alSym("u<"), alSym("xl"), alSym("yl")},
											},
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_fmx_combine", alSym("y"), alSym("x"), 1},
							[]any{
								alSym("ret"),
								[]any{
									alSym("call"),
									"rt_fmx_round",
									alSym("y"),
									alSym("top_exp"),
									alSym("frac"),
									alSym("bias"),
									alSym("cs"),
								},
							},
						},
						[]any{alSym("call-void"), "rt_fmx_combine", alSym("x"), alSym("y"), alSym("other")},
						[]any{
							alSym("ret"),
							[]any{
								alSym("call"),
								"rt_fmx_round",
								alSym("x"),
								alSym("top_exp"),
								alSym("frac"),
								alSym("bias"),
								alSym("ps"),
							},
						},
					},
				},
			},
		},
		[]any{alSym("routine"), "rt_fma_soft_f64", 4, alSym("f64"), 0, 23},
		[]any{alSym("routine"), "rt_fma_soft_f32", 4, alSym("f32"), 0, 24},
		[]any{alSym("routine"), "rt_fmsub_soft_f64", 4, alSym("f64"), 1, 23},
		[]any{alSym("routine"), "rt_fmsub_soft_f32", 4, alSym("f32"), 1, 24},
		[]any{alSym("routine"), "rt_fma_soft_v2f64", 5, "rt_fma_soft_f64", alSym("f64"), 2, 8},
		[]any{alSym("routine"), "rt_fma_soft_v4f32", 5, "rt_fma_soft_f32", alSym("f32"), 4, 4},
		[]any{
			alSym("routine"),
			"rt_b_f64_fma",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("c"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("x"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("a")}},
					[]any{alSym("y"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("b")}},
					[]any{alSym("z"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("c")}},
				},
				[]any{alSym("$x27"), []any{alSym("fma"), alSym("x"), alSym("y"), alSym("z")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_fma",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("c"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("x"),
						alSym("f32"),
						[]any{alSym("f64->f32"), []any{alSym("call"), "rt_f64_unbox", alSym("a")}},
					},
					[]any{
						alSym("y"),
						alSym("f32"),
						[]any{alSym("f64->f32"), []any{alSym("call"), "rt_f64_unbox", alSym("b")}},
					},
					[]any{
						alSym("z"),
						alSym("f32"),
						[]any{alSym("f64->f32"), []any{alSym("call"), "rt_f64_unbox", alSym("c")}},
					},
				},
				[]any{
					alSym("$x27"),
					[]any{alSym("f32->f64"), []any{alSym("f32-fma"), alSym("x"), alSym("y"), alSym("z")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f16_bits_to_f32",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("bits"), []any{alSym("call"), "rt_val_to_i64", alSym("h")}},
				[]any{
					alSym("$x27"),
					[]any{alSym("f32->f64"), []any{alSym("call"), "rt_f16_to_f32", alSym("bits")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_soft_f64_round",
			[]any{[]any{alSym("x"), alSym("f64")}, []any{alSym("mode"), alSym("i64")}},
			alSym("f64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("bx"),
					[]any{alSym("f64->bits"), alSym("x")},
					alSym("exp"),
					[]any{alSym("$x21"), alSym("bx"), 52, 2047},
					alSym("frac"),
					[]any{alSym("and"), alSym("bx"), 4503599627370495},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("=="), alSym("exp"), 2047},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("frac"), 0},
						[]any{alSym("bits->f64"), []any{alSym("or"), alSym("bx"), 2251799813685248}},
						alSym("x"),
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym(">="), alSym("exp"), 1075},
						[]any{alSym("and"), []any{alSym("=="), alSym("exp"), 0}, []any{alSym("=="), alSym("frac"), 0}},
					},
					[]any{alSym("ret"), alSym("x")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sgn"), alSym("i64"), []any{alSym("and"), alSym("bx"), []any{alSym("shl"), 1, 63}}},
						[]any{
							alSym("m"),
							alSym("f64"),
							[]any{alSym("bits->f64"), []any{alSym("$x20"), alSym("sgn"), 1075, 52}},
						},
						[]any{
							alSym("r"),
							alSym("f64"),
							[]any{alSym("fsub"), []any{alSym("fadd"), alSym("x"), alSym("m")}, alSym("m")},
						},
						[]any{
							alSym("down"),
							alSym("b1"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("mode"), 0},
								[]any{alSym("and"), []any{alSym("=="), alSym("mode"), 2}, []any{alSym("=="), alSym("sgn"), 0}},
							},
						},
						[]any{
							alSym("res"),
							alSym("f64"),
							[]any{
								alSym("if"),
								alSym("down"),
								[]any{
									alSym("if"),
									[]any{alSym("f>"), alSym("r"), alSym("x")},
									[]any{alSym("fsub"), alSym("r"), []any{alSym("f"), 1.0}},
									alSym("r"),
								},
								[]any{
									alSym("if"),
									[]any{alSym("f<"), alSym("r"), alSym("x")},
									[]any{alSym("fadd"), alSym("r"), []any{alSym("f"), 1.0}},
									alSym("r"),
								},
							},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("bits->f64"),
							[]any{alSym("or"), []any{alSym("f64->bits"), alSym("res")}, alSym("sgn")},
						},
					},
				},
			},
		},
		[]any{alSym("routine"), "rt_soft_f64_floor", 3, 0},
		[]any{alSym("routine"), "rt_soft_f64_ceil", 3, 1},
		[]any{alSym("routine"), "rt_soft_f64_trunc", 3, 2},
		[]any{
			alSym("routine"),
			"rt_b_f32_to_f16_bits",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("f"),
						alSym("f32"),
						[]any{alSym("f64->f32"), []any{alSym("call"), "rt_f64_unbox", alSym("x")}},
					},
					[]any{alSym("h"), alSym("i64"), []any{alSym("call"), "rt_f32_to_f16", alSym("f")}},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("h"), 3}}},
			},
		},
	}
}

// Compact float, vector reduction, BLAS, and diet routines (part 12).
// local
func xaAirRtW1nGrpc12() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1n_fmt_u64_long_diet",
			[]any{[]any{alSym("$x7"), alSym("u"), alSym("neg")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 24}},
					[]any{alSym("$x2"), alSym("wp"), 24, alSym("v"), alSym("u")},
					[]any{
						alSym("tbl"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_digits100"}}, 14},
						},
					},
					[]any{alSym("m25"), alSym("i64"), 2951479051793528259},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u>="), alSym("v"), 100},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("q"),
							[]any{alSym("$x17"), []any{alSym("shr"), alSym("v"), 2}, alSym("m25"), 2},
							alSym("r"),
							[]any{alSym("-"), alSym("v"), []any{alSym("*"), alSym("q"), 100}},
						},
						[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 2}},
						[]any{
							alSym("store"),
							alSym("i16"),
							alSym("tmp"),
							alSym("wp"),
							[]any{alSym("loadx"), alSym("i16"), alSym("tbl"), alSym("r"), 2, 0},
						},
						[]any{alSym("set!"), alSym("v"), alSym("q")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("v"), 10},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 2}},
						[]any{
							alSym("store"),
							alSym("i16"),
							alSym("tmp"),
							alSym("wp"),
							[]any{alSym("loadx"), alSym("i16"), alSym("tbl"), alSym("v"), 2, 0},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 1}},
						[]any{alSym("$x4"), alSym("tmp"), alSym("wp"), []any{alSym("+"), alSym("v"), 48}},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("neg"), 0},
					[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 1}},
					[]any{
						alSym("store"),
						alSym("i8"),
						alSym("tmp"),
						alSym("wp"),
						[]any{alSym("trunc"), alSym("i8"), 45},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("len"),
						[]any{alSym("-"), 24, alSym("wp")},
						alSym("totb"),
						[]any{alSym("and"), []any{alSym("+"), alSym("len"), 24}, -8},
						alSym("hp"),
						[]any{alSym("hp-get")},
						alSym("end"),
						[]any{alSym("+"), alSym("hp"), alSym("totb")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("u>="), alSym("end"), alSym("hp")},
							[]any{alSym("u<="), alSym("end"), []any{alSym("hl-get")}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}}},
							[]any{alSym("hp-set"), alSym("end")},
							[]any{
								alSym("$x3"),
								alSym("p"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
								8,
								alSym("len"),
								[]any{alSym("-"), alSym("totb"), 8},
								0,
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("ptr+"), alSym("p"), 16},
								[]any{alSym("ptr+"), alSym("tmp"), alSym("wp")},
								alSym("len"),
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("tmp_i"), alSym("i64"), []any{alSym("ptr->i64"), alSym("tmp")}},
							[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("len")}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tmp_i"), alSym("wp")}},
							alSym("len"),
						},
						[]any{alSym("ret"), alSym("s")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f64_parse_str_diet",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("os"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
						alSym("slen"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
					},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}},
					[]any{alSym("$x2"), alSym("i"), 0, alSym("neg"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("slen")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("c"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("c"), 32},
								[]any{alSym("=="), alSym("c"), 10},
								[]any{alSym("=="), alSym("c"), 9},
								[]any{alSym("=="), alSym("c"), 13},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							[]any{alSym("break")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("i"), alSym("slen")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("c0"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("c0"), 45},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("neg"), 1},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("c0"), 43},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("i")}, 3},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("c1"),
							[]any{
								alSym("or"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
								32,
							},
							alSym("c2"),
							[]any{alSym("or"), []any{alSym("$x5"), alSym("sp"), []any{alSym("+"), alSym("i"), 1}}, 32},
							alSym("c3"),
							[]any{alSym("or"), []any{alSym("$x5"), alSym("sp"), []any{alSym("+"), alSym("i"), 2}}, 32},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("c1"), 110},
								[]any{alSym("=="), alSym("c2"), 97},
								[]any{alSym("=="), alSym("c3"), 110},
							},
							"rt_f64_box",
							[]any{alSym("bits->f64"), 9221120237041090560},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("c1"), 105},
								[]any{alSym("=="), alSym("c2"), 110},
								[]any{alSym("=="), alSym("c3"), 102},
							},
							"rt_f64_box",
							[]any{
								alSym("bits->f64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("neg"), 0},
									[]any{alSym("xor"), 9218868437227405312, -9223372036854775808},
									9218868437227405312,
								},
							},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_f64_parse_exact", alSym("s")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_div5_pow_p",
			[]any{[]any{alSym("$x7"), alSym("x"), alSym("q")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{true, alSym("x"), alSym("k"), 0, alSym("m5"), -3689348814741910323},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("q")},
					[]any{
						alSym("$x9"),
						[]any{alSym("qt"), []any{alSym("$x17"), true, alSym("m5"), 2}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), true, []any{alSym("*"), alSym("qt"), 5}},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("set!"), true, alSym("qt")},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1n_ryu_diet_emit",
			[]any{
				[]any{alSym("$x7"), alSym("vr"), alSym("e10_tot"), alSym("sign")},
				[]any{alSym("buf"), alSym("ptr")},
			},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("digs"), alSym("ptr"), []any{alSym("alloca"), 24}},
					[]any{
						alSym("$x2"),
						alSym("wp"),
						24,
						alSym("v"),
						alSym("vr"),
						alSym("m10"),
						-3689348814741910323,
						alSym("out"),
						0,
					},
				},
				[]any{alSym("$x37"), alSym("v"), alSym("wp")},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("olen"),
						[]any{alSym("-"), 24, alSym("wp")},
						alSym("exp"),
						[]any{alSym("-"), []any{alSym("+"), alSym("e10_tot"), alSym("olen")}, 1},
						alSym("di"),
						0,
					},
					[]any{
						alSym("$x12"),
						alSym("sign"),
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
							[]any{alSym("set!"), alSym("out"), 1},
						},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("u>="), []any{alSym("+"), alSym("exp"), 4}, 19},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("buf"),
							alSym("out"),
							[]any{alSym("load"), alSym("i8"), alSym("digs"), alSym("wp")},
						},
						[]any{alSym("$x4"), alSym("buf"), []any{alSym("+"), alSym("out"), 1}, 46},
						[]any{alSym("$x23"), alSym("out"), 2},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("olen"), 1},
							[]any{
								alSym("progn"),
								[]any{alSym("$x1"), 63, []any{[]any{[]any{alSym("trunc"), alSym("i8"), 48}}}},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("k"), alSym("i64"), 1}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("olen")},
									[]any{
										alSym("$x1"),
										63,
										[]any{[]any{[]any{alSym("load"), alSym("i8"), alSym("digs"), []any{alSym("+"), alSym("wp"), alSym("k")}}}},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
						},
						[]any{alSym("$x4"), alSym("buf"), alSym("out"), 101},
						[]any{
							alSym("$x4"),
							alSym("buf"),
							[]any{alSym("+"), alSym("out"), 1},
							[]any{alSym("if"), []any{alSym("<"), alSym("exp"), 0}, 45, 43},
						},
						[]any{alSym("$x23"), alSym("out"), 2},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("ae"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("exp"), 0},
									[]any{alSym("-"), 0, alSym("exp")},
									alSym("exp"),
								},
								alSym("ew"),
								24,
							},
							[]any{alSym("$x37"), alSym("ae"), alSym("ew")},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("ew"), 24},
								[]any{
									alSym("$x1"),
									63,
									[]any{[]any{[]any{alSym("load"), alSym("i8"), alSym("digs"), alSym("ew")}}},
								},
								[]any{alSym("$x23"), alSym("ew"), 1},
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("<"), alSym("exp"), 0},
						[]any{alSym("$x4"), alSym("buf"), alSym("out"), 48},
						[]any{alSym("$x4"), alSym("buf"), []any{alSym("+"), alSym("out"), 1}, 46},
						[]any{alSym("$x23"), alSym("out"), 2},
						[]any{
							alSym("$x9"),
							[]any{alSym("z"), []any{alSym("-"), -1, alSym("exp")}},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("z"), 0},
								[]any{alSym("$x1"), 63, []any{[]any{[]any{alSym("trunc"), alSym("i8"), 48}}}},
								[]any{alSym("$x24"), alSym("z"), 1},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("int_d"), []any{alSym("+"), alSym("exp"), 1}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("di"), alSym("olen")},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("exp"), 0},
									[]any{alSym("=="), alSym("di"), alSym("int_d")},
								},
								[]any{alSym("$x1"), 63, []any{[]any{[]any{alSym("trunc"), alSym("i8"), 46}}}},
							},
							[]any{
								alSym("$x1"),
								63,
								[]any{[]any{[]any{alSym("load"), alSym("i8"), alSym("digs"), []any{alSym("+"), alSym("wp"), alSym("di")}}}},
							},
							[]any{alSym("set!"), alSym("di"), []any{alSym("+"), alSym("di"), 1}},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("exp"), 0},
								[]any{alSym("<="), alSym("olen"), alSym("int_d")},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("di"), alSym("int_d")},
								[]any{alSym("$x1"), 63, []any{[]any{[]any{alSym("trunc"), alSym("i8"), 48}}}},
								[]any{alSym("set!"), alSym("di"), []any{alSym("+"), alSym("di"), 1}},
							},
							[]any{alSym("$x4"), alSym("buf"), alSym("out"), 46},
							[]any{alSym("$x4"), alSym("buf"), []any{alSym("+"), alSym("out"), 1}, 48},
							[]any{alSym("$x23"), alSym("out"), 2},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}
}

// Compact float, vector reduction, BLAS, and diet routines (part 13).
// local
func xaAirRtW1nGrpc13() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1n_ryu_diet",
		[]any{[]any{alSym("$x7"), alSym("abs_bits"), alSym("sign")}, []any{alSym("buf"), alSym("ptr")}},
		alSym("i64"),
		[]any{
			alSym("$x8"),
			[]any{
				alSym("ieee_exp"),
				[]any{alSym("shr"), alSym("abs_bits"), 52},
				alSym("ieee_mant"),
				[]any{alSym("and"), alSym("abs_bits"), 4503599627370495},
				alSym("m2"),
				[]any{
					alSym("select"),
					[]any{alSym("=="), alSym("ieee_exp"), 0},
					alSym("ieee_mant"),
					[]any{alSym("or"), alSym("ieee_mant"), 4503599627370496},
				},
				alSym("e2"),
				[]any{
					alSym("-"),
					[]any{alSym("select"), []any{alSym("=="), alSym("ieee_exp"), 0}, 1, alSym("ieee_exp")},
					1077,
				},
				alSym("mm_shift"),
				[]any{
					alSym("select"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), alSym("ieee_mant"), 0},
						[]any{alSym("u<="), alSym("ieee_exp"), 1},
					},
					1,
					0,
				},
				alSym("even"),
				[]any{alSym("xor"), []any{alSym("and"), alSym("ieee_mant"), 1}, 1},
				alSym("mv"),
				[]any{alSym("shl"), alSym("m2"), 2},
				alSym("ix"),
				0,
				alSym("jj"),
				0,
				alSym("e10"),
				0,
				alSym("vr_tz"),
				0,
				alSym("vm_tz"),
				0,
				alSym("vp_adj"),
				0,
			},
			[]any{
				alSym("if"),
				[]any{alSym(">="), alSym("e2"), 0},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("q"),
						[]any{
							alSym("-"),
							[]any{alSym("$x19"), alSym("e2"), 78913, 18},
							[]any{alSym("select"), []any{alSym(">"), alSym("e2"), 3}, 1, 0},
						},
					},
					[]any{
						alSym("$x10"),
						alSym("ix"),
						alSym("q"),
						alSym("jj"),
						[]any{
							alSym("+"),
							[]any{
								alSym("-"),
								[]any{alSym("+"), []any{alSym("$x19"), alSym("q"), 1217359, 19}, alSym("q")},
								alSym("e2"),
							},
							61,
						},
						alSym("e10"),
						alSym("q"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("q"), 21},
						[]any{
							alSym("$x12"),
							[]any{alSym("call"), "rt_w1n_div5_pow_p", alSym("mv"), 1},
							[]any{
								alSym("set!"),
								alSym("vr_tz"),
								[]any{alSym("call"), "rt_w1n_div5_pow_p", alSym("mv"), alSym("q")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("even"), 0},
								[]any{
									alSym("$x10"),
									alSym("vm_tz"),
									[]any{
										alSym("call"),
										"rt_w1n_div5_pow_p",
										[]any{alSym("-"), alSym("mv"), []any{alSym("+"), 1, alSym("mm_shift")}},
										alSym("q"),
									},
									alSym("vp_adj"),
									[]any{alSym("call"), "rt_w1n_div5_pow_p", []any{alSym("+"), alSym("mv"), 2}, alSym("q")},
								},
							},
						},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("ae2"),
						[]any{alSym("-"), 0, alSym("e2")},
						alSym("q"),
						[]any{
							alSym("-"),
							[]any{alSym("$x19"), alSym("ae2"), 732923, 20},
							[]any{alSym("select"), []any{alSym(">"), alSym("ae2"), 1}, 1, 0},
						},
						alSym("ii"),
						[]any{alSym("-"), alSym("ae2"), alSym("q")},
					},
					[]any{
						alSym("$x10"),
						alSym("ix"),
						alSym("ii"),
						alSym("jj"),
						[]any{
							alSym("+"),
							[]any{alSym("-"), alSym("q"), []any{alSym("$x19"), alSym("ii"), 1217359, 19}},
							60,
						},
						alSym("e10"),
						[]any{alSym("+"), alSym("q"), alSym("e2")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("q"), 1},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("vr_tz"), 1},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("even"), 0},
								[]any{alSym("$x10"), alSym("vm_tz"), 1, alSym("vp_adj"), 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("q"), 63},
							[]any{
								alSym("$x13"),
								[]any{alSym("and"), alSym("mv"), []any{alSym("-"), []any{alSym("shl"), 1, alSym("q")}, 1}},
								[]any{alSym("set!"), alSym("vr_tz"), 1},
							},
						},
					},
				},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("elo"), alSym("i64")}, []any{alSym("ehi"), alSym("i64")}},
				[]any{
					alSym("call"),
					"rt_w1n_ryu_ent_cold",
					alSym("ix"),
					[]any{alSym("select"), []any{alSym(">="), alSym("e2"), 0}, 1, 0},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sh"), alSym("i64"), []any{alSym("-"), 64, alSym("jj")}},
						[]any{alSym("$x1"), 36, []any{[]any{alSym("mv"), alSym("rl"), alSym("rh"), alSym("rm")}}},
						[]any{
							alSym("$x2"),
							alSym("vr"),
							[]any{alSym("$x35"), alSym("rm"), alSym("rh"), alSym("rl")},
							alSym("mp"),
							[]any{alSym("+"), alSym("mv"), 2},
						},
						[]any{alSym("$x1"), 36, []any{[]any{alSym("mp"), alSym("pl"), alSym("ph"), alSym("pm")}}},
						[]any{
							alSym("$x2"),
							alSym("vp"),
							[]any{alSym("-"), []any{alSym("$x35"), alSym("pm"), alSym("ph"), alSym("pl")}, alSym("vp_adj")},
							alSym("mn"),
							[]any{alSym("-"), alSym("mv"), []any{alSym("+"), 1, alSym("mm_shift")}},
						},
						[]any{alSym("$x1"), 36, []any{[]any{alSym("mn"), alSym("nl"), alSym("nh"), alSym("nm")}}},
						[]any{
							alSym("$x2"),
							alSym("vm"),
							[]any{alSym("$x35"), alSym("nm"), alSym("nh"), alSym("nl")},
							alSym("removed"),
							0,
							alSym("last_rem"),
							0,
							alSym("m10"),
							-3689348814741910323,
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("qvp"),
								[]any{alSym("$x17"), alSym("vp"), alSym("m10"), 3},
								alSym("qvm"),
								[]any{alSym("$x17"), alSym("vm"), alSym("m10"), 3},
							},
							[]any{alSym("if"), []any{alSym("u<="), alSym("qvp"), alSym("qvm")}, []any{alSym("break")}},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("vm_rem"),
									[]any{alSym("$x18"), alSym("vm"), alSym("qvm"), 10},
									alSym("qvr"),
									[]any{alSym("$x17"), alSym("vr"), alSym("m10"), 3},
									alSym("vr_rem"),
									[]any{alSym("$x18"), alSym("vr"), alSym("qvr"), 10},
								},
								[]any{
									alSym("$x10"),
									alSym("vm_tz"),
									[]any{alSym("select"), []any{alSym("=="), alSym("vm_rem"), 0}, alSym("vm_tz"), 0},
									alSym("vr_tz"),
									[]any{alSym("select"), []any{alSym("=="), alSym("last_rem"), 0}, alSym("vr_tz"), 0},
									alSym("last_rem"),
									alSym("vr_rem"),
									alSym("vr"),
									alSym("qvr"),
									alSym("vp"),
									alSym("qvp"),
									alSym("vm"),
									alSym("qvm"),
								},
								[]any{alSym("set!"), alSym("removed"), []any{alSym("+"), alSym("removed"), 1}},
							},
						},
					},
					[]any{
						alSym("$x12"),
						alSym("vm_tz"),
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("qvm"),
									[]any{alSym("$x17"), alSym("vm"), alSym("m10"), 3},
									alSym("vm_rem"),
									[]any{alSym("$x18"), alSym("vm"), alSym("qvm"), 10},
								},
								[]any{alSym("$x12"), alSym("vm_rem"), []any{alSym("break")}},
								[]any{
									alSym("set!"),
									alSym("vr_tz"),
									[]any{alSym("select"), []any{alSym("=="), alSym("last_rem"), 0}, alSym("vr_tz"), 0},
								},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("qvr"),
										[]any{alSym("$x17"), alSym("vr"), alSym("m10"), 3},
										alSym("vr_rem"),
										[]any{alSym("$x18"), alSym("vr"), alSym("qvr"), 10},
										alSym("qvp"),
										[]any{alSym("$x17"), alSym("vp"), alSym("m10"), 3},
									},
									[]any{
										alSym("$x10"),
										alSym("last_rem"),
										alSym("vr_rem"),
										alSym("vr"),
										alSym("qvr"),
										alSym("vp"),
										alSym("qvp"),
										alSym("vm"),
										alSym("qvm"),
									},
									[]any{alSym("set!"), alSym("removed"), []any{alSym("+"), alSym("removed"), 1}},
								},
							},
						},
					},
					[]any{
						alSym("$x15"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("vr_tz"), 0},
							[]any{alSym("=="), alSym("last_rem"), 5},
							[]any{alSym("=="), []any{alSym("and"), alSym("vr"), 1}, 0},
						},
						alSym("last_rem"),
						4,
					},
					[]any{
						alSym("$x15"),
						[]any{
							alSym("or"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("vr"), alSym("vm")},
								[]any{alSym("or"), []any{alSym("=="), alSym("even"), 0}, []any{alSym("=="), alSym("vm_tz"), 0}},
							},
							[]any{alSym("u>="), alSym("last_rem"), 5},
						},
						alSym("vr"),
						[]any{alSym("+"), alSym("vr"), 1},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1n_ryu_diet_emit",
						alSym("vr"),
						[]any{alSym("+"), alSym("e10"), alSym("removed")},
						alSym("sign"),
						alSym("buf"),
					},
				},
			},
		},
	}}
}

// Combined numeric template table for w1_num routines (shared with lazy on-demand expansion).
func xaAirRtW1nNtbl() any {
	return append(xaAirRtW1nNtmpl1(), xaAirRtW1nNtmpl2())
}

// Public shared symbol shorthand AIR template table reused across w1_num and w1_data_bytes.
func xaAirRtW1nStmpl() any {
	return xaAirRtW1nStmpl1()
}

// Raw compact f64 ops and u64 format routine group for w1_num.
// local
func xaAirRtW1nGrpaAll() any {
	return append(xaAirRtW1nGrpa1(), append(xaAirRtW1nGrpa2(), xaAirRtW1nGrpa3()))
}

// Raw compact Ryu formatting routine group for w1_num.
// local
func xaAirRtW1nGrpbAll() any {
	return append(xaAirRtW1nGrpb1(), append(xaAirRtW1nGrpb2(), xaAirRtW1nGrpb3()))
}

// Raw compact float, vector reduction, BLAS, and diet routine group for w1_num.
// local
func xaAirRtW1nGrpcAll() any {
	return append(
		xaAirRtW1nGrpc1(),
		append(
			xaAirRtW1nGrpc2(),
			append(
				xaAirRtW1nGrpc3(),
				append(
					xaAirRtW1nGrpc4(),
					append(
						xaAirRtW1nGrpc5(),
						append(
							xaAirRtW1nGrpc6(),
							append(
								xaAirRtW1nGrpc7(),
								append(
									xaAirRtW1nGrpc8(),
									append(
										xaAirRtW1nGrpc9(),
										append(
											xaAirRtW1nGrpc10(),
											append(xaAirRtW1nGrpc11(), append(xaAirRtW1nGrpc12(), xaAirRtW1nGrpc13())),
										),
									),
								),
							),
						),
					),
				),
			),
		),
	)
}

// Public export returning Wave 1 Numerics Alien-S v2 routines (eagerly expanded).
func xaAirRtW1nRoutines() any {
	nvec := xaAirRtW1nFillNmap(xaAirRtW1nNtbl(), map[any]any{})
	smap := xaAirRtW1nMakeSmap(xaAirRtW1nStmpl())
	return append(
		xaAirRtW1nExpandLoop(xaAirRtW1nGrpaAll(), nvec, smap, nil),
		alCons(xaAirRtW1nParseFixnumFastRoutine(), alCons(xaAirRtW1nScanDecExpRoutine(), append(
			xaAirRtW1nExpandLoop(xaAirRtW1nGrpbAll(), nvec, smap, nil),
			append(xaAirRtW1nBigRoutines(), xaAirRtW1nExpandLoop(xaAirRtW1nGrpcAll(), nvec, smap, nil)),
		))),
	)
}

// Lazy Wave 1 Numerics routines: valid AIR headers with (xa-lazy-rt w1n it) bodies expanded only when reachable.
func xaAirRtW1nRoutinesLazy() any {
	nvec := xaAirRtW1nFillNmap(xaAirRtW1nNtbl(), map[any]any{})
	return append(
		xaAirRtW1nLazyLoop(xaAirRtW1nGrpaAll(), alSym("w1n"), nvec, nil),
		alCons(xaAirRtW1nParseFixnumFastRoutine(), alCons(xaAirRtW1nScanDecExpRoutine(), append(
			xaAirRtW1nLazyLoop(xaAirRtW1nGrpbAll(), alSym("w1n"), nvec, nil),
			append(
				xaAirRtW1nBigRoutines(),
				xaAirRtW1nLazyLoop(xaAirRtW1nGrpcAll(), alSym("w1n"), nvec, nil),
			),
		))),
	)
}

