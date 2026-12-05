// [Alien pure view (go) | 31 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Stage-0 tail-recursive helper extracting fixed-width little-endian bytes from an integer.
func xaAirRtW1nU64Bytes(v any, k any, acc any) any {
	if (k <= 0) {
		return reverse(acc)
	} else {
		q := alDiv(v, 256)
		return xaAirRtW1nU64Bytes(q, (k - 1), alCons((v - (q * 256)), acc))
	}
}

// Flattens a list of 64-bit unsigned table entries into contiguous little-endian raw bytes.
func xaAirRtW1nU64sBytes(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		bs := xaAirRtW1nU64Bytes(alHead(xs), 8, nil)
		return xaAirRtW1nU64sBytes(alTail(xs), xaRevPrepend(bs, acc))
	}
}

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
			xaAirRtW1nU64sBytes(xaAirRtW1nF64Pow10List(), nil),
		},
		[]any{
			alSym("data"),
			"rt_d_w1n_ryu_hot_pos",
			"raw",
			xaAirRtW1nU64sBytes(xaAirRtW1nRyuHot(0, 1, 1, nil, nil), nil),
		},
		[]any{
			alSym("data"),
			"rt_d_w1n_ryu_hot_inv",
			"raw",
			xaAirRtW1nU64sBytes(xaAirRtW1nRyuHot(0, 1, 1, true, nil), nil),
		},
		[]any{
			alSym("data"),
			"rt_d_ryu_pow10_u64",
			"raw",
			xaAirRtW1nU64sBytes(xaAirRtW1nPow10U64List(), nil),
		},
		[]any{
			alSym("data"),
			"rt_d_w1n_p5div",
			"raw",
			xaAirRtW1nU64sBytes(xaAirRtW1nP5divList(0, 1, 1, nil), nil),
		},
		[]any{
			alSym("data"),
			"rt_d_ryu_p5",
			"raw",
			xaAirRtW1nU64sBytes(xaAirRtW1nP5ListLoop(26, 1, nil), nil),
		},
		[]any{alSym("data"), "rt_d_ryu_bsp", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nRyuBspList(), nil)},
		[]any{alSym("data"), "rt_d_ryu_binv", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nRyuBinvList(), nil)},
		[]any{alSym("data"), "rt_d_ryu_csp", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nRyuCspList(), nil)},
		[]any{alSym("data"), "rt_d_ryu_cinv", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nRyuCinvList(), nil)},
	}
}

// Scan a bounded byte span once. A non-fixnum result encodes the first digit's offset and the minus flag.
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
				[]any{alSym("c"), alSym("i64"), 0},
				[]any{alSym("mask"), alSym("i64"), 0},
			},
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

// Alien-S statement writing the k (>= 1) decimal digits of x (x < 10^k, leading zeros kept) so they end just before
// `end`, right to left, eight SWAR digits per 8-byte store; the leftmost store may put up to seven '0' bytes before
// the run, so callers write runs right to left and their fixed characters last.
func xaAirRtW1nRunStmt(x any, k any, end any) any {
	return []any{
		alSym("let"),
		[]any{
			[]any{alSym("rx"), alSym("i64"), x},
			[]any{alSym("rk"), alSym("i64"), k},
			[]any{alSym("re"), alSym("ptr"), end},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("rk"), 1},
			[]any{
				alSym("store"),
				alSym("i8"),
				alSym("re"),
				-1,
				[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("rx"), 48}},
			},
			[]any{
				alSym("while"),
				[]any{alSym(">"), alSym("rk"), 0},
				alCons(alSym("let*"), alCons(alCons([]any{
					alSym("q"),
					alSym("i64"),
					[]any{alSym("shr"), []any{alSym("umulh"), alSym("rx"), -6067343680855748867}, 26},
				}, alCons([]any{
					alSym("rr"),
					alSym("i64"),
					[]any{alSym("-"), alSym("rx"), []any{alSym("*"), alSym("q"), 100000000}},
				}, xaAirRtW1nSwar8Binds(alSym("rr"), alSym("dw")))), []any{
					[]any{alSym("store"), alSym("i64"), alSym("re"), -8, alSym("dw")},
					[]any{alSym("set!"), alSym("rx"), alSym("q")},
					[]any{alSym("set!"), alSym("re"), []any{alSym("ptr+"), alSym("re"), -8}},
					[]any{alSym("set!"), alSym("rk"), []any{alSym("-"), alSym("rk"), 8}},
				})),
			},
		},
	}
}

// Ryu core routine `hdr` for positive finite non-zero f64 bits: picks the 125-bit factor and the trailing-zero facts,
// forms the three bounds and tail calls rt_w1n_ryu_shorten. hot = t builds rt_ryu_format, a call-free leaf for exponents >= 2 whose factor is
// in the 64-entry hot tables (anything else tail calls rt_ryu); hot = nil builds the general rt_ryu (subnormals,
// cold exponents via rt_ryu_ent_mv). O(1) inverse-multiply tests (rt_d_w1n_p5div) replace the 5^q loops.
func xaAirRtW1nRyuFormatRoutine(hdr any, hot any) any {
	return append(
		hdr,
		[]any{
			alCons(alSym("let*"), alCons(append(
				func() any {
					if alTruthy(hot) {
						return []any{
							[]any{alSym("ieee_exp"), alSym("i64"), []any{alSym("shr"), alSym("abs_bits"), 52}},
							[]any{
								alSym("ieee_mant"),
								alSym("i64"),
								[]any{alSym("and"), alSym("abs_bits"), 4503599627370495},
							},
							[]any{alSym("m2"), alSym("i64"), []any{alSym("or"), alSym("ieee_mant"), 4503599627370496}},
							[]any{alSym("e2"), alSym("i64"), []any{alSym("-"), alSym("ieee_exp"), 1077}},
							[]any{
								alSym("mm_shift"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("!="), alSym("ieee_mant"), 0}, 1, 0},
							},
						}
					} else {
						return []any{
							[]any{alSym("ieee_exp"), alSym("i64"), []any{alSym("shr"), alSym("abs_bits"), 52}},
							[]any{
								alSym("ieee_mant"),
								alSym("i64"),
								[]any{alSym("and"), alSym("abs_bits"), 4503599627370495},
							},
							[]any{
								alSym("m2"),
								alSym("i64"),
								[]any{
									alSym("select"),
									[]any{alSym("=="), alSym("ieee_exp"), 0},
									alSym("ieee_mant"),
									[]any{alSym("or"), alSym("ieee_mant"), 4503599627370496},
								},
							},
							[]any{
								alSym("e2"),
								alSym("i64"),
								[]any{
									alSym("-"),
									[]any{alSym("select"), []any{alSym("=="), alSym("ieee_exp"), 0}, 1, alSym("ieee_exp")},
									1077,
								},
							},
							[]any{
								alSym("mm_shift"),
								alSym("i64"),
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
							},
						}
					}
				}(),
				[]any{
					[]any{
						alSym("even"),
						alSym("i64"),
						[]any{alSym("xor"), []any{alSym("and"), alSym("ieee_mant"), 1}, 1},
					},
					[]any{alSym("mv"), alSym("i64"), []any{alSym("shl"), alSym("m2"), 2}},
					[]any{alSym("ix"), alSym("i64"), 0},
					[]any{alSym("tbl"), alSym("i64"), 0},
					[]any{
						alSym("jf"),
						alSym("i64"),
						[]any{
							alSym("or"),
							[]any{alSym("shl"), alSym("sign"), 8},
							[]any{
								alSym("or"),
								[]any{alSym("shl"), alSym("even"), 9},
								[]any{alSym("shl"), alSym("mm_shift"), 13},
							},
						},
					},
				},
			), append(
				func() any {
					if alTruthy(hot) {
						return []any{
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("ieee_exp"), 1},
								[]any{alSym("tailcall"), "rt_ryu", alSym("abs_bits"), alSym("sign"), alSym("buf")},
							},
						}
					} else {
						return nil
					}
				}(),
				alCons([]any{
					alSym("if"),
					[]any{alSym(">="), alSym("e2"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("q"),
								alSym("i64"),
								[]any{
									alSym("-"),
									[]any{alSym("shr"), []any{alSym("*"), alSym("e2"), 78913}, 18},
									[]any{alSym("select"), []any{alSym(">"), alSym("e2"), 3}, 1, 0},
								},
							},
						},
						[]any{alSym("set!"), alSym("ix"), alSym("q")},
						[]any{
							alSym("set!"),
							alSym("tbl"),
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_ryu_hot_inv"}},
						},
						[]any{
							alSym("set!"),
							alSym("jf"),
							[]any{
								alSym("or"),
								alSym("jf"),
								[]any{
									alSym("or"),
									[]any{
										alSym("+"),
										[]any{
											alSym("-"),
											[]any{alSym("+"), []any{alSym("shr"), []any{alSym("*"), alSym("q"), 1217359}, 19}, alSym("q")},
											alSym("e2"),
										},
										61,
									},
									[]any{alSym("shl"), alSym("q"), 16},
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
									[]any{alSym("inv"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 0}},
									[]any{alSym("lim"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 8}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), []any{alSym("*"), alSym("mv"), -3689348814741910323}, 3689348814741910323},
									[]any{
										alSym("if"),
										[]any{alSym("u<="), []any{alSym("*"), alSym("mv"), alSym("inv")}, alSym("lim")},
										[]any{alSym("set!"), alSym("jf"), []any{alSym("or"), alSym("jf"), 1024}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("even"), 0},
										[]any{
											alSym("if"),
											[]any{
												alSym("u<="),
												[]any{
													alSym("*"),
													[]any{alSym("-"), alSym("mv"), []any{alSym("+"), 1, alSym("mm_shift")}},
													alSym("inv"),
												},
												alSym("lim"),
											},
											[]any{alSym("set!"), alSym("jf"), []any{alSym("or"), alSym("jf"), 2048}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("u<="),
												[]any{alSym("*"), []any{alSym("+"), alSym("mv"), 2}, alSym("inv")},
												alSym("lim"),
											},
											[]any{alSym("set!"), alSym("jf"), []any{alSym("or"), alSym("jf"), 4096}},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ae2"), alSym("i64"), []any{alSym("-"), 0, alSym("e2")}},
							[]any{
								alSym("q"),
								alSym("i64"),
								[]any{
									alSym("-"),
									[]any{alSym("shr"), []any{alSym("*"), alSym("ae2"), 732923}, 20},
									[]any{alSym("select"), []any{alSym(">"), alSym("ae2"), 1}, 1, 0},
								},
							},
							[]any{alSym("ii"), alSym("i64"), []any{alSym("-"), alSym("ae2"), alSym("q")}},
						},
						[]any{alSym("set!"), alSym("ix"), alSym("ii")},
						[]any{
							alSym("set!"),
							alSym("tbl"),
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_ryu_hot_pos"}},
						},
						[]any{
							alSym("set!"),
							alSym("jf"),
							[]any{
								alSym("or"),
								alSym("jf"),
								[]any{
									alSym("or"),
									[]any{
										alSym("+"),
										[]any{alSym("-"), alSym("q"), []any{alSym("shr"), []any{alSym("*"), alSym("ii"), 1217359}, 19}},
										60,
									},
									[]any{alSym("shl"), []any{alSym("+"), alSym("q"), alSym("e2")}, 16},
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
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("and"), alSym("mv"), []any{alSym("-"), []any{alSym("shl"), 1, alSym("q")}, 1}},
										0,
									},
									[]any{alSym("set!"), alSym("jf"), []any{alSym("or"), alSym("jf"), 1024}},
								},
							},
						},
					},
				}, func() any {
					if alTruthy(hot) {
						return []any{
							[]any{
								alSym("if"),
								[]any{alSym("u>="), alSym("ix"), 64},
								[]any{alSym("tailcall"), "rt_ryu", alSym("abs_bits"), alSym("sign"), alSym("buf")},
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
									[]any{alSym("elo"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
									[]any{alSym("ehi"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
								},
								xaAirRtW1nRyuMulLet(),
							},
						}
					} else {
						return []any{
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("elo"), alSym("i64")}, []any{alSym("ehi"), alSym("i64")}},
								[]any{
									alSym("call"),
									"rt_ryu_ent_mv",
									alSym("ix"),
									[]any{alSym("select"), []any{alSym(">="), alSym("e2"), 0}, 1, 0},
								},
								xaAirRtW1nRyuMulLet(),
							},
						}
					}
				}()),
			))),
		},
	)
}

// Ryu bounds once the 125-bit factor E = (elo, ehi) is known: one 64x128-bit multiply each gives vr = floor(mv*E /
// 2^(64+jj)), vp (from mv + 2, minus vp_adj) and vm (from mv - 1 - mm_shift). jf packs jj (bits 0..5), sign (8),
// even (9), vr_tz (10), vm_tz (11), vp_adj (12), mm_shift (13) and the decimal exponent (bits 16.., signed).
func xaAirRtW1nRyuMulLet() any {
	return []any{
		alSym("let*"),
		[]any{
			[]any{alSym("jj"), alSym("i64"), []any{alSym("and"), alSym("jf"), 63}},
			[]any{alSym("sh"), alSym("i64"), []any{alSym("-"), 64, alSym("jj")}},
			[]any{alSym("rl"), alSym("i64"), []any{alSym("*"), alSym("mv"), alSym("ehi")}},
			[]any{alSym("rh"), alSym("i64"), []any{alSym("umulh"), alSym("mv"), alSym("ehi")}},
			[]any{
				alSym("rm"),
				alSym("i64"),
				[]any{alSym("+"), alSym("rl"), []any{alSym("umulh"), alSym("mv"), alSym("elo")}},
			},
			[]any{
				alSym("vr"),
				alSym("i64"),
				[]any{
					alSym("or"),
					[]any{alSym("shr"), alSym("rm"), alSym("jj")},
					[]any{
						alSym("shl"),
						[]any{
							alSym("+"),
							alSym("rh"),
							[]any{alSym("select"), []any{alSym("u<"), alSym("rm"), alSym("rl")}, 1, 0},
						},
						alSym("sh"),
					},
				},
			},
			[]any{alSym("mp"), alSym("i64"), []any{alSym("+"), alSym("mv"), 2}},
			[]any{alSym("pl"), alSym("i64"), []any{alSym("*"), alSym("mp"), alSym("ehi")}},
			[]any{alSym("ph"), alSym("i64"), []any{alSym("umulh"), alSym("mp"), alSym("ehi")}},
			[]any{
				alSym("pm"),
				alSym("i64"),
				[]any{alSym("+"), alSym("pl"), []any{alSym("umulh"), alSym("mp"), alSym("elo")}},
			},
			[]any{
				alSym("vp"),
				alSym("i64"),
				[]any{
					alSym("-"),
					[]any{
						alSym("or"),
						[]any{alSym("shr"), alSym("pm"), alSym("jj")},
						[]any{
							alSym("shl"),
							[]any{
								alSym("+"),
								alSym("ph"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("pm"), alSym("pl")}, 1, 0},
							},
							alSym("sh"),
						},
					},
					[]any{alSym("and"), []any{alSym("shr"), alSym("jf"), 12}, 1},
				},
			},
			[]any{
				alSym("mn"),
				alSym("i64"),
				[]any{
					alSym("-"),
					alSym("mv"),
					[]any{alSym("+"), 1, []any{alSym("and"), []any{alSym("shr"), alSym("jf"), 13}, 1}},
				},
			},
			[]any{alSym("nl"), alSym("i64"), []any{alSym("*"), alSym("mn"), alSym("ehi")}},
			[]any{alSym("nh"), alSym("i64"), []any{alSym("umulh"), alSym("mn"), alSym("ehi")}},
			[]any{
				alSym("nm"),
				alSym("i64"),
				[]any{alSym("+"), alSym("nl"), []any{alSym("umulh"), alSym("mn"), alSym("elo")}},
			},
		},
		[]any{
			alSym("tailcall"),
			"rt_w1n_ryu_shorten",
			alSym("vr"),
			alSym("vp"),
			[]any{
				alSym("or"),
				[]any{alSym("shr"), alSym("nm"), alSym("jj")},
				[]any{
					alSym("shl"),
					[]any{
						alSym("+"),
						alSym("nh"),
						[]any{alSym("select"), []any{alSym("u<"), alSym("nm"), alSym("nl")}, 1, 0},
					},
					alSym("sh"),
				},
			},
			alSym("jf"),
			alSym("buf"),
		},
	}
}

// rt_ryu_emit_digits (`hdr`): lay out Ryu digits vr (< 10^17) with decimal exponent e10_tot as positional text for
// exponents -4..14 and d.ddde+-X otherwise (a leading '-' when sign = 1), returning the length. Each layout writes
// its digit runs right to left (one division splits off a fraction) and its fixed characters last; it needs 32
// bytes at buf and 7 scratch bytes before it.
func xaAirRtW1nRyuEmitRoutine(hdr any) any {
	return append(
		hdr,
		[]any{
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("p10"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_pow10_u64"}}},
					},
					[]any{
						alSym("t0"),
						alSym("i64"),
						[]any{
							alSym("shr"),
							[]any{alSym("*"), []any{alSym("-"), 64, []any{alSym("clz"), alSym("vr")}}, 1233},
							12,
						},
					},
					[]any{
						alSym("olen"),
						alSym("i64"),
						[]any{
							alSym("+"),
							alSym("t0"),
							[]any{
								alSym("select"),
								[]any{
									alSym("u>="),
									alSym("vr"),
									[]any{alSym("loadx"), alSym("i64"), alSym("p10"), alSym("t0"), 8, 0},
								},
								1,
								0,
							},
						},
					},
					[]any{
						alSym("exp"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("+"), alSym("e10_tot"), alSym("olen")}, 1},
					},
					[]any{alSym("p"), alSym("ptr"), []any{alSym("ptr+"), alSym("buf"), alSym("sign")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("exp"), 15},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("int_d"), alSym("i64"), []any{alSym("+"), alSym("exp"), 1}}},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("olen"), alSym("int_d")},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), alSym("p"), alSym("olen"), 3472328296227680304},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("p"),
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
								xaAirRtW1nRunStmt(alSym("vr"), alSym("olen"), []any{alSym("ptr+"), alSym("p"), alSym("olen")}),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("sign"), 0},
									[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
								},
								[]any{alSym("ret"), []any{alSym("+"), []any{alSym("+"), alSym("sign"), alSym("int_d")}, 2}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("pf"),
									alSym("i64"),
									[]any{
										alSym("loadx"),
										alSym("i64"),
										alSym("p10"),
										[]any{alSym("-"), alSym("olen"), alSym("int_d")},
										8,
										0,
									},
								},
								[]any{alSym("ip"), alSym("i64"), []any{alSym("udiv"), alSym("vr"), alSym("pf")}},
							},
							xaAirRtW1nRunStmt(
								[]any{alSym("-"), alSym("vr"), []any{alSym("*"), alSym("ip"), alSym("pf")}},
								[]any{alSym("-"), alSym("olen"), alSym("int_d")},
								[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("olen"), 1}},
							),
							xaAirRtW1nRunStmt(alSym("ip"), alSym("int_d"), []any{alSym("ptr+"), alSym("p"), alSym("int_d")}),
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("p"),
								alSym("int_d"),
								[]any{alSym("trunc"), alSym("i8"), 46},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("sign"), 0},
								[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
							},
							[]any{alSym("ret"), []any{alSym("+"), []any{alSym("+"), alSym("sign"), alSym("olen")}, 1}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), []any{alSym("+"), alSym("exp"), 4}, 4},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), alSym("p"), 0, 3472328296227680304},
						xaAirRtW1nRunStmt(
							alSym("vr"),
							alSym("olen"),
							[]any{
								alSym("ptr+"),
								alSym("p"),
								[]any{alSym("-"), []any{alSym("+"), alSym("olen"), 1}, alSym("exp")},
							},
						),
						[]any{alSym("store"), alSym("i16"), alSym("p"), 0, []any{alSym("trunc"), alSym("i16"), 11824}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("sign"), 0},
							[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("-"),
								[]any{alSym("+"), []any{alSym("+"), alSym("sign"), alSym("olen")}, 1},
								alSym("exp"),
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("kk"),
							alSym("i64"),
							[]any{alSym("select"), []any{alSym("=="), alSym("olen"), 1}, 2, alSym("olen")},
						},
						[]any{
							alSym("xx"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{alSym("=="), alSym("olen"), 1},
								[]any{alSym("*"), alSym("vr"), 10},
								alSym("vr"),
							},
						},
						[]any{
							alSym("pf"),
							alSym("i64"),
							[]any{alSym("loadx"), alSym("i64"), alSym("p10"), []any{alSym("-"), alSym("kk"), 1}, 8, 0},
						},
						[]any{alSym("ip"), alSym("i64"), []any{alSym("udiv"), alSym("xx"), alSym("pf")}},
						[]any{
							alSym("aexp"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{alSym("<"), alSym("exp"), 0},
								[]any{alSym("-"), 0, alSym("exp")},
								alSym("exp"),
							},
						},
						[]any{
							alSym("ew"),
							alSym("i64"),
							[]any{
								alSym("or"),
								101,
								[]any{alSym("shl"), []any{alSym("select"), []any{alSym("<"), alSym("exp"), 0}, 45, 43}, 8},
							},
						},
						[]any{alSym("el"), alSym("i64"), 3},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("aexp"), 10},
						[]any{
							alSym("set!"),
							alSym("ew"),
							[]any{alSym("or"), alSym("ew"), []any{alSym("shl"), []any{alSym("+"), alSym("aexp"), 48}, 16}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("aexp"), 100},
							[]any{
								alSym("let"),
								[]any{[]any{true, alSym("i64"), []any{alSym("shr"), []any{alSym("*"), alSym("aexp"), 103}, 10}}},
								[]any{
									alSym("set!"),
									alSym("ew"),
									[]any{
										alSym("or"),
										alSym("ew"),
										[]any{
											alSym("or"),
											[]any{alSym("shl"), []any{alSym("+"), true, 48}, 16},
											[]any{
												alSym("shl"),
												[]any{alSym("+"), []any{alSym("-"), alSym("aexp"), []any{alSym("*"), true, 10}}, 48},
												24,
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("el"), 4},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("h"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), alSym("aexp"), 5243}, 19}},
									[]any{
										alSym("r"),
										alSym("i64"),
										[]any{alSym("-"), alSym("aexp"), []any{alSym("*"), alSym("h"), 100}},
									},
									[]any{true, alSym("i64"), []any{alSym("shr"), []any{alSym("*"), alSym("r"), 103}, 10}},
								},
								[]any{
									alSym("set!"),
									alSym("ew"),
									[]any{
										alSym("or"),
										alSym("ew"),
										[]any{
											alSym("or"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("h"), 48}, 16},
											[]any{
												alSym("or"),
												[]any{alSym("shl"), []any{alSym("+"), true, 48}, 24},
												[]any{
													alSym("shl"),
													[]any{alSym("+"), []any{alSym("-"), alSym("r"), []any{alSym("*"), true, 10}}, 48},
													32,
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("el"), 5},
							},
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("p"), []any{alSym("+"), alSym("kk"), 1}, alSym("ew")},
					xaAirRtW1nRunStmt(
						[]any{alSym("-"), alSym("xx"), []any{alSym("*"), alSym("ip"), alSym("pf")}},
						[]any{alSym("-"), alSym("kk"), 1},
						[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("kk"), 1}},
					),
					[]any{
						alSym("store"),
						alSym("i16"),
						alSym("p"),
						0,
						[]any{
							alSym("trunc"),
							alSym("i16"),
							[]any{alSym("or"), []any{alSym("+"), alSym("ip"), 48}, 11776},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("sign"), 0},
						[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 45}},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("+"),
							[]any{alSym("+"), []any{alSym("+"), alSym("sign"), alSym("kk")}, 1},
							alSym("el"),
						},
					},
				},
			},
		},
	)
}

// Emit one binary f64 operation. The common fixnum/boxed-f64 pair needs no calls
// to the coercer; cold cases still perform the original left-to-right coercions.
func xaAirRtW1nF64Binop(name any, slowName any, op any, pred any) any {
	applyOp := func() any {
		if alTruthy(pred) {
			return []any{
				alSym("ret"),
				[]any{alSym("if"), []any{op, alSym("fa"), alSym("fb")}, []any{alSym("true")}, []any{nil}},
			}
		} else {
			return []any{alSym("tailcall"), "rt_f64_box", []any{op, alSym("fa"), alSym("fb")}}
		}
	}()
	return []any{
		[]any{
			alSym("routine"),
			name,
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("fa"), alSym("f64"), []any{alSym("f"), 0.0}},
						[]any{alSym("fb"), alSym("f64"), []any{alSym("f"), 0.0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("wa"), 7}, 0},
						[]any{alSym("set!"), alSym("fa"), []any{alSym("i64->f64"), []any{alSym("sar"), alSym("wa"), 3}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), []any{alSym("and"), alSym("wa"), 7}, 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
											0,
										},
										248,
									},
									216,
								},
							},
							[]any{
								alSym("set!"),
								alSym("fa"),
								[]any{
									alSym("load"),
									alSym("f64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									8,
								},
							},
							[]any{alSym("tailcall"), slowName, alSym("a"), alSym("b")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("wb"), 7}, 0},
						[]any{alSym("set!"), alSym("fb"), []any{alSym("i64->f64"), []any{alSym("sar"), alSym("wb"), 3}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), []any{alSym("and"), alSym("wb"), 7}, 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
											0,
										},
										248,
									},
									216,
								},
							},
							[]any{
								alSym("set!"),
								alSym("fb"),
								[]any{
									alSym("load"),
									alSym("f64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									8,
								},
							},
							[]any{alSym("tailcall"), slowName, alSym("a"), alSym("b")},
						},
					},
					applyOp,
				},
			},
		},
		[]any{
			alSym("routine"),
			slowName,
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fa"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("a")}},
					[]any{alSym("fb"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("b")}},
				},
				applyOp,
			},
		},
	}
}

// Keep the arithmetic and ordered predicates on the same dispatch path.
func xaAirRtW1nF64Binops() any {
	return append(
		xaAirRtW1nF64Binop("rt_b_f64_add", "rt_w1n_f64_add_slow", alSym("fadd"), nil),
		append(
			xaAirRtW1nF64Binop("rt_b_f64_sub", "rt_w1n_f64_sub_slow", alSym("fsub"), nil),
			append(
				xaAirRtW1nF64Binop("rt_b_f64_mul", "rt_w1n_f64_mul_slow", alSym("fmul"), nil),
				append(
					xaAirRtW1nF64Binop("rt_b_f64_div", "rt_w1n_f64_div_slow", alSym("fdiv"), nil),
					append(
						xaAirRtW1nF64Binop("rt_b_f64_lt", "rt_w1n_f64_lt_slow", alSym("f<"), true),
						append(
							xaAirRtW1nF64Binop("rt_b_f64_gt", "rt_w1n_f64_gt_slow", alSym("f>"), true),
							xaAirRtW1nF64Binop("rt_b_f64_eq", "rt_w1n_f64_eq_slow", alSym("f=="), true),
						),
					),
				),
			),
		),
	)
}

// Alien-S statement writing the 8 decimal digits of r (< 10^8) directly to `dst` via four 2-byte table copies
// (using 32-bit imul 109951163 >> 40 and 5243 >> 19; zero zext/and/shift packing, zero umulh, zero spills).
func xaAirRtW1nStoreD8Stmt(r any, tbl_i any, dst any, off any) any {
	return []any{
		alSym("let*"),
		[]any{
			[]any{alSym("d8_a"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), r, 109951163}, 40}},
			[]any{
				alSym("d8_b"),
				alSym("i64"),
				[]any{alSym("-"), r, []any{alSym("*"), alSym("d8_a"), 10000}},
			},
			[]any{
				alSym("d8_ah"),
				alSym("i64"),
				[]any{alSym("shr"), []any{alSym("*"), alSym("d8_a"), 5243}, 19},
			},
			[]any{
				alSym("d8_al"),
				alSym("i64"),
				[]any{alSym("-"), alSym("d8_a"), []any{alSym("*"), alSym("d8_ah"), 100}},
			},
		},
		[]any{
			alSym("store"),
			alSym("i16"),
			dst,
			off,
			[]any{
				alSym("load"),
				alSym("i16"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), tbl_i, []any{alSym("shl"), alSym("d8_ah"), 1}}},
				0,
			},
		},
		[]any{
			alSym("store"),
			alSym("i16"),
			dst,
			(off + 2),
			[]any{
				alSym("load"),
				alSym("i16"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), tbl_i, []any{alSym("shl"), alSym("d8_al"), 1}}},
				0,
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("d8_bh"),
					alSym("i64"),
					[]any{alSym("shr"), []any{alSym("*"), alSym("d8_b"), 5243}, 19},
				},
				[]any{
					alSym("d8_bl"),
					alSym("i64"),
					[]any{alSym("-"), alSym("d8_b"), []any{alSym("*"), alSym("d8_bh"), 100}},
				},
			},
			[]any{
				alSym("store"),
				alSym("i16"),
				dst,
				(off + 4),
				[]any{
					alSym("load"),
					alSym("i16"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), tbl_i, []any{alSym("shl"), alSym("d8_bh"), 1}}},
					0,
				},
			},
			[]any{
				alSym("store"),
				alSym("i16"),
				dst,
				(off + 6),
				[]any{
					alSym("load"),
					alSym("i16"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), tbl_i, []any{alSym("shl"), alSym("d8_bl"), 1}}},
					0,
				},
			},
		},
	}
}

// Alien-S statement writing the 1..4 decimal digits of x (1 <= x < 10000) directly to `dst` via i8/i16 table stores.
func xaAirRtW1nStoreD4Stmt(x any, tbl_i any, dst any) any {
	return []any{
		alSym("if"),
		[]any{alSym("u<"), x, 100},
		[]any{
			alSym("if"),
			[]any{alSym("u<"), x, 10},
			[]any{
				alSym("store"),
				alSym("i8"),
				dst,
				0,
				[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), x, 48}},
			},
			[]any{
				alSym("store"),
				alSym("i16"),
				dst,
				0,
				[]any{
					alSym("load"),
					alSym("i16"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), tbl_i, []any{alSym("shl"), x, 1}}},
					0,
				},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("d4_h"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), x, 5243}, 19}},
				[]any{alSym("d4_l"), alSym("i64"), []any{alSym("-"), x, []any{alSym("*"), alSym("d4_h"), 100}}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u<"), alSym("d4_h"), 10},
				[]any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i8"),
						dst,
						0,
						[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("d4_h"), 48}},
					},
					[]any{
						alSym("store"),
						alSym("i16"),
						dst,
						1,
						[]any{
							alSym("load"),
							alSym("i16"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), tbl_i, []any{alSym("shl"), alSym("d4_l"), 1}}},
							0,
						},
					},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i16"),
						dst,
						0,
						[]any{
							alSym("load"),
							alSym("i16"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), tbl_i, []any{alSym("shl"), alSym("d4_h"), 1}}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i16"),
						dst,
						2,
						[]any{
							alSym("load"),
							alSym("i16"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), tbl_i, []any{alSym("shl"), alSym("d4_l"), 1}}},
							0,
						},
					},
				},
			},
		},
	}
}

// Frameless 5..8 digit integer formatter (positive and negative) using 32-bit imul (109951163 >> 40) + direct
// rt_d_digits100 loads straight into the nursery with zero stack scratch, zero umulh, and zero spills.
func xaAirRtW1nFmtU64D8Routine() any {
	return []any{
		alSym("routine"),
		"rt_w1n_fmt_u64_d8",
		[]any{[]any{alSym("u"), alSym("i64")}, []any{alSym("neg"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("tbl_i"),
					alSym("i64"),
					[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_digits100"}}, 14},
				},
				[]any{
					alSym("q"),
					alSym("i64"),
					[]any{alSym("shr"), []any{alSym("*"), alSym("u"), 109951163}, 40},
				},
				[]any{
					alSym("r"),
					alSym("i64"),
					[]any{alSym("-"), alSym("u"), []any{alSym("*"), alSym("q"), 10000}},
				},
				[]any{alSym("rhi"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), alSym("r"), 5243}, 19}},
				[]any{
					alSym("rlo"),
					alSym("i64"),
					[]any{alSym("-"), alSym("r"), []any{alSym("*"), alSym("rhi"), 100}},
				},
				[]any{
					alSym("lo4"),
					alSym("i64"),
					[]any{
						alSym("or"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i16"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("rhi"), 1}},
								},
								0,
							},
						},
						[]any{
							alSym("shl"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i16"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("rlo"), 1}},
									},
									0,
								},
							},
							16,
						},
					},
				},
				[]any{alSym("digits"), alSym("i64"), 0},
				[]any{alSym("dlen"), alSym("i64"), 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u<"), alSym("q"), 100},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("q"), 10},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("digits"),
							[]any{alSym("or"), []any{alSym("+"), alSym("q"), 48}, []any{alSym("shl"), alSym("lo4"), 8}},
						},
						[]any{alSym("set!"), alSym("dlen"), 5},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("digits"),
							[]any{
								alSym("or"),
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
								[]any{alSym("shl"), alSym("lo4"), 16},
							},
						},
						[]any{alSym("set!"), alSym("dlen"), 6},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("qhi"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), alSym("q"), 5243}, 19}},
						[]any{
							alSym("qlo"),
							alSym("i64"),
							[]any{alSym("-"), alSym("q"), []any{alSym("*"), alSym("qhi"), 100}},
						},
						[]any{
							alSym("ql2"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i16"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("qlo"), 1}},
									},
									0,
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("qhi"), 10},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("digits"),
								[]any{
									alSym("or"),
									[]any{alSym("or"), []any{alSym("+"), alSym("qhi"), 48}, []any{alSym("shl"), alSym("ql2"), 8}},
									[]any{alSym("shl"), alSym("lo4"), 24},
								},
							},
							[]any{alSym("set!"), alSym("dlen"), 7},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("digits"),
								[]any{
									alSym("or"),
									[]any{
										alSym("or"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i16"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("qhi"), 1}},
												},
												0,
											},
										},
										[]any{alSym("shl"), alSym("ql2"), 16},
									},
									[]any{alSym("shl"), alSym("lo4"), 32},
								},
							},
							[]any{alSym("set!"), alSym("dlen"), 8},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym("=="), alSym("dlen"), 8}, []any{alSym("!="), alSym("neg"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("hp"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("hp"), 32}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u<"), alSym("end"), alSym("hp")},
							[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
						},
						[]any{alSym("tailcall"), "rt_w1n_fmt_neg8_slow", alSym("digits")},
					},
					[]any{alSym("hp-set"), alSym("end")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}}},
						[]any{alSym("store"), alSym("i64"), alSym("p"), 0, 8208},
						[]any{alSym("store"), alSym("i64"), alSym("p"), 8, 9},
						[]any{alSym("store"), alSym("i64"), alSym("p"), 24, 0},
						[]any{alSym("store"), alSym("i8"), alSym("p"), 16, []any{alSym("trunc"), alSym("i8"), 45}},
						[]any{alSym("store"), alSym("i64"), alSym("p"), 17, alSym("digits")},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("out_d"), alSym("i64"), alSym("digits")},
					[]any{alSym("slen"), alSym("i64"), alSym("dlen")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("neg"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("out_d"),
							[]any{alSym("or"), []any{alSym("shl"), alSym("out_d"), 8}, 45},
						},
						[]any{alSym("set!"), alSym("slen"), []any{alSym("+"), alSym("slen"), 1}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hp"), alSym("i64"), []any{alSym("hp-get")}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("slen"), 8},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("hp"), 32}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("end"), alSym("hp")},
									[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
								},
								[]any{alSym("tailcall"), "rt_w1n_fmt_short_slow", alSym("out_d"), 8},
							},
							[]any{alSym("hp-set"), alSym("end")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}}},
								[]any{alSym("store"), alSym("i64"), alSym("p"), 0, 8208},
								[]any{alSym("store"), alSym("i64"), alSym("p"), 8, 8},
								[]any{alSym("store"), alSym("i64"), alSym("p"), 16, alSym("out_d")},
								[]any{alSym("store"), alSym("i64"), alSym("p"), 24, 0},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("hp"), 24}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("end"), alSym("hp")},
									[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
								},
								[]any{alSym("tailcall"), "rt_w1n_fmt_short_slow", alSym("out_d"), alSym("slen")},
							},
							[]any{alSym("hp-set"), alSym("end")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}}},
								[]any{alSym("store"), alSym("i64"), alSym("p"), 0, 6160},
								[]any{alSym("store"), alSym("i64"), alSym("p"), 8, alSym("slen")},
								[]any{alSym("store"), alSym("i64"), alSym("p"), 16, alSym("out_d")},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
							},
						},
					},
				},
			},
		},
	}
}

// Frameless 9..12 digit integer formatter (u in 10^8..10^12-1): tot_len is always 9..13 so totb is always 32 B
// (header 8208). Writes q1 (1..4 digits) and r0 (8 digits) directly into the nursery with zero frame and zero spills;
// values >= 10^12 tail-call rt_w1n_fmt_u64_d16 (13..16 digits) or rt_w1n_fmt_u64_d20 (17..20 digits).
func xaAirRtW1nFmtU64LongRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1n_fmt_u64_long",
		[]any{[]any{alSym("u"), alSym("i64")}, []any{alSym("neg"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("q1"),
					alSym("i64"),
					[]any{alSym("shr"), []any{alSym("umulh"), alSym("u"), -6067343680855748867}, 26},
				},
				[]any{
					alSym("r0"),
					alSym("i64"),
					[]any{alSym("-"), alSym("u"), []any{alSym("*"), alSym("q1"), 100000000}},
				},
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
				alSym("let*"),
				[]any{
					[]any{
						alSym("hi_len"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("q1"), 100},
							[]any{alSym("select"), []any{alSym("u<"), alSym("q1"), 10}, 1, 2},
							[]any{alSym("select"), []any{alSym("u<"), alSym("q1"), 1000}, 3, 4},
						},
					},
					[]any{
						alSym("tot_len"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("+"), alSym("hi_len"), 8}, alSym("neg")},
					},
					[]any{alSym("hp"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("hp"), 32}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("end"), alSym("hp")},
						[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1n_fmt_d16_slow",
						alSym("q1"),
						alSym("r0"),
						alSym("hi_len"),
						alSym("neg"),
					},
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
					[]any{alSym("store"), alSym("i64"), alSym("p"), 0, 8208},
					[]any{alSym("store"), alSym("i64"), alSym("p"), 8, alSym("tot_len")},
					[]any{alSym("store"), alSym("i64"), alSym("p"), 24, 0},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("neg"), 0},
						[]any{alSym("store"), alSym("i8"), alSym("p"), 16, []any{alSym("trunc"), alSym("i8"), 45}},
					},
					xaAirRtW1nStoreD4Stmt(alSym("q1"), alSym("tbl_i"), alSym("p0")),
					xaAirRtW1nStoreD8Stmt(alSym("r0"), alSym("tbl_i"), alSym("dst"), 0),
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
				},
			},
		},
	}
}

// Frameless 13..16 digit integer formatter (q1 in 10^4..10^8-1, r0 = u mod 10^8): splits q1 via 32-bit imul
// (109951163 >> 40) and writes qa (1..4 digits), qb (4 digits), and r0 (8 digits) straight into the nursery (0 spills).
func xaAirRtW1nFmtU64D16Routine() any {
	return []any{
		alSym("routine"),
		"rt_w1n_fmt_u64_d16",
		[]any{
			[]any{alSym("q1"), alSym("i64")},
			[]any{alSym("r0"), alSym("i64")},
			[]any{alSym("neg"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("qa"),
					alSym("i64"),
					[]any{alSym("shr"), []any{alSym("*"), alSym("q1"), 109951163}, 40},
				},
				[]any{
					alSym("qb"),
					alSym("i64"),
					[]any{alSym("-"), alSym("q1"), []any{alSym("*"), alSym("qa"), 10000}},
				},
				[]any{
					alSym("qal"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("qa"), 100},
						[]any{alSym("select"), []any{alSym("u<"), alSym("qa"), 10}, 1, 2},
						[]any{alSym("select"), []any{alSym("u<"), alSym("qa"), 1000}, 3, 4},
					},
				},
				[]any{
					alSym("tot_len"),
					alSym("i64"),
					[]any{alSym("+"), []any{alSym("+"), alSym("qal"), 12}, alSym("neg")},
				},
				[]any{
					alSym("totb"),
					alSym("i64"),
					[]any{alSym("select"), []any{alSym("u<="), alSym("tot_len"), 15}, 32, 40},
				},
				[]any{alSym("hp"), alSym("i64"), []any{alSym("hp-get")}},
				[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("hp"), alSym("totb")}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("u<"), alSym("end"), alSym("hp")},
					[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1n_fmt_d16_slow",
					alSym("q1"),
					alSym("r0"),
					[]any{alSym("+"), alSym("qal"), 4},
					alSym("neg"),
				},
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
					alSym("store"),
					alSym("i64"),
					alSym("p"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
				},
				[]any{alSym("store"), alSym("i64"), alSym("p"), 8, alSym("tot_len")},
				[]any{alSym("store"), alSym("i64"), alSym("p"), []any{alSym("-"), alSym("totb"), 8}, 0},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("neg"), 0},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 16, []any{alSym("trunc"), alSym("i8"), 45}},
				},
				xaAirRtW1nStoreD4Stmt(alSym("qa"), alSym("tbl_i"), alSym("p0")),
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("qbh"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), alSym("qb"), 5243}, 19}},
						[]any{
							alSym("qbl"),
							alSym("i64"),
							[]any{alSym("-"), alSym("qb"), []any{alSym("*"), alSym("qbh"), 100}},
						},
					},
					[]any{
						alSym("store"),
						alSym("i16"),
						alSym("pb"),
						0,
						[]any{
							alSym("load"),
							alSym("i16"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("qbh"), 1}},
							},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i16"),
						alSym("pb"),
						2,
						[]any{
							alSym("load"),
							alSym("i16"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("qbl"), 1}},
							},
							0,
						},
					},
				},
				xaAirRtW1nStoreD8Stmt(alSym("r0"), alSym("tbl_i"), alSym("pb"), 4),
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
			},
		},
	}
}

// Frameless 17..20 digit integer formatter (q1 = u / 10^8 >= 10^8, r0 = u mod 10^8): computes tlen from q2 early,
// bumps 40-byte nursery string (header 10256), and writes top, r1, r0 directly via i8/i16 table copies (0 spills).
func xaAirRtW1nFmtU64D20Routine() any {
	return []any{
		alSym("routine"),
		"rt_w1n_fmt_u64_d20",
		[]any{
			[]any{alSym("q1"), alSym("i64")},
			[]any{alSym("r0"), alSym("i64")},
			[]any{alSym("neg"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("q2"),
					alSym("i64"),
					[]any{alSym("shr"), []any{alSym("umulh"), alSym("q1"), -6067343680855748867}, 26},
				},
				[]any{
					alSym("r1"),
					alSym("i64"),
					[]any{alSym("-"), alSym("q1"), []any{alSym("*"), alSym("q2"), 100000000}},
				},
				[]any{
					alSym("tlen"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("q2"), 100},
						[]any{alSym("select"), []any{alSym("u<"), alSym("q2"), 10}, 1, 2},
						[]any{alSym("select"), []any{alSym("u<"), alSym("q2"), 1000}, 3, 4},
					},
				},
				[]any{
					alSym("tot_len"),
					alSym("i64"),
					[]any{alSym("+"), []any{alSym("+"), alSym("tlen"), 16}, alSym("neg")},
				},
				[]any{alSym("hp"), alSym("i64"), []any{alSym("hp-get")}},
				[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("hp"), 40}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("u<"), alSym("end"), alSym("hp")},
					[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1n_fmt_d20_slow",
					alSym("q2"),
					alSym("r1"),
					alSym("r0"),
					alSym("tlen"),
					alSym("neg"),
				},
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
				[]any{alSym("store"), alSym("i64"), alSym("p"), 0, 10256},
				[]any{alSym("store"), alSym("i64"), alSym("p"), 8, alSym("tot_len")},
				[]any{alSym("store"), alSym("i64"), alSym("p"), 32, 0},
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
					xaAirRtW1nStoreD4Stmt(alSym("q2"), alSym("tbl_i"), alSym("p0")),
					xaAirRtW1nStoreD8Stmt(alSym("r1"), alSym("tbl_i"), alSym("dst"), 0),
					xaAirRtW1nStoreD8Stmt(alSym("r0"), alSym("tbl_i"), alSym("dst"), 8),
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
			},
		},
	}
}

// Nursery-full fallback for 9..16 digit integers: allocates via rt_str_alloc then writes q1 and r0 via table copies.
func xaAirRtW1nFmtD16SlowRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1n_fmt_d16_slow",
		[]any{
			[]any{alSym("q1"), alSym("i64")},
			[]any{alSym("r0"), alSym("i64")},
			[]any{alSym("hi_len"), alSym("i64")},
			[]any{alSym("neg"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("tot_len"),
					alSym("i64"),
					[]any{alSym("+"), []any{alSym("+"), alSym("hi_len"), 8}, alSym("neg")},
				},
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
				xaAirRtW1nStoreD4Stmt(alSym("q1"), alSym("tbl_i"), alSym("p0")),
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("qa"),
							alSym("i64"),
							[]any{alSym("shr"), []any{alSym("*"), alSym("q1"), 109951163}, 40},
						},
						[]any{
							alSym("qb"),
							alSym("i64"),
							[]any{alSym("-"), alSym("q1"), []any{alSym("*"), alSym("qa"), 10000}},
						},
						[]any{alSym("qbh"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), alSym("qb"), 5243}, 19}},
						[]any{
							alSym("qbl"),
							alSym("i64"),
							[]any{alSym("-"), alSym("qb"), []any{alSym("*"), alSym("qbh"), 100}},
						},
						[]any{
							alSym("pb"),
							alSym("ptr"),
							[]any{alSym("ptr+"), alSym("p0"), []any{alSym("-"), alSym("hi_len"), 4}},
						},
					},
					xaAirRtW1nStoreD4Stmt(alSym("qa"), alSym("tbl_i"), alSym("p0")),
					[]any{
						alSym("store"),
						alSym("i16"),
						alSym("pb"),
						0,
						[]any{
							alSym("load"),
							alSym("i16"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("qbh"), 1}},
							},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i16"),
						alSym("pb"),
						2,
						[]any{
							alSym("load"),
							alSym("i16"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("qbl"), 1}},
							},
							0,
						},
					},
				},
			},
			xaAirRtW1nStoreD8Stmt(
				alSym("r0"),
				alSym("tbl_i"),
				[]any{alSym("ptr+"), alSym("p0"), alSym("hi_len")},
				0,
			),
			[]any{alSym("ret"), alSym("s")},
		},
	}
}

// Nursery-full fallback for 17..20 digit integers: allocates via rt_str_alloc then writes q2, r1, r0 via table copies.
func xaAirRtW1nFmtD20SlowRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1n_fmt_d20_slow",
		[]any{
			[]any{alSym("q2"), alSym("i64")},
			[]any{alSym("r1"), alSym("i64")},
			[]any{alSym("r0"), alSym("i64")},
			[]any{alSym("tlen"), alSym("i64")},
			[]any{alSym("neg"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("tot_len"),
					alSym("i64"),
					[]any{alSym("+"), []any{alSym("+"), alSym("tlen"), 16}, alSym("neg")},
				},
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
			xaAirRtW1nStoreD4Stmt(alSym("q2"), alSym("tbl_i"), alSym("p0")),
			xaAirRtW1nStoreD8Stmt(alSym("r1"), alSym("tbl_i"), alSym("dst"), 0),
			xaAirRtW1nStoreD8Stmt(alSym("r0"), alSym("tbl_i"), alSym("dst"), 8),
			[]any{alSym("ret"), alSym("s")},
		},
	}
}

// Public export returning Wave 1 Numerics Alien-S v2 routines: arbitrary-precision BigInt ops,
// fixnum/f64 arithmetic, Ryu shortest-decimal f64->str, and Eisel-Lemire/exact str->f64 parsing.
func xaAirRtW1nRoutines() any {
	return append(
		xaAirRtW1nF64Binops(),
		alCons(xaAirRtW1nFmtU64D8Routine(), alCons(xaAirRtW1nFmtU64LongRoutine(), alCons(xaAirRtW1nFmtU64D16Routine(), alCons(xaAirRtW1nFmtU64D20Routine(), alCons(xaAirRtW1nFmtD16SlowRoutine(), alCons(xaAirRtW1nFmtD20SlowRoutine(), alCons(xaAirRtW1nParseFixnumFastRoutine(), alCons(xaAirRtW1nScanDecExpRoutine(), alCons(xaAirRtW1nRyuFormatRoutine(
			[]any{
				alSym("routine"),
				"rt_ryu_format",
				[]any{
					[]any{alSym("abs_bits"), alSym("i64")},
					[]any{alSym("sign"), alSym("i64")},
					[]any{alSym("buf"), alSym("ptr")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			true,
		), alCons(xaAirRtW1nRyuFormatRoutine(
			[]any{
				alSym("routine"),
				"rt_ryu",
				[]any{
					[]any{alSym("abs_bits"), alSym("i64")},
					[]any{alSym("sign"), alSym("i64")},
					[]any{alSym("buf"), alSym("ptr")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			nil,
		), alCons(xaAirRtW1nRyuEmitRoutine(
			[]any{
				alSym("routine"),
				"rt_ryu_emit_digits",
				[]any{
					[]any{alSym("vr"), alSym("i64")},
					[]any{alSym("e10_tot"), alSym("i64")},
					[]any{alSym("sign"), alSym("i64")},
					[]any{alSym("buf"), alSym("ptr")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
		), []any{
			[]any{
				alSym("routine"),
				"rt_err_f64_int",
				nil,
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
				[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_f64_int"}},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_fatal_sb_mem",
				nil,
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 424}},
					0,
					1,
				},
				[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1n_sb_mem"}},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_ws_prefix",
				[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
									},
								},
							},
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
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), alSym("i")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_s2n_ws_fuel",
				[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("call-void"),
					"rt_w1n_sb_charge",
					[]any{alSym("+"), []any{alSym("call"), "rt_w1n_ws_prefix", alSym("buf"), alSym("n")}, 1},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_sb_charge",
				[]any{[]any{alSym("cost"), alSym("i64")}},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
								0,
							},
							2,
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cur"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("cur"), alSym("cost")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
										0,
										-1,
									},
									[]any{alSym("call-void"), "rt_sandbox_fuel_err"},
									[]any{alSym("ret")},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
								0,
								[]any{alSym("-"), alSym("cur"), alSym("cost")},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_alloc_big",
				[]any{[]any{alSym("nlimbs"), alSym("i64")}, []any{alSym("sign"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u<="), alSym("nlimbs"), 4},
						[]any{alSym("u>="), alSym("nlimbs"), 1},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("shl"), alSym("nlimbs"), 2}, 31}, -8},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("hp-get")}},
							[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("p"), alSym("totb")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>="), alSym("end"), alSym("p")},
								[]any{alSym("u<="), alSym("end"), []any{alSym("hl-get")}},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
								[]any{alSym("hp-set"), alSym("end")},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("pp"),
									0,
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 48},
								},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("sign")},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("nlimbs")},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, 0},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("nlimbs"), 2},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 32, 0},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 6}}},
							},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_w1n_alloc_big_slow", alSym("nlimbs"), alSym("sign")},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_alloc_big_slow",
				[]any{[]any{alSym("nlimbs"), alSym("i64")}, []any{alSym("sign"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("nlimbs"), 0},
						[]any{alSym(">"), alSym("nlimbs"), 134217720},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym(">"), alSym("nlimbs"), 4096},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1n_fatal_sb_mem"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("shl"), alSym("nlimbs"), 2}, 31}, -8},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 48},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("sign")},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("nlimbs")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("off"), alSym("i64"), 24}},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("off"), alSym("totb")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("off")}},
								0,
								0,
							},
							[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 6}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_alloc_big_raw",
				[]any{[]any{alSym("nlimbs"), alSym("i64")}, []any{alSym("sign"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<="), alSym("nlimbs"), 4},
						[]any{alSym("u>"), alSym("nlimbs"), 134217720},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("tailcall"), "rt_alloc_big", alSym("nlimbs"), alSym("sign")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("shl"), alSym("nlimbs"), 2}, 31}, -8},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("p"), alSym("totb")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("u>="), alSym("end"), alSym("p")},
							[]any{alSym("u<="), alSym("end"), []any{alSym("hl-get")}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
							[]any{alSym("hp-set"), alSym("end")},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("pp"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 48},
							},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("sign")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("nlimbs")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 6}}},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1n_alloc_big_raw_slow",
						alSym("totb"),
						alSym("nlimbs"),
						alSym("sign"),
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_alloc_big_raw_slow",
				[]any{
					[]any{alSym("totb"), alSym("i64")},
					[]any{alSym("nlimbs"), alSym("i64")},
					[]any{alSym("sign"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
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
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 48},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("sign")},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("nlimbs")},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 6}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_big_norm",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
						[]any{alSym("ret"), alSym("x")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 6}},
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
							},
							[]any{
								alSym("limbs_p"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 24}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("top"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												alSym("limbs_p"),
												[]any{alSym("*"), []any{alSym("-"), alSym("n"), 1}, 4},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("top"), 0},
									[]any{alSym("break")},
									[]any{alSym("set!"), alSym("n"), []any{alSym("-"), alSym("n"), 1}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("n"), 0},
							[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16, alSym("n")},
						[]any{alSym("if"), []any{alSym(">"), alSym("n"), 2}, []any{alSym("ret"), alSym("x")}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("u"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("limbs_p"), 0}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("n"), 2},
								[]any{
									alSym("set!"),
									alSym("u"),
									[]any{
										alSym("or"),
										alSym("u"),
										[]any{
											alSym("shl"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("limbs_p"), 4}},
											32,
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("sign"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("sign"), 0},
									[]any{
										alSym("if"),
										[]any{alSym("u<="), alSym("u"), 1152921504606846975},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("u"), 3}}},
										[]any{alSym("ret"), alSym("x")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u<="), alSym("u"), 1152921504606846976},
										[]any{
											alSym("ret"),
											[]any{alSym("i64->val"), []any{alSym("shl"), []any{alSym("-"), 0, alSym("u")}, 3}},
										},
										[]any{alSym("ret"), alSym("x")},
									},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_to_big",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 6}, []any{alSym("ret"), alSym("x")}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("tg"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_num"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("v"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}},
							[]any{alSym("sign"), alSym("i64"), []any{alSym("if"), []any{alSym("<"), alSym("v"), 0}, -1, 1}},
							[]any{
								alSym("u"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("v"), 0},
									[]any{alSym("-"), 0, alSym("v")},
									alSym("v"),
								},
							},
							[]any{alSym("hi"), alSym("i64"), []any{alSym("shr"), alSym("u"), 32}},
							[]any{alSym("nl"), alSym("i64"), []any{alSym("if"), []any{alSym("=="), alSym("hi"), 0}, 1, 2}},
							[]any{
								alSym("b"),
								alSym("val"),
								[]any{alSym("call"), "rt_alloc_big", alSym("nl"), alSym("sign")},
							},
							[]any{alSym("bo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 6}},
							[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bo"), 24}}},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("lp"),
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("u")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("nl"), 2},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("lp"),
								4,
								[]any{alSym("trunc"), alSym("i32"), alSym("hi")},
							},
						},
						[]any{alSym("ret"), alSym("b")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_u64_to_val",
				[]any{[]any{alSym("x"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("x"), 1152921504606846975},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("x"), 3}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("b"), alSym("val"), []any{alSym("call"), "rt_alloc_big", 2, 1}},
						[]any{alSym("bo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 6}},
						[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bo"), 24}}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("lp"),
						0,
						[]any{alSym("trunc"), alSym("i32"), alSym("x")},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("lp"),
						4,
						[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("x"), 32}},
					},
					[]any{alSym("ret"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_i64_to_val",
				[]any{[]any{alSym("x"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("x"), -1152921504606846976},
						[]any{alSym("<="), alSym("x"), 1152921504606846975},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("x"), 3}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("x"), 1152921504606846975},
					[]any{alSym("tailcall"), "rt_u64_to_val", alSym("x")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("u"), alSym("i64"), []any{alSym("-"), 0, alSym("x")}},
						[]any{alSym("b"), alSym("val"), []any{alSym("call"), "rt_alloc_big", 2, -1}},
						[]any{alSym("bo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 6}},
						[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bo"), 24}}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("lp"),
						0,
						[]any{alSym("trunc"), alSym("i32"), alSym("u")},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("lp"),
						4,
						[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("u"), 32}},
					},
					[]any{alSym("ret"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_val_to_i64",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("tailcall"), "rt_val_to_i64_checked", alSym("x"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_val_to_raw_i64",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("tailcall"), "rt_val_to_i64_checked", alSym("x"), 1},
			},
			[]any{
				alSym("routine"),
				"rt_val_to_i64_overflow",
				[]any{[]any{alSym("raw"), alSym("i64")}},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("if"), []any{alSym("=="), alSym("raw"), 0}, []any{alSym("tailcall"), "rt_prim_oob"}},
				[]any{alSym("tailcall"), "rt_err_i64raw_ovf"},
			},
			[]any{
				alSym("routine"),
				"rt_val_to_i64_checked",
				[]any{[]any{alSym("x"), alSym("val")}, []any{alSym("raw"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 0},
						[]any{alSym("ret"), []any{alSym("sar"), alSym("w"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("tg"), 6},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 6}},
							[]any{
								alSym("nl"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("nl"), 2},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_val_to_i64_overflow", alSym("raw")},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("u"), alSym("i64"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("nl"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 24}}}},
									[]any{
										alSym("set!"),
										alSym("u"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("lp"), 0}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("nl"), 2},
										[]any{
											alSym("set!"),
											alSym("u"),
											[]any{
												alSym("or"),
												alSym("u"),
												[]any{
													alSym("shl"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("lp"), 4}},
													32,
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
										alSym("sign"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("sign"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("u>="), alSym("u"), -9223372036854775808},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_val_to_i64_overflow", alSym("raw")},
												[]any{alSym("ret"), 0},
											},
										},
										[]any{alSym("ret"), alSym("u")},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("u>"), alSym("u"), -9223372036854775808},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_val_to_i64_overflow", alSym("raw")},
												[]any{alSym("ret"), 0},
											},
										},
										[]any{alSym("ret"), []any{alSym("-"), 0, alSym("u")}},
									},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_big_cmp_abs",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("pa"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 6}},
						},
						[]any{
							alSym("pb"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 6}},
						},
						[]any{alSym("na"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pa"), 16}},
						[]any{alSym("nb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pb"), 16}},
					},
					[]any{alSym("if"), []any{alSym("u<"), alSym("na"), alSym("nb")}, []any{alSym("ret"), -1}},
					[]any{alSym("if"), []any{alSym("u>"), alSym("na"), alSym("nb")}, []any{alSym("ret"), 1}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), alSym("na")}},
						[]any{
							alSym("while"),
							[]any{alSym(">="), alSym("i"), 2},
							[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 2}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("va"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), alSym("pa"), alSym("i"), 4, 24},
									},
									[]any{
										alSym("vb"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), alSym("pb"), alSym("i"), 4, 24},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("va"), alSym("vb")},
									[]any{alSym("ret"), []any{alSym("select"), []any{alSym("u<"), alSym("va"), alSym("vb")}, -1, 1}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("i"), 1},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("va"), alSym("i32"), []any{alSym("load"), alSym("i32"), alSym("pa"), 24}},
									[]any{alSym("vb"), alSym("i32"), []any{alSym("load"), alSym("i32"), alSym("pb"), 24}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("va"), alSym("vb")},
									[]any{alSym("ret"), []any{alSym("select"), []any{alSym("u<"), alSym("va"), alSym("vb")}, -1, 1}},
								},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_big_add_abs",
				[]any{
					[]any{alSym("a"), alSym("val")},
					[]any{alSym("b"), alSym("val")},
					[]any{alSym("sign"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 6}},
								16,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 6}},
								16,
							},
						},
						[]any{alSym("a_long"), alSym("b1"), []any{alSym("u>="), alSym("na"), alSym("nb")}},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("select"), alSym("a_long"), alSym("na"), alSym("nb")},
						},
						[]any{
							alSym("k"),
							alSym("i64"),
							[]any{alSym("select"), alSym("a_long"), alSym("nb"), alSym("na")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1n_sb_charge", []any{alSym("+"), alSym("n"), 2}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{alSym("call"), "rt_w1n_alloc_big_raw", []any{alSym("+"), alSym("n"), 1}, alSym("sign")},
							},
							[]any{
								alSym("la"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 18}},
							},
							[]any{
								alSym("lb"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 18}},
							},
							[]any{
								alSym("lo"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 18}},
							},
							[]any{alSym("i"), alSym("i64"), 0},
							[]any{alSym("carry"), alSym("i64"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("kp"), alSym("i64"), []any{alSym("shr"), alSym("k"), 1}},
								[]any{alSym("j"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("j"), alSym("kp")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("x"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), alSym("la"), alSym("j"), 8, 0},
										},
										[]any{
											alSym("y"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), alSym("lb"), alSym("j"), 8, 0},
										},
										[]any{
											true,
											alSym("i64"),
											[]any{alSym("+"), []any{alSym("+"), alSym("x"), alSym("y")}, alSym("carry")},
										},
									},
									[]any{alSym("storex"), alSym("i64"), alSym("lo"), alSym("j"), 8, 0, true},
									[]any{
										alSym("set!"),
										alSym("carry"),
										[]any{
											alSym("shr"),
											[]any{
												alSym("or"),
												[]any{alSym("and"), alSym("x"), alSym("y")},
												[]any{alSym("and"), []any{alSym("or"), alSym("x"), alSym("y")}, []any{alSym("xor"), true, -1}},
											},
											63,
										},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("shl"), alSym("kp"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("i"), alSym("k")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("s"),
										alSym("i64"),
										[]any{
											alSym("+"),
											[]any{
												alSym("+"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), alSym("la"), alSym("i"), 4, 0},
												},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), alSym("lb"), alSym("i"), 4, 0},
												},
											},
											alSym("carry"),
										},
									},
								},
								[]any{
									alSym("storex"),
									alSym("i32"),
									alSym("lo"),
									alSym("i"),
									4,
									0,
									[]any{alSym("trunc"), alSym("i32"), alSym("s")},
								},
								[]any{alSym("set!"), alSym("carry"), []any{alSym("shr"), alSym("s"), 32}},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rest"),
									alSym("ptr"),
									[]any{alSym("if"), alSym("a_long"), alSym("la"), alSym("lb")},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rp"),
										alSym("ptr"),
										[]any{alSym("ptr+"), alSym("rest"), []any{alSym("shl"), alSym("i"), 2}},
									},
									[]any{
										alSym("op"),
										alSym("ptr"),
										[]any{alSym("ptr+"), alSym("lo"), []any{alSym("shl"), alSym("i"), 2}},
									},
									[]any{
										alSym("rn"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("-"), alSym("n"), alSym("i")}, 1},
									},
									[]any{alSym("j"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("j"), alSym("rn")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("x"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i64"), alSym("rp"), alSym("j"), 8, 0},
											},
											[]any{true, alSym("i64"), []any{alSym("+"), alSym("x"), alSym("carry")}},
										},
										[]any{alSym("storex"), alSym("i64"), alSym("op"), alSym("j"), 8, 0, true},
										[]any{
											alSym("set!"),
											alSym("carry"),
											[]any{alSym("shr"), []any{alSym("and"), alSym("x"), []any{alSym("xor"), true, -1}}, 63},
										},
										[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
									},
								},
								[]any{
									alSym("set!"),
									alSym("i"),
									[]any{alSym("+"), alSym("i"), []any{alSym("shl"), alSym("rn"), 1}},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("i"), alSym("n")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("s"),
											alSym("i64"),
											[]any{
												alSym("+"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), alSym("rest"), alSym("i"), 4, 0},
												},
												alSym("carry"),
											},
										},
									},
									[]any{
										alSym("storex"),
										alSym("i32"),
										alSym("lo"),
										alSym("i"),
										4,
										0,
										[]any{alSym("trunc"), alSym("i32"), alSym("s")},
									},
									[]any{alSym("set!"), alSym("carry"), []any{alSym("shr"), alSym("s"), 32}},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("lo"),
							alSym("n"),
							4,
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("carry")},
						},
						[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_big_sub_abs",
				[]any{
					[]any{alSym("a"), alSym("val")},
					[]any{alSym("b"), alSym("val")},
					[]any{alSym("sign"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 6}},
								16,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1n_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{alSym("call"), "rt_w1n_alloc_big_raw", alSym("na"), alSym("sign")},
							},
							[]any{
								alSym("nb"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 6}},
									16,
								},
							},
							[]any{
								alSym("la"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 18}},
							},
							[]any{
								alSym("lb"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 18}},
							},
							[]any{
								alSym("lo"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 18}},
							},
							[]any{alSym("i"), alSym("i64"), 0},
							[]any{alSym("borrow"), alSym("i64"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("kp"), alSym("i64"), []any{alSym("shr"), alSym("nb"), 1}},
								[]any{alSym("j"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("j"), alSym("kp")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("x"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), alSym("la"), alSym("j"), 8, 0},
										},
										[]any{
											alSym("y"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), alSym("lb"), alSym("j"), 8, 0},
										},
										[]any{
											true,
											alSym("i64"),
											[]any{alSym("-"), []any{alSym("-"), alSym("x"), alSym("y")}, alSym("borrow")},
										},
									},
									[]any{alSym("storex"), alSym("i64"), alSym("lo"), alSym("j"), 8, 0, true},
									[]any{
										alSym("set!"),
										alSym("borrow"),
										[]any{
											alSym("shr"),
											[]any{
												alSym("or"),
												[]any{alSym("and"), []any{alSym("xor"), alSym("x"), -1}, alSym("y")},
												[]any{alSym("and"), []any{alSym("xor"), []any{alSym("xor"), alSym("x"), alSym("y")}, -1}, true},
											},
											63,
										},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("shl"), alSym("kp"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("i"), alSym("nb")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("d"),
										alSym("i64"),
										[]any{
											alSym("-"),
											[]any{
												alSym("-"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), alSym("la"), alSym("i"), 4, 0},
												},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), alSym("lb"), alSym("i"), 4, 0},
												},
											},
											alSym("borrow"),
										},
									},
								},
								[]any{
									alSym("storex"),
									alSym("i32"),
									alSym("lo"),
									alSym("i"),
									4,
									0,
									[]any{alSym("trunc"), alSym("i32"), alSym("d")},
								},
								[]any{alSym("set!"), alSym("borrow"), []any{alSym("shr"), alSym("d"), 63}},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rp"),
									alSym("ptr"),
									[]any{alSym("ptr+"), alSym("la"), []any{alSym("shl"), alSym("i"), 2}},
								},
								[]any{
									alSym("op"),
									alSym("ptr"),
									[]any{alSym("ptr+"), alSym("lo"), []any{alSym("shl"), alSym("i"), 2}},
								},
								[]any{
									alSym("rn"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("-"), alSym("na"), alSym("i")}, 1},
								},
								[]any{alSym("j"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("j"), alSym("rn")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("x"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), alSym("rp"), alSym("j"), 8, 0},
										},
										[]any{true, alSym("i64"), []any{alSym("-"), alSym("x"), alSym("borrow")}},
									},
									[]any{alSym("storex"), alSym("i64"), alSym("op"), alSym("j"), 8, 0, true},
									[]any{
										alSym("set!"),
										alSym("borrow"),
										[]any{alSym("shr"), []any{alSym("and"), []any{alSym("xor"), alSym("x"), -1}, true}, 63},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								},
							},
							[]any{
								alSym("set!"),
								alSym("i"),
								[]any{alSym("+"), alSym("i"), []any{alSym("shl"), alSym("rn"), 1}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("i"), alSym("na")},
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
												[]any{alSym("loadx"), alSym("i32"), alSym("la"), alSym("i"), 4, 0},
											},
											alSym("borrow"),
										},
									},
								},
								[]any{
									alSym("storex"),
									alSym("i32"),
									alSym("lo"),
									alSym("i"),
									4,
									0,
									[]any{alSym("trunc"), alSym("i32"), alSym("d")},
								},
								[]any{alSym("set!"), alSym("borrow"), []any{alSym("shr"), alSym("d"), 63}},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_neg",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("d"), alSym("i64")}, []any{alSym("ov"), alSym("b1")}},
							[]any{alSym("sub-ovf"), 0, alSym("w")},
							[]any{
								alSym("if"),
								[]any{alSym("not"), alSym("ov")},
								[]any{alSym("ret"), []any{alSym("i64->val"), alSym("d")}},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("bx"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("x")}},
							[]any{alSym("ob0"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bx")}, 6}},
							[]any{
								alSym("nl"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob0")}, 16},
							},
							[]any{
								alSym("sg"),
								alSym("i64"),
								[]any{
									alSym("-"),
									0,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob0")}, 8},
								},
							},
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{alSym("call"), "rt_alloc_big", alSym("nl"), alSym("sg")},
							},
							[]any{
								alSym("lb"),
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
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("i"), alSym("nl")},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("lo"),
								[]any{alSym("*"), alSym("i"), 4},
								[]any{alSym("load"), alSym("i32"), alSym("lb"), []any{alSym("*"), alSym("i"), 4}},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_f64_both",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							216,
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							216,
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("ret"), 1},
				},
			},
			[]any{
				alSym("routine"),
				"rt_add2",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("s"), alSym("i64")}, []any{alSym("ov"), alSym("b1")}},
							[]any{alSym("add-ovf"), alSym("wa"), alSym("wb")},
							[]any{
								alSym("if"),
								[]any{alSym("not"), alSym("ov")},
								[]any{alSym("ret"), []any{alSym("i64->val"), alSym("s")}},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_add_slow", alSym("a"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_add_slow",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("val->i64"), alSym("a")}, []any{alSym("val->i64"), alSym("b")}},
								7,
							},
							0,
						},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{
						alSym("tailcall"),
						"rt_i64_to_val",
						[]any{
							alSym("+"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("a")}, 3},
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("b")}, 3},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_w1n_add_gen", alSym("a"), alSym("b")},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_add_gen",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("call"), "rt_f64_both", alSym("a"), alSym("b")}, 1},
					[]any{alSym("tailcall"), "rt_b_f64_add", alSym("a"), alSym("b")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ba"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("a")}},
						[]any{alSym("bb"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("b")}},
						[]any{
							alSym("sa"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ba")}, 6}},
								8,
							},
						},
						[]any{
							alSym("sb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bb")}, 6}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sa"), alSym("sb")},
						[]any{alSym("tailcall"), "rt_big_add_abs", alSym("ba"), alSym("bb"), alSym("sa")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), []any{alSym("call"), "rt_big_cmp_abs", alSym("ba"), alSym("bb")}, 0},
						[]any{alSym("tailcall"), "rt_big_sub_abs", alSym("bb"), alSym("ba"), alSym("sb")},
						[]any{alSym("tailcall"), "rt_big_sub_abs", alSym("ba"), alSym("bb"), alSym("sa")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_sub2",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("d"), alSym("i64")}, []any{alSym("ov"), alSym("b1")}},
							[]any{alSym("sub-ovf"), alSym("wa"), alSym("wb")},
							[]any{
								alSym("if"),
								[]any{alSym("not"), alSym("ov")},
								[]any{alSym("ret"), []any{alSym("i64->val"), alSym("d")}},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_sub_slow", alSym("a"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_sub_slow",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("val->i64"), alSym("a")}, []any{alSym("val->i64"), alSym("b")}},
								7,
							},
							0,
						},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{
						alSym("tailcall"),
						"rt_i64_to_val",
						[]any{
							alSym("-"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("a")}, 3},
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("b")}, 3},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_w1n_sub_gen", alSym("a"), alSym("b")},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_sub_gen",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("call"), "rt_f64_both", alSym("a"), alSym("b")}, 1},
					[]any{alSym("tailcall"), "rt_b_f64_sub", alSym("a"), alSym("b")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("rhs"), alSym("val"), []any{alSym("call"), "rt_neg", alSym("b")}},
							[]any{alSym("ba"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("a")}},
							[]any{alSym("bb"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("rhs")}},
							[]any{
								alSym("sb"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bb")}, 6}},
									8,
								},
							},
						},
						[]any{alSym("tailcall"), "rt_w1n_add_big_signed", alSym("ba"), alSym("bb"), alSym("sb")},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("bb"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("b")}},
						[]any{alSym("ba"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("a")}},
						[]any{
							alSym("bsign"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bb")}, 6}},
								8,
							},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1n_add_big_signed",
						alSym("ba"),
						alSym("bb"),
						[]any{
							alSym("select"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("b")}, 0},
							alSym("bsign"),
							[]any{alSym("-"), 0, alSym("bsign")},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_add_big_signed",
				[]any{
					[]any{alSym("ba"), alSym("val")},
					[]any{alSym("bb"), alSym("val")},
					[]any{alSym("sb"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sa"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ba")}, 6}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sa"), alSym("sb")},
						[]any{alSym("tailcall"), "rt_big_add_abs", alSym("ba"), alSym("bb"), alSym("sa")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), []any{alSym("call"), "rt_big_cmp_abs", alSym("ba"), alSym("bb")}, 0},
						[]any{alSym("tailcall"), "rt_big_sub_abs", alSym("bb"), alSym("ba"), alSym("sb")},
					},
					[]any{alSym("tailcall"), "rt_big_sub_abs", alSym("ba"), alSym("bb"), alSym("sa")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_mul2",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("ov"), alSym("b1")}},
							[]any{alSym("mul-ovf"), []any{alSym("sar"), alSym("wa"), 3}, alSym("wb")},
							[]any{
								alSym("if"),
								[]any{alSym("not"), alSym("ov")},
								[]any{alSym("ret"), []any{alSym("i64->val"), alSym("p")}},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_mul_slow", alSym("a"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_mul_slow",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
							[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
							[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}},
							[]any{alSym("tb"), alSym("i64"), []any{alSym("and"), alSym("wb"), 7}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("or"), alSym("ta"), alSym("tb")}, 0},
							[]any{
								alSym("tailcall"),
								"rt_w1n_mul_fix",
								[]any{alSym("sar"), alSym("wa"), 3},
								[]any{alSym("sar"), alSym("wb"), 3},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("=="), alSym("ta"), 6}, []any{alSym("=="), alSym("tb"), 0}},
							[]any{alSym("tailcall"), "rt_w1n_mul_big_fix", alSym("a"), []any{alSym("sar"), alSym("wb"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("=="), alSym("ta"), 0}, []any{alSym("=="), alSym("tb"), 6}},
							[]any{alSym("tailcall"), "rt_w1n_mul_big_fix", alSym("b"), []any{alSym("sar"), alSym("wa"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("=="), alSym("ta"), 6}, []any{alSym("=="), alSym("tb"), 6}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("na"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 6}},
											16,
										},
									},
									[]any{
										alSym("nb"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 6}},
											16,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("u<="), alSym("na"), 4},
										[]any{alSym("u<="), alSym("nb"), 4},
										[]any{alSym("or"), []any{alSym("u>"), alSym("na"), 2}, []any{alSym("u>"), alSym("nb"), 2}},
									},
									[]any{
										alSym("tailcall"),
										"rt_w1n_mul_big_small",
										alSym("a"),
										alSym("b"),
										alSym("na"),
										alSym("nb"),
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("or"), []any{alSym("u>"), alSym("na"), 2}, []any{alSym("u>"), alSym("nb"), 2}},
										[]any{alSym("u<="), []any{alSym("+"), alSym("na"), alSym("nb")}, 134217700},
									},
									[]any{alSym("tailcall"), "rt_w1n_mul_big64", alSym("a"), alSym("b")},
								},
							},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_w1n_mul_gen", alSym("a"), alSym("b")},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_mul_gen",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("call"), "rt_f64_both", alSym("a"), alSym("b")}, 1},
					[]any{alSym("tailcall"), "rt_b_f64_mul", alSym("a"), alSym("b")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ba"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("a")}},
						[]any{alSym("bb"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("b")}},
						[]any{alSym("oa0"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ba")}, 6}},
						[]any{alSym("ob0"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bb")}, 6}},
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa0")}, 16},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob0")}, 16},
						},
						[]any{
							alSym("sa"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa0")}, 8},
						},
						[]any{
							alSym("sb"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob0")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1n_sb_charge",
							[]any{alSym("+"), []any{alSym("*"), alSym("na"), alSym("nb")}, 1},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_alloc_big",
									[]any{alSym("+"), alSym("na"), alSym("nb")},
									[]any{alSym("*"), alSym("sa"), alSym("sb")},
								},
							},
							[]any{
								alSym("pa"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ba")}, 6}},
							},
							[]any{
								alSym("pb"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bb")}, 6}},
							},
							[]any{
								alSym("po"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 6}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("<="), alSym("na"), 2},
								[]any{alSym("<="), alSym("nb"), 2},
								[]any{alSym(">="), []any{alSym("+"), alSym("na"), alSym("nb")}, 2},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("x"),
										alSym("i64"),
										[]any{alSym("call"), "rt_w1n_big_u64", alSym("pa"), alSym("na")},
									},
									[]any{
										alSym("y"),
										alSym("i64"),
										[]any{alSym("call"), "rt_w1n_big_u64", alSym("pb"), alSym("nb")},
									},
									[]any{alSym("lo"), alSym("i64"), []any{alSym("*"), alSym("x"), alSym("y")}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("po"), 24, alSym("lo")},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("+"), alSym("na"), alSym("nb")}, 4},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("po"),
										32,
										[]any{alSym("umulh"), alSym("x"), alSym("y")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("+"), alSym("na"), alSym("nb")}, 3},
										[]any{
											alSym("store"),
											alSym("i32"),
											alSym("po"),
											32,
											[]any{alSym("trunc"), alSym("i32"), []any{alSym("umulh"), alSym("x"), alSym("y")}},
										},
									},
								},
								[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("i"), alSym("na")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ai"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("pa"), alSym("i"), 4, 24},
											},
										},
										[]any{
											alSym("loi"),
											alSym("ptr"),
											[]any{alSym("ptr+"), alSym("po"), []any{alSym("+"), []any{alSym("shl"), alSym("i"), 2}, 24}},
										},
										[]any{alSym("j"), alSym("i64"), 0},
										[]any{alSym("carry"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("u<"), alSym("j"), alSym("nb")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("bj"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("loadx"), alSym("i32"), alSym("pb"), alSym("j"), 4, 24},
													},
												},
												[]any{
													alSym("cur"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("loadx"), alSym("i32"), alSym("loi"), alSym("j"), 4, 0},
													},
												},
												[]any{
													alSym("prod"),
													alSym("i64"),
													[]any{
														alSym("+"),
														[]any{alSym("+"), []any{alSym("*"), alSym("ai"), alSym("bj")}, alSym("cur")},
														alSym("carry"),
													},
												},
											},
											[]any{
												alSym("storex"),
												alSym("i32"),
												alSym("loi"),
												alSym("j"),
												4,
												0,
												[]any{alSym("trunc"), alSym("i32"), alSym("prod")},
											},
											[]any{alSym("set!"), alSym("carry"), []any{alSym("shr"), alSym("prod"), 32}},
											[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
										},
									},
									[]any{
										alSym("storex"),
										alSym("i32"),
										alSym("loi"),
										alSym("j"),
										4,
										0,
										[]any{alSym("trunc"), alSym("i32"), alSym("carry")},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_mul_fix",
				[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("sign"),
							alSym("i64"),
							[]any{alSym("select"), []any{alSym("<"), []any{alSym("xor"), alSym("x"), alSym("y")}, 0}, -1, 1},
						},
						[]any{
							alSym("ux"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{alSym("<"), alSym("x"), 0},
								[]any{alSym("-"), 0, alSym("x")},
								alSym("x"),
							},
						},
						[]any{
							alSym("uy"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{alSym("<"), alSym("y"), 0},
								[]any{alSym("-"), 0, alSym("y")},
								alSym("y"),
							},
						},
						[]any{alSym("lo"), alSym("i64"), []any{alSym("*"), alSym("ux"), alSym("uy")}},
						[]any{alSym("hi"), alSym("i64"), []any{alSym("umulh"), alSym("ux"), alSym("uy")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("hi"), 0},
						[]any{alSym("tailcall"), "rt_w1n_signed_u64", alSym("lo"), alSym("sign")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("nl"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("hi"), 4294967296}, 3, 4},
							},
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{alSym("call"), "rt_alloc_big", alSym("nl"), alSym("sign")},
							},
							[]any{
								alSym("po"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 6}},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("po"), 24, alSym("lo")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("nl"), 3},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("po"),
								32,
								[]any{alSym("trunc"), alSym("i32"), alSym("hi")},
							},
							[]any{alSym("store"), alSym("i64"), alSym("po"), 32, alSym("hi")},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_mul_big_fix",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("y"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("y"), 0},
					[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("oa"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 6}},
						},
						[]any{alSym("na"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 16}},
						[]any{alSym("sa"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
						[]any{
							alSym("u"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{alSym("<"), alSym("y"), 0},
								[]any{alSym("-"), 0, alSym("y")},
								alSym("y"),
							},
						},
						[]any{alSym("np"), alSym("i64"), []any{alSym("shr"), alSym("na"), 1}},
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_w1n_alloc_big_raw",
								[]any{alSym("+"), alSym("na"), 3},
								[]any{
									alSym("select"),
									[]any{alSym("<"), alSym("y"), 0},
									[]any{alSym("-"), 0, alSym("sa")},
									alSym("sa"),
								},
							},
						},
						[]any{
							alSym("la"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 18}},
						},
						[]any{
							alSym("lo"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 18}},
						},
						[]any{alSym("j"), alSym("i64"), 0},
						[]any{alSym("carry"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("j"), alSym("np")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("x"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i64"), alSym("la"), alSym("j"), 8, 0},
								},
								[]any{alSym("pl"), alSym("i64"), []any{alSym("*"), alSym("x"), alSym("u")}},
								[]any{alSym("ph"), alSym("i64"), []any{alSym("umulh"), alSym("x"), alSym("u")}},
								[]any{true, alSym("i64"), []any{alSym("+"), alSym("pl"), alSym("carry")}},
							},
							[]any{alSym("storex"), alSym("i64"), alSym("lo"), alSym("j"), 8, 0, true},
							[]any{
								alSym("set!"),
								alSym("carry"),
								[]any{
									alSym("+"),
									alSym("ph"),
									[]any{alSym("select"), []any{alSym("u<"), true, alSym("pl")}, 1, 0},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("na"), 1}, 0},
						[]any{
							alSym("progn"),
							[]any{alSym("storex"), alSym("i64"), alSym("lo"), alSym("np"), 8, 0, alSym("carry")},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("lo"),
								[]any{alSym("+"), alSym("na"), 2},
								4,
								0,
								[]any{alSym("trunc"), alSym("i32"), 0},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("x"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("la"), []any{alSym("-"), alSym("na"), 1}, 4, 0},
									},
								},
								[]any{alSym("pl"), alSym("i64"), []any{alSym("*"), alSym("x"), alSym("u")}},
								[]any{alSym("ph"), alSym("i64"), []any{alSym("umulh"), alSym("x"), alSym("u")}},
								[]any{true, alSym("i64"), []any{alSym("+"), alSym("pl"), alSym("carry")}},
							},
							[]any{alSym("storex"), alSym("i64"), alSym("lo"), alSym("np"), 8, 0, true},
							[]any{
								alSym("storex"),
								alSym("i64"),
								alSym("lo"),
								[]any{alSym("+"), alSym("na"), 1},
								4,
								0,
								[]any{
									alSym("+"),
									alSym("ph"),
									[]any{alSym("select"), []any{alSym("u<"), true, alSym("pl")}, 1, 0},
								},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_mul_big_small",
				[]any{
					[]any{alSym("a"), alSym("val")},
					[]any{alSym("b"), alSym("val")},
					[]any{alSym("na"), alSym("i64")},
					[]any{alSym("nb"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("nw"),
							alSym("i64"),
							[]any{alSym("shr"), []any{alSym("+"), []any{alSym("+"), alSym("na"), alSym("nb")}, 1}, 1},
						},
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_w1n_alloc_big_raw",
								[]any{alSym("shl"), alSym("nw"), 1},
								[]any{
									alSym("*"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 6}},
										8,
									},
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 6}},
										8,
									},
								},
							},
						},
						[]any{
							alSym("la"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 18}},
						},
						[]any{
							alSym("lb"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 18}},
						},
						[]any{
							alSym("lo"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 18}},
						},
						[]any{alSym("x0"), alSym("i64"), 0},
						[]any{alSym("x1"), alSym("i64"), 0},
						[]any{alSym("y0"), alSym("i64"), 0},
						[]any{alSym("y1"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("na"), 1},
						[]any{
							alSym("set!"),
							alSym("x0"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("la"), 0}},
						},
						[]any{alSym("set!"), alSym("x0"), []any{alSym("load"), alSym("i64"), alSym("la"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("na"), 3},
						[]any{
							alSym("set!"),
							alSym("x1"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("la"), 8}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("na"), 4},
						[]any{alSym("set!"), alSym("x1"), []any{alSym("load"), alSym("i64"), alSym("la"), 8}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("nb"), 1},
						[]any{
							alSym("set!"),
							alSym("y0"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("lb"), 0}},
						},
						[]any{alSym("set!"), alSym("y0"), []any{alSym("load"), alSym("i64"), alSym("lb"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("nb"), 3},
						[]any{
							alSym("set!"),
							alSym("y1"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("lb"), 8}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("nb"), 4},
						[]any{alSym("set!"), alSym("y1"), []any{alSym("load"), alSym("i64"), alSym("lb"), 8}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p00l"), alSym("i64"), []any{alSym("*"), alSym("x0"), alSym("y0")}},
							[]any{alSym("p00h"), alSym("i64"), []any{alSym("umulh"), alSym("x0"), alSym("y0")}},
							[]any{alSym("p01l"), alSym("i64"), []any{alSym("*"), alSym("x0"), alSym("y1")}},
							[]any{alSym("p01h"), alSym("i64"), []any{alSym("umulh"), alSym("x0"), alSym("y1")}},
							[]any{alSym("p10l"), alSym("i64"), []any{alSym("*"), alSym("x1"), alSym("y0")}},
							[]any{alSym("p10h"), alSym("i64"), []any{alSym("umulh"), alSym("x1"), alSym("y0")}},
							[]any{alSym("p11l"), alSym("i64"), []any{alSym("*"), alSym("x1"), alSym("y1")}},
							[]any{alSym("p11h"), alSym("i64"), []any{alSym("umulh"), alSym("x1"), alSym("y1")}},
							[]any{alSym("t1"), alSym("i64"), []any{alSym("+"), alSym("p00h"), alSym("p01l")}},
							[]any{alSym("r1"), alSym("i64"), []any{alSym("+"), alSym("t1"), alSym("p10l")}},
							[]any{
								alSym("c1"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("select"), []any{alSym("u<"), alSym("t1"), alSym("p00h")}, 1, 0},
									[]any{alSym("select"), []any{alSym("u<"), alSym("r1"), alSym("t1")}, 1, 0},
								},
							},
							[]any{alSym("t2"), alSym("i64"), []any{alSym("+"), alSym("p01h"), alSym("p10h")}},
							[]any{alSym("t3"), alSym("i64"), []any{alSym("+"), alSym("t2"), alSym("c1")}},
							[]any{alSym("r2"), alSym("i64"), []any{alSym("+"), alSym("t3"), alSym("p11l")}},
							[]any{
								alSym("r3"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("p11h"),
									[]any{
										alSym("+"),
										[]any{alSym("select"), []any{alSym("u<"), alSym("t2"), alSym("p01h")}, 1, 0},
										[]any{
											alSym("+"),
											[]any{alSym("select"), []any{alSym("u<"), alSym("t3"), alSym("t2")}, 1, 0},
											[]any{alSym("select"), []any{alSym("u<"), alSym("r2"), alSym("t3")}, 1, 0},
										},
									},
								},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("lo"), 0, alSym("p00l")},
						[]any{alSym("store"), alSym("i64"), alSym("lo"), 8, alSym("r1")},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("nw"), 2},
							[]any{alSym("store"), alSym("i64"), alSym("lo"), 16, alSym("r2")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("nw"), 3},
							[]any{alSym("store"), alSym("i64"), alSym("lo"), 24, alSym("r3")},
						},
						[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_mul_big64",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("oa"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 6}},
						},
						[]any{
							alSym("ob"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 6}},
						},
						[]any{alSym("na"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 16}},
						[]any{alSym("nb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 16}},
						[]any{alSym("pa_n"), alSym("i64"), []any{alSym("shr"), []any{alSym("+"), alSym("na"), 1}, 1}},
						[]any{alSym("pb_n"), alSym("i64"), []any{alSym("shr"), []any{alSym("+"), alSym("nb"), 1}, 1}},
						[]any{alSym("bf"), alSym("i64"), []any{alSym("shr"), alSym("nb"), 1}},
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_alloc_big",
								[]any{alSym("shl"), []any{alSym("+"), alSym("pa_n"), alSym("pb_n")}, 1},
								[]any{
									alSym("*"),
									[]any{alSym("load"), alSym("i64"), alSym("oa"), 8},
									[]any{alSym("load"), alSym("i64"), alSym("ob"), 8},
								},
							},
						},
						[]any{
							alSym("la"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 18}},
						},
						[]any{
							alSym("lb"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 18}},
						},
						[]any{
							alSym("lo"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 18}},
						},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("i"), alSym("pa_n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("x"),
									alSym("i64"),
									[]any{
										alSym("select"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), []any{alSym("+"), alSym("i"), 1}, alSym("pa_n")},
											[]any{alSym("!="), []any{alSym("and"), alSym("na"), 1}, 0},
										},
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("la"), []any{alSym("-"), alSym("na"), 1}, 4, 0},
										},
										[]any{alSym("loadx"), alSym("i64"), alSym("la"), alSym("i"), 8, 0},
									},
								},
								[]any{
									alSym("row"),
									alSym("ptr"),
									[]any{alSym("ptr+"), alSym("lo"), []any{alSym("shl"), alSym("i"), 3}},
								},
								[]any{alSym("j"), alSym("i64"), 0},
								[]any{alSym("carry"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("j"), alSym("bf")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("y"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), alSym("lb"), alSym("j"), 8, 0},
										},
										[]any{alSym("pl"), alSym("i64"), []any{alSym("*"), alSym("x"), alSym("y")}},
										[]any{alSym("ph"), alSym("i64"), []any{alSym("umulh"), alSym("x"), alSym("y")}},
										[]any{
											alSym("s1"),
											alSym("i64"),
											[]any{
												alSym("+"),
												alSym("pl"),
												[]any{alSym("loadx"), alSym("i64"), alSym("row"), alSym("j"), 8, 0},
											},
										},
										[]any{alSym("s2"), alSym("i64"), []any{alSym("+"), alSym("s1"), alSym("carry")}},
									},
									[]any{alSym("storex"), alSym("i64"), alSym("row"), alSym("j"), 8, 0, alSym("s2")},
									[]any{
										alSym("set!"),
										alSym("carry"),
										[]any{
											alSym("+"),
											alSym("ph"),
											[]any{
												alSym("+"),
												[]any{alSym("select"), []any{alSym("u<"), alSym("s1"), alSym("pl")}, 1, 0},
												[]any{alSym("select"), []any{alSym("u<"), alSym("s2"), alSym("s1")}, 1, 0},
											},
										},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("nb"), 1}, 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("y"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("lb"), []any{alSym("-"), alSym("nb"), 1}, 4, 0},
											},
										},
										[]any{alSym("pl"), alSym("i64"), []any{alSym("*"), alSym("x"), alSym("y")}},
										[]any{alSym("ph"), alSym("i64"), []any{alSym("umulh"), alSym("x"), alSym("y")}},
										[]any{
											alSym("s1"),
											alSym("i64"),
											[]any{
												alSym("+"),
												alSym("pl"),
												[]any{alSym("loadx"), alSym("i64"), alSym("row"), alSym("j"), 8, 0},
											},
										},
										[]any{alSym("s2"), alSym("i64"), []any{alSym("+"), alSym("s1"), alSym("carry")}},
									},
									[]any{alSym("storex"), alSym("i64"), alSym("row"), alSym("j"), 8, 0, alSym("s2")},
									[]any{
										alSym("set!"),
										alSym("carry"),
										[]any{
											alSym("+"),
											alSym("ph"),
											[]any{
												alSym("+"),
												[]any{alSym("select"), []any{alSym("u<"), alSym("s1"), alSym("pl")}, 1, 0},
												[]any{alSym("select"), []any{alSym("u<"), alSym("s2"), alSym("s1")}, 1, 0},
											},
										},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								},
							},
							[]any{alSym("storex"), alSym("i64"), alSym("row"), alSym("j"), 8, 0, alSym("carry")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_big_u64",
				[]any{[]any{alSym("p"), alSym("ptr")}, []any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 2},
					[]any{alSym("ret"), []any{alSym("load"), alSym("i64"), alSym("p"), 24}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 1},
					[]any{
						alSym("ret"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 24}},
					},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_signed_u64",
				[]any{[]any{alSym("u"), alSym("i64")}, []any{alSym("sign"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("sign"), 0},
					[]any{alSym("tailcall"), "rt_u64_to_val", alSym("u")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("u"), 1152921504606846976},
					[]any{
						alSym("ret"),
						[]any{alSym("i64->val"), []any{alSym("shl"), []any{alSym("-"), 0, alSym("u")}, 3}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_alloc_big", 2, -1}}},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 6}},
						24,
						alSym("u"),
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_divmod_big",
				[]any{
					[]any{alSym("a"), alSym("val")},
					[]any{alSym("b"), alSym("val")},
					[]any{alSym("is_mod"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("is_mod"), 0},
						[]any{alSym("=="), []any{alSym("call"), "rt_f64_both", alSym("a"), alSym("b")}, 1},
					},
					[]any{alSym("tailcall"), "rt_b_f64_div", alSym("a"), alSym("b")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("val->i64"), alSym("b")}, 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), []any{alSym("val->i64"), alSym("a")}, 7}}},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("ta"), 0}, []any{alSym("!="), alSym("ta"), 6}},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_num"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("call-void"), "rt_div_zero"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ba"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("a")}},
						[]any{alSym("bb"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("b")}},
						[]any{alSym("oa0"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ba")}, 6}},
						[]any{alSym("ob0"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bb")}, 6}},
						[]any{
							alSym("sa"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa0")}, 8},
						},
						[]any{
							alSym("sb"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob0")}, 8},
						},
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa0")}, 16},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob0")}, 16},
						},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym(">"), alSym("na"), 1},
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oa0"), 24}},
										[]any{alSym("*"), []any{alSym("-"), alSym("na"), 1}, 4},
									},
								},
								0,
							},
						},
						[]any{alSym("set!"), alSym("na"), []any{alSym("-"), alSym("na"), 1}},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym(">"), alSym("nb"), 1},
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ob0"), 24}},
										[]any{alSym("*"), []any{alSym("-"), alSym("nb"), 1}, 4},
									},
								},
								0,
							},
						},
						[]any{alSym("set!"), alSym("nb"), []any{alSym("-"), alSym("nb"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<="), alSym("nb"), 0},
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("nb"), 1},
								[]any{
									alSym("=="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ob0"), 24}},
											0,
										},
									},
									0,
								},
							},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_div_zero"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("<="), alSym("na"), 2},
							[]any{alSym("<="), alSym("nb"), 2},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("ua"),
									alSym("i64"),
									[]any{alSym("call"), "rt_w1n_big_u64", []any{alSym("i64->ptr"), alSym("oa0")}, alSym("na")},
								},
								[]any{
									alSym("ub"),
									alSym("i64"),
									[]any{alSym("call"), "rt_w1n_big_u64", []any{alSym("i64->ptr"), alSym("ob0")}, alSym("nb")},
								},
								[]any{alSym("q"), alSym("i64"), []any{alSym("udiv"), alSym("ua"), alSym("ub")}},
								[]any{
									alSym("r"),
									alSym("i64"),
									[]any{alSym("-"), alSym("ua"), []any{alSym("*"), alSym("q"), alSym("ub")}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("is_mod"), 0},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sa"), alSym("sb")},
									[]any{alSym("tailcall"), "rt_u64_to_val", alSym("q")},
									[]any{
										alSym("tailcall"),
										"rt_w1n_signed_u64",
										[]any{alSym("+"), alSym("q"), []any{alSym("select"), []any{alSym("!="), alSym("r"), 0}, 1, 0}},
										-1,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("r"), 0},
									[]any{alSym("!="), alSym("sa"), alSym("sb")},
								},
								[]any{alSym("set!"), alSym("r"), []any{alSym("-"), alSym("ub"), alSym("r")}},
							},
							[]any{alSym("tailcall"), "rt_w1n_signed_u64", alSym("r"), alSym("sb")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1n_sb_charge",
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("nb"), 1},
									[]any{alSym("u<"), alSym("na"), alSym("nb")},
								},
								[]any{alSym("+"), alSym("na"), 1},
								[]any{
									alSym("+"),
									[]any{
										alSym("*"),
										[]any{alSym("-"), []any{alSym("+"), alSym("na"), 1}, alSym("nb")},
										alSym("nb"),
									},
									[]any{alSym("+"), alSym("na"), 1},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("q_big"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("is_mod"), 0},
									[]any{alSym("call"), "rt_alloc_big", alSym("na"), 1},
									[]any{alSym("i64->val"), 0},
								},
							},
							[]any{
								alSym("r_big"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("is_mod"), 0},
									[]any{alSym("call"), "rt_alloc_big", []any{alSym("+"), alSym("nb"), 1}, 1},
									[]any{alSym("i64->val"), 0},
								},
							},
							[]any{alSym("rem_nz"), alSym("i64"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("la"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ba")}, 6}, 24},
									},
								},
								[]any{
									alSym("lb"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bb")}, 6}, 24},
									},
								},
								[]any{
									alSym("lq"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("q_big")}, 6}, 24},
									},
								},
								[]any{
									alSym("lr"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("r_big")}, 6}, 24},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("nb"), 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("d0"),
											alSym("i64"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("lb"), 0}},
										},
										[]any{alSym("rem"), alSym("i64"), 0},
										[]any{alSym("k"), alSym("i64"), alSym("na")},
									},
									[]any{
										alSym("while"),
										[]any{alSym(">"), alSym("k"), 0},
										[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("cur"),
													alSym("i64"),
													[]any{
														alSym("or"),
														[]any{alSym("shl"), alSym("rem"), 32},
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i32"), alSym("la"), []any{alSym("*"), alSym("k"), 4}},
														},
													},
												},
												[]any{alSym("qdigit"), alSym("i64"), []any{alSym("udiv"), alSym("cur"), alSym("d0")}},
											},
											[]any{
												alSym("set!"),
												alSym("rem"),
												[]any{alSym("-"), alSym("cur"), []any{alSym("*"), alSym("qdigit"), alSym("d0")}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("is_mod"), 0},
												[]any{
													alSym("store"),
													alSym("i32"),
													alSym("lq"),
													[]any{alSym("*"), alSym("k"), 4},
													[]any{alSym("trunc"), alSym("i32"), alSym("qdigit")},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("rem"), 0},
										[]any{alSym("set!"), alSym("rem_nz"), 1},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("is_mod"), 0},
										[]any{
											alSym("store"),
											alSym("i32"),
											alSym("lr"),
											0,
											[]any{alSym("trunc"), alSym("i32"), alSym("rem")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("na"), alSym("nb")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("ci"), alSym("i64"), 0}},
										[]any{
											alSym("while"),
											[]any{alSym("u<"), alSym("ci"), alSym("na")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("w"),
														alSym("i32"),
														[]any{alSym("load"), alSym("i32"), alSym("la"), []any{alSym("*"), alSym("ci"), 4}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("zext"), alSym("i64"), alSym("w")}, 0},
													[]any{alSym("set!"), alSym("rem_nz"), 1},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("is_mod"), 0},
													[]any{alSym("store"), alSym("i32"), alSym("lr"), []any{alSym("*"), alSym("ci"), 4}, alSym("w")},
												},
											},
											[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("u_buf"), alSym("val"), []any{nil}},
											[]any{alSym("v_buf"), alSym("val"), []any{nil}},
											[]any{alSym("lu_i"), alSym("i64"), 0},
											[]any{alSym("lv_i"), alSym("i64"), 0},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<="), alSym("na"), 31},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("lu_i"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
												[]any{alSym("set!"), alSym("lv_i"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("set!"),
													alSym("u_buf"),
													[]any{alSym("call"), "rt_str_alloc", []any{alSym("shl"), []any{alSym("+"), alSym("na"), 1}, 2}},
												},
												[]any{
													alSym("set!"),
													alSym("v_buf"),
													[]any{alSym("call"), "rt_str_alloc", []any{alSym("shl"), alSym("nb"), 2}},
												},
												[]any{
													alSym("set!"),
													alSym("lu_i"),
													[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("u_buf")}, 2}, 16},
												},
												[]any{
													alSym("set!"),
													alSym("lv_i"),
													[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v_buf")}, 2}, 16},
												},
											},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("la2"),
													alSym("ptr"),
													[]any{
														alSym("i64->ptr"),
														[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ba")}, 6}, 24},
													},
												},
												[]any{
													alSym("lb2"),
													alSym("ptr"),
													[]any{
														alSym("i64->ptr"),
														[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bb")}, 6}, 24},
													},
												},
												[]any{
													alSym("lq2"),
													alSym("ptr"),
													[]any{
														alSym("i64->ptr"),
														[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("q_big")}, 6}, 24},
													},
												},
												[]any{
													alSym("lr2"),
													alSym("ptr"),
													[]any{
														alSym("i64->ptr"),
														[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("r_big")}, 6}, 24},
													},
												},
												[]any{alSym("lu"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lu_i")}},
												[]any{alSym("lv"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lv_i")}},
												[]any{
													alSym("top_b"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i32"),
															alSym("lb2"),
															[]any{alSym("*"), []any{alSym("-"), alSym("nb"), 1}, 4},
														},
													},
												},
												[]any{alSym("s"), alSym("i64"), []any{alSym("-"), []any{alSym("clz"), alSym("top_b")}, 32}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("s"), 0},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("ki"), alSym("i64"), 0}},
													[]any{
														alSym("while"),
														[]any{alSym("u<"), alSym("ki"), alSym("nb")},
														[]any{
															alSym("store"),
															alSym("i32"),
															alSym("lv"),
															[]any{alSym("*"), alSym("ki"), 4},
															[]any{alSym("load"), alSym("i32"), alSym("lb2"), []any{alSym("*"), alSym("ki"), 4}},
														},
														[]any{alSym("set!"), alSym("ki"), []any{alSym("+"), alSym("ki"), 1}},
													},
													[]any{alSym("set!"), alSym("ki"), 0},
													[]any{
														alSym("while"),
														[]any{alSym("u<"), alSym("ki"), alSym("na")},
														[]any{
															alSym("store"),
															alSym("i32"),
															alSym("lu"),
															[]any{alSym("*"), alSym("ki"), 4},
															[]any{alSym("load"), alSym("i32"), alSym("la2"), []any{alSym("*"), alSym("ki"), 4}},
														},
														[]any{alSym("set!"), alSym("ki"), []any{alSym("+"), alSym("ki"), 1}},
													},
													[]any{
														alSym("store"),
														alSym("i32"),
														alSym("lu"),
														[]any{alSym("*"), alSym("na"), 4},
														[]any{alSym("trunc"), alSym("i32"), 0},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{alSym("rs"), alSym("i64"), []any{alSym("-"), 32, alSym("s")}},
														[]any{alSym("carry"), alSym("i64"), 0},
														[]any{alSym("ki"), alSym("i64"), 0},
													},
													[]any{
														alSym("while"),
														[]any{alSym("u<"), alSym("ki"), alSym("nb")},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("w"),
																	alSym("i64"),
																	[]any{
																		alSym("zext"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i32"), alSym("lb2"), []any{alSym("*"), alSym("ki"), 4}},
																	},
																},
															},
															[]any{
																alSym("store"),
																alSym("i32"),
																alSym("lv"),
																[]any{alSym("*"), alSym("ki"), 4},
																[]any{
																	alSym("trunc"),
																	alSym("i32"),
																	[]any{alSym("or"), []any{alSym("shl"), alSym("w"), alSym("s")}, alSym("carry")},
																},
															},
															[]any{alSym("set!"), alSym("carry"), []any{alSym("shr"), alSym("w"), alSym("rs")}},
															[]any{alSym("set!"), alSym("ki"), []any{alSym("+"), alSym("ki"), 1}},
														},
													},
													[]any{alSym("set!"), alSym("carry"), 0},
													[]any{alSym("set!"), alSym("ki"), 0},
													[]any{
														alSym("while"),
														[]any{alSym("u<"), alSym("ki"), alSym("na")},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("w"),
																	alSym("i64"),
																	[]any{
																		alSym("zext"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i32"), alSym("la2"), []any{alSym("*"), alSym("ki"), 4}},
																	},
																},
															},
															[]any{
																alSym("store"),
																alSym("i32"),
																alSym("lu"),
																[]any{alSym("*"), alSym("ki"), 4},
																[]any{
																	alSym("trunc"),
																	alSym("i32"),
																	[]any{alSym("or"), []any{alSym("shl"), alSym("w"), alSym("s")}, alSym("carry")},
																},
															},
															[]any{alSym("set!"), alSym("carry"), []any{alSym("shr"), alSym("w"), alSym("rs")}},
															[]any{alSym("set!"), alSym("ki"), []any{alSym("+"), alSym("ki"), 1}},
														},
													},
													[]any{
														alSym("store"),
														alSym("i32"),
														alSym("lu"),
														[]any{alSym("*"), alSym("na"), 4},
														[]any{alSym("trunc"), alSym("i32"), alSym("carry")},
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("vn1"),
														alSym("i64"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i32"),
																alSym("lv"),
																[]any{alSym("*"), []any{alSym("-"), alSym("nb"), 1}, 4},
															},
														},
													},
													[]any{
														alSym("vn2"),
														alSym("i64"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i32"),
																alSym("lv"),
																[]any{alSym("*"), []any{alSym("-"), alSym("nb"), 2}, 4},
															},
														},
													},
													[]any{alSym("j"), alSym("i64"), []any{alSym("-"), alSym("na"), alSym("nb")}},
												},
												[]any{
													alSym("while"),
													[]any{alSym(">="), alSym("j"), 0},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("luj"),
																alSym("ptr"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("lu_i"), []any{alSym("shl"), alSym("j"), 2}}},
															},
															[]any{
																alSym("u2"),
																alSym("i64"),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i32"), alSym("luj"), []any{alSym("*"), alSym("nb"), 4}},
																},
															},
															[]any{
																alSym("u1"),
																alSym("i64"),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{
																		alSym("load"),
																		alSym("i32"),
																		alSym("luj"),
																		[]any{alSym("*"), []any{alSym("-"), alSym("nb"), 1}, 4},
																	},
																},
															},
															[]any{
																alSym("u0"),
																alSym("i64"),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{
																		alSym("load"),
																		alSym("i32"),
																		alSym("luj"),
																		[]any{alSym("*"), []any{alSym("-"), alSym("nb"), 2}, 4},
																	},
																},
															},
															[]any{
																alSym("num"),
																alSym("i64"),
																[]any{alSym("or"), []any{alSym("shl"), alSym("u2"), 32}, alSym("u1")},
															},
															[]any{alSym("qhat"), alSym("i64"), []any{alSym("udiv"), alSym("num"), alSym("vn1")}},
															[]any{
																alSym("rhat"),
																alSym("i64"),
																[]any{alSym("-"), alSym("num"), []any{alSym("*"), alSym("qhat"), alSym("vn1")}},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("u>="), alSym("qhat"), 4294967296},
															[]any{
																alSym("progn"),
																[]any{alSym("set!"), alSym("qhat"), 4294967295},
																[]any{
																	alSym("set!"),
																	alSym("rhat"),
																	[]any{alSym("-"), alSym("num"), []any{alSym("*"), alSym("qhat"), alSym("vn1")}},
																},
															},
														},
														[]any{
															alSym("while"),
															[]any{
																alSym("and"),
																[]any{alSym("u<"), alSym("rhat"), 4294967296},
																[]any{
																	alSym("u>"),
																	[]any{alSym("*"), alSym("qhat"), alSym("vn2")},
																	[]any{alSym("or"), []any{alSym("shl"), alSym("rhat"), 32}, alSym("u0")},
																},
															},
															[]any{alSym("set!"), alSym("qhat"), []any{alSym("-"), alSym("qhat"), 1}},
															[]any{alSym("set!"), alSym("rhat"), []any{alSym("+"), alSym("rhat"), alSym("vn1")}},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{alSym("mcarry"), alSym("i64"), 0},
																[]any{alSym("sborrow"), alSym("i64"), 0},
																[]any{alSym("mi"), alSym("i64"), 0},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{alSym("pn"), alSym("i64"), []any{alSym("shr"), alSym("nb"), 1}},
																	[]any{alSym("pj"), alSym("i64"), 0},
																},
																[]any{
																	alSym("while"),
																	[]any{alSym("u<"), alSym("pj"), alSym("pn")},
																	[]any{
																		alSym("let*"),
																		[]any{
																			[]any{
																				alSym("vw"),
																				alSym("i64"),
																				[]any{alSym("loadx"), alSym("i64"), alSym("lv"), alSym("pj"), 8, 0},
																			},
																			[]any{alSym("pl"), alSym("i64"), []any{alSym("*"), alSym("qhat"), alSym("vw")}},
																			[]any{alSym("ph"), alSym("i64"), []any{alSym("umulh"), alSym("qhat"), alSym("vw")}},
																			[]any{alSym("plo"), alSym("i64"), []any{alSym("+"), alSym("pl"), alSym("mcarry")}},
																			[]any{
																				alSym("uw"),
																				alSym("i64"),
																				[]any{alSym("loadx"), alSym("i64"), alSym("luj"), alSym("pj"), 8, 0},
																			},
																			[]any{
																				alSym("dw"),
																				alSym("i64"),
																				[]any{alSym("-"), []any{alSym("-"), alSym("uw"), alSym("plo")}, alSym("sborrow")},
																			},
																		},
																		[]any{
																			alSym("set!"),
																			alSym("mcarry"),
																			[]any{
																				alSym("+"),
																				alSym("ph"),
																				[]any{alSym("select"), []any{alSym("u<"), alSym("plo"), alSym("pl")}, 1, 0},
																			},
																		},
																		[]any{
																			alSym("set!"),
																			alSym("sborrow"),
																			[]any{
																				alSym("shr"),
																				[]any{
																					alSym("or"),
																					[]any{alSym("and"), []any{alSym("xor"), alSym("uw"), -1}, alSym("plo")},
																					[]any{
																						alSym("and"),
																						[]any{alSym("xor"), []any{alSym("xor"), alSym("uw"), alSym("plo")}, -1},
																						alSym("dw"),
																					},
																				},
																				63,
																			},
																		},
																		[]any{alSym("storex"), alSym("i64"), alSym("luj"), alSym("pj"), 8, 0, alSym("dw")},
																		[]any{alSym("set!"), alSym("pj"), []any{alSym("+"), alSym("pj"), 1}},
																	},
																},
																[]any{alSym("set!"), alSym("mi"), []any{alSym("shl"), alSym("pn"), 1}},
															},
															[]any{
																alSym("while"),
																[]any{alSym("u<"), alSym("mi"), alSym("nb")},
																[]any{
																	alSym("let*"),
																	[]any{
																		[]any{
																			alSym("vi"),
																			alSym("i64"),
																			[]any{
																				alSym("zext"),
																				alSym("i64"),
																				[]any{alSym("load"), alSym("i32"), alSym("lv"), []any{alSym("*"), alSym("mi"), 4}},
																			},
																		},
																		[]any{
																			alSym("p"),
																			alSym("i64"),
																			[]any{alSym("+"), []any{alSym("*"), alSym("qhat"), alSym("vi")}, alSym("mcarry")},
																		},
																		[]any{alSym("plo"), alSym("i64"), []any{alSym("and"), alSym("p"), 4294967295}},
																		[]any{
																			alSym("uji"),
																			alSym("i64"),
																			[]any{
																				alSym("zext"),
																				alSym("i64"),
																				[]any{alSym("load"), alSym("i32"), alSym("luj"), []any{alSym("*"), alSym("mi"), 4}},
																			},
																		},
																		[]any{
																			alSym("sub"),
																			alSym("i64"),
																			[]any{alSym("-"), []any{alSym("-"), alSym("uji"), alSym("plo")}, alSym("sborrow")},
																		},
																	},
																	[]any{alSym("set!"), alSym("mcarry"), []any{alSym("shr"), alSym("p"), 32}},
																	[]any{
																		alSym("set!"),
																		alSym("sborrow"),
																		[]any{alSym("select"), []any{alSym("<"), alSym("sub"), 0}, 1, 0},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i32"),
																		alSym("luj"),
																		[]any{alSym("*"), alSym("mi"), 4},
																		[]any{alSym("trunc"), alSym("i32"), alSym("sub")},
																	},
																	[]any{alSym("set!"), alSym("mi"), []any{alSym("+"), alSym("mi"), 1}},
																},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("tsub"),
																		alSym("i64"),
																		[]any{
																			alSym("-"),
																			[]any{
																				alSym("-"),
																				[]any{
																					alSym("zext"),
																					alSym("i64"),
																					[]any{alSym("load"), alSym("i32"), alSym("luj"), []any{alSym("*"), alSym("nb"), 4}},
																				},
																				alSym("mcarry"),
																			},
																			alSym("sborrow"),
																		},
																	},
																},
																[]any{
																	alSym("store"),
																	alSym("i32"),
																	alSym("luj"),
																	[]any{alSym("*"), alSym("nb"), 4},
																	[]any{alSym("trunc"), alSym("i32"), alSym("tsub")},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("<"), alSym("tsub"), 0},
																	[]any{
																		alSym("let"),
																		[]any{[]any{alSym("ac"), alSym("i64"), 0}, []any{alSym("ai"), alSym("i64"), 0}},
																		[]any{alSym("set!"), alSym("qhat"), []any{alSym("-"), alSym("qhat"), 1}},
																		[]any{
																			alSym("while"),
																			[]any{alSym("u<"), alSym("ai"), alSym("nb")},
																			[]any{
																				alSym("let"),
																				[]any{
																					[]any{
																						alSym("sm"),
																						alSym("i64"),
																						[]any{
																							alSym("+"),
																							[]any{
																								alSym("+"),
																								[]any{
																									alSym("zext"),
																									alSym("i64"),
																									[]any{alSym("load"), alSym("i32"), alSym("luj"), []any{alSym("*"), alSym("ai"), 4}},
																								},
																								[]any{
																									alSym("zext"),
																									alSym("i64"),
																									[]any{alSym("load"), alSym("i32"), alSym("lv"), []any{alSym("*"), alSym("ai"), 4}},
																								},
																							},
																							alSym("ac"),
																						},
																					},
																				},
																				[]any{
																					alSym("store"),
																					alSym("i32"),
																					alSym("luj"),
																					[]any{alSym("*"), alSym("ai"), 4},
																					[]any{alSym("trunc"), alSym("i32"), alSym("sm")},
																				},
																				[]any{alSym("set!"), alSym("ac"), []any{alSym("shr"), alSym("sm"), 32}},
																				[]any{alSym("set!"), alSym("ai"), []any{alSym("+"), alSym("ai"), 1}},
																			},
																		},
																		[]any{
																			alSym("store"),
																			alSym("i32"),
																			alSym("luj"),
																			[]any{alSym("*"), alSym("nb"), 4},
																			[]any{
																				alSym("trunc"),
																				alSym("i32"),
																				[]any{
																					alSym("+"),
																					[]any{
																						alSym("zext"),
																						alSym("i64"),
																						[]any{alSym("load"), alSym("i32"), alSym("luj"), []any{alSym("*"), alSym("nb"), 4}},
																					},
																					alSym("ac"),
																				},
																			},
																		},
																	},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("is_mod"), 0},
															[]any{
																alSym("store"),
																alSym("i32"),
																alSym("lq2"),
																[]any{alSym("*"), alSym("j"), 4},
																[]any{alSym("trunc"), alSym("i32"), alSym("qhat")},
															},
														},
													},
													[]any{alSym("set!"), alSym("j"), []any{alSym("-"), alSym("j"), 1}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("is_mod"), 0},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("s"), 0},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("ri"), alSym("i64"), 0}},
															[]any{
																alSym("while"),
																[]any{alSym("u<"), alSym("ri"), alSym("nb")},
																[]any{
																	alSym("store"),
																	alSym("i32"),
																	alSym("lr2"),
																	[]any{alSym("*"), alSym("ri"), 4},
																	[]any{alSym("load"), alSym("i32"), alSym("lu"), []any{alSym("*"), alSym("ri"), 4}},
																},
																[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 1}},
															},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{alSym("ls"), alSym("i64"), []any{alSym("-"), 32, alSym("s")}},
																[]any{alSym("ri"), alSym("i64"), 0},
																[]any{alSym("nbm1"), alSym("i64"), []any{alSym("-"), alSym("nb"), 1}},
															},
															[]any{
																alSym("while"),
																[]any{alSym("u<"), alSym("ri"), alSym("nbm1")},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{
																			alSym("w0"),
																			alSym("i64"),
																			[]any{
																				alSym("zext"),
																				alSym("i64"),
																				[]any{alSym("load"), alSym("i32"), alSym("lu"), []any{alSym("*"), alSym("ri"), 4}},
																			},
																		},
																		[]any{
																			alSym("w1"),
																			alSym("i64"),
																			[]any{
																				alSym("zext"),
																				alSym("i64"),
																				[]any{
																					alSym("load"),
																					alSym("i32"),
																					alSym("lu"),
																					[]any{alSym("*"), []any{alSym("+"), alSym("ri"), 1}, 4},
																				},
																			},
																		},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i32"),
																		alSym("lr2"),
																		[]any{alSym("*"), alSym("ri"), 4},
																		[]any{
																			alSym("trunc"),
																			alSym("i32"),
																			[]any{
																				alSym("or"),
																				[]any{alSym("shr"), alSym("w0"), alSym("s")},
																				[]any{alSym("shl"), alSym("w1"), alSym("ls")},
																			},
																		},
																	},
																	[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 1}},
																},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("wlast"),
																		alSym("i64"),
																		[]any{
																			alSym("zext"),
																			alSym("i64"),
																			[]any{alSym("load"), alSym("i32"), alSym("lu"), []any{alSym("*"), alSym("nbm1"), 4}},
																		},
																	},
																},
																[]any{
																	alSym("store"),
																	alSym("i32"),
																	alSym("lr2"),
																	[]any{alSym("*"), alSym("nbm1"), 4},
																	[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("wlast"), alSym("s")}},
																},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("sa"), alSym("sb")},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("ri"), alSym("i64"), 0}},
															[]any{
																alSym("while"),
																[]any{alSym("u<"), alSym("ri"), alSym("nb")},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("!="),
																		[]any{
																			alSym("zext"),
																			alSym("i64"),
																			[]any{alSym("load"), alSym("i32"), alSym("lu"), []any{alSym("*"), alSym("ri"), 4}},
																		},
																		0,
																	},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("rem_nz"), 1}, []any{alSym("break")}},
																},
																[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 1}},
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
								[]any{alSym("=="), alSym("is_mod"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("qv"), alSym("val"), []any{alSym("call"), "rt_big_norm", alSym("q_big")}}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sa"), alSym("sb")},
										[]any{alSym("ret"), alSym("qv")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("rem_nz"), 0},
										[]any{
											alSym("set!"),
											alSym("qv"),
											[]any{alSym("call"), "rt_add2", alSym("qv"), []any{alSym("i64->val"), 8}},
										},
									},
									[]any{alSym("tailcall"), "rt_neg", alSym("qv")},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("rv"), alSym("val"), []any{alSym("call"), "rt_big_norm", alSym("r_big")}}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("val->i64"), alSym("rv")}, 0},
										[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sa"), alSym("sb")},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("sb"), 0},
											[]any{alSym("ret"), alSym("rv")},
											[]any{alSym("tailcall"), "rt_neg", alSym("rv")},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("br"), alSym("val"), []any{alSym("call"), "rt_to_big", alSym("rv")}}},
											[]any{alSym("tailcall"), "rt_big_sub_abs", alSym("bb"), alSym("br"), alSym("sb")},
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
				"rt_div2",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
							[]any{alSym("!="), alSym("wb"), 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("not"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("wa"), -9223372036854775808},
									[]any{alSym("=="), alSym("wb"), -8},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("q"), alSym("i64"), []any{alSym("sdiv"), alSym("wa"), alSym("wb")}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), []any{alSym("xor"), alSym("wa"), alSym("wb")}, 0},
										[]any{alSym("!="), alSym("wa"), []any{alSym("*"), alSym("q"), alSym("wb")}},
									},
									[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("q"), 3}}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), alSym("wa"), 7}, 6},
							[]any{alSym("=="), []any{alSym("and"), alSym("wb"), 7}, 0},
							[]any{alSym("!="), alSym("wb"), 0},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						[]any{alSym("tailcall"), "rt_w1n_div_big_fixnum", alSym("a"), alSym("b")},
					},
				},
				[]any{alSym("tailcall"), "rt_divmod_big", alSym("a"), alSym("b"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_div_big_fixnum",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("divisor"),
							alSym("i64"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("b")}, 3},
						},
						[]any{
							alSym("d"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{alSym("<"), alSym("divisor"), 0},
								[]any{alSym("-"), 0, alSym("divisor")},
								alSym("divisor"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("d"), 4294967295},
						[]any{alSym("tailcall"), "rt_divmod_big", alSym("a"), alSym("b"), 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("na"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 6}},
									16,
								},
							},
							[]any{
								alSym("neg"),
								alSym("i64"),
								[]any{
									alSym("select"),
									[]any{
										alSym("<"),
										[]any{
											alSym("xor"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 6}},
												8,
											},
											alSym("divisor"),
										},
										0,
									},
									1,
									0,
								},
							},
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_w1n_alloc_big_raw",
									alSym("na"),
									[]any{alSym("select"), []any{alSym("!="), alSym("neg"), 0}, -1, 1},
								},
							},
							[]any{
								alSym("la"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 18}},
							},
							[]any{
								alSym("lq"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 18}},
							},
							[]any{alSym("rem"), alSym("i64"), 0},
							[]any{alSym("k"), alSym("i64"), alSym("na")},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("cur"),
										alSym("i64"),
										[]any{
											alSym("or"),
											[]any{alSym("shl"), alSym("rem"), 32},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("la"), alSym("k"), 4, 0},
											},
										},
									},
									[]any{alSym("q"), alSym("i64"), []any{alSym("udiv"), alSym("cur"), alSym("d")}},
								},
								[]any{
									alSym("set!"),
									alSym("rem"),
									[]any{alSym("-"), alSym("cur"), []any{alSym("*"), alSym("q"), alSym("d")}},
								},
								[]any{
									alSym("storex"),
									alSym("i32"),
									alSym("lq"),
									alSym("k"),
									4,
									0,
									[]any{alSym("trunc"), alSym("i32"), alSym("q")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("neg"), 0}, []any{alSym("!="), alSym("rem"), 0}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("i"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("i"), alSym("na")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("v"),
												alSym("i64"),
												[]any{
													alSym("+"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("loadx"), alSym("i32"), alSym("lq"), alSym("i"), 4, 0},
													},
													1,
												},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("lq"),
											alSym("i"),
											4,
											0,
											[]any{alSym("trunc"), alSym("i32"), alSym("v")},
										},
										[]any{alSym("if"), []any{alSym("u<"), alSym("v"), 4294967296}, []any{alSym("break")}},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_mod2",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
							[]any{alSym("!="), alSym("wb"), 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("not"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("wa"), -9223372036854775808},
									[]any{alSym("=="), alSym("wb"), -8},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("r"), alSym("i64"), []any{alSym("srem"), alSym("wa"), alSym("wb")}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("r"), 0},
										[]any{alSym("<"), []any{alSym("xor"), alSym("r"), alSym("wb")}, 0},
									},
									[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), alSym("wb")}},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), alSym("r")}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), alSym("wa"), 7}, 6},
							[]any{alSym("=="), []any{alSym("and"), alSym("wb"), 7}, 0},
							[]any{alSym("!="), alSym("wb"), 0},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						[]any{alSym("tailcall"), "rt_w1n_mod_big_fixnum", alSym("a"), alSym("b")},
					},
				},
				[]any{alSym("tailcall"), "rt_divmod_big", alSym("a"), alSym("b"), 1},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_mod_big_fixnum",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("p"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 6}},
						},
						[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 16}},
						[]any{
							alSym("divisor"),
							alSym("i64"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("b")}, 3},
						},
						[]any{
							alSym("d"),
							alSym("i64"),
							[]any{
								alSym("select"),
								[]any{alSym("<"), alSym("divisor"), 0},
								[]any{alSym("-"), 0, alSym("divisor")},
								alSym("divisor"),
							},
						},
						[]any{alSym("r"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<="), alSym("d"), 4294967295},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("k"), alSym("i64"), alSym("n")}},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("k"), 0},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
								[]any{
									alSym("set!"),
									alSym("r"),
									[]any{
										alSym("urem"),
										[]any{
											alSym("or"),
											[]any{alSym("shl"), alSym("r"), 32},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("p"), alSym("k"), 4, 24},
											},
										},
										alSym("d"),
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 2},
							[]any{
								alSym("set!"),
								alSym("r"),
								[]any{alSym("urem"), []any{alSym("load"), alSym("i64"), alSym("p"), 24}, alSym("d")},
							},
							[]any{alSym("tailcall"), "rt_divmod_big", alSym("a"), alSym("b"), 1},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("r"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("sa"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 8}}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("xor"), alSym("sa"), alSym("divisor")}, 0},
								[]any{alSym("set!"), alSym("r"), []any{alSym("-"), alSym("d"), alSym("r")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("divisor"), 0},
								[]any{alSym("set!"), alSym("r"), []any{alSym("-"), 0, alSym("r")}},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("r"), 3}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_cmp",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{
							alSym("progn"),
							[]any{alSym("if"), []any{alSym("<"), alSym("wa"), alSym("wb")}, []any{alSym("ret"), -1}},
							[]any{alSym("if"), []any{alSym(">"), alSym("wa"), alSym("wb")}, []any{alSym("ret"), 1}},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_cmp_slow", alSym("a"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_cmp_slow",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
						[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}},
						[]any{alSym("tb"), alSym("i64"), []any{alSym("and"), alSym("wb"), 7}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("ta"), 5},
							[]any{alSym("=="), alSym("tb"), 5},
							[]any{
								alSym("=="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
										0,
									},
									248,
								},
								216,
							},
							[]any{
								alSym("=="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
										0,
									},
									248,
								},
								216,
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("fa"),
									alSym("f64"),
									[]any{
										alSym("load"),
										alSym("f64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
										8,
									},
								},
								[]any{
									alSym("fb"),
									alSym("f64"),
									[]any{
										alSym("load"),
										alSym("f64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
										8,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("not"), []any{alSym("f-ord"), alSym("fa"), alSym("fb")}},
								[]any{alSym("ret"), 2},
							},
							[]any{alSym("if"), []any{alSym("f<"), alSym("fa"), alSym("fb")}, []any{alSym("ret"), -1}},
							[]any{alSym("if"), []any{alSym("f>"), alSym("fa"), alSym("fb")}, []any{alSym("ret"), 1}},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("ta"), 6}, []any{alSym("=="), alSym("tb"), 6}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sa"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 6}},
										8,
									},
								},
								[]any{
									alSym("sb"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 6}},
										8,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("sa"), alSym("sb")},
								[]any{alSym("ret"), alSym("sa")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("call-void"),
									"rt_w1n_sb_charge",
									[]any{
										alSym("+"),
										[]any{
											alSym("shr"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 6}},
												16,
											},
											6,
										},
										1,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("sa"), 0},
								[]any{alSym("tailcall"), "rt_big_cmp_abs", alSym("a"), alSym("b")},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_big_cmp_abs", alSym("a"), alSym("b")}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("ta"), 0}, []any{alSym("=="), alSym("tb"), 6}},
						[]any{
							alSym("ret"),
							[]any{
								alSym("-"),
								0,
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 6}},
									8,
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("ta"), 6}, []any{alSym("=="), alSym("tb"), 0}},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 6}},
								8,
							},
						},
					},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), 0},
				},
			},
			[]any{
				alSym("routine"),
				"rt_cmp_i",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("call"), "rt_f64_both", alSym("a"), alSym("b")}, 1},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{alSym("tailcall"), "rt_cmp", alSym("a"), alSym("b")},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_lt_slow",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("c"), alSym("i64"), []any{alSym("call"), "rt_cmp", alSym("a"), alSym("b")}}},
					[]any{
						alSym("ret"),
						[]any{alSym("if"), []any{alSym("=="), alSym("c"), -1}, []any{alSym("true")}, []any{nil}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_lt",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("wa"), alSym("wb")},
								[]any{alSym("true")},
								[]any{nil},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_lt_slow", alSym("a"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_gt_slow",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("c"), alSym("i64"), []any{alSym("call"), "rt_cmp", alSym("a"), alSym("b")}}},
					[]any{
						alSym("ret"),
						[]any{alSym("if"), []any{alSym("=="), alSym("c"), 1}, []any{alSym("true")}, []any{nil}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_gt",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("wa"), alSym("wb")},
								[]any{alSym("true")},
								[]any{nil},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_gt_slow", alSym("a"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_le_slow",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("c"), alSym("i64"), []any{alSym("call"), "rt_cmp_i", alSym("a"), alSym("b")}}},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("c"), -1}, []any{alSym("=="), alSym("c"), 0}},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_le",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("wa"), alSym("wb")},
								[]any{alSym("true")},
								[]any{nil},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_le_slow", alSym("a"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_ge_slow",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("c"), alSym("i64"), []any{alSym("call"), "rt_cmp_i", alSym("a"), alSym("b")}}},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("c"), 1}, []any{alSym("=="), alSym("c"), 0}},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_ge",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("wa"), alSym("wb")},
								[]any{alSym("true")},
								[]any{nil},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_ge_slow", alSym("a"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_num_eq_slow",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("c"), alSym("i64"), []any{alSym("call"), "rt_cmp", alSym("a"), alSym("b")}}},
					[]any{
						alSym("ret"),
						[]any{alSym("if"), []any{alSym("=="), alSym("c"), 0}, []any{alSym("true")}, []any{nil}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_num_eq",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("wa"), alSym("wb")},
								[]any{alSym("true")},
								[]any{nil},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_w1n_num_eq_slow", alSym("a"), alSym("b")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_div_zero_val",
				nil,
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
				[]any{alSym("call-void"), "rt_div_zero"},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_add",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wa"), alSym("wb")}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_sub",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("-"), alSym("wa"), alSym("wb")}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_mul",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("i64->val"), []any{alSym("*"), []any{alSym("sar"), alSym("wa"), 3}, alSym("wb")}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_div",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("wb"), 0},
						[]any{alSym("tailcall"), "rt_w1n_div_zero_val"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ax"), alSym("i64"), []any{alSym("sar"), alSym("wa"), 3}},
							[]any{alSym("bx"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
							[]any{alSym("q"), alSym("i64"), []any{alSym("sdiv"), alSym("ax"), alSym("bx")}},
							[]any{alSym("r"), alSym("i64"), []any{alSym("srem"), alSym("ax"), alSym("bx")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("r"), 0},
								[]any{alSym("<"), []any{alSym("xor"), alSym("r"), alSym("bx")}, 0},
							},
							[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("q"), 3}}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_mod",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("wb"), 0},
						[]any{alSym("tailcall"), "rt_w1n_div_zero_val"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ax"), alSym("i64"), []any{alSym("sar"), alSym("wa"), 3}},
							[]any{alSym("bx"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
							[]any{alSym("r"), alSym("i64"), []any{alSym("srem"), alSym("ax"), alSym("bx")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("r"), 0},
								[]any{alSym("<"), []any{alSym("xor"), alSym("r"), alSym("bx")}, 0},
							},
							[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), alSym("bx")}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("r"), 3}}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_lt",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("wa"), alSym("wb")},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_gt",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("wa"), alSym("wb")},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_le",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("wa"), alSym("wb")},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_ge",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("wa"), alSym("wb")},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_eq",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
						[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("wa"), alSym("wb")},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_fx_sub_v",
				[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("argc"), 1},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("w0"),
									alSym("i64"),
									[]any{
										alSym("val->i64"),
										[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 0, 8, 0},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("w0"), 7}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_err_not_num"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("-"), 0, alSym("w0")}}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("argc"), 2},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("w0"),
									alSym("i64"),
									[]any{
										alSym("val->i64"),
										[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 0, 8, 0},
									},
								},
								[]any{
									alSym("w1"),
									alSym("i64"),
									[]any{
										alSym("val->i64"),
										[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 1, 8, 0},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("w0"), alSym("w1")}, 7}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_err_not_num"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("-"), alSym("w0"), alSym("w1")}}},
						},
					},
					[]any{alSym("call-void"), "rt_err_arity"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_number_to_string",
				[]any{[]any{alSym("n"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("n")}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("w"), 792},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("tbl"),
											alSym("i64"),
											[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1n_i100_strs"}},
										},
									},
									[]any{
										alSym("ret"),
										[]any{
											alSym("i64->val"),
											[]any{alSym("or"), []any{alSym("+"), alSym("tbl"), []any{alSym("*"), alSym("w"), 3}}, 2},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("mask"), alSym("i64"), []any{alSym("sar"), alSym("w"), 63}},
									[]any{alSym("x"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1n_fmt_u64",
									[]any{alSym("-"), []any{alSym("xor"), alSym("x"), alSym("mask")}, alSym("mask")},
									[]any{alSym("and"), alSym("mask"), 1},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 6},
						[]any{alSym("tailcall"), "rt_w1n_fmt_big", alSym("n")},
					},
					[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_fmt_bad",
				nil,
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_fmt_u64",
				[]any{[]any{alSym("u"), alSym("i64")}, []any{alSym("neg"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("u"), 10000},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("u"), 100000000},
						[]any{alSym("tailcall"), "rt_w1n_fmt_u64_d8", alSym("u"), alSym("neg")},
						[]any{alSym("tailcall"), "rt_w1n_fmt_u64_long", alSym("u"), alSym("neg")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("u"), 10},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("d1"), alSym("i64"), []any{alSym("+"), alSym("u"), 48}},
							[]any{
								alSym("d_out"),
								alSym("i64"),
								[]any{
									alSym("select"),
									[]any{alSym("!="), alSym("neg"), 0},
									[]any{alSym("or"), []any{alSym("shl"), alSym("d1"), 8}, 45},
									alSym("d1"),
								},
							},
							[]any{alSym("l_out"), alSym("i64"), []any{alSym("+"), 1, alSym("neg")}},
							[]any{alSym("hp"), alSym("i64"), []any{alSym("hp-get")}},
							[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("hp"), 24}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), alSym("end"), alSym("hp")},
								[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
							},
							[]any{alSym("tailcall"), "rt_w1n_fmt_short_slow", alSym("d_out"), alSym("l_out")},
						},
						[]any{alSym("hp-set"), alSym("end")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}}},
							[]any{alSym("store"), alSym("i64"), alSym("p"), 0, 6160},
							[]any{alSym("store"), alSym("i64"), alSym("p"), 8, alSym("l_out")},
							[]any{alSym("store"), alSym("i64"), alSym("p"), 16, alSym("d_out")},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("tbl_i"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_digits100"}}, 14},
						},
						[]any{alSym("digits"), alSym("i64"), 0},
						[]any{alSym("len"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("u"), 100},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("digits"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("u"), 1}}},
										0,
									},
								},
							},
							[]any{alSym("set!"), alSym("len"), 2},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("q"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), alSym("u"), 5243}, 19}},
								[]any{
									alSym("r"),
									alSym("i64"),
									[]any{alSym("-"), alSym("u"), []any{alSym("*"), alSym("q"), 100}},
								},
								[]any{
									alSym("lo"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i16"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tbl_i"), []any{alSym("shl"), alSym("r"), 1}}},
											0,
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("q"), 10},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("digits"),
										[]any{alSym("or"), []any{alSym("+"), alSym("q"), 48}, []any{alSym("shl"), alSym("lo"), 8}},
									},
									[]any{alSym("set!"), alSym("len"), 3},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("digits"),
										[]any{
											alSym("or"),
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
											[]any{alSym("shl"), alSym("lo"), 16},
										},
									},
									[]any{alSym("set!"), alSym("len"), 4},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("d_out"),
								alSym("i64"),
								[]any{
									alSym("select"),
									[]any{alSym("!="), alSym("neg"), 0},
									[]any{alSym("or"), []any{alSym("shl"), alSym("digits"), 8}, 45},
									alSym("digits"),
								},
							},
							[]any{alSym("l_out"), alSym("i64"), []any{alSym("+"), alSym("len"), alSym("neg")}},
							[]any{alSym("hp"), alSym("i64"), []any{alSym("hp-get")}},
							[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("hp"), 24}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), alSym("end"), alSym("hp")},
								[]any{alSym("u>"), alSym("end"), []any{alSym("hl-get")}},
							},
							[]any{alSym("tailcall"), "rt_w1n_fmt_short_slow", alSym("d_out"), alSym("l_out")},
						},
						[]any{alSym("hp-set"), alSym("end")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}}},
							[]any{alSym("store"), alSym("i64"), alSym("p"), 0, 6160},
							[]any{alSym("store"), alSym("i64"), alSym("p"), 8, alSym("l_out")},
							[]any{alSym("store"), alSym("i64"), alSym("p"), 16, alSym("d_out")},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}}},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_fmt_short_slow",
				[]any{[]any{alSym("digits"), alSym("i64")}, []any{alSym("len"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("len")}}},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
						16,
						alSym("digits"),
					},
					[]any{alSym("ret"), alSym("s")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_fmt_neg8_slow",
				[]any{[]any{alSym("digits"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 9}},
						[]any{
							alSym("p"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
						},
					},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 16, []any{alSym("trunc"), alSym("i8"), 45}},
					[]any{alSym("store"), alSym("i64"), alSym("p"), 17, alSym("digits")},
					[]any{alSym("ret"), alSym("s")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_fmt_big",
				[]any{[]any{alSym("n"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("obj"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("n")}, 6}},
						},
						[]any{alSym("sign"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("obj"), 8}},
						[]any{alSym("nl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("obj"), 16}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("nl"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_zero_str"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1n_sb_charge",
							[]any{
								alSym("+"),
								[]any{alSym("*"), alSym("nl"), alSym("nl")},
								[]any{alSym("+"), alSym("nl"), 1},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("nl"), 2},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("p"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("n")}, 6}},
								},
								[]any{
									alSym("lo"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 24}},
								},
								[]any{
									alSym("hi"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("nl"), 2},
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 28}},
										0,
									},
								},
								[]any{
									alSym("u"),
									alSym("i64"),
									[]any{alSym("or"), alSym("lo"), []any{alSym("shl"), alSym("hi"), 32}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("u"), 0},
								[]any{alSym("ret"), []any{alSym("data"), "rt_d_zero_str"}},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1n_fmt_u64",
								alSym("u"),
								[]any{alSym("select"), []any{alSym("<"), alSym("sign"), 0}, 1, 0},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">"), alSym("nl"), 32},
							[]any{alSym("<="), alSym("nl"), 256},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("floor"), alSym("i64"), []any{alSym("tc-load"), alSym("stack-limit")}},
								[]any{alSym("fp"), alSym("i64"), []any{alSym("fp-get")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("floor"), 0},
									[]any{alSym("u>"), alSym("fp"), alSym("floor")},
									[]any{alSym("u>"), []any{alSym("-"), alSym("fp"), alSym("floor")}, 8192},
								},
								[]any{alSym("tailcall"), "rt_w1n_fmt_big_stack", alSym("n"), alSym("nl"), alSym("sign")},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("maxd"), alSym("i64"), []any{alSym("+"), []any{alSym("*"), alSym("nl"), 10}, 16}},
							[]any{alSym("digits"), alSym("val"), []any{nil}},
							[]any{
								alSym("use_stk"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("<="), alSym("nl"), 32}, 1, 0},
							},
							[]any{alSym("work"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
							[]any{alSym("buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 352}}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("use_stk"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("limbs"), alSym("val"), []any{alSym("call"), "rt_alloc_big", alSym("nl"), 1}}},
								[]any{alSym("set!"), alSym("digits"), []any{alSym("call"), "rt_str_alloc", alSym("maxd")}},
								[]any{
									alSym("set!"),
									alSym("work"),
									[]any{alSym("+"), []any{alSym("val->i64"), alSym("limbs")}, 18},
								},
								[]any{
									alSym("set!"),
									alSym("buf"),
									[]any{alSym("+"), []any{alSym("val->i64"), alSym("digits")}, 14},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("wp"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1n_fmt_big_digits",
										alSym("n"),
										alSym("nl"),
										alSym("sign"),
										[]any{alSym("i64->ptr"), alSym("work")},
										[]any{alSym("i64->ptr"), alSym("buf")},
										alSym("maxd"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("wp"), 0},
								[]any{alSym("ret"), []any{alSym("data"), "rt_d_zero_str"}},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("out_len"), alSym("i64"), []any{alSym("-"), alSym("maxd"), alSym("wp")}},
									[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("out_len")}},
									[]any{
										alSym("src"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("use_stk"), 0},
											alSym("buf"),
											[]any{alSym("+"), []any{alSym("val->i64"), alSym("digits")}, 14},
										},
									},
									[]any{
										alSym("dst"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 14}},
									},
								},
								[]any{
									alSym("memcpy"),
									alSym("dst"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("src"), alSym("wp")}},
									alSym("out_len"),
								},
								[]any{alSym("ret"), alSym("out")},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_fmt_big_stack",
				[]any{
					[]any{alSym("n"), alSym("val")},
					[]any{alSym("nl"), alSym("i64")},
					[]any{alSym("sign"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("work"), alSym("ptr"), []any{alSym("alloca"), 1024}},
						[]any{alSym("buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 2576}}},
						[]any{alSym("cap"), alSym("i64"), []any{alSym("+"), []any{alSym("*"), alSym("nl"), 10}, 16}},
						[]any{
							alSym("wp"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w1n_fmt_big_digits",
								alSym("n"),
								alSym("nl"),
								alSym("sign"),
								alSym("work"),
								[]any{alSym("i64->ptr"), alSym("buf")},
								alSym("cap"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("wp"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_zero_str"}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("len"), alSym("i64"), []any{alSym("-"), alSym("cap"), alSym("wp")}},
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("len")}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 14}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("wp")}},
							alSym("len"),
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_fmt_big_digits",
				[]any{
					[]any{alSym("n"), alSym("val")},
					[]any{alSym("nl"), alSym("i64")},
					[]any{alSym("sign"), alSym("i64")},
					[]any{alSym("work"), alSym("ptr")},
					[]any{alSym("digits"), alSym("ptr")},
					[]any{alSym("maxd"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{
					alSym("memcpy"),
					alSym("work"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("n")}, 18}},
					[]any{alSym("shl"), alSym("nl"), 2},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("cur_n"), alSym("i64"), alSym("nl")},
						[]any{alSym("wp"), alSym("i64"), alSym("maxd")},
						[]any{
							alSym("tbl"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_digits100"}}, 14},
							},
						},
						[]any{alSym("m1e9"), alSym("i64"), 4835703278458517},
						[]any{alSym("m25"), alSym("i64"), 2951479051793528259},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("cur_n"), 0},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("loadx"), alSym("i32"), alSym("work"), []any{alSym("-"), alSym("cur_n"), 1}, 4, 0},
								0,
							},
							[]any{alSym("break")},
							[]any{alSym("set!"), alSym("cur_n"), []any{alSym("-"), alSym("cur_n"), 1}},
						},
					},
					[]any{alSym("if"), []any{alSym("<="), alSym("cur_n"), 0}, []any{alSym("ret"), -1}},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("cur_n"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rem"), alSym("i64"), 0}, []any{alSym("di"), alSym("i64"), alSym("cur_n")}},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("di"), 0},
								[]any{alSym("set!"), alSym("di"), []any{alSym("-"), alSym("di"), 1}},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("cur"),
											alSym("i64"),
											[]any{
												alSym("or"),
												[]any{alSym("shl"), alSym("rem"), 32},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), alSym("work"), alSym("di"), 4, 0},
												},
											},
										},
										[]any{
											alSym("q"),
											alSym("i64"),
											[]any{
												alSym("shr"),
												[]any{alSym("umulh"), []any{alSym("shr"), alSym("cur"), 9}, alSym("m1e9")},
												9,
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("rem"),
										[]any{alSym("-"), alSym("cur"), []any{alSym("*"), alSym("q"), 1000000000}},
									},
									[]any{
										alSym("storex"),
										alSym("i32"),
										alSym("work"),
										alSym("di"),
										4,
										0,
										[]any{alSym("trunc"), alSym("i32"), alSym("q")},
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("cur_n"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{alSym("loadx"), alSym("i32"), alSym("work"), []any{alSym("-"), alSym("cur_n"), 1}, 4, 0},
										0,
									},
									[]any{alSym("break")},
									[]any{alSym("set!"), alSym("cur_n"), []any{alSym("-"), alSym("cur_n"), 1}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("cur_n"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), 0}},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("wp"), 9},
										[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), -1}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("k"), 4},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("q"),
													alSym("i64"),
													[]any{
														alSym("shr"),
														[]any{alSym("umulh"), []any{alSym("shr"), alSym("rem"), 2}, alSym("m25")},
														2,
													},
												},
												[]any{
													alSym("r"),
													alSym("i64"),
													[]any{alSym("-"), alSym("rem"), []any{alSym("*"), alSym("q"), 100}},
												},
											},
											[]any{alSym("set!"), alSym("rem"), alSym("q")},
											[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 2}},
											[]any{
												alSym("store"),
												alSym("i16"),
												alSym("digits"),
												alSym("wp"),
												[]any{alSym("loadx"), alSym("i16"), alSym("tbl"), alSym("r"), 2, 0},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
									},
									[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 1}},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("digits"),
										alSym("wp"),
										[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("rem"), 48}},
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("while"),
										[]any{alSym("u>="), alSym("rem"), 100},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("wp"), 2},
											[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), -1}},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("q"),
													alSym("i64"),
													[]any{
														alSym("shr"),
														[]any{alSym("umulh"), []any{alSym("shr"), alSym("rem"), 2}, alSym("m25")},
														2,
													},
												},
												[]any{
													alSym("r"),
													alSym("i64"),
													[]any{alSym("-"), alSym("rem"), []any{alSym("*"), alSym("q"), 100}},
												},
											},
											[]any{alSym("set!"), alSym("rem"), alSym("q")},
											[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 2}},
											[]any{
												alSym("store"),
												alSym("i16"),
												alSym("digits"),
												alSym("wp"),
												[]any{alSym("loadx"), alSym("i16"), alSym("tbl"), alSym("r"), 2, 0},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("rem"), 10},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{alSym("<"), alSym("wp"), 2},
												[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), -1}},
											},
											[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 2}},
											[]any{
												alSym("store"),
												alSym("i16"),
												alSym("digits"),
												alSym("wp"),
												[]any{alSym("loadx"), alSym("i16"), alSym("tbl"), alSym("rem"), 2, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("rem"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("<="), alSym("wp"), 0},
													[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), -1}},
												},
												[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 1}},
												[]any{
													alSym("store"),
													alSym("i8"),
													alSym("digits"),
													alSym("wp"),
													[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("rem"), 48}},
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
						[]any{alSym("<"), alSym("sign"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("wp"), 0},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), -1}},
							},
							[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 1}},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("digits"),
								alSym("wp"),
								[]any{alSym("trunc"), alSym("i8"), 45},
							},
						},
					},
					[]any{alSym("ret"), alSym("wp")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_cstr_to_num",
				[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("call-void"), "rt_w1n_s2n_ws_fuel", alSym("buf"), alSym("n")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("fast"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1n_parse_fixnum_fast", alSym("buf"), alSym("n")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("fast"), 7}, 0},
						[]any{alSym("ret"), []any{alSym("i64->val"), alSym("fast")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 67108864},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_num"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("i"), alSym("i64"), []any{alSym("shr"), alSym("fast"), 2}},
							[]any{alSym("neg"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("fast"), 1}, 1}},
							[]any{
								alSym("saw_sign"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("neg"), 0},
									1,
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">"), alSym("i"), 0},
											[]any{
												alSym("=="),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i8"),
														[]any{alSym("i64->ptr"), alSym("buf")},
														[]any{alSym("-"), alSym("i"), 1},
													},
												},
												43,
											},
										},
										1,
										0,
									},
								},
							},
							[]any{alSym("start"), alSym("i64"), []any{alSym("-"), alSym("i"), alSym("saw_sign")}},
							[]any{alSym("sublen"), alSym("i64"), []any{alSym("-"), alSym("n"), alSym("start")}},
							[]any{alSym("tmp"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("sublen")}},
						},
						[]any{
							alSym("memcpy"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("tmp")}, 2}, 16},
							},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("start")}},
							alSym("sublen"),
						},
						[]any{alSym("tailcall"), "rt_b_string_to_number", alSym("tmp")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_string_to_number",
				[]any{[]any{alSym("s"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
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
						alSym("let*"),
						[]any{
							[]any{alSym("os0"), alSym("i64"), []any{alSym("-"), alSym("ws"), 2}},
							[]any{
								alSym("slen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os0")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("slen"), 0},
									[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("sp0"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os0"), 16}}},
										[]any{
											alSym("c0"),
											alSym("i64"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), 0}},
										},
										[]any{alSym("neg"), alSym("i64"), 0},
										[]any{alSym("i0"), alSym("i64"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("c0"), 45},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("slen"), 1},
												[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
											},
											[]any{alSym("set!"), alSym("neg"), 1},
											[]any{alSym("set!"), alSym("i0"), 1},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("!="), alSym("neg"), 0},
											[]any{alSym("u<="), []any{alSym("-"), alSym("c0"), 48}, 9},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("rem0"), alSym("i64"), []any{alSym("-"), alSym("slen"), alSym("i0")}}},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("rem0"), 67108864},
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
														alSym("n18"),
														alSym("i64"),
														[]any{alSym("select"), []any{alSym("u<"), alSym("rem0"), 18}, alSym("rem0"), 18},
													},
													[]any{alSym("lim"), alSym("i64"), []any{alSym("+"), alSym("i0"), alSym("n18")}},
													[]any{alSym("p"), alSym("i64"), alSym("i0")},
													[]any{alSym("acc"), alSym("i64"), 0},
												},
												[]any{
													alSym("while"),
													[]any{alSym("u<="), []any{alSym("+"), alSym("p"), 8}, alSym("lim")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("v0"),
																alSym("i64"),
																[]any{
																	alSym("xor"),
																	[]any{alSym("load"), alSym("i64"), alSym("sp0"), alSym("p")},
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
															alSym("set!"),
															alSym("v0"),
															[]any{
																alSym("and"),
																[]any{alSym("shr"), []any{alSym("*"), alSym("v0"), 2561}, 8},
																71777214294589695,
															},
														},
														[]any{
															alSym("set!"),
															alSym("v0"),
															[]any{
																alSym("and"),
																[]any{alSym("shr"), []any{alSym("*"), alSym("v0"), 6553601}, 16},
																281470681808895,
															},
														},
														[]any{
															alSym("set!"),
															alSym("acc"),
															[]any{
																alSym("+"),
																[]any{alSym("*"), alSym("acc"), 100000000},
																[]any{alSym("shr"), []any{alSym("*"), alSym("v0"), 42949672960001}, 32},
															},
														},
														[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 8}},
													},
												},
												[]any{
													alSym("while"),
													[]any{alSym("u<"), alSym("p"), alSym("lim")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("d"),
																alSym("i64"),
																[]any{
																	alSym("-"),
																	[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("p")}},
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
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("u<="), alSym("rem0"), 18},
														[]any{alSym("u<"), alSym("p"), alSym("lim")},
														[]any{
															alSym("u>"),
															[]any{
																alSym("-"),
																[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("p")}},
																48,
															},
															9,
														},
													},
													[]any{
														alSym("ret"),
														[]any{
															alSym("i64->val"),
															[]any{
																alSym("shl"),
																[]any{
																	alSym("select"),
																	[]any{alSym("!="), alSym("neg"), 0},
																	[]any{alSym("-"), 0, alSym("acc")},
																	alSym("acc"),
																},
																3,
															},
														},
													},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("e"), alSym("i64"), alSym("p")}},
													[]any{
														alSym("while"),
														[]any{alSym("<="), []any{alSym("+"), alSym("e"), 8}, alSym("slen")},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("v0"),
																	alSym("i64"),
																	[]any{
																		alSym("xor"),
																		[]any{alSym("load"), alSym("i64"), alSym("sp0"), alSym("e")},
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
															[]any{alSym("set!"), alSym("e"), []any{alSym("+"), alSym("e"), 8}},
														},
													},
													[]any{
														alSym("while"),
														[]any{
															alSym("and"),
															[]any{alSym("<"), alSym("e"), alSym("slen")},
															[]any{
																alSym("u<="),
																[]any{
																	alSym("-"),
																	[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("e")}},
																	48,
																},
																9,
															},
														},
														[]any{alSym("set!"), alSym("e"), []any{alSym("+"), alSym("e"), 1}},
													},
													[]any{alSym("tailcall"), "rt_w1n_s2n_big", alSym("s"), alSym("i0"), alSym("e"), alSym("neg")},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_w1n_s2n_ws_fuel",
								[]any{alSym("+"), alSym("os0"), 16},
								alSym("slen"),
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("fast"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1n_parse_fixnum_fast",
										[]any{alSym("+"), alSym("os0"), 16},
										alSym("slen"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("fast"), 7}, 0},
								[]any{alSym("ret"), []any{alSym("i64->val"), alSym("fast")}},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("i"), alSym("i64"), []any{alSym("shr"), alSym("fast"), 2}},
									[]any{alSym("neg"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("fast"), 1}, 1}},
									[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("slen"), alSym("i")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("rem"), 67108864},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_err_not_num"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">"), alSym("rem"), 18},
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os0"), 16}}},
											[]any{alSym("e"), alSym("i64"), alSym("i")},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<="), []any{alSym("+"), alSym("e"), 8}, alSym("slen")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("v0"),
														alSym("i64"),
														[]any{
															alSym("xor"),
															[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("e")},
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
												[]any{alSym("set!"), alSym("e"), []any{alSym("+"), alSym("e"), 8}},
											},
										},
										[]any{
											alSym("while"),
											[]any{
												alSym("and"),
												[]any{alSym("<"), alSym("e"), alSym("slen")},
												[]any{
													alSym("u<="),
													[]any{
														alSym("-"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("e")}},
														48,
													},
													9,
												},
											},
											[]any{alSym("set!"), alSym("e"), []any{alSym("+"), alSym("e"), 1}},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), []any{alSym("-"), alSym("e"), alSym("i")}, 18},
											[]any{alSym("tailcall"), "rt_w1n_s2n_big", alSym("s"), alSym("i"), alSym("e"), alSym("neg")},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("acc"), alSym("val"), []any{alSym("i64->val"), 0}}},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("slen")},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
											[]any{alSym("call-void"), "rt_w1n_sb_charge", 2},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("sp"),
													alSym("ptr"),
													[]any{
														alSym("i64->ptr"),
														[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
													},
												},
												[]any{alSym("start"), alSym("i64"), alSym("i")},
												[]any{
													alSym("end"),
													alSym("i64"),
													[]any{
														alSym("select"),
														[]any{alSym("<"), []any{alSym("-"), alSym("slen"), alSym("i")}, 18},
														alSym("slen"),
														[]any{alSym("+"), alSym("i"), 18},
													},
												},
												[]any{alSym("chunk"), alSym("i64"), 0},
											},
											[]any{
												alSym("while"),
												[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("end")},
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
															alSym("chunk"),
															[]any{alSym("+"), []any{alSym("*"), alSym("chunk"), 100000000}, alSym("d8")},
														},
														[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
													},
												},
											},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("i"), alSym("end")},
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
													[]any{alSym("if"), []any{alSym("u>"), alSym("d"), 9}, []any{alSym("break")}},
													[]any{
														alSym("set!"),
														alSym("chunk"),
														[]any{alSym("+"), []any{alSym("*"), alSym("chunk"), 10}, alSym("d")},
													},
													[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
												},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("i"), alSym("start")}, []any{alSym("break")}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("val->i64"), alSym("acc")}, 0},
												[]any{
													alSym("set!"),
													alSym("acc"),
													[]any{alSym("i64->val"), []any{alSym("shl"), alSym("chunk"), 3}},
												},
												[]any{
													alSym("let*"),
													[]any{
														[]any{alSym("k"), alSym("i64"), []any{alSym("-"), alSym("i"), alSym("start")}},
														[]any{
															alSym("pow10"),
															alSym("ptr"),
															[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_pow10_u64"}}},
														},
														[]any{
															alSym("power"),
															alSym("i64"),
															[]any{alSym("loadx"), alSym("i64"), alSym("pow10"), alSym("k"), 8, 0},
														},
														[]any{
															alSym("scaled"),
															alSym("val"),
															[]any{
																alSym("call"),
																"rt_mul2",
																alSym("acc"),
																[]any{alSym("i64->val"), []any{alSym("shl"), alSym("power"), 3}},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("chunk"), 0},
														[]any{
															alSym("set!"),
															alSym("acc"),
															[]any{
																alSym("call"),
																"rt_add2",
																alSym("scaled"),
																[]any{alSym("i64->val"), []any{alSym("shl"), alSym("chunk"), 3}},
															},
														},
														[]any{alSym("set!"), alSym("acc"), alSym("scaled")},
													},
												},
											},
											[]any{alSym("if"), []any{alSym("<"), alSym("i"), alSym("end")}, []any{alSym("break")}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("neg"), 0},
											[]any{alSym("!="), []any{alSym("val->i64"), alSym("acc")}, 0},
										},
										[]any{alSym("tailcall"), "rt_neg", alSym("acc")},
										[]any{alSym("ret"), alSym("acc")},
									},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_s2n_big",
				[]any{
					[]any{alSym("s"), alSym("val")},
					[]any{alSym("i0_in"), alSym("i64")},
					[]any{alSym("e"), alSym("i64")},
					[]any{alSym("neg"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sp0"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
							},
						},
						[]any{alSym("i0"), alSym("i64"), alSym("i0_in")},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("i0"), alSym("e")},
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("i0")}},
								48,
							},
						},
						[]any{alSym("set!"), alSym("i0"), []any{alSym("+"), alSym("i0"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("i0"), alSym("e")},
						[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("d"), alSym("i64"), []any{alSym("-"), alSym("e"), alSym("i0")}}},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("d"), 20},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("n18"),
										alSym("i64"),
										[]any{alSym("select"), []any{alSym("u<"), alSym("d"), 18}, alSym("d"), 18},
									},
									[]any{alSym("lim"), alSym("i64"), []any{alSym("+"), alSym("i0"), alSym("n18")}},
									[]any{alSym("p"), alSym("i64"), alSym("i0")},
									[]any{alSym("u"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("p"), 8}, alSym("lim")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("v0"),
												alSym("i64"),
												[]any{
													alSym("xor"),
													[]any{alSym("load"), alSym("i64"), alSym("sp0"), alSym("p")},
													3472328296227680304,
												},
											},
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
										},
										[]any{
											alSym("set!"),
											alSym("u"),
											[]any{
												alSym("+"),
												[]any{alSym("*"), alSym("u"), 100000000},
												[]any{alSym("shr"), []any{alSym("*"), alSym("v2"), 42949672960001}, 32},
											},
										},
										[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 8}},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("p"), alSym("lim")},
									[]any{
										alSym("set!"),
										alSym("u"),
										[]any{
											alSym("+"),
											[]any{alSym("*"), alSym("u"), 10},
											[]any{
												alSym("-"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("p")}},
												48,
											},
										},
									},
									[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("d"), 18},
									[]any{
										alSym("ret"),
										[]any{
											alSym("i64->val"),
											[]any{
												alSym("shl"),
												[]any{
													alSym("select"),
													[]any{alSym("!="), alSym("neg"), 0},
													[]any{alSym("-"), 0, alSym("u")},
													alSym("u"),
												},
												3,
											},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("u"),
									[]any{
										alSym("+"),
										[]any{alSym("*"), alSym("u"), 10},
										[]any{
											alSym("-"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("p")}},
											48,
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("sign"),
											alSym("i64"),
											[]any{alSym("select"), []any{alSym("!="), alSym("neg"), 0}, -1, 1},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("d"), 19},
										[]any{alSym("tailcall"), "rt_w1n_signed_u64", alSym("u"), alSym("sign")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("d19"),
												alSym("i64"),
												[]any{
													alSym("-"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), alSym("sp0"), []any{alSym("+"), alSym("p"), 1}},
													},
													48,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("u<"), alSym("u"), 1844674407370955161},
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("u"), 1844674407370955161},
													[]any{alSym("u<="), alSym("d19"), 5},
												},
											},
											[]any{
												alSym("tailcall"),
												"rt_w1n_signed_u64",
												[]any{alSym("+"), []any{alSym("*"), alSym("u"), 10}, alSym("d19")},
												alSym("sign"),
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("np"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("shr"), []any{alSym("*"), alSym("d"), 1701}, 15}, 3},
								},
								[]any{
									alSym("out"),
									alSym("val"),
									[]any{
										alSym("call"),
										"rt_alloc_big",
										[]any{alSym("shl"), alSym("np"), 1},
										[]any{alSym("select"), []any{alSym("!="), alSym("neg"), 0}, -1, 1},
									},
								},
								[]any{
									alSym("pow10"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_pow10_u64"}}},
								},
								[]any{alSym("cur_p"), alSym("i64"), 0},
								[]any{alSym("i"), alSym("i64"), alSym("i0")},
								[]any{
									alSym("k"),
									alSym("i64"),
									[]any{
										alSym("-"),
										alSym("d"),
										[]any{alSym("*"), 18, []any{alSym("udiv"), []any{alSym("-"), alSym("d"), 1}, 18}},
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("e")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("sp"),
											alSym("ptr"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
											},
										},
										[]any{
											alSym("lp"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("out")}, 18}},
										},
										[]any{alSym("cend"), alSym("i64"), []any{alSym("+"), alSym("i"), alSym("k")}},
										[]any{alSym("chunk"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("cend")},
										[]any{
											alSym("let*"),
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
											},
											[]any{
												alSym("set!"),
												alSym("chunk"),
												[]any{
													alSym("+"),
													[]any{alSym("*"), alSym("chunk"), 100000000},
													[]any{alSym("shr"), []any{alSym("*"), alSym("v2"), 42949672960001}, 32},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("cend")},
										[]any{
											alSym("set!"),
											alSym("chunk"),
											[]any{
												alSym("+"),
												[]any{alSym("*"), alSym("chunk"), 10},
												[]any{
													alSym("-"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
													48,
												},
											},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("m"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i64"), alSym("pow10"), alSym("k"), 8, 0},
											},
											[]any{alSym("j"), alSym("i64"), 0},
											[]any{alSym("carry"), alSym("i64"), alSym("chunk")},
										},
										[]any{
											alSym("while"),
											[]any{alSym("u<"), alSym("j"), alSym("cur_p")},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("x"),
														alSym("i64"),
														[]any{alSym("loadx"), alSym("i64"), alSym("lp"), alSym("j"), 8, 0},
													},
													[]any{alSym("pl"), alSym("i64"), []any{alSym("*"), alSym("x"), alSym("m")}},
													[]any{alSym("ph"), alSym("i64"), []any{alSym("umulh"), alSym("x"), alSym("m")}},
													[]any{true, alSym("i64"), []any{alSym("+"), alSym("pl"), alSym("carry")}},
												},
												[]any{alSym("storex"), alSym("i64"), alSym("lp"), alSym("j"), 8, 0, true},
												[]any{
													alSym("set!"),
													alSym("carry"),
													[]any{
														alSym("+"),
														alSym("ph"),
														[]any{alSym("select"), []any{alSym("u<"), true, alSym("pl")}, 1, 0},
													},
												},
												[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("carry"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("storex"), alSym("i64"), alSym("lp"), alSym("cur_p"), 8, 0, alSym("carry")},
												[]any{alSym("set!"), alSym("cur_p"), []any{alSym("+"), alSym("cur_p"), 1}},
											},
										},
									},
									[]any{alSym("set!"), alSym("k"), 18},
								},
							},
							[]any{alSym("tailcall"), "rt_big_norm", alSym("out")},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_int",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("tg"), 6}},
						[]any{alSym("ret"), alSym("x")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 2},
						[]any{alSym("tailcall"), "rt_b_string_to_number", alSym("x")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("hdr"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 216},
								[]any{alSym("tailcall"), "rt_b_f64_to_int", alSym("x")},
							},
						},
					},
					[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_int"}, alSym("w")},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_f64_unbox",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("f64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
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
				alSym("->"),
				[]any{alSym("f64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 6},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_num"},
							[]any{alSym("ret"), []any{alSym("bits->f64"), 0}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 6}},
							[]any{
								alSym("sign"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
							},
							[]any{
								alSym("nl"),
								alSym("i64"),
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
							alSym("let*"),
							[]any{
								[]any{alSym("top_idx"), alSym("i64"), []any{alSym("-"), alSym("nl"), 1}},
								[]any{
									alSym("l0"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), alSym("lp"), []any{alSym("*"), alSym("top_idx"), 4}},
									},
								},
								[]any{alSym("hi64"), alSym("i64"), []any{alSym("shl"), alSym("l0"), 32}},
								[]any{alSym("lo32"), alSym("i64"), 0},
								[]any{alSym("sticky"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("top_idx"), 1},
								[]any{
									alSym("set!"),
									alSym("hi64"),
									[]any{
										alSym("or"),
										alSym("hi64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												alSym("lp"),
												[]any{alSym("*"), []any{alSym("-"), alSym("top_idx"), 1}, 4},
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("top_idx"), 2},
								[]any{
									alSym("set!"),
									alSym("lo32"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											alSym("lp"),
											[]any{alSym("*"), []any{alSym("-"), alSym("top_idx"), 2}, 4},
										},
									},
								},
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
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), alSym("lp"), []any{alSym("*"), alSym("si"), 4}},
											},
										},
									},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("lz"), alSym("i64"), []any{alSym("clz"), alSym("hi64")}},
									[]any{
										alSym("norm64"),
										alSym("i64"),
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
									},
									[]any{
										alSym("rem_lo32"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("lz"), 0},
											[]any{alSym("and"), []any{alSym("shl"), alSym("lo32"), alSym("lz")}, 4294967295},
											alSym("lo32"),
										},
									},
									[]any{
										alSym("exp"),
										alSym("i64"),
										[]any{alSym("-"), []any{alSym("+"), []any{alSym("shl"), alSym("top_idx"), 5}, 31}, alSym("lz")},
									},
									[]any{alSym("mant"), alSym("i64"), []any{alSym("shr"), alSym("norm64"), 11}},
									[]any{alSym("rem11"), alSym("i64"), []any{alSym("and"), alSym("norm64"), 2047}},
									[]any{alSym("rnd"), alSym("i64"), []any{alSym("shr"), alSym("rem11"), 10}},
									[]any{
										alSym("stk"),
										alSym("i64"),
										[]any{
											alSym("or"),
											[]any{alSym("and"), alSym("rem11"), 1023},
											[]any{alSym("or"), alSym("rem_lo32"), alSym("sticky")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("rnd"), 0},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("!="), alSym("stk"), 0},
											[]any{alSym("!="), []any{alSym("and"), alSym("mant"), 1}, 0},
										},
										[]any{
											alSym("progn"),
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
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("bexp"), alSym("i64"), []any{alSym("+"), alSym("exp"), 1023}},
										[]any{
											alSym("fbits"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("bexp"), 2047},
												9218868437227405312,
												[]any{
													alSym("or"),
													[]any{alSym("shl"), alSym("bexp"), 52},
													[]any{alSym("and"), alSym("mant"), 4503599627370495},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("sign"), 0},
										[]any{alSym("set!"), alSym("fbits"), []any{alSym("xor"), alSym("fbits"), -9223372036854775808}},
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
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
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
			[]any{
				alSym("routine"),
				"rt_b_f64_sqrt",
				[]any{[]any{alSym("a"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("fa"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("a")}}},
					[]any{alSym("tailcall"), "rt_f64_box", []any{alSym("fsqrt"), alSym("fa")}},
				},
			},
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
						[]any{alSym("bits"), alSym("i64"), []any{alSym("f64->bits"), alSym("f")}},
						[]any{alSym("abs_bits"), alSym("i64"), []any{alSym("and"), alSym("bits"), 9223372036854775807}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("abs_bits"), 4890909195324358656},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("bits"), -4332462841530417152},
								[]any{alSym("tailcall"), "rt_i64_to_val", -9223372036854775808},
							},
							[]any{alSym("call-void"), "rt_err_f64_int"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{alSym("tailcall"), "rt_i64_to_val", []any{alSym("f64->i64"), alSym("f")}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_f64_pow10",
				[]any{[]any{alSym("e"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("f64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("e"), 22},
					[]any{
						alSym("ret"),
						[]any{
							alSym("loadx"),
							alSym("f64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_f64_pow10"}}},
							alSym("e"),
							8,
							0,
						},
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
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("n"), 1}, 0},
							[]any{alSym("set!"), alSym("res"), []any{alSym("fmul"), alSym("res"), alSym("cur")}},
						},
						[]any{alSym("set!"), alSym("n"), []any{alSym("shr"), alSym("n"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{alSym("set!"), alSym("cur"), []any{alSym("fmul"), alSym("cur"), alSym("cur")}},
						},
					},
					[]any{alSym("ret"), alSym("res")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_f64",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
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
							[]any{[]any{alSym("f"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("x")}}},
							[]any{alSym("tailcall"), "rt_f64_box", alSym("f")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 2},
						[]any{alSym("tailcall"), "rt_f64_parse_str", alSym("x")},
					},
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_ryu_ent_mv",
				[]any{[]any{alSym("q"), alSym("i64")}, []any{alSym("is_inv"), alSym("i64")}},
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
									alSym("if"),
									[]any{alSym("=="), alSym("is_inv"), 0},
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
			[]any{
				alSym("routine"),
				"rt_w1n_ryu_ent_cold",
				[]any{[]any{alSym("q"), alSym("i64")}, []any{alSym("is_inv"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64"), alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("rem"), alSym("i64"), 0},
						[]any{alSym("blo"), alSym("i64"), 0},
						[]any{alSym("bhi"), alSym("i64"), 0},
						[]any{alSym("delta"), alSym("i64"), 0},
						[]any{alSym("corr"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("is_inv"), 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("bsp_a"),
									alSym("i64"),
									[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_bsp"}},
								},
								[]any{alSym("bsp_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("bsp_a")}},
								[]any{alSym("bi"), alSym("i64"), []any{alSym("shr"), []any{alSym("*"), alSym("q"), 2521}, 16}},
								[]any{alSym("bq"), alSym("i64"), []any{alSym("*"), alSym("bi"), 26}},
							},
							[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("q"), alSym("bq")}},
							[]any{
								alSym("set!"),
								alSym("blo"),
								[]any{alSym("load"), alSym("i64"), alSym("bsp_p"), []any{alSym("*"), alSym("bi"), 16}},
							},
							[]any{
								alSym("set!"),
								alSym("bhi"),
								[]any{
									alSym("load"),
									alSym("i64"),
									alSym("bsp_p"),
									[]any{alSym("+"), []any{alSym("*"), alSym("bi"), 16}, 8},
								},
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
									[]any{alSym("shr"), []any{alSym("*"), alSym("q"), 1217359}, 19},
									[]any{alSym("shr"), []any{alSym("*"), alSym("bq"), 1217359}, 19},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("csp_a"),
										alSym("i64"),
										[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_csp"}},
									},
									[]any{
										alSym("cw"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("csp_a")},
											[]any{alSym("*"), []any{alSym("shr"), alSym("q"), 5}, 8},
										},
									},
									[]any{alSym("sh"), alSym("i64"), []any{alSym("shl"), []any{alSym("and"), alSym("q"), 31}, 1}},
								},
								[]any{
									alSym("set!"),
									alSym("corr"),
									[]any{alSym("and"), []any{alSym("shr"), alSym("cw"), alSym("sh")}, 3},
								},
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
									alSym("bi"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("*"), []any{alSym("+"), alSym("q"), 25}, 2521}, 16},
								},
								[]any{alSym("bq"), alSym("i64"), []any{alSym("*"), alSym("bi"), 26}},
							},
							[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("bq"), alSym("q")}},
							[]any{
								alSym("set!"),
								alSym("blo"),
								[]any{alSym("load"), alSym("i64"), alSym("binv_p"), []any{alSym("*"), alSym("bi"), 16}},
							},
							[]any{
								alSym("set!"),
								alSym("bhi"),
								[]any{
									alSym("load"),
									alSym("i64"),
									alSym("binv_p"),
									[]any{alSym("+"), []any{alSym("*"), alSym("bi"), 16}, 8},
								},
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
									[]any{alSym("shr"), []any{alSym("*"), alSym("bq"), 1217359}, 19},
									[]any{alSym("shr"), []any{alSym("*"), alSym("q"), 1217359}, 19},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("blo"), 0},
								[]any{alSym("set!"), alSym("bhi"), []any{alSym("-"), alSym("bhi"), 1}},
							},
							[]any{alSym("set!"), alSym("blo"), []any{alSym("-"), alSym("blo"), 1}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("cinv_a"),
										alSym("i64"),
										[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_ryu_cinv"}},
									},
									[]any{
										alSym("cw"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("cinv_a")},
											[]any{alSym("*"), []any{alSym("shr"), alSym("q"), 5}, 8},
										},
									},
									[]any{alSym("sh"), alSym("i64"), []any{alSym("shl"), []any{alSym("and"), alSym("q"), 31}, 1}},
								},
								[]any{
									alSym("set!"),
									alSym("corr"),
									[]any{alSym("+"), []any{alSym("and"), []any{alSym("shr"), alSym("cw"), alSym("sh")}, 3}, 1},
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
								alSym("p5"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), alSym("p5_p"), alSym("rem"), 8, 0},
							},
							[]any{alSym("p0_lo"), alSym("i64"), []any{alSym("*"), alSym("blo"), alSym("p5")}},
							[]any{alSym("p0_hi"), alSym("i64"), []any{alSym("umulh"), alSym("blo"), alSym("p5")}},
							[]any{alSym("p1_lo"), alSym("i64"), []any{alSym("*"), alSym("bhi"), alSym("p5")}},
							[]any{alSym("p1_hi"), alSym("i64"), []any{alSym("umulh"), alSym("bhi"), alSym("p5")}},
							[]any{alSym("mid"), alSym("i64"), []any{alSym("+"), alSym("p0_hi"), alSym("p1_lo")}},
							[]any{
								alSym("carry"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("u<"), alSym("mid"), alSym("p0_hi")}, 1, 0},
							},
							[]any{alSym("top"), alSym("i64"), []any{alSym("+"), alSym("p1_hi"), alSym("carry")}},
							[]any{alSym("sh_inv"), alSym("i64"), []any{alSym("-"), 64, alSym("delta")}},
							[]any{
								alSym("r_lo"),
								alSym("i64"),
								[]any{
									alSym("or"),
									[]any{alSym("shr"), alSym("p0_lo"), alSym("delta")},
									[]any{alSym("shl"), alSym("mid"), alSym("sh_inv")},
								},
							},
							[]any{
								alSym("r_hi"),
								alSym("i64"),
								[]any{
									alSym("or"),
									[]any{alSym("shr"), alSym("mid"), alSym("delta")},
									[]any{alSym("shl"), alSym("top"), alSym("sh_inv")},
								},
							},
							[]any{alSym("f_lo"), alSym("i64"), []any{alSym("+"), alSym("r_lo"), alSym("corr")}},
							[]any{
								alSym("f_hi"),
								alSym("i64"),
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
					[]any{alSym("vr"), alSym("i64")},
					[]any{alSym("vp"), alSym("i64")},
					[]any{alSym("vm"), alSym("i64")},
					[]any{alSym("jf"), alSym("i64")},
					[]any{alSym("buf"), alSym("ptr")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("jf"), 3072}, 0},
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
					alSym("let"),
					[]any{
						[]any{
							alSym("qvp0"),
							alSym("i64"),
							[]any{alSym("shr"), []any{alSym("umulh"), alSym("vp"), -3689348814741910323}, 3},
						},
						[]any{
							alSym("qvm0"),
							alSym("i64"),
							[]any{alSym("shr"), []any{alSym("umulh"), alSym("vm"), -3689348814741910323}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<="), alSym("qvp0"), alSym("qvm0")},
						[]any{
							alSym("tailcall"),
							"rt_ryu_emit_digits",
							[]any{
								alSym("+"),
								alSym("vr"),
								[]any{alSym("select"), []any{alSym("=="), alSym("vr"), alSym("vm")}, 1, 0},
							},
							[]any{alSym("sar"), alSym("jf"), 16},
							[]any{alSym("and"), []any{alSym("shr"), alSym("jf"), 8}, 1},
							alSym("buf"),
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("qvp1"),
								alSym("i64"),
								[]any{alSym("shr"), []any{alSym("umulh"), alSym("qvp0"), -3689348814741910323}, 3},
							},
							[]any{
								alSym("qvm1"),
								alSym("i64"),
								[]any{alSym("shr"), []any{alSym("umulh"), alSym("qvm0"), -3689348814741910323}, 3},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("qvp1"), alSym("qvm1")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("qvr0"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("umulh"), alSym("vr"), -3689348814741910323}, 3},
									},
									[]any{
										alSym("ru0"),
										alSym("i64"),
										[]any{
											alSym("select"),
											[]any{alSym("u>="), []any{alSym("-"), alSym("vr"), []any{alSym("*"), alSym("qvr0"), 10}}, 5},
											1,
											0,
										},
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
									[]any{alSym("and"), []any{alSym("shr"), alSym("jf"), 8}, 1},
									alSym("buf"),
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("qvr0"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("umulh"), alSym("vr"), -3689348814741910323}, 3},
								},
								[]any{
									alSym("qvp2"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("umulh"), alSym("qvp1"), -3689348814741910323}, 3},
								},
								[]any{
									alSym("qvm2"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("umulh"), alSym("qvm1"), -3689348814741910323}, 3},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("qvp2"), alSym("qvm2")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("qvr1"),
											alSym("i64"),
											[]any{alSym("shr"), []any{alSym("umulh"), alSym("qvr0"), -3689348814741910323}, 3},
										},
										[]any{
											alSym("ru1"),
											alSym("i64"),
											[]any{
												alSym("select"),
												[]any{alSym("u>="), []any{alSym("-"), alSym("qvr0"), []any{alSym("*"), alSym("qvr1"), 10}}, 5},
												1,
												0,
											},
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
										[]any{alSym("and"), []any{alSym("shr"), alSym("jf"), 8}, 1},
										alSym("buf"),
									},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1n_ryu_shorten_long",
								[]any{alSym("shr"), []any{alSym("umulh"), alSym("qvr0"), -3689348814741910323}, 3},
								alSym("qvp1"),
								alSym("qvm1"),
								[]any{alSym("+"), alSym("jf"), 131072},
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
					[]any{alSym("vr_in"), alSym("i64")},
					[]any{alSym("vp_in"), alSym("i64")},
					[]any{alSym("vm_in"), alSym("i64")},
					[]any{alSym("jf_in"), alSym("i64")},
					[]any{alSym("buf"), alSym("ptr")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("vr"), alSym("i64"), alSym("vr_in")},
						[]any{alSym("vp"), alSym("i64"), alSym("vp_in")},
						[]any{alSym("vm"), alSym("i64"), alSym("vm_in")},
						[]any{alSym("jf"), alSym("i64"), alSym("jf_in")},
						[]any{alSym("round_up"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("qvp"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("umulh"), alSym("vp"), -6067343680855748867}, 26},
								},
								[]any{
									alSym("qvm"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("umulh"), alSym("vm"), -6067343680855748867}, 26},
								},
							},
							[]any{alSym("if"), []any{alSym("u<="), alSym("qvp"), alSym("qvm")}, []any{alSym("break")}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("qvr"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("umulh"), alSym("vr"), -6067343680855748867}, 26},
									},
								},
								[]any{
									alSym("set!"),
									alSym("round_up"),
									[]any{
										alSym("select"),
										[]any{
											alSym("u>="),
											[]any{alSym("-"), alSym("vr"), []any{alSym("*"), alSym("qvr"), 100000000}},
											50000000,
										},
										1,
										0,
									},
								},
								[]any{alSym("set!"), alSym("vr"), alSym("qvr")},
								[]any{alSym("set!"), alSym("vp"), alSym("qvp")},
								[]any{alSym("set!"), alSym("vm"), alSym("qvm")},
								[]any{alSym("set!"), alSym("jf"), []any{alSym("+"), alSym("jf"), 524288}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("qvp"),
								alSym("i64"),
								[]any{alSym("shr"), []any{alSym("umulh"), alSym("vp"), 3777893186295716171}, 11},
							},
							[]any{
								alSym("qvm"),
								alSym("i64"),
								[]any{alSym("shr"), []any{alSym("umulh"), alSym("vm"), 3777893186295716171}, 11},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("qvp"), alSym("qvm")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("qvr"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("umulh"), alSym("vr"), 3777893186295716171}, 11},
									},
								},
								[]any{
									alSym("set!"),
									alSym("round_up"),
									[]any{
										alSym("select"),
										[]any{
											alSym("u>="),
											[]any{alSym("-"), alSym("vr"), []any{alSym("*"), alSym("qvr"), 10000}},
											5000,
										},
										1,
										0,
									},
								},
								[]any{alSym("set!"), alSym("vr"), alSym("qvr")},
								[]any{alSym("set!"), alSym("vp"), alSym("qvp")},
								[]any{alSym("set!"), alSym("vm"), alSym("qvm")},
								[]any{alSym("set!"), alSym("jf"), []any{alSym("+"), alSym("jf"), 262144}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("qvp"),
								alSym("i64"),
								[]any{
									alSym("shr"),
									[]any{alSym("umulh"), []any{alSym("shr"), alSym("vp"), 2}, 2951479051793528259},
									2,
								},
							},
							[]any{
								alSym("qvm"),
								alSym("i64"),
								[]any{
									alSym("shr"),
									[]any{alSym("umulh"), []any{alSym("shr"), alSym("vm"), 2}, 2951479051793528259},
									2,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("qvp"), alSym("qvm")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("qvr"),
										alSym("i64"),
										[]any{
											alSym("shr"),
											[]any{alSym("umulh"), []any{alSym("shr"), alSym("vr"), 2}, 2951479051793528259},
											2,
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("round_up"),
									[]any{
										alSym("select"),
										[]any{alSym("u>="), []any{alSym("-"), alSym("vr"), []any{alSym("*"), alSym("qvr"), 100}}, 50},
										1,
										0,
									},
								},
								[]any{alSym("set!"), alSym("vr"), alSym("qvr")},
								[]any{alSym("set!"), alSym("vp"), alSym("qvp")},
								[]any{alSym("set!"), alSym("vm"), alSym("qvm")},
								[]any{alSym("set!"), alSym("jf"), []any{alSym("+"), alSym("jf"), 131072}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("qvp"),
								alSym("i64"),
								[]any{alSym("shr"), []any{alSym("umulh"), alSym("vp"), -3689348814741910323}, 3},
							},
							[]any{
								alSym("qvm"),
								alSym("i64"),
								[]any{alSym("shr"), []any{alSym("umulh"), alSym("vm"), -3689348814741910323}, 3},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("qvp"), alSym("qvm")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("qvr"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("umulh"), alSym("vr"), -3689348814741910323}, 3},
									},
								},
								[]any{
									alSym("set!"),
									alSym("round_up"),
									[]any{
										alSym("select"),
										[]any{alSym("u>="), []any{alSym("-"), alSym("vr"), []any{alSym("*"), alSym("qvr"), 10}}, 5},
										1,
										0,
									},
								},
								[]any{alSym("set!"), alSym("vr"), alSym("qvr")},
								[]any{alSym("set!"), alSym("vp"), alSym("qvp")},
								[]any{alSym("set!"), alSym("vm"), alSym("qvm")},
								[]any{alSym("set!"), alSym("jf"), []any{alSym("+"), alSym("jf"), 65536}},
							},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_ryu_emit_digits",
						[]any{
							alSym("+"),
							alSym("vr"),
							[]any{alSym("select"), []any{alSym("=="), alSym("vr"), alSym("vm")}, 1, alSym("round_up")},
						},
						[]any{alSym("sar"), alSym("jf"), 16},
						[]any{alSym("and"), []any{alSym("shr"), alSym("jf"), 8}, 1},
						alSym("buf"),
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_ryu_shorten_slow",
				[]any{
					[]any{alSym("vr_in"), alSym("i64")},
					[]any{alSym("vp_in"), alSym("i64")},
					[]any{alSym("vm_in"), alSym("i64")},
					[]any{alSym("jf"), alSym("i64")},
					[]any{alSym("buf"), alSym("ptr")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("vr"), alSym("i64"), alSym("vr_in")},
						[]any{alSym("vp"), alSym("i64"), alSym("vp_in")},
						[]any{alSym("vm"), alSym("i64"), alSym("vm_in")},
						[]any{alSym("even"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("jf"), 9}, 1}},
						[]any{
							alSym("vr_tz"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("shr"), alSym("jf"), 10}, 1},
						},
						[]any{
							alSym("vm_tz"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("shr"), alSym("jf"), 11}, 1},
						},
						[]any{alSym("removed"), alSym("i64"), 0},
						[]any{alSym("last_rem"), alSym("i64"), 0},
						[]any{alSym("m10"), alSym("i64"), -3689348814741910323},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("qvp"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("umulh"), alSym("vp"), -6067343680855748867}, 26},
								},
								[]any{
									alSym("qvm"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("umulh"), alSym("vm"), -6067343680855748867}, 26},
								},
							},
							[]any{alSym("if"), []any{alSym("u<="), alSym("qvp"), alSym("qvm")}, []any{alSym("break")}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("qvr"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("umulh"), alSym("vr"), -6067343680855748867}, 26},
									},
									[]any{
										alSym("rvr"),
										alSym("i64"),
										[]any{alSym("-"), alSym("vr"), []any{alSym("*"), alSym("qvr"), 100000000}},
									},
									[]any{alSym("top"), alSym("i64"), []any{alSym("udiv"), alSym("rvr"), 10000000}},
								},
								[]any{
									alSym("set!"),
									alSym("vm_tz"),
									[]any{
										alSym("select"),
										[]any{alSym("=="), alSym("vm"), []any{alSym("*"), alSym("qvm"), 100000000}},
										alSym("vm_tz"),
										0,
									},
								},
								[]any{
									alSym("set!"),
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
								},
								[]any{alSym("set!"), alSym("last_rem"), alSym("top")},
								[]any{alSym("set!"), alSym("vr"), alSym("qvr")},
								[]any{alSym("set!"), alSym("vp"), alSym("qvp")},
								[]any{alSym("set!"), alSym("vm"), alSym("qvm")},
								[]any{alSym("set!"), alSym("removed"), []any{alSym("+"), alSym("removed"), 8}},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("qvp"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("umulh"), alSym("vp"), alSym("m10")}, 3},
								},
								[]any{
									alSym("qvm"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("umulh"), alSym("vm"), alSym("m10")}, 3},
								},
							},
							[]any{alSym("if"), []any{alSym("u<="), alSym("qvp"), alSym("qvm")}, []any{alSym("break")}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("vm_rem"),
										alSym("i64"),
										[]any{alSym("-"), alSym("vm"), []any{alSym("*"), alSym("qvm"), 10}},
									},
									[]any{
										alSym("qvr"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("umulh"), alSym("vr"), alSym("m10")}, 3},
									},
									[]any{
										alSym("vr_rem"),
										alSym("i64"),
										[]any{alSym("-"), alSym("vr"), []any{alSym("*"), alSym("qvr"), 10}},
									},
								},
								[]any{
									alSym("set!"),
									alSym("vm_tz"),
									[]any{alSym("select"), []any{alSym("=="), alSym("vm_rem"), 0}, alSym("vm_tz"), 0},
								},
								[]any{
									alSym("set!"),
									alSym("vr_tz"),
									[]any{alSym("select"), []any{alSym("=="), alSym("last_rem"), 0}, alSym("vr_tz"), 0},
								},
								[]any{alSym("set!"), alSym("last_rem"), alSym("vr_rem")},
								[]any{alSym("set!"), alSym("vr"), alSym("qvr")},
								[]any{alSym("set!"), alSym("vp"), alSym("qvp")},
								[]any{alSym("set!"), alSym("vm"), alSym("qvm")},
								[]any{alSym("set!"), alSym("removed"), []any{alSym("+"), alSym("removed"), 1}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("vm_tz"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("qvm"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("umulh"), alSym("vm"), alSym("m10")}, 3},
									},
									[]any{
										alSym("vm_rem"),
										alSym("i64"),
										[]any{alSym("-"), alSym("vm"), []any{alSym("*"), alSym("qvm"), 10}},
									},
								},
								[]any{alSym("if"), []any{alSym("!="), alSym("vm_rem"), 0}, []any{alSym("break")}},
								[]any{
									alSym("set!"),
									alSym("vr_tz"),
									[]any{alSym("select"), []any{alSym("=="), alSym("last_rem"), 0}, alSym("vr_tz"), 0},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("qvr"),
											alSym("i64"),
											[]any{alSym("shr"), []any{alSym("umulh"), alSym("vr"), alSym("m10")}, 3},
										},
										[]any{
											alSym("vr_rem"),
											alSym("i64"),
											[]any{alSym("-"), alSym("vr"), []any{alSym("*"), alSym("qvr"), 10}},
										},
										[]any{
											alSym("qvp"),
											alSym("i64"),
											[]any{alSym("shr"), []any{alSym("umulh"), alSym("vp"), alSym("m10")}, 3},
										},
									},
									[]any{alSym("set!"), alSym("last_rem"), alSym("vr_rem")},
									[]any{alSym("set!"), alSym("vr"), alSym("qvr")},
									[]any{alSym("set!"), alSym("vp"), alSym("qvp")},
									[]any{alSym("set!"), alSym("vm"), alSym("qvm")},
									[]any{alSym("set!"), alSym("removed"), []any{alSym("+"), alSym("removed"), 1}},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("vr_tz"), 0},
							[]any{alSym("=="), alSym("last_rem"), 5},
							[]any{alSym("=="), []any{alSym("and"), alSym("vr"), 1}, 0},
						},
						[]any{alSym("set!"), alSym("last_rem"), 4},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("vr"), alSym("vm")},
								[]any{alSym("or"), []any{alSym("=="), alSym("even"), 0}, []any{alSym("=="), alSym("vm_tz"), 0}},
							},
							[]any{alSym("u>="), alSym("last_rem"), 5},
						},
						[]any{alSym("set!"), alSym("vr"), []any{alSym("+"), alSym("vr"), 1}},
					},
					[]any{
						alSym("tailcall"),
						"rt_ryu_emit_digits",
						alSym("vr"),
						[]any{alSym("+"), []any{alSym("sar"), alSym("jf"), 16}, alSym("removed")},
						[]any{alSym("and"), []any{alSym("shr"), alSym("jf"), 8}, 1},
						alSym("buf"),
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_f64_to_str_raw",
				[]any{[]any{alSym("f"), alSym("f64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("bits"), alSym("i64"), []any{alSym("f64->bits"), alSym("f")}},
						[]any{alSym("sign"), alSym("i64"), []any{alSym("shr"), alSym("bits"), 63}},
						[]any{alSym("abs_bits"), alSym("i64"), []any{alSym("and"), alSym("bits"), 9223372036854775807}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), []any{alSym("-"), alSym("abs_bits"), 1}, 9218868437227405311},
						[]any{alSym("tailcall"), "rt_w1n_f64_str_special", alSym("abs_bits"), alSym("sign")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
							[]any{alSym("chk"), alSym("i64"), []any{alSym("+"), alSym("cur"), 48}},
						},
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
										alSym("len"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_ryu_format",
											alSym("abs_bits"),
											alSym("sign"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 16}},
										},
									},
									[]any{alSym("totb"), alSym("i64"), []any{alSym("and"), []any{alSym("+"), alSym("len"), 24}, -8}},
									[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
								},
								[]any{alSym("hp-set"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("pp"),
									0,
									[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
								},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("len")},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("+"), 16, alSym("len")}, 0},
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
				[]any{[]any{alSym("abs_bits"), alSym("i64")}, []any{alSym("sign"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("abs_bits"), 9218868437227405312},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_nan"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("abs_bits"), 9218868437227405312},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("sign"), 0},
							[]any{alSym("data"), "rt_d_neg_inf"},
							[]any{alSym("data"), "rt_d_inf"},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("sign"), 0},
						[]any{alSym("data"), "rt_d_neg_zero"},
						[]any{alSym("data"), "rt_d_pos_zero"},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_f64_str_slow",
				[]any{[]any{alSym("abs_bits"), alSym("i64")}, []any{alSym("sign"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("buf"), alSym("ptr"), []any{alSym("ptr+"), []any{alSym("alloca"), 48}, 8}},
						[]any{alSym("buf_i"), alSym("i64"), []any{alSym("ptr->i64"), alSym("buf")}},
						[]any{
							alSym("len"),
							alSym("i64"),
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
			[]any{
				alSym("routine"),
				"rt_b_f64_to_str",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}, 248},
									216,
								},
								[]any{alSym("tailcall"), "rt_f64_to_str_raw", []any{alSym("load"), alSym("f64"), alSym("p"), 8}},
							},
							[]any{alSym("tailcall"), "rt_w1n_fmt_bad"},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 0},
						[]any{
							alSym("tailcall"),
							"rt_f64_to_str_raw",
							[]any{alSym("i64->f64"), []any{alSym("sar"), alSym("w"), 3}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 6},
						[]any{alSym("tailcall"), "rt_w1n_f64_str_big", alSym("x")},
					},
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
				[]any{[]any{alSym("w0"), alSym("i64")}, []any{alSym("q"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("lz"), alSym("i64"), []any{alSym("clz"), alSym("w0")}},
						[]any{alSym("w"), alSym("i64"), []any{alSym("shl"), alSym("w0"), alSym("lz")}},
						[]any{alSym("exp2_base"), alSym("i64"), 0},
						[]any{alSym("elo"), alSym("i64"), 0},
						[]any{alSym("ehi"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("q"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("k"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("shr"), []any{alSym("*"), alSym("q"), 1217359}, 19}, 1},
								},
							},
							[]any{
								alSym("set!"),
								alSym("exp2_base"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("+"), alSym("k"), alSym("q")}, alSym("lz")}, 10},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("q"), 64},
								[]any{
									alSym("let"),
									[]any{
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
									[]any{alSym("set!"), alSym("elo"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
									[]any{alSym("set!"), alSym("ehi"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("rlo"), alSym("i64")}, []any{alSym("rhi"), alSym("i64")}},
									[]any{alSym("call"), "rt_w1n_ryu_ent_cold", alSym("q"), 0},
									[]any{alSym("set!"), alSym("elo"), alSym("rlo")},
									[]any{alSym("set!"), alSym("ehi"), alSym("rhi")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("ae"), alSym("i64"), []any{alSym("-"), 0, alSym("q")}},
								[]any{
									alSym("k"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("shr"), []any{alSym("*"), alSym("ae"), 1217359}, 19}, 1},
								},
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
								alSym("if"),
								[]any{alSym("u<"), alSym("ae"), 64},
								[]any{
									alSym("let"),
									[]any{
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
									[]any{alSym("set!"), alSym("elo"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
									[]any{alSym("set!"), alSym("ehi"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("rlo"), alSym("i64")}, []any{alSym("rhi"), alSym("i64")}},
									[]any{alSym("call"), "rt_w1n_ryu_ent_cold", alSym("ae"), 1},
									[]any{alSym("set!"), alSym("elo"), alSym("rlo")},
									[]any{alSym("set!"), alSym("ehi"), alSym("rhi")},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hi_w"),
								alSym("i64"),
								[]any{alSym("or"), []any{alSym("shl"), alSym("ehi"), 3}, []any{alSym("shr"), alSym("elo"), 61}},
							},
							[]any{alSym("lo_w"), alSym("i64"), []any{alSym("shl"), alSym("elo"), 3}},
							[]any{alSym("p0_hi"), alSym("i64"), []any{alSym("umulh"), alSym("w"), alSym("lo_w")}},
							[]any{alSym("p1_lo"), alSym("i64"), []any{alSym("*"), alSym("w"), alSym("hi_w")}},
							[]any{alSym("p1_hi"), alSym("i64"), []any{alSym("umulh"), alSym("w"), alSym("hi_w")}},
							[]any{alSym("mid_sum"), alSym("i64"), []any{alSym("+"), alSym("p1_lo"), alSym("p0_hi")}},
							[]any{
								alSym("carry"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("mid_sum"), alSym("p1_lo")}, 1, 0},
							},
							[]any{alSym("upper"), alSym("i64"), []any{alSym("+"), alSym("p1_hi"), alSym("carry")}},
							[]any{alSym("u_low9"), alSym("i64"), []any{alSym("and"), alSym("upper"), 511}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("u_low9"), 511},
								[]any{alSym("u>="), alSym("mid_sum"), -16},
							},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("u_low9"), 0},
								[]any{alSym("u<"), alSym("mid_sum"), 16},
							},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("msb"), alSym("i64"), []any{alSym("shr"), alSym("upper"), 63}},
								[]any{
									alSym("bexp"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("+"), alSym("exp2_base"), alSym("msb")}, 1075},
								},
							},
							[]any{alSym("if"), []any{alSym("<="), alSym("bexp"), 0}, []any{alSym("ret"), -1}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("mant"),
										alSym("i64"),
										[]any{alSym("shr"), alSym("upper"), []any{alSym("+"), 9, alSym("msb")}},
									},
									[]any{alSym("half_bit"), alSym("i64"), []any{alSym("and"), alSym("mant"), 1}},
								},
								[]any{
									alSym("set!"),
									alSym("mant"),
									[]any{alSym("shr"), []any{alSym("+"), alSym("mant"), alSym("half_bit")}, 1},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("shr"), alSym("mant"), 53}, 0},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("mant"), []any{alSym("shr"), alSym("mant"), 1}},
										[]any{alSym("set!"), alSym("bexp"), []any{alSym("+"), alSym("bexp"), 1}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("bexp"), 2047},
									[]any{alSym("ret"), 9218868437227405312},
								},
								[]any{
									alSym("ret"),
									[]any{
										alSym("or"),
										[]any{alSym("shl"), alSym("bexp"), 52},
										[]any{alSym("and"), alSym("mant"), 4503599627370495},
									},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_el_scan",
				[]any{[]any{alSym("s"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
						},
						[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}},
						[]any{alSym("i"), alSym("i64"), 0},
						[]any{alSym("neg"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
								},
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
						alSym("let"),
						[]any{
							[]any{
								alSym("c0"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
							},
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
						alSym("let"),
						[]any{
							[]any{alSym("w"), alSym("i64"), 0},
							[]any{alSym("nd"), alSym("i64"), 0},
							[]any{alSym("exp_adj"), alSym("i64"), 0},
							[]any{alSym("trunc_f"), alSym("i64"), 0},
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
											[]any{
												alSym("set!"),
												alSym("w"),
												[]any{alSym("+"), []any{alSym("*"), alSym("w"), 10}, alSym("d")},
											},
											[]any{alSym("set!"), alSym("nd"), []any{alSym("+"), alSym("nd"), 1}},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("exp_adj"), []any{alSym("+"), alSym("exp_adj"), 1}},
											[]any{alSym("if"), []any{alSym("!="), alSym("d"), 0}, []any{alSym("set!"), alSym("trunc_f"), 1}},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("i"), alSym("slen")},
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
									46,
								},
							},
							[]any{
								alSym("progn"),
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
													[]any{
														alSym("set!"),
														alSym("w"),
														[]any{alSym("+"), []any{alSym("*"), alSym("w"), 10}, alSym("d")},
													},
													[]any{alSym("set!"), alSym("nd"), []any{alSym("+"), alSym("nd"), 1}},
													[]any{alSym("set!"), alSym("exp_adj"), []any{alSym("-"), alSym("exp_adj"), 1}},
												},
												[]any{alSym("if"), []any{alSym("!="), alSym("d"), 0}, []any{alSym("set!"), alSym("trunc_f"), 1}},
											},
											[]any{alSym("set!"), alSym("exp_adj"), []any{alSym("-"), alSym("exp_adj"), 1}},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("e_val"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1n_scan_dec_exp",
										[]any{alSym("+"), alSym("os"), 16},
										alSym("slen"),
										alSym("i"),
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("q"), alSym("i64"), []any{alSym("+"), alSym("exp_adj"), alSym("e_val")}}},
								[]any{alSym("if"), []any{alSym("=="), alSym("w"), 0}, []any{alSym("ret"), -1}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("q"), 308},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("neg"), 0},
											[]any{alSym("xor"), 9218868437227405312, -9223372036854775808},
											9218868437227405312,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("q"), -342},
									[]any{
										alSym("ret"),
										[]any{alSym("if"), []any{alSym("!="), alSym("neg"), 0}, -9223372036854775808, 0},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("res"), alSym("i64"), []any{alSym("call"), "rt_el_core", alSym("w"), alSym("q")}}},
									[]any{alSym("if"), []any{alSym("=="), alSym("res"), -1}, []any{alSym("ret"), -1}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("trunc_f"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("res2"),
													alSym("i64"),
													[]any{alSym("call"), "rt_el_core", []any{alSym("+"), alSym("w"), 1}, alSym("q")},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("res"), alSym("res2")}, []any{alSym("ret"), -1}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("neg"), 0},
										[]any{alSym("set!"), alSym("res"), []any{alSym("xor"), alSym("res"), -9223372036854775808}},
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
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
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
							[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 6}},
							[]any{
								alSym("nl"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
							},
							[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 24}}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("nl"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("top"),
										alSym("i64"),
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
						[]any{alSym("ob0"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bx")}, 6}},
						[]any{
							alSym("nx"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob0")}, 16},
						},
						[]any{
							alSym("sx"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob0")}, 8},
						},
						[]any{alSym("ws"), alSym("i64"), []any{alSym("shr"), alSym("shift"), 5}},
						[]any{alSym("bs"), alSym("i64"), []any{alSym("and"), alSym("shift"), 31}},
						[]any{
							alSym("out_n"),
							alSym("i64"),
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
						[]any{alSym("i"), alSym("i64"), 0},
						[]any{alSym("carry"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("bs"), 0},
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
									alSym("let*"),
									[]any{
										[]any{
											alSym("v"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), alSym("lx"), []any{alSym("*"), alSym("i"), 4}},
											},
										},
										[]any{
											alSym("nv"),
											alSym("i64"),
											[]any{alSym("or"), []any{alSym("shl"), alSym("v"), alSym("bs")}, alSym("carry")},
										},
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
			[]any{
				alSym("routine"),
				"rt_big_pow",
				[]any{[]any{alSym("base"), alSym("i64")}, []any{alSym("exp"), alSym("i64")}},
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
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("n"), 1}, 0},
							[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_mul2", alSym("acc"), alSym("b")}},
						},
						[]any{alSym("set!"), alSym("n"), []any{alSym("shr"), alSym("n"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{alSym("set!"), alSym("b"), []any{alSym("call"), "rt_mul2", alSym("b"), alSym("b")}},
						},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_f64_ldexp",
				[]any{[]any{alSym("x_in"), alSym("f64")}, []any{alSym("k_in"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("f64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("x"), alSym("f64"), alSym("x_in")},
						[]any{alSym("k"), alSym("i64"), alSym("k_in")},
						[]any{alSym("two64"), alSym("f64"), []any{alSym("bits->f64"), 4895412794951729152}},
						[]any{alSym("two"), alSym("f64"), []any{alSym("bits->f64"), 4611686018427387904}},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">="), alSym("k"), 64},
						[]any{alSym("set!"), alSym("x"), []any{alSym("fdiv"), alSym("x"), alSym("two64")}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 64}},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">="), alSym("k"), 1},
						[]any{alSym("set!"), alSym("x"), []any{alSym("fdiv"), alSym("x"), alSym("two")}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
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
			[]any{
				alSym("routine"),
				"rt_f64_parse_exact",
				[]any{[]any{alSym("s"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("os0"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os0")}, 8},
						},
						[]any{alSym("sp0"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os0"), 16}}},
						[]any{alSym("i"), alSym("i64"), 0},
						[]any{alSym("neg"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("i")}},
								},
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
							alSym("let"),
							[]any{
								[]any{
									alSym("c0"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("i")}},
								},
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
						alSym("let"),
						[]any{
							[]any{alSym("sig"), alSym("i64"), 0},
							[]any{alSym("frac_len"), alSym("i64"), 0},
							[]any{alSym("saw_nz"), alSym("i64"), 0},
							[]any{alSym("saw_digit"), alSym("i64"), 0},
							[]any{alSym("sticky_800"), alSym("i64"), 0},
							[]any{alSym("j"), alSym("i64"), alSym("i")},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("d"),
										alSym("i64"),
										[]any{
											alSym("-"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("j")}},
											48,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
									[]any{alSym("break")},
								},
								[]any{alSym("set!"), alSym("saw_digit"), 1},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("!="), alSym("saw_nz"), 0}, []any{alSym("!="), alSym("d"), 0}},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("saw_nz"), 1},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("sig"), 800},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("d"), 0},
												[]any{alSym("set!"), alSym("sticky_800"), 1},
											},
										},
										[]any{alSym("set!"), alSym("sig"), []any{alSym("+"), alSym("sig"), 1}},
									},
								},
								[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("j"), alSym("slen")},
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("j")}},
									46,
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("j"), alSym("slen")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("d"),
												alSym("i64"),
												[]any{
													alSym("-"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp0"), alSym("j")}},
													48,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
											[]any{alSym("break")},
										},
										[]any{alSym("set!"), alSym("saw_digit"), 1},
										[]any{alSym("set!"), alSym("frac_len"), []any{alSym("+"), alSym("frac_len"), 1}},
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("!="), alSym("saw_nz"), 0}, []any{alSym("!="), alSym("d"), 0}},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("saw_nz"), 1},
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("sig"), 800},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("d"), 0},
														[]any{alSym("set!"), alSym("sticky_800"), 1},
													},
												},
												[]any{alSym("set!"), alSym("sig"), []any{alSym("+"), alSym("sig"), 1}},
											},
										},
										[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("e_val"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1n_scan_dec_exp",
										[]any{alSym("+"), alSym("os0"), 16},
										alSym("slen"),
										alSym("j"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("saw_nz"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("z_neg"),
											alSym("i64"),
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
									},
									[]any{
										alSym("tailcall"),
										"rt_f64_box",
										[]any{
											alSym("bits->f64"),
											[]any{alSym("if"), []any{alSym("!="), alSym("z_neg"), 0}, -9223372036854775808, 0},
										},
									},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("keep_sig"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym(">"), alSym("sig"), 800}, 801, alSym("sig")},
									},
									[]any{alSym("e"), alSym("i64"), []any{alSym("-"), alSym("e_val"), alSym("frac_len")}},
									[]any{
										alSym("e_adj"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("sig"), 800},
											[]any{alSym("+"), alSym("e"), []any{alSym("-"), alSym("sig"), 801}},
											alSym("e"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym(">="),
										[]any{alSym("+"), []any{alSym("-"), alSym("keep_sig"), 1}, alSym("e_adj")},
										309,
									},
									[]any{
										alSym("tailcall"),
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
								[]any{
									alSym("if"),
									[]any{alSym("<="), []any{alSym("+"), alSym("keep_sig"), alSym("e_adj")}, -326},
									[]any{
										alSym("tailcall"),
										"rt_f64_box",
										[]any{
											alSym("bits->f64"),
											[]any{alSym("if"), []any{alSym("!="), alSym("neg"), 0}, -9223372036854775808, 0},
										},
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
										[]any{alSym("k"), alSym("i64"), alSym("i")},
										[]any{alSym("wp"), alSym("i64"), 0},
										[]any{alSym("nz2"), alSym("i64"), 0},
										[]any{
											alSym("max_fill"),
											alSym("i64"),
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
											alSym("let"),
											[]any{
												[]any{
													alSym("d"),
													alSym("i64"),
													[]any{
														alSym("-"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("k")}},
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
												[]any{alSym("or"), []any{alSym("!="), alSym("nz2"), 0}, []any{alSym("!="), alSym("d"), 0}},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("nz2"), 1},
													[]any{
														alSym("store"),
														alSym("i8"),
														alSym("dp"),
														alSym("wp"),
														[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("d"), 48}},
													},
													[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
												},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("<"), alSym("k"), alSym("slen")},
											[]any{
												alSym("=="),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("k")}},
												46,
											},
											[]any{alSym("<"), alSym("wp"), alSym("max_fill")},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
											[]any{
												alSym("while"),
												[]any{
													alSym("and"),
													[]any{alSym("<"), alSym("k"), alSym("slen")},
													[]any{alSym("<"), alSym("wp"), alSym("max_fill")},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("d"),
															alSym("i64"),
															[]any{
																alSym("-"),
																[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("k")}},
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
														[]any{alSym("or"), []any{alSym("!="), alSym("nz2"), 0}, []any{alSym("!="), alSym("d"), 0}},
														[]any{
															alSym("progn"),
															[]any{alSym("set!"), alSym("nz2"), 1},
															[]any{
																alSym("store"),
																alSym("i8"),
																alSym("dp"),
																alSym("wp"),
																[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("d"), 48}},
															},
															[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
														},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("sig"), 800},
										[]any{
											alSym("store"),
											alSym("i8"),
											alSym("dp"),
											800,
											[]any{
												alSym("trunc"),
												alSym("i8"),
												[]any{alSym("if"), []any{alSym("!="), alSym("sticky_800"), 0}, 49, 48},
											},
										},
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
												[]any{alSym("bl_n"), alSym("i64"), []any{alSym("call"), "rt_big_bitlen", alSym("num")}},
												[]any{alSym("bl_d"), alSym("i64"), []any{alSym("call"), "rt_big_bitlen", alSym("den")}},
												[]any{
													alSym("k0"),
													alSym("i64"),
													[]any{alSym("-"), 52, []any{alSym("-"), alSym("bl_n"), alSym("bl_d")}},
												},
												[]any{alSym("nn"), alSym("val"), alSym("num")},
												[]any{alSym("dd"), alSym("val"), alSym("den")},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("k0"), 0},
												[]any{alSym("set!"), alSym("nn"), []any{alSym("call"), "rt_big_shl", alSym("num"), alSym("k0")}},
												[]any{
													alSym("set!"),
													alSym("dd"),
													[]any{alSym("call"), "rt_big_shl", alSym("den"), []any{alSym("-"), 0, alSym("k0")}},
												},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("q0"), alSym("val"), []any{alSym("call"), "rt_div2", alSym("nn"), alSym("dd")}},
													[]any{
														alSym("k1"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{
																alSym("<"),
																[]any{
																	alSym("call"),
																	"rt_cmp",
																	alSym("q0"),
																	[]any{alSym("i64->val"), []any{alSym("shl"), 4503599627370496, 3}},
																},
																0,
															},
															[]any{alSym("+"), alSym("k0"), 1},
															alSym("k0"),
														},
													},
													[]any{
														alSym("kf"),
														alSym("i64"),
														[]any{alSym("if"), []any{alSym(">"), alSym("k1"), 1074}, 1074, alSym("k1")},
													},
													[]any{alSym("nn2"), alSym("val"), alSym("num")},
													[]any{alSym("dd2"), alSym("val"), alSym("den")},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("kf"), 0},
													[]any{
														alSym("set!"),
														alSym("nn2"),
														[]any{alSym("call"), "rt_big_shl", alSym("num"), alSym("kf")},
													},
													[]any{
														alSym("set!"),
														alSym("dd2"),
														[]any{alSym("call"), "rt_big_shl", alSym("den"), []any{alSym("-"), 0, alSym("kf")}},
													},
												},
												[]any{
													alSym("let*"),
													[]any{
														[]any{alSym("q"), alSym("val"), []any{alSym("call"), "rt_div2", alSym("nn2"), alSym("dd2")}},
														[]any{alSym("rem"), alSym("val"), []any{alSym("call"), "rt_mod2", alSym("nn2"), alSym("dd2")}},
														[]any{
															alSym("r2"),
															alSym("val"),
															[]any{alSym("call"), "rt_mul2", alSym("rem"), []any{alSym("i64->val"), 16}},
														},
														[]any{alSym("c"), alSym("i64"), []any{alSym("call"), "rt_cmp", alSym("r2"), alSym("dd2")}},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym(">"), alSym("c"), 0},
															[]any{
																alSym("and"),
																[]any{alSym("=="), alSym("c"), 0},
																[]any{alSym("!="), []any{alSym("and"), []any{alSym("call"), "rt_val_to_i64", alSym("q")}, 1}, 0},
															},
														},
														[]any{
															alSym("set!"),
															alSym("q"),
															[]any{alSym("call"), "rt_add2", alSym("q"), []any{alSym("i64->val"), 8}},
														},
													},
													[]any{
														alSym("let*"),
														[]any{
															[]any{alSym("qi"), alSym("i64"), []any{alSym("call"), "rt_val_to_i64", alSym("q")}},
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
															alSym("if"),
															[]any{alSym("!="), alSym("neg"), 0},
															[]any{alSym("set!"), alSym("rbits"), []any{alSym("xor"), alSym("rbits"), -9223372036854775808}},
														},
														[]any{alSym("tailcall"), "rt_f64_box", []any{alSym("bits->f64"), alSym("rbits")}},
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
				"rt_f64_parse_fast_raw",
				[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("slen"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym(">"), alSym("slen"), 0}, []any{alSym("<="), alSym("slen"), 32}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("p"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
							},
							[]any{
								alSym("first"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 0}},
							},
							[]any{
								alSym("neg"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("=="), alSym("first"), 45}, -9223372036854775808, 0},
							},
							[]any{
								alSym("is_d0"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), []any{alSym("-"), alSym("first"), 48}, 10}, 1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), alSym("is_d0"), 0},
								[]any{alSym("=="), alSym("first"), 45},
								[]any{alSym("=="), alSym("first"), 43},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("i"),
										alSym("i64"),
										[]any{alSym("select"), []any{alSym("!="), alSym("is_d0"), 0}, 0, 1},
									},
									[]any{alSym("w"), alSym("i64"), 0},
									[]any{alSym("sig"), alSym("i64"), 0},
									[]any{alSym("saw_digit"), alSym("i64"), 0},
									[]any{alSym("exp"), alSym("i64"), 0},
									[]any{alSym("in_frac"), alSym("i64"), 0},
									[]any{alSym("bad"), alSym("i64"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("i"), alSym("slen")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("d0"),
													alSym("i64"),
													[]any{
														alSym("-"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
														48,
													},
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
													[]any{alSym("set!"), alSym("saw_digit"), 1},
													[]any{alSym("set!"), alSym("w"), alSym("d0")},
													[]any{
														alSym("set!"),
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
															alSym("let"),
															[]any{
																[]any{
																	alSym("v0"),
																	alSym("i64"),
																	[]any{
																		alSym("xor"),
																		[]any{alSym("load"), alSym("i64"), alSym("p"), alSym("i")},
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
																[]any{alSym("set!"), alSym("saw_digit"), 1},
																[]any{
																	alSym("set!"),
																	alSym("w"),
																	[]any{alSym("+"), []any{alSym("*"), alSym("w"), 100000000}, alSym("d8")},
																},
																[]any{alSym("set!"), alSym("sig"), []any{alSym("+"), alSym("sig"), 8}},
																[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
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
																		[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
																		48,
																	},
																},
															},
															[]any{alSym("if"), []any{alSym("u>="), alSym("d"), 10}, []any{alSym("break")}},
															[]any{alSym("set!"), alSym("saw_digit"), 1},
															[]any{
																alSym("if"),
																[]any{alSym(">="), alSym("sig"), 19},
																[]any{alSym("progn"), []any{alSym("set!"), alSym("bad"), 1}, []any{alSym("break")}},
															},
															[]any{
																alSym("set!"),
																alSym("w"),
																[]any{alSym("+"), []any{alSym("*"), alSym("w"), 10}, alSym("d")},
															},
															[]any{alSym("set!"), alSym("sig"), []any{alSym("+"), alSym("sig"), 1}},
															[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), alSym("bad"), 0},
															[]any{alSym("<"), alSym("i"), alSym("slen")},
															[]any{
																alSym("=="),
																[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
																46,
															},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
															[]any{alSym("set!"), alSym("in_frac"), 1},
														},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("in_frac"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("frac_start"), alSym("i64"), alSym("i")}},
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
													alSym("let"),
													[]any{[]any{alSym("sig_rem"), alSym("i64"), []any{alSym("-"), 19, alSym("sig")}}},
													[]any{
														alSym("while"),
														[]any{
															alSym("and"),
															[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("slen")},
															[]any{alSym(">="), alSym("sig_rem"), 8},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("v0"),
																	alSym("i64"),
																	[]any{
																		alSym("xor"),
																		[]any{alSym("load"), alSym("i64"), alSym("p"), alSym("i")},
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
																[]any{alSym("set!"), alSym("saw_digit"), 1},
																[]any{
																	alSym("set!"),
																	alSym("w"),
																	[]any{alSym("+"), []any{alSym("*"), alSym("w"), 100000000}, alSym("d8")},
																},
																[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
																[]any{alSym("set!"), alSym("sig_rem"), []any{alSym("-"), alSym("sig_rem"), 8}},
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
															alSym("let*"),
															[]any{
																[]any{
																	alSym("ch4"),
																	alSym("i64"),
																	[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), alSym("i")}},
																},
																[]any{alSym("mask4"), alSym("i64"), 4042322160},
																[]any{alSym("ascii4"), alSym("i64"), 808464432},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("=="),
																	[]any{
																		alSym("or"),
																		[]any{alSym("xor"), []any{alSym("and"), alSym("ch4"), alSym("mask4")}, alSym("ascii4")},
																		[]any{
																			alSym("xor"),
																			[]any{alSym("and"), []any{alSym("+"), alSym("ch4"), 101058054}, alSym("mask4")},
																			alSym("ascii4"),
																		},
																	},
																	0,
																},
																[]any{
																	alSym("let*"),
																	[]any{
																		[]any{alSym("v0"), alSym("i64"), []any{alSym("and"), alSym("ch4"), 252645135}},
																		[]any{
																			alSym("v1"),
																			alSym("i64"),
																			[]any{
																				alSym("+"),
																				[]any{alSym("*"), []any{alSym("and"), alSym("v0"), 16711935}, 10},
																				[]any{alSym("and"), []any{alSym("shr"), alSym("v0"), 8}, 16711935},
																			},
																		},
																		[]any{
																			alSym("d4"),
																			alSym("i64"),
																			[]any{
																				alSym("+"),
																				[]any{alSym("*"), []any{alSym("and"), alSym("v1"), 65535}, 100},
																				[]any{alSym("shr"), alSym("v1"), 16},
																			},
																		},
																	},
																	[]any{alSym("set!"), alSym("saw_digit"), 1},
																	[]any{
																		alSym("set!"),
																		alSym("w"),
																		[]any{alSym("+"), []any{alSym("*"), alSym("w"), 10000}, alSym("d4")},
																	},
																	[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
																	[]any{alSym("set!"), alSym("sig_rem"), []any{alSym("-"), alSym("sig_rem"), 4}},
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
																		[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
																		48,
																	},
																},
															},
															[]any{alSym("if"), []any{alSym("u>="), alSym("d"), 10}, []any{alSym("break")}},
															[]any{alSym("set!"), alSym("saw_digit"), 1},
															[]any{
																alSym("if"),
																[]any{alSym("<="), alSym("sig_rem"), 0},
																[]any{alSym("progn"), []any{alSym("set!"), alSym("bad"), 1}, []any{alSym("break")}},
															},
															[]any{
																alSym("set!"),
																alSym("w"),
																[]any{alSym("+"), []any{alSym("*"), alSym("w"), 10}, alSym("d")},
															},
															[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
															[]any{alSym("set!"), alSym("sig_rem"), []any{alSym("-"), alSym("sig_rem"), 1}},
														},
													},
													[]any{alSym("set!"), alSym("exp"), []any{alSym("-"), alSym("frac_start"), alSym("i")}},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("bad"), 0},
												[]any{alSym("<"), alSym("i"), alSym("slen")},
											},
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
													alSym("let"),
													[]any{
														[]any{alSym("e_neg"), alSym("i64"), 0},
														[]any{alSym("e_val"), alSym("i64"), 0},
														[]any{alSym("e_dig"), alSym("i64"), 0},
													},
													[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
													[]any{
														alSym("if"),
														[]any{alSym("<"), alSym("i"), alSym("slen")},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("ce1"),
																	alSym("i64"),
																	[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
																},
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
																		[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
																		48,
																	},
																},
															},
															[]any{alSym("if"), []any{alSym("u>="), alSym("d"), 10}, []any{alSym("break")}},
															[]any{
																alSym("if"),
																[]any{alSym(">="), alSym("e_dig"), 4},
																[]any{alSym("progn"), []any{alSym("set!"), alSym("bad"), 1}, []any{alSym("break")}},
															},
															[]any{
																alSym("set!"),
																alSym("e_val"),
																[]any{alSym("+"), []any{alSym("*"), alSym("e_val"), 10}, alSym("d")},
															},
															[]any{alSym("set!"), alSym("e_dig"), []any{alSym("+"), alSym("e_dig"), 1}},
															[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("e_dig"), 0},
														[]any{alSym("set!"), alSym("bad"), 1},
														[]any{
															alSym("set!"),
															alSym("exp"),
															[]any{
																alSym("+"),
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
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("bad"), 0},
												[]any{alSym("=="), alSym("i"), alSym("slen")},
												[]any{alSym("!="), alSym("saw_digit"), 0},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("w"), 0},
													[]any{alSym("tailcall"), "rt_f64_box", []any{alSym("bits->f64"), alSym("neg")}},
												},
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
																alSym("if"),
																[]any{alSym("<"), alSym("exp"), 0},
																[]any{
																	alSym("set!"),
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
														},
														[]any{
															alSym("tailcall"),
															"rt_f64_box",
															[]any{
																alSym("bits->f64"),
																[]any{alSym("or"), []any{alSym("f64->bits"), alSym("f")}, alSym("neg")},
															},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym(">="), alSym("exp"), -342},
														[]any{alSym("<="), alSym("exp"), 308},
													},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("res"), alSym("i64"), []any{alSym("call"), "rt_el_core", alSym("w"), alSym("exp")}}},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("res"), -1},
															[]any{alSym("tailcall"), "rt_f64_parse_exact", alSym("s")},
														},
														[]any{
															alSym("tailcall"),
															"rt_f64_box",
															[]any{alSym("bits->f64"), []any{alSym("or"), alSym("res"), alSym("neg")}},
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
				[]any{alSym("tailcall"), "rt_w1n_f64_parse_general", alSym("s"), alSym("slen")},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_f64_parse_general",
				[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("slen"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
						},
						[]any{alSym("i"), alSym("i64"), 0},
						[]any{alSym("neg"), alSym("i64"), 0},
						[]any{alSym("saw_digit"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
								},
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
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("i"), alSym("slen")},
						[]any{alSym("tailcall"), "rt_f64_box", []any{alSym("bits->f64"), 0}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c0"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
							},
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
						alSym("if"),
						[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("i")}, 3},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c0n"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), []any{alSym("-"), alSym("c0n"), 48}, 10},
									[]any{alSym("!="), alSym("c0n"), 46},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("c1"), alSym("i64"), []any{alSym("or"), alSym("c0n"), 32}},
										[]any{
											alSym("c2"),
											alSym("i64"),
											[]any{
												alSym("or"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("i"), 1}},
												},
												32,
											},
										},
										[]any{
											alSym("c3"),
											alSym("i64"),
											[]any{
												alSym("or"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("i"), 2}},
												},
												32,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("c1"), 110},
											[]any{alSym("=="), alSym("c2"), 97},
											[]any{alSym("=="), alSym("c3"), 110},
										},
										[]any{alSym("tailcall"), "rt_f64_box", []any{alSym("bits->f64"), 9221120237041090560}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("c1"), 105},
											[]any{alSym("=="), alSym("c2"), 110},
											[]any{alSym("=="), alSym("c3"), 102},
										},
										[]any{
											alSym("tailcall"),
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
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("mant"), alSym("i64"), 0},
							[]any{alSym("sig_cnt"), alSym("i64"), 0},
							[]any{alSym("dec_exp"), alSym("i64"), 0},
							[]any{alSym("trunc_f"), alSym("i64"), 0},
						},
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
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("and"),
												[]any{alSym("or"), alSym("v0"), []any{alSym("+"), alSym("v0"), 434041037028460038}},
												-1085102592571150096,
											},
											0,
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
												alSym("mant"),
												[]any{alSym("+"), []any{alSym("*"), alSym("mant"), 100000000}, alSym("d8")},
											},
											[]any{alSym("set!"), alSym("sig_cnt"), []any{alSym("+"), alSym("sig_cnt"), 8}},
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
											[]any{
												alSym("set!"),
												alSym("mant"),
												[]any{alSym("+"), []any{alSym("*"), alSym("mant"), 10}, alSym("d")},
											},
											[]any{alSym("set!"), alSym("sig_cnt"), []any{alSym("+"), alSym("sig_cnt"), 1}},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("dec_exp"), []any{alSym("+"), alSym("dec_exp"), 1}},
											[]any{alSym("if"), []any{alSym("!="), alSym("d"), 0}, []any{alSym("set!"), alSym("trunc_f"), 1}},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("i"), alSym("slen")},
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
									46,
								},
							},
							[]any{
								alSym("progn"),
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
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{
														alSym("and"),
														[]any{alSym("or"), alSym("v0"), []any{alSym("+"), alSym("v0"), 434041037028460038}},
														-1085102592571150096,
													},
													0,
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
													[]any{alSym("set!"), alSym("saw_digit"), 1},
													[]any{
														alSym("set!"),
														alSym("mant"),
														[]any{alSym("+"), []any{alSym("*"), alSym("mant"), 100000000}, alSym("d8")},
													},
													[]any{alSym("set!"), alSym("sig_cnt"), []any{alSym("+"), alSym("sig_cnt"), 8}},
													[]any{alSym("set!"), alSym("dec_exp"), []any{alSym("-"), alSym("dec_exp"), 8}},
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
													[]any{
														alSym("set!"),
														alSym("mant"),
														[]any{alSym("+"), []any{alSym("*"), alSym("mant"), 10}, alSym("d")},
													},
													[]any{alSym("set!"), alSym("sig_cnt"), []any{alSym("+"), alSym("sig_cnt"), 1}},
													[]any{alSym("set!"), alSym("dec_exp"), []any{alSym("-"), alSym("dec_exp"), 1}},
												},
												[]any{alSym("if"), []any{alSym("!="), alSym("d"), 0}, []any{alSym("set!"), alSym("trunc_f"), 1}},
											},
											[]any{alSym("set!"), alSym("dec_exp"), []any{alSym("-"), alSym("dec_exp"), 1}},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ce"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("ce"), 101}, []any{alSym("=="), alSym("ce"), 69}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("e_neg"), alSym("i64"), 0}, []any{alSym("e_val"), alSym("i64"), 0}},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("i"), alSym("slen")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("ce1"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
													},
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
											alSym("if"),
											[]any{alSym("!="), alSym("e_neg"), 0},
											[]any{alSym("set!"), alSym("e_val"), []any{alSym("-"), 0, alSym("e_val")}},
										},
										[]any{alSym("set!"), alSym("dec_exp"), []any{alSym("+"), alSym("dec_exp"), alSym("e_val")}},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("mant"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("z_neg"),
										alSym("i64"),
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
								},
								[]any{
									alSym("tailcall"),
									"rt_f64_box",
									[]any{
										alSym("bits->f64"),
										[]any{alSym("if"), []any{alSym("!="), alSym("z_neg"), 0}, -9223372036854775808, 0},
									},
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
									alSym("let"),
									[]any{[]any{alSym("fb"), alSym("i64"), []any{alSym("f64->bits"), alSym("f")}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("neg"), 0},
										[]any{alSym("set!"), alSym("fb"), []any{alSym("xor"), alSym("fb"), -9223372036854775808}},
									},
									[]any{alSym("tailcall"), "rt_f64_box", []any{alSym("bits->f64"), alSym("fb")}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("dec_exp"), 308},
							[]any{
								alSym("tailcall"),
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
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("dec_exp"), -342},
							[]any{
								alSym("tailcall"),
								"rt_f64_box",
								[]any{
									alSym("bits->f64"),
									[]any{alSym("if"), []any{alSym("!="), alSym("neg"), 0}, -9223372036854775808, 0},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("res"),
									alSym("i64"),
									[]any{alSym("call"), "rt_el_core", alSym("mant"), alSym("dec_exp")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("res"), -1},
								[]any{alSym("tailcall"), "rt_f64_parse_exact", alSym("s")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("trunc_f"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("res2"),
											alSym("i64"),
											[]any{alSym("call"), "rt_el_core", []any{alSym("+"), alSym("mant"), 1}, alSym("dec_exp")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("res"), alSym("res2")},
										[]any{alSym("tailcall"), "rt_f64_parse_exact", alSym("s")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("neg"), 0},
								[]any{alSym("set!"), alSym("res"), []any{alSym("xor"), alSym("res"), -9223372036854775808}},
							},
							[]any{alSym("tailcall"), "rt_f64_box", []any{alSym("bits->f64"), alSym("res")}},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1n_f64_parse_sb",
				[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("slen"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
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
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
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
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("tailcall"), "rt_w1n_f64_parse_sb", alSym("s"), alSym("slen")},
					},
					[]any{alSym("tailcall"), "rt_f64_parse_fast_raw", alSym("s"), alSym("slen")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_vref_f64s",
				[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_num"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 248}, 120},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("i"), 0},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("i"), 0},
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
										alSym("f"),
										alSym("f64"),
										[]any{
											alSym("load"),
											alSym("f64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
											[]any{alSym("+"), 8, []any{alSym("*"), alSym("i"), 8}},
										},
									},
								},
								[]any{alSym("tailcall"), "rt_f64_box", alSym("f")},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_vref_i64s",
				[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_num"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 248}, 152},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("i"), 0},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("i"), 0},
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
										alSym("v"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
											[]any{alSym("+"), 8, []any{alSym("*"), alSym("i"), 8}},
										},
									},
								},
								[]any{alSym("tailcall"), "rt_i64_to_val", alSym("v")},
							},
						},
					},
				},
			},
		}))))))))))),
	)
}

