// [Alien pure view (rust) | 22 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored

/// Stage-0 tail-recursive helper extracting fixed-width little-endian bytes from an integer.
pub fn xa_air_rt_w1n_u64_bytes(v: Val, k: Val, acc: Val) -> Val {
    if (k <= 0) {
        reverse(acc)
    } else {
        let q = al_div(v, 256);
        xa_air_rt_w1n_u64_bytes(q, (k - 1), cons((v - (q * 256)), acc))
    }
}

/// Flattens a list of 64-bit unsigned table entries into contiguous little-endian raw bytes.
pub fn xa_air_rt_w1n_u64s_bytes(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let bs = xa_air_rt_w1n_u64_bytes(head(xs), 8, None);
        xa_air_rt_w1n_u64s_bytes(tail(xs), xa_rev_prepend(bs, acc))
    }
}

/// Returns the Ryu compressed 128-bit positive power-of-5 base table (26 u64 words) for f64 formatting.
pub fn xa_air_rt_w1n_ryu_bsp_list() -> Val {
    vec![
        0,
        1152921504606846976,
        0,
        1490116119384765625,
        1032610780636961552,
        1925929944387235853,
        7910200175544436838,
        1244603055572228341,
        bigint("16941905809032713930"),
        1608611746708759036,
        bigint("13024893955298202172"),
        2079081953128979843,
        6607496772837067824,
        1343575221513417750,
        bigint("17332926989895652603"),
        1736530273035216783,
        bigint("13037379183483547984"),
        2244412773384604712,
        1605989338741628675,
        1450417759929778918,
        bigint("9630225068416591280"),
        1874621017369538693,
        665883850346957067,
        1211445438634777304,
        bigint("14931890668723713708"),
        1565756531257009982
    ]
}

/// Returns the Ryu compressed 128-bit inverse power-of-5 base table (30 u64 words) for f64 formatting.
pub fn xa_air_rt_w1n_ryu_binv_list() -> Val {
    vec![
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
        bigint("17965325103354776697"),
        1278668206209430417,
        8928596168509315048,
        1978643211784836272,
        bigint("10075671573058298858"),
        1530901034580419511,
        597001226353042382,
        1184477304306571148,
        1527430471115325346,
        1832889850782397517,
        bigint("12533209867169019542"),
        1418129833677084982,
        5577825024675947042,
        2194449627517475473,
        bigint("11006974540203867551"),
        1697873161311732311,
        bigint("10313493231639821582"),
        1313665730009899186,
        bigint("12701016819766672773"),
        2032799256770390445
    ]
}

/// Returns the Ryu carry/correction words used to reconstruct full-precision positive power-of-5 factors.
pub fn xa_air_rt_w1n_ryu_csp_list() -> Val {
    vec![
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
        261
    ]
}

/// Returns the Ryu carry/correction words used to reconstruct full-precision inverse power-of-5 factors.
pub fn xa_air_rt_w1n_ryu_cinv_list() -> Val {
    vec![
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
        84148496
    ]
}

/// Generates exact 64-bit powers of 5 (5^0..5^(n-1)) for Ryu scaling and Eisel-Lemire decimal parsing.
pub fn xa_air_rt_w1n_p5_list_loop(n: Val, cur: Val, acc: Val) -> Val {
    if (n <= 0) {
        reverse(acc)
    } else {
        xa_air_rt_w1n_p5_list_loop((n - 1), (cur * 5), cons(cur, acc))
    }
}

/// Cache the first 64 exact Ryu factors per direction. e is the leading power of two in 5^q.
/// Larger exponents still use the compact tables; both paths return the same 125-bit factor.
pub fn xa_air_rt_w1n_ryu_hot(q: Val, p: Val, e: Val, inv: Val, acc: Val) -> Val {
    if (q >= 64) {
        reverse(acc)
    } else {
        let v = if al_truthy(inv) {
            (al_div((e * bigint("42535295865117307932921825928971026432")), p) + 1)
        } else {
            al_div((p * bigint("21267647932558653966460912964485513216")), e)
        };
        let u = bigint("18446744073709551616");
        let next = (p * 5);
        let e4 = (e * 4);
        xa_air_rt_w1n_ryu_hot((q + 1), next, (if (next >= (e4 * 2)) { (e4 * 2) } else { e4 }), inv, cons(al_div(v, u), cons(al_mod(v, u), acc)))
    }
}

/// Multiplicative-inverse divisibility pairs for 5^p, p = 0..23: (inv(5)^p mod 2^64, floor((2^64 - 1) / 5^p)). A u64 v is
/// a multiple of 5^p exactly when (v * inv) mod 2^64 <= the bound, the O(1) form of Ryu's 5^q trailing-zero loops.
pub fn xa_air_rt_w1n_p5div_list(p: Val, inv: Val, p5: Val, acc: Val) -> Val {
    if (p > 23) {
        reverse(acc)
    } else {
        xa_air_rt_w1n_p5div_list((p + 1), al_mod((inv * bigint("14757395258967641293")), bigint("18446744073709551616")), (p5 * 5), cons(al_div(bigint("18446744073709551615"), p5), cons(inv, acc)))
    }
}

/// Returns IEEE-754 bit patterns for exact f64 powers of 10 (10^0..10^22) for fast float conversion.
pub fn xa_air_rt_w1n_f64_pow10_list() -> Val {
    vec![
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
        4936209963552724370
    ]
}

/// Returns the 20 unsigned 64-bit powers of ten (10^0..10^19) emitted into `rt_d_ryu_pow10_u64`: Ryu digit counts,
/// fraction splits and the floor(log10) of any u64 interval width index it directly.
pub fn xa_air_rt_w1n_pow10_u64_list() -> Val {
    vec![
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
        bigint("10000000000000000000")
    ]
}

/// Public export returning Wave 1 Numerics static (data ...) forms: special-float/error strings,
/// 2-digit decimal pair table, exact f64 powers of 10, and compressed Ryu tables.
pub fn xa_air_rt_w1n_data() -> Val {
    vec![
        vec![
            sym("data"),
            "rt_d_msg_f64_int",
            "string",
            "f64->int: value is NaN, infinite, or outside the 64-bit integer range\n"
        ],
        vec![sym("data"), "rt_d_nan", "string", "nan"],
        vec![sym("data"), "rt_d_inf", "string", "inf"],
        vec![sym("data"), "rt_d_neg_inf", "string", "-inf"],
        vec![sym("data"), "rt_d_pos_zero", "string", "0.0"],
        vec![sym("data"), "rt_d_neg_zero", "string", "-0.0"],
        vec![sym("data"), "rt_d_zero_str", "string", "0"],
        vec![sym("data"), "rt_d_w1n_sb_mem", "string", "Sandbox memory limit exceeded"],
        vec![
            sym("data"),
            "rt_d_digits100",
            "string",
            "00010203040506070809101112131415161718192021222324252627282930313233343536373839404142434445464748495051525354555657585960616263646566676869707172737475767778798081828384858687888990919293949596979899"
        ],
        vec![
            sym("data"),
            "rt_d_f64_pow10",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_f64_pow10_list(), None)
        ],
        vec![
            sym("data"),
            "rt_d_w1n_ryu_hot_pos",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, None, None), None)
        ],
        vec![
            sym("data"),
            "rt_d_w1n_ryu_hot_inv",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, true, None), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_pow10_u64",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_pow10_u64_list(), None)
        ],
        vec![
            sym("data"),
            "rt_d_w1n_p5div",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_p5div_list(0, 1, 1, None), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_p5",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_p5_list_loop(26, 1, None), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_bsp",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_bsp_list(), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_binv",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_binv_list(), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_csp",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_csp_list(), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_cinv",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_cinv_list(), None)
        ]
    ]
}

/// Scan a bounded byte span once. A non-fixnum result encodes the first digit's offset and the minus flag.
pub fn xa_air_rt_w1n_parse_fixnum_fast_routine() -> Val {
    vec![
        sym("routine"),
        "rt_w1n_parse_fixnum_fast",
        vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard")],
        vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("ret"), 0]],
        vec![
            sym("let*"),
            vec![
                vec![sym("end"), sym("i64"), vec![sym("+"), sym("buf"), sym("n")]],
                vec![sym("p"), sym("i64"), sym("buf")],
                vec![sym("c"), sym("i64"), 0],
                vec![sym("mask"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("u<"), sym("p"), sym("end")],
                vec![
                    sym("set!"),
                    sym("c"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p")], 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("c"), 32],
                        vec![sym("!="), sym("c"), 10],
                        vec![sym("!="), sym("c"), 9],
                        vec![sym("!="), sym("c"), 13]
                    ],
                    vec![sym("break")]
                ],
                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]]
            ],
            vec![sym("if"), vec![sym("u>="), sym("p"), sym("end")], vec![sym("ret"), 0]],
            vec![
                sym("if"),
                vec![sym("=="), sym("c"), 45],
                vec![
                    sym("progn"),
                    vec![sym("set!"), sym("mask"), -1],
                    vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("c"), 43],
                    vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("u>"), vec![sym("-"), sym("end"), sym("p")], 18],
                vec![
                    sym("ret"),
                    vec![
                        sym("or"),
                        vec![sym("shl"), vec![sym("-"), sym("p"), sym("buf")], 2],
                        vec![sym("select"), vec![sym("=="), sym("mask"), 0], 1, 3]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("acc"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("p"), sym("end")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("d"),
                                sym("i64"),
                                vec![
                                    sym("-"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p")], 0]],
                                    48
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("u>"), sym("d"), 9], vec![sym("break")]],
                        vec![sym("set!"), sym("acc"), vec![sym("+"), vec![sym("*"), sym("acc"), 10], sym("d")]],
                        vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![sym("shl"), vec![sym("-"), vec![sym("xor"), sym("acc"), sym("mask")], sym("mask")], 3]
                ]
            ]
        ]
    ]
}

/// Typed Alien-S decimal exponent scanner leaf (`(slice u8) pos -> i64`, `noguard`, checked `at` proven in bounds).
/// Shared by `rt_el_scan` and `rt_f64_parse_exact`; parses `e`/`E`, optional sign, and digits clamped once `e_val > 10^14`.
pub fn xa_air_rt_w1n_scan_dec_exp_routine() -> Val {
    xa_air_rt_s_expand(
        vec![
            sym("def"),
            sym("rt_w1n_scan_dec_exp"),
            vec![vec![sym("s"), vec![sym("slice"), sym("u8")]], vec![sym("pos"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("n"), sym("i64"), vec![sym("len"), sym("s")]],
                    vec![sym("i"), sym("i64"), sym("pos")],
                    vec![sym("e_val"), sym("i64"), 0],
                    vec![sym("e_neg"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                    vec![sym("return"), 0]
                ],
                vec![
                    sym("let*"),
                    vec![vec![sym("ce"), sym("i64"), vec![sym("at"), sym("s"), sym("i")]]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("ce"), 101], vec![sym("!="), sym("ce"), 69]],
                        vec![sym("return"), 0]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("i"), sym("n")],
                        vec![
                            sym("let*"),
                            vec![vec![sym("ce1"), sym("i64"), vec![sym("at"), sym("s"), sym("i")]]],
                            vec![
                                sym("if"),
                                vec![sym("="), sym("ce1"), 45],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("e_neg"), 1],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("="), sym("ce1"), 43],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("n")],
                        vec![
                            sym("let*"),
                            vec![vec![sym("d"), sym("i64"), vec![sym("-"), vec![sym("at"), sym("s"), sym("i")], 48]]],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("d"), 9],
                                vec![
                                    sym("return"),
                                    vec![sym("if"), vec![sym("!="), sym("e_neg"), 0], vec![sym("-"), 0, sym("e_val")], sym("e_val")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("e_val"), 100000000000000],
                                vec![sym("set!"), sym("e_val"), vec![sym("+"), vec![sym("*"), sym("e_val"), 10], sym("d")]]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![
                        sym("return"),
                        vec![sym("if"), vec![sym("!="), sym("e_neg"), 0], vec![sym("-"), 0, sym("e_val")], sym("e_val")]
                    ]
                ]
            ]
        ]
    )
}

/// Alien-S let* bindings converting r (< 10^8) into its eight ASCII digits as the i64 `out`, first digit in the low byte,
/// with no table loads: 4+4 digits into 32-bit lanes, 2+2 into 16-bit lanes, then tens/ones bytes plus '0'. Lane
/// products stay below their lane width, so no carry crosses lanes.
pub fn xa_air_rt_w1n_swar8_binds(r: Val, out: Val) -> Val {
    vec![
        vec![sym("sw_h"), sym("i64"), vec![sym("shr"), vec![sym("*"), r, 109951163], 40]],
        vec![
            sym("sw_v"),
            sym("i64"),
            vec![
                sym("or"),
                sym("sw_h"),
                vec![sym("shl"), vec![sym("-"), r, vec![sym("*"), sym("sw_h"), 10000]], 32]
            ]
        ],
        vec![
            sym("sw_t"),
            sym("i64"),
            vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("sw_v"), 10486], 20], 545460846719]
        ],
        vec![
            sym("sw_w"),
            sym("i64"),
            vec![sym("+"), vec![sym("shl"), sym("sw_v"), 16], vec![sym("*"), sym("sw_t"), -6553599]]
        ],
        vec![
            sym("sw_d"),
            sym("i64"),
            vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("sw_w"), 103], 10], 4222189076152335]
        ],
        vec![
            out,
            sym("i64"),
            vec![
                sym("+"),
                vec![sym("+"), vec![sym("shl"), sym("sw_w"), 8], vec![sym("*"), sym("sw_d"), -2559]],
                3472328296227680304
            ]
        ]
    ]
}

/// Alien-S statement writing the k (>= 1) decimal digits of x (x < 10^k, leading zeros kept) so they end just before
/// `end`, right to left, eight SWAR digits per 8-byte store; the leftmost store may put up to seven '0' bytes before
/// the run, so callers write runs right to left and their fixed characters last.
pub fn xa_air_rt_w1n_run_stmt(x: Val, k: Val, end: Val) -> Val {
    vec![
        sym("let"),
        vec![
            vec![sym("rx"), sym("i64"), x],
            vec![sym("rk"), sym("i64"), k],
            vec![sym("re"), sym("ptr"), end]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("rk"), 1],
            vec![
                sym("store"),
                sym("i8"),
                sym("re"),
                -1,
                vec![sym("trunc"), sym("i8"), vec![sym("+"), sym("rx"), 48]]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("rk"), 0],
                cons(
                    sym("let*"),
                    cons(
                        cons(
                            vec![
                                sym("q"),
                                sym("i64"),
                                vec![sym("shr"), vec![sym("umulh"), sym("rx"), -6067343680855748867], 26]
                            ],
                            cons(
                                vec![sym("rr"), sym("i64"), vec![sym("-"), sym("rx"), vec![sym("*"), sym("q"), 100000000]]],
                                xa_air_rt_w1n_swar8_binds(sym("rr"), sym("dw"))
                            )
                        ),
                        vec![
                            vec![sym("store"), sym("i64"), sym("re"), -8, sym("dw")],
                            vec![sym("set!"), sym("rx"), sym("q")],
                            vec![sym("set!"), sym("re"), vec![sym("ptr+"), sym("re"), -8]],
                            vec![sym("set!"), sym("rk"), vec![sym("-"), sym("rk"), 8]]
                        ]
                    )
                )
            ]
        ]
    ]
}

/// Ryu core routine `hdr` for positive finite non-zero f64 bits: picks the 125-bit factor and the trailing-zero facts,
/// forms the three bounds and tail calls rt_w1n_ryu_shorten. hot = t builds rt_ryu_format, a call-free leaf for exponents >= 2 whose factor is
/// in the 64-entry hot tables (anything else tail calls rt_ryu); hot = nil builds the general rt_ryu (subnormals,
/// cold exponents via rt_ryu_ent_mv). O(1) inverse-multiply tests (rt_d_w1n_p5div) replace the 5^q loops.
pub fn xa_air_rt_w1n_ryu_format_routine(hdr: Val, hot: Val) -> Val {
    append(
        hdr,
        vec![
            cons(
                sym("let*"),
                cons(
                    append(
                        if al_truthy(hot) {
                            vec![
                                vec![sym("ieee_exp"), sym("i64"), vec![sym("shr"), sym("abs_bits"), 52]],
                                vec![sym("ieee_mant"), sym("i64"), vec![sym("and"), sym("abs_bits"), 4503599627370495]],
                                vec![sym("m2"), sym("i64"), vec![sym("or"), sym("ieee_mant"), 4503599627370496]],
                                vec![sym("e2"), sym("i64"), vec![sym("-"), sym("ieee_exp"), 1077]],
                                vec![sym("mm_shift"), sym("i64"), vec![sym("select"), vec![sym("!="), sym("ieee_mant"), 0], 1, 0]]
                            ]
                        } else {
                            vec![
                                vec![sym("ieee_exp"), sym("i64"), vec![sym("shr"), sym("abs_bits"), 52]],
                                vec![sym("ieee_mant"), sym("i64"), vec![sym("and"), sym("abs_bits"), 4503599627370495]],
                                vec![
                                    sym("m2"),
                                    sym("i64"),
                                    vec![
                                        sym("select"),
                                        vec![sym("=="), sym("ieee_exp"), 0],
                                        sym("ieee_mant"),
                                        vec![sym("or"), sym("ieee_mant"), 4503599627370496]
                                    ]
                                ],
                                vec![
                                    sym("e2"),
                                    sym("i64"),
                                    vec![sym("-"), vec![sym("select"), vec![sym("=="), sym("ieee_exp"), 0], 1, sym("ieee_exp")], 1077]
                                ],
                                vec![
                                    sym("mm_shift"),
                                    sym("i64"),
                                    vec![
                                        sym("select"),
                                        vec![sym("or"), vec![sym("!="), sym("ieee_mant"), 0], vec![sym("u<="), sym("ieee_exp"), 1]],
                                        1,
                                        0
                                    ]
                                ]
                            ]
                        },
                        vec![
                            vec![sym("even"), sym("i64"), vec![sym("xor"), vec![sym("and"), sym("ieee_mant"), 1], 1]],
                            vec![sym("mv"), sym("i64"), vec![sym("shl"), sym("m2"), 2]],
                            vec![sym("ix"), sym("i64"), 0],
                            vec![sym("tbl"), sym("i64"), 0],
                            vec![
                                sym("jf"),
                                sym("i64"),
                                vec![
                                    sym("or"),
                                    vec![sym("shl"), sym("sign"), 8],
                                    vec![sym("or"), vec![sym("shl"), sym("even"), 9], vec![sym("shl"), sym("mm_shift"), 13]]
                                ]
                            ]
                        ]
                    ),
                    append(
                        if al_truthy(hot) {
                            vec![
                                vec![
                                    sym("if"),
                                    vec![sym("u<="), sym("ieee_exp"), 1],
                                    vec![sym("tailcall"), "rt_ryu", sym("abs_bits"), sym("sign"), sym("buf")]
                                ]
                            ]
                        } else {
                            None
                        },
                        cons(
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("e2"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("q"),
                                            sym("i64"),
                                            vec![
                                                sym("-"),
                                                vec![sym("shr"), vec![sym("*"), sym("e2"), 78913], 18],
                                                vec![sym("select"), vec![sym(">"), sym("e2"), 3], 1, 0]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("ix"), sym("q")],
                                    vec![sym("set!"), sym("tbl"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1n_ryu_hot_inv"]]],
                                    vec![
                                        sym("set!"),
                                        sym("jf"),
                                        vec![
                                            sym("or"),
                                            sym("jf"),
                                            vec![
                                                sym("or"),
                                                vec![
                                                    sym("+"),
                                                    vec![
                                                        sym("-"),
                                                        vec![sym("+"), vec![sym("shr"), vec![sym("*"), sym("q"), 1217359], 19], sym("q")],
                                                        sym("e2")
                                                    ],
                                                    61
                                                ],
                                                vec![sym("shl"), sym("q"), 16]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<="), sym("q"), 21],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("dp"),
                                                    sym("ptr"),
                                                    vec![
                                                        sym("ptr+"),
                                                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1n_p5div"]]],
                                                        vec![sym("shl"), sym("q"), 4]
                                                    ]
                                                ],
                                                vec![sym("inv"), sym("i64"), vec![sym("load"), sym("i64"), sym("dp"), 0]],
                                                vec![sym("lim"), sym("i64"), vec![sym("load"), sym("i64"), sym("dp"), 8]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u<="), vec![sym("*"), sym("mv"), -3689348814741910323], 3689348814741910323],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<="), vec![sym("*"), sym("mv"), sym("inv")], sym("lim")],
                                                    vec![sym("set!"), sym("jf"), vec![sym("or"), sym("jf"), 1024]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("even"), 0],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("u<="),
                                                            vec![sym("*"), vec![sym("-"), sym("mv"), vec![sym("+"), 1, sym("mm_shift")]], sym("inv")],
                                                            sym("lim")
                                                        ],
                                                        vec![sym("set!"), sym("jf"), vec![sym("or"), sym("jf"), 2048]]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("u<="), vec![sym("*"), vec![sym("+"), sym("mv"), 2], sym("inv")], sym("lim")],
                                                        vec![sym("set!"), sym("jf"), vec![sym("or"), sym("jf"), 4096]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ae2"), sym("i64"), vec![sym("-"), 0, sym("e2")]],
                                        vec![
                                            sym("q"),
                                            sym("i64"),
                                            vec![
                                                sym("-"),
                                                vec![sym("shr"), vec![sym("*"), sym("ae2"), 732923], 20],
                                                vec![sym("select"), vec![sym(">"), sym("ae2"), 1], 1, 0]
                                            ]
                                        ],
                                        vec![sym("ii"), sym("i64"), vec![sym("-"), sym("ae2"), sym("q")]]
                                    ],
                                    vec![sym("set!"), sym("ix"), sym("ii")],
                                    vec![sym("set!"), sym("tbl"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1n_ryu_hot_pos"]]],
                                    vec![
                                        sym("set!"),
                                        sym("jf"),
                                        vec![
                                            sym("or"),
                                            sym("jf"),
                                            vec![
                                                sym("or"),
                                                vec![
                                                    sym("+"),
                                                    vec![sym("-"), sym("q"), vec![sym("shr"), vec![sym("*"), sym("ii"), 1217359], 19]],
                                                    60
                                                ],
                                                vec![sym("shl"), vec![sym("+"), sym("q"), sym("e2")], 16]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<="), sym("q"), 1],
                                        vec![
                                            sym("set!"),
                                            sym("jf"),
                                            vec![sym("or"), sym("jf"), vec![sym("select"), vec![sym("!="), sym("even"), 0], 3072, 5120]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("q"), 63],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("and"), sym("mv"), vec![sym("-"), vec![sym("shl"), 1, sym("q")], 1]], 0],
                                                vec![sym("set!"), sym("jf"), vec![sym("or"), sym("jf"), 1024]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            if al_truthy(hot) {
                                vec![
                                    vec![
                                        sym("if"),
                                        vec![sym("u>="), sym("ix"), 64],
                                        vec![sym("tailcall"), "rt_ryu", sym("abs_bits"), sym("sign"), sym("buf")]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("ep"),
                                                sym("ptr"),
                                                vec![sym("ptr+"), vec![sym("i64->ptr"), sym("tbl")], vec![sym("shl"), sym("ix"), 4]]
                                            ],
                                            vec![sym("elo"), sym("i64"), vec![sym("load"), sym("i64"), sym("ep"), 0]],
                                            vec![sym("ehi"), sym("i64"), vec![sym("load"), sym("i64"), sym("ep"), 8]]
                                        ],
                                        xa_air_rt_w1n_ryu_mul_let()
                                    ]
                                ]
                            } else {
                                vec![
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("elo"), sym("i64")], vec![sym("ehi"), sym("i64")]],
                                        vec![
                                            sym("call"),
                                            "rt_ryu_ent_mv",
                                            sym("ix"),
                                            vec![sym("select"), vec![sym(">="), sym("e2"), 0], 1, 0]
                                        ],
                                        xa_air_rt_w1n_ryu_mul_let()
                                    ]
                                ]
                            }
                        )
                    )
                )
            )
        ]
    )
}

/// Ryu bounds once the 125-bit factor E = (elo, ehi) is known: one 64x128-bit multiply each gives vr = floor(mv*E /
/// 2^(64+jj)), vp (from mv + 2, minus vp_adj) and vm (from mv - 1 - mm_shift). jf packs jj (bits 0..5), sign (8),
/// even (9), vr_tz (10), vm_tz (11), vp_adj (12), mm_shift (13) and the decimal exponent (bits 16.., signed).
pub fn xa_air_rt_w1n_ryu_mul_let() -> Val {
    vec![
        sym("let*"),
        vec![
            vec![sym("jj"), sym("i64"), vec![sym("and"), sym("jf"), 63]],
            vec![sym("sh"), sym("i64"), vec![sym("-"), 64, sym("jj")]],
            vec![sym("rl"), sym("i64"), vec![sym("*"), sym("mv"), sym("ehi")]],
            vec![sym("rh"), sym("i64"), vec![sym("umulh"), sym("mv"), sym("ehi")]],
            vec![sym("rm"), sym("i64"), vec![sym("+"), sym("rl"), vec![sym("umulh"), sym("mv"), sym("elo")]]],
            vec![
                sym("vr"),
                sym("i64"),
                vec![
                    sym("or"),
                    vec![sym("shr"), sym("rm"), sym("jj")],
                    vec![
                        sym("shl"),
                        vec![sym("+"), sym("rh"), vec![sym("select"), vec![sym("u<"), sym("rm"), sym("rl")], 1, 0]],
                        sym("sh")
                    ]
                ]
            ],
            vec![sym("mp"), sym("i64"), vec![sym("+"), sym("mv"), 2]],
            vec![sym("pl"), sym("i64"), vec![sym("*"), sym("mp"), sym("ehi")]],
            vec![sym("ph"), sym("i64"), vec![sym("umulh"), sym("mp"), sym("ehi")]],
            vec![sym("pm"), sym("i64"), vec![sym("+"), sym("pl"), vec![sym("umulh"), sym("mp"), sym("elo")]]],
            vec![
                sym("vp"),
                sym("i64"),
                vec![
                    sym("-"),
                    vec![
                        sym("or"),
                        vec![sym("shr"), sym("pm"), sym("jj")],
                        vec![
                            sym("shl"),
                            vec![sym("+"), sym("ph"), vec![sym("select"), vec![sym("u<"), sym("pm"), sym("pl")], 1, 0]],
                            sym("sh")
                        ]
                    ],
                    vec![sym("and"), vec![sym("shr"), sym("jf"), 12], 1]
                ]
            ],
            vec![
                sym("mn"),
                sym("i64"),
                vec![sym("-"), sym("mv"), vec![sym("+"), 1, vec![sym("and"), vec![sym("shr"), sym("jf"), 13], 1]]]
            ],
            vec![sym("nl"), sym("i64"), vec![sym("*"), sym("mn"), sym("ehi")]],
            vec![sym("nh"), sym("i64"), vec![sym("umulh"), sym("mn"), sym("ehi")]],
            vec![sym("nm"), sym("i64"), vec![sym("+"), sym("nl"), vec![sym("umulh"), sym("mn"), sym("elo")]]]
        ],
        vec![
            sym("tailcall"),
            "rt_w1n_ryu_shorten",
            sym("vr"),
            sym("vp"),
            vec![
                sym("or"),
                vec![sym("shr"), sym("nm"), sym("jj")],
                vec![
                    sym("shl"),
                    vec![sym("+"), sym("nh"), vec![sym("select"), vec![sym("u<"), sym("nm"), sym("nl")], 1, 0]],
                    sym("sh")
                ]
            ],
            sym("jf"),
            sym("buf")
        ]
    ]
}

/// rt_ryu_emit_digits (`hdr`): lay out Ryu digits vr (< 10^17) with decimal exponent e10_tot as positional text for
/// exponents -4..14 and d.ddde+-X otherwise (a leading '-' when sign = 1), returning the length. Each layout writes
/// its digit runs right to left (one division splits off a fraction) and its fixed characters last; it needs 32
/// bytes at buf and 7 scratch bytes before it.
pub fn xa_air_rt_w1n_ryu_emit_routine(hdr: Val) -> Val {
    append(
        hdr,
        vec![
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("p10"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_pow10_u64"]]]
                    ],
                    vec![
                        sym("t0"),
                        sym("i64"),
                        vec![sym("shr"), vec![sym("*"), vec![sym("-"), 64, vec![sym("clz"), sym("vr")]], 1233], 12]
                    ],
                    vec![
                        sym("olen"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            sym("t0"),
                            vec![
                                sym("select"),
                                vec![sym("u>="), sym("vr"), vec![sym("loadx"), sym("i64"), sym("p10"), sym("t0"), 8, 0]],
                                1,
                                0
                            ]
                        ]
                    ],
                    vec![sym("exp"), sym("i64"), vec![sym("-"), vec![sym("+"), sym("e10_tot"), sym("olen")], 1]],
                    vec![sym("p"), sym("ptr"), vec![sym("ptr+"), sym("buf"), sym("sign")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("exp"), 15],
                    vec![
                        sym("let"),
                        vec![vec![sym("int_d"), sym("i64"), vec![sym("+"), sym("exp"), 1]]],
                        vec![
                            sym("if"),
                            vec![sym("u<="), sym("olen"), sym("int_d")],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), sym("p"), sym("olen"), 3472328296227680304],
                                vec![sym("store"), sym("i64"), sym("p"), vec![sym("+"), sym("olen"), 8], 3472328296227680304],
                                vec![sym("store"), sym("i16"), sym("p"), sym("int_d"), vec![sym("trunc"), sym("i16"), 12334]],
                                xa_air_rt_w1n_run_stmt(sym("vr"), sym("olen"), vec![sym("ptr+"), sym("p"), sym("olen")]),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("sign"), 0],
                                    vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                                ],
                                vec![sym("ret"), vec![sym("+"), vec![sym("+"), sym("sign"), sym("int_d")], 2]]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("pf"),
                                    sym("i64"),
                                    vec![sym("loadx"), sym("i64"), sym("p10"), vec![sym("-"), sym("olen"), sym("int_d")], 8, 0]
                                ],
                                vec![sym("ip"), sym("i64"), vec![sym("udiv"), sym("vr"), sym("pf")]]
                            ],
                            xa_air_rt_w1n_run_stmt(vec![sym("-"), sym("vr"), vec![sym("*"), sym("ip"), sym("pf")]], vec![sym("-"), sym("olen"), sym("int_d")], vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("olen"), 1]]),
                            xa_air_rt_w1n_run_stmt(sym("ip"), sym("int_d"), vec![sym("ptr+"), sym("p"), sym("int_d")]),
                            vec![sym("store"), sym("i8"), sym("p"), sym("int_d"), vec![sym("trunc"), sym("i8"), 46]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("sign"), 0],
                                vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                            ],
                            vec![sym("ret"), vec![sym("+"), vec![sym("+"), sym("sign"), sym("olen")], 1]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<"), vec![sym("+"), sym("exp"), 4], 4],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("p"), 0, 3472328296227680304],
                        xa_air_rt_w1n_run_stmt(sym("vr"), sym("olen"), vec![sym("ptr+"), sym("p"), vec![sym("-"), vec![sym("+"), sym("olen"), 1], sym("exp")]]),
                        vec![sym("store"), sym("i16"), sym("p"), 0, vec![sym("trunc"), sym("i16"), 11824]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sign"), 0],
                            vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                        ],
                        vec![
                            sym("ret"),
                            vec![sym("-"), vec![sym("+"), vec![sym("+"), sym("sign"), sym("olen")], 1], sym("exp")]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("kk"), sym("i64"), vec![sym("select"), vec![sym("=="), sym("olen"), 1], 2, sym("olen")]],
                        vec![
                            sym("xx"),
                            sym("i64"),
                            vec![sym("select"), vec![sym("=="), sym("olen"), 1], vec![sym("*"), sym("vr"), 10], sym("vr")]
                        ],
                        vec![
                            sym("pf"),
                            sym("i64"),
                            vec![sym("loadx"), sym("i64"), sym("p10"), vec![sym("-"), sym("kk"), 1], 8, 0]
                        ],
                        vec![sym("ip"), sym("i64"), vec![sym("udiv"), sym("xx"), sym("pf")]],
                        vec![
                            sym("aexp"),
                            sym("i64"),
                            vec![sym("select"), vec![sym("<"), sym("exp"), 0], vec![sym("-"), 0, sym("exp")], sym("exp")]
                        ],
                        vec![
                            sym("ew"),
                            sym("i64"),
                            vec![
                                sym("or"),
                                101,
                                vec![sym("shl"), vec![sym("select"), vec![sym("<"), sym("exp"), 0], 45, 43], 8]
                            ]
                        ],
                        vec![sym("el"), sym("i64"), 3]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("aexp"), 10],
                        vec![
                            sym("set!"),
                            sym("ew"),
                            vec![sym("or"), sym("ew"), vec![sym("shl"), vec![sym("+"), sym("aexp"), 48], 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("aexp"), 100],
                            vec![
                                sym("let"),
                                vec![vec![true, sym("i64"), vec![sym("shr"), vec![sym("*"), sym("aexp"), 103], 10]]],
                                vec![
                                    sym("set!"),
                                    sym("ew"),
                                    vec![
                                        sym("or"),
                                        sym("ew"),
                                        vec![
                                            sym("or"),
                                            vec![sym("shl"), vec![sym("+"), true, 48], 16],
                                            vec![sym("shl"), vec![sym("+"), vec![sym("-"), sym("aexp"), vec![sym("*"), true, 10]], 48], 24]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("el"), 4]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("h"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("aexp"), 5243], 19]],
                                    vec![sym("r"), sym("i64"), vec![sym("-"), sym("aexp"), vec![sym("*"), sym("h"), 100]]],
                                    vec![true, sym("i64"), vec![sym("shr"), vec![sym("*"), sym("r"), 103], 10]]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("ew"),
                                    vec![
                                        sym("or"),
                                        sym("ew"),
                                        vec![
                                            sym("or"),
                                            vec![sym("shl"), vec![sym("+"), sym("h"), 48], 16],
                                            vec![
                                                sym("or"),
                                                vec![sym("shl"), vec![sym("+"), true, 48], 24],
                                                vec![sym("shl"), vec![sym("+"), vec![sym("-"), sym("r"), vec![sym("*"), true, 10]], 48], 32]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("el"), 5]
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), sym("p"), vec![sym("+"), sym("kk"), 1], sym("ew")],
                    xa_air_rt_w1n_run_stmt(vec![sym("-"), sym("xx"), vec![sym("*"), sym("ip"), sym("pf")]], vec![sym("-"), sym("kk"), 1], vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("kk"), 1]]),
                    vec![
                        sym("store"),
                        sym("i16"),
                        sym("p"),
                        0,
                        vec![sym("trunc"), sym("i16"), vec![sym("or"), vec![sym("+"), sym("ip"), 48], 11776]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("sign"), 0],
                        vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("+"), vec![sym("+"), vec![sym("+"), sym("sign"), sym("kk")], 1], sym("el")]
                    ]
                ]
            ]
        ]
    )
}

/// Emit one binary f64 operation. The common fixnum/boxed-f64 pair needs no calls
/// to the coercer; cold cases still perform the original left-to-right coercions.
pub fn xa_air_rt_w1n_f64_binop(name: Val, slow_name: Val, op: Val, pred: Val) -> Val {
    let apply_op = if al_truthy(pred) {
        vec![sym("ret"), vec![sym("if"), vec![op, sym("fa"), sym("fb")], vec![sym("true")], vec![None]]]
    } else {
        vec![sym("tailcall"), "rt_f64_box", vec![op, sym("fa"), sym("fb")]]
    };
    vec![
        vec![
            sym("routine"),
            name,
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("fa"), sym("f64"), vec![sym("f"), 0.0]],
                        vec![sym("fb"), sym("f64"), vec![sym("f"), 0.0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), sym("wa"), 7], 0],
                        vec![sym("set!"), sym("fa"), vec![sym("i64->f64"), vec![sym("sar"), sym("wa"), 3]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("and"), sym("wa"), 7], 5],
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("and"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 0],
                                        248
                                    ],
                                    216
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("fa"),
                                vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 8]
                            ],
                            vec![sym("tailcall"), slow_name, sym("a"), sym("b")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), sym("wb"), 7], 0],
                        vec![sym("set!"), sym("fb"), vec![sym("i64->f64"), vec![sym("sar"), sym("wb"), 3]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("and"), sym("wb"), 7], 5],
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("and"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 5]], 0],
                                        248
                                    ],
                                    216
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("fb"),
                                vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 5]], 8]
                            ],
                            vec![sym("tailcall"), slow_name, sym("a"), sym("b")]
                        ]
                    ],
                    apply_op
                ]
            ]
        ],
        vec![
            sym("routine"),
            slow_name,
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("fa"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("a")]],
                    vec![sym("fb"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("b")]]
                ],
                apply_op
            ]
        ]
    ]
}

/// Keep the arithmetic and ordered predicates on the same dispatch path.
pub fn xa_air_rt_w1n_f64_binops() -> Val {
    append(
        xa_air_rt_w1n_f64_binop("rt_b_f64_add", "rt_w1n_f64_add_slow", sym("fadd"), None),
        append(
            xa_air_rt_w1n_f64_binop("rt_b_f64_sub", "rt_w1n_f64_sub_slow", sym("fsub"), None),
            append(
                xa_air_rt_w1n_f64_binop("rt_b_f64_mul", "rt_w1n_f64_mul_slow", sym("fmul"), None),
                append(
                    xa_air_rt_w1n_f64_binop("rt_b_f64_div", "rt_w1n_f64_div_slow", sym("fdiv"), None),
                    append(
                        xa_air_rt_w1n_f64_binop("rt_b_f64_lt", "rt_w1n_f64_lt_slow", sym("f<"), true),
                        append(
                            xa_air_rt_w1n_f64_binop("rt_b_f64_gt", "rt_w1n_f64_gt_slow", sym("f>"), true),
                            xa_air_rt_w1n_f64_binop("rt_b_f64_eq", "rt_w1n_f64_eq_slow", sym("f=="), true)
                        )
                    )
                )
            )
        )
    )
}

/// Public export returning Wave 1 Numerics Alien-S v2 routines: arbitrary-precision BigInt ops,
/// fixnum/f64 arithmetic, Ryu shortest-decimal f64->str, and Eisel-Lemire/exact str->f64 parsing.
pub fn xa_air_rt_w1n_routines() -> Val {
    append(
        xa_air_rt_w1n_f64_binops(),
        cons(
            xa_air_rt_w1n_parse_fixnum_fast_routine(),
            cons(
                xa_air_rt_w1n_scan_dec_exp_routine(),
                cons(
                    xa_air_rt_w1n_ryu_format_routine(vec![
                        sym("routine"),
                        "rt_ryu_format",
                        vec![vec![sym("abs_bits"), sym("i64")], vec![sym("sign"), sym("i64")], vec![sym("buf"), sym("ptr")]],
                        sym("->"),
                        vec![sym("i64")],
                        vec![sym("attrs"), sym("noguard")]
                    ], true),
                    cons(
                        xa_air_rt_w1n_ryu_format_routine(vec![
                            sym("routine"),
                            "rt_ryu",
                            vec![vec![sym("abs_bits"), sym("i64")], vec![sym("sign"), sym("i64")], vec![sym("buf"), sym("ptr")]],
                            sym("->"),
                            vec![sym("i64")],
                            vec![sym("attrs"), sym("noguard")]
                        ], None),
                        cons(
                            xa_air_rt_w1n_ryu_emit_routine(vec![
                                sym("routine"),
                                "rt_ryu_emit_digits",
                                vec![
                                    vec![sym("vr"), sym("i64")],
                                    vec![sym("e10_tot"), sym("i64")],
                                    vec![sym("sign"), sym("i64")],
                                    vec![sym("buf"), sym("ptr")]
                                ],
                                sym("->"),
                                vec![sym("i64")],
                                vec![sym("attrs"), sym("noguard")]
                            ]),
                            vec![
                                vec![
                                    sym("routine"),
                                    "rt_err_f64_int",
                                    None,
                                    sym("->"),
                                    None,
                                    vec![sym("attrs"), sym("noguard"), sym("noreturn")],
                                    vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_f64_int"]]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_fatal_sb_mem",
                                    None,
                                    sym("->"),
                                    None,
                                    vec![sym("attrs"), sym("noguard"), sym("noreturn")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 424]],
                                        0,
                                        1
                                    ],
                                    vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_w1n_sb_mem"]]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_ws_prefix",
                                    vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("i"), sym("i64"), 0]],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("i"), sym("n")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("!="), sym("c"), 32],
                                                        vec![sym("!="), sym("c"), 10],
                                                        vec![sym("!="), sym("c"), 9],
                                                        vec![sym("!="), sym("c"), 13]
                                                    ],
                                                    vec![sym("break")]
                                                ],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                            ]
                                        ],
                                        vec![sym("ret"), sym("i")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_s2n_ws_fuel",
                                    vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
                                    sym("->"),
                                    None,
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1n_sb_charge",
                                        vec![sym("+"), vec![sym("call"), "rt_w1n_ws_prefix", sym("buf"), sym("n")], 1]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_sb_charge",
                                    vec![vec![sym("cost"), sym("i64")]],
                                    sym("->"),
                                    None,
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("=="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0],
                                                2
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("cur"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<"), sym("cur"), sym("cost")],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0, -1],
                                                        vec![sym("call-void"), "rt_sandbox_fuel_err"],
                                                        vec![sym("ret")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]],
                                                    0,
                                                    vec![sym("-"), sym("cur"), sym("cost")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_alloc_big",
                                    vec![vec![sym("nlimbs"), sym("i64")], vec![sym("sign"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("u<="), sym("nlimbs"), 4],
                                            vec![sym("u>="), sym("nlimbs"), 1],
                                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("totb"),
                                                    sym("i64"),
                                                    vec![sym("and"), vec![sym("+"), vec![sym("shl"), sym("nlimbs"), 2], 31], -8]
                                                ],
                                                vec![sym("p"), sym("i64"), vec![sym("hp-get")]],
                                                vec![sym("end"), sym("i64"), vec![sym("+"), sym("p"), sym("totb")]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("u>="), sym("end"), sym("p")],
                                                    vec![sym("u<="), sym("end"), vec![sym("hl-get")]]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]],
                                                    vec![sym("hp-set"), sym("end")],
                                                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 48]],
                                                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                                                    vec![sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                                                    vec![sym("store"), sym("i64"), sym("pp"), 24, 0],
                                                    vec![sym("if"), vec![sym("u>"), sym("nlimbs"), 2], vec![sym("store"), sym("i64"), sym("pp"), 32, 0]],
                                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 6]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_w1n_alloc_big_slow", sym("nlimbs"), sym("sign")]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_alloc_big_slow",
                                    vec![vec![sym("nlimbs"), sym("i64")], vec![sym("sign"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<"), sym("nlimbs"), 0], vec![sym(">"), sym("nlimbs"), 134217720]],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![sym(">"), sym("nlimbs"), 4096]
                                        ],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_w1n_fatal_sb_mem"], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("totb"),
                                                sym("i64"),
                                                vec![sym("and"), vec![sym("+"), vec![sym("shl"), sym("nlimbs"), 2], 31], -8]
                                            ],
                                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                                        ],
                                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 48]],
                                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                                        vec![sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("off"), sym("i64"), 24]],
                                            vec![
                                                sym("while"),
                                                vec![sym("u<"), sym("off"), sym("totb")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("off")]], 0, 0],
                                                vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                                            ]
                                        ],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 6]]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_alloc_big_raw",
                                    vec![vec![sym("nlimbs"), sym("i64")], vec![sym("sign"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("u<="), sym("nlimbs"), 4],
                                            vec![sym("u>"), sym("nlimbs"), 134217720],
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                                        ],
                                        vec![sym("tailcall"), "rt_alloc_big", sym("nlimbs"), sym("sign")]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("totb"),
                                                sym("i64"),
                                                vec![sym("and"), vec![sym("+"), vec![sym("shl"), sym("nlimbs"), 2], 31], -8]
                                            ],
                                            vec![sym("p"), sym("i64"), vec![sym("hp-get")]],
                                            vec![sym("end"), sym("i64"), vec![sym("+"), sym("p"), sym("totb")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("u>="), sym("end"), sym("p")],
                                                vec![sym("u<="), sym("end"), vec![sym("hl-get")]]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]],
                                                vec![sym("hp-set"), sym("end")],
                                                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 48]],
                                                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                                                vec![sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                                                vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0],
                                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 6]]]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_w1n_alloc_big_raw_slow", sym("totb"), sym("nlimbs"), sym("sign")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_alloc_big_raw_slow",
                                    vec![vec![sym("totb"), sym("i64")], vec![sym("nlimbs"), sym("i64")], vec![sym("sign"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                                        ],
                                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 48]],
                                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                                        vec![sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                                        vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 6]]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_big_norm",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                                        vec![sym("if"), vec![sym("=="), vec![sym("and"), sym("w"), 7], 0], vec![sym("ret"), sym("x")]],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 6]],
                                                vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]],
                                                vec![sym("limbs_p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 24]]]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym(">"), sym("n"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("top"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("zext"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i32"), sym("limbs_p"), vec![sym("*"), vec![sym("-"), sym("n"), 1], 4]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("top"), 0],
                                                        vec![sym("break")],
                                                        vec![sym("set!"), sym("n"), vec![sym("-"), sym("n"), 1]]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("ret"), vec![sym("i64->val"), 0]]],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16, sym("n")],
                                            vec![sym("if"), vec![sym(">"), sym("n"), 2], vec![sym("ret"), sym("x")]],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("u"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("limbs_p"), 0]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("n"), 2],
                                                    vec![
                                                        sym("set!"),
                                                        sym("u"),
                                                        vec![
                                                            sym("or"),
                                                            sym("u"),
                                                            vec![
                                                                sym("shl"),
                                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("limbs_p"), 4]],
                                                                32
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("sign"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), sym("sign"), 0],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("u<="), sym("u"), 1152921504606846975],
                                                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("u"), 3]]],
                                                            vec![sym("ret"), sym("x")]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("u<="), sym("u"), 1152921504606846976],
                                                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), vec![sym("-"), 0, sym("u")], 3]]],
                                                            vec![sym("ret"), sym("x")]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_to_big",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                                            vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                                        ],
                                        vec![sym("if"), vec![sym("=="), sym("tg"), 6], vec![sym("ret"), sym("x")]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("tg"), 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("v"), sym("i64"), vec![sym("sar"), sym("w"), 3]],
                                                vec![sym("sign"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("v"), 0], -1, 1]],
                                                vec![
                                                    sym("u"),
                                                    sym("i64"),
                                                    vec![sym("if"), vec![sym("<"), sym("v"), 0], vec![sym("-"), 0, sym("v")], sym("v")]
                                                ],
                                                vec![sym("hi"), sym("i64"), vec![sym("shr"), sym("u"), 32]],
                                                vec![sym("nl"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("hi"), 0], 1, 2]],
                                                vec![sym("b"), sym("val"), vec![sym("call"), "rt_alloc_big", sym("nl"), sym("sign")]],
                                                vec![sym("bo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 6]],
                                                vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bo"), 24]]]
                                            ],
                                            vec![sym("store"), sym("i32"), sym("lp"), 0, vec![sym("trunc"), sym("i32"), sym("u")]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("nl"), 2],
                                                vec![sym("store"), sym("i32"), sym("lp"), 4, vec![sym("trunc"), sym("i32"), sym("hi")]]
                                            ],
                                            vec![sym("ret"), sym("b")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_u64_to_val",
                                    vec![vec![sym("x"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<="), sym("x"), 1152921504606846975],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("x"), 3]]]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("b"), sym("val"), vec![sym("call"), "rt_alloc_big", 2, 1]],
                                            vec![sym("bo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 6]],
                                            vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bo"), 24]]]
                                        ],
                                        vec![sym("store"), sym("i32"), sym("lp"), 0, vec![sym("trunc"), sym("i32"), sym("x")]],
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            sym("lp"),
                                            4,
                                            vec![sym("trunc"), sym("i32"), vec![sym("shr"), sym("x"), 32]]
                                        ],
                                        vec![sym("ret"), sym("b")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_i64_to_val",
                                    vec![vec![sym("x"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym(">="), sym("x"), -1152921504606846976],
                                            vec![sym("<="), sym("x"), 1152921504606846975]
                                        ],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("x"), 3]]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("x"), 1152921504606846975],
                                        vec![sym("tailcall"), "rt_u64_to_val", sym("x")]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("u"), sym("i64"), vec![sym("-"), 0, sym("x")]],
                                            vec![sym("b"), sym("val"), vec![sym("call"), "rt_alloc_big", 2, -1]],
                                            vec![sym("bo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 6]],
                                            vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bo"), 24]]]
                                        ],
                                        vec![sym("store"), sym("i32"), sym("lp"), 0, vec![sym("trunc"), sym("i32"), sym("u")]],
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            sym("lp"),
                                            4,
                                            vec![sym("trunc"), sym("i32"), vec![sym("shr"), sym("u"), 32]]
                                        ],
                                        vec![sym("ret"), sym("b")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_val_to_i64",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![sym("tailcall"), "rt_val_to_i64_checked", sym("x"), 0]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_val_to_raw_i64",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![sym("tailcall"), "rt_val_to_i64_checked", sym("x"), 1]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_val_to_i64_overflow",
                                    vec![vec![sym("raw"), sym("i64")]],
                                    sym("->"),
                                    None,
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![sym("if"), vec![sym("=="), sym("raw"), 0], vec![sym("tailcall"), "rt_prim_oob"]],
                                    vec![sym("tailcall"), "rt_err_i64raw_ovf"]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_val_to_i64_checked",
                                    vec![vec![sym("x"), sym("val")], vec![sym("raw"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                                            vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                                        ],
                                        vec![sym("if"), vec![sym("=="), sym("tg"), 0], vec![sym("ret"), vec![sym("sar"), sym("w"), 3]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("tg"), 6],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 6]],
                                                vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u>"), sym("nl"), 2],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("call-void"), "rt_val_to_i64_overflow", sym("raw")],
                                                    vec![sym("ret"), 0]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("u"), sym("i64"), 0]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("nl"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 24]]]],
                                                        vec![
                                                            sym("set!"),
                                                            sym("u"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lp"), 0]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("nl"), 2],
                                                            vec![
                                                                sym("set!"),
                                                                sym("u"),
                                                                vec![
                                                                    sym("or"),
                                                                    sym("u"),
                                                                    vec![sym("shl"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lp"), 4]], 32]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("sign"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), sym("sign"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("u>="), sym("u"), -9223372036854775808],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("call-void"), "rt_val_to_i64_overflow", sym("raw")],
                                                                    vec![sym("ret"), 0]
                                                                ]
                                                            ],
                                                            vec![sym("ret"), sym("u")]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("u>"), sym("u"), -9223372036854775808],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("call-void"), "rt_val_to_i64_overflow", sym("raw")],
                                                                    vec![sym("ret"), 0]
                                                                ]
                                                            ],
                                                            vec![sym("ret"), vec![sym("-"), 0, sym("u")]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_big_cmp_abs",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("pa"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 6]]
                                            ],
                                            vec![
                                                sym("pb"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 6]]
                                            ],
                                            vec![sym("na"), sym("i64"), vec![sym("load"), sym("i64"), sym("pa"), 16]],
                                            vec![sym("nb"), sym("i64"), vec![sym("load"), sym("i64"), sym("pb"), 16]]
                                        ],
                                        vec![sym("if"), vec![sym("u<"), sym("na"), sym("nb")], vec![sym("ret"), -1]],
                                        vec![sym("if"), vec![sym("u>"), sym("na"), sym("nb")], vec![sym("ret"), 1]],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("i"), sym("i64"), sym("na")]],
                                            vec![
                                                sym("while"),
                                                vec![sym(">="), sym("i"), 2],
                                                vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 2]],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("va"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("pa"), sym("i"), 4, 24]],
                                                        vec![sym("vb"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("pb"), sym("i"), 4, 24]]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("va"), sym("vb")],
                                                        vec![sym("ret"), vec![sym("select"), vec![sym("u<"), sym("va"), sym("vb")], -1, 1]]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("i"), 1],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("va"), sym("i32"), vec![sym("load"), sym("i32"), sym("pa"), 24]],
                                                        vec![sym("vb"), sym("i32"), vec![sym("load"), sym("i32"), sym("pb"), 24]]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("va"), sym("vb")],
                                                        vec![sym("ret"), vec![sym("select"), vec![sym("u<"), sym("va"), sym("vb")], -1, 1]]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("ret"), 0]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_big_add_abs",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")], vec![sym("sign"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("na"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 6]],
                                                    16
                                                ]
                                            ],
                                            vec![
                                                sym("nb"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 6]],
                                                    16
                                                ]
                                            ],
                                            vec![sym("a_long"), sym("b1"), vec![sym("u>="), sym("na"), sym("nb")]],
                                            vec![sym("n"), sym("i64"), vec![sym("select"), sym("a_long"), sym("na"), sym("nb")]],
                                            vec![sym("k"), sym("i64"), vec![sym("select"), sym("a_long"), sym("nb"), sym("na")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![sym("call-void"), "rt_w1n_sb_charge", vec![sym("+"), sym("n"), 2]]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("out"),
                                                    sym("val"),
                                                    vec![sym("call"), "rt_w1n_alloc_big_raw", vec![sym("+"), sym("n"), 1], sym("sign")]
                                                ],
                                                vec![
                                                    sym("la"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], 18]]
                                                ],
                                                vec![
                                                    sym("lb"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], 18]]
                                                ],
                                                vec![
                                                    sym("lo"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 18]]
                                                ],
                                                vec![sym("i"), sym("i64"), 0],
                                                vec![sym("carry"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("kp"), sym("i64"), vec![sym("shr"), sym("k"), 1]], vec![sym("j"), sym("i64"), 0]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("u<"), sym("j"), sym("kp")],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("x"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("la"), sym("j"), 8, 0]],
                                                            vec![sym("y"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8, 0]],
                                                            vec![true, sym("i64"), vec![sym("+"), vec![sym("+"), sym("x"), sym("y")], sym("carry")]]
                                                        ],
                                                        vec![sym("storex"), sym("i64"), sym("lo"), sym("j"), 8, 0, true],
                                                        vec![
                                                            sym("set!"),
                                                            sym("carry"),
                                                            vec![
                                                                sym("shr"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("and"), sym("x"), sym("y")],
                                                                    vec![sym("and"), vec![sym("or"), sym("x"), sym("y")], vec![sym("xor"), true, -1]]
                                                                ],
                                                                63
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("i"), vec![sym("shl"), sym("kp"), 1]]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("u<"), sym("i"), sym("k")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("s"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("+"),
                                                                vec![
                                                                    sym("+"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("la"), sym("i"), 4, 0]],
                                                                    vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("lb"), sym("i"), 4, 0]]
                                                                ],
                                                                sym("carry")
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, vec![sym("trunc"), sym("i32"), sym("s")]],
                                                    vec![sym("set!"), sym("carry"), vec![sym("shr"), sym("s"), 32]],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("rest"), sym("ptr"), vec![sym("if"), sym("a_long"), sym("la"), sym("lb")]]],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("rp"), sym("ptr"), vec![sym("ptr+"), sym("rest"), vec![sym("shl"), sym("i"), 2]]],
                                                        vec![sym("op"), sym("ptr"), vec![sym("ptr+"), sym("lo"), vec![sym("shl"), sym("i"), 2]]],
                                                        vec![sym("rn"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("n"), sym("i")], 1]],
                                                        vec![sym("j"), sym("i64"), 0]
                                                    ],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("u<"), sym("j"), sym("rn")],
                                                        vec![
                                                            sym("let*"),
                                                            vec![
                                                                vec![sym("x"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("rp"), sym("j"), 8, 0]],
                                                                vec![true, sym("i64"), vec![sym("+"), sym("x"), sym("carry")]]
                                                            ],
                                                            vec![sym("storex"), sym("i64"), sym("op"), sym("j"), 8, 0, true],
                                                            vec![
                                                                sym("set!"),
                                                                sym("carry"),
                                                                vec![sym("shr"), vec![sym("and"), sym("x"), vec![sym("xor"), true, -1]], 63]
                                                            ],
                                                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), vec![sym("shl"), sym("rn"), 1]]]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("u<"), sym("i"), sym("n")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("s"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("+"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("rest"), sym("i"), 4, 0]],
                                                                    sym("carry")
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, vec![sym("trunc"), sym("i32"), sym("s")]],
                                                        vec![sym("set!"), sym("carry"), vec![sym("shr"), sym("s"), 32]],
                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("storex"),
                                                sym("i32"),
                                                sym("lo"),
                                                sym("n"),
                                                4,
                                                0,
                                                vec![sym("trunc"), sym("i32"), sym("carry")]
                                            ],
                                            vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_big_sub_abs",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")], vec![sym("sign"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("na"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 6]],
                                                    16
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![sym("call-void"), "rt_w1n_sb_charge", vec![sym("+"), sym("na"), 1]]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w1n_alloc_big_raw", sym("na"), sym("sign")]],
                                                vec![
                                                    sym("nb"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("load"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 6]],
                                                        16
                                                    ]
                                                ],
                                                vec![
                                                    sym("la"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], 18]]
                                                ],
                                                vec![
                                                    sym("lb"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], 18]]
                                                ],
                                                vec![
                                                    sym("lo"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 18]]
                                                ],
                                                vec![sym("i"), sym("i64"), 0],
                                                vec![sym("borrow"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("kp"), sym("i64"), vec![sym("shr"), sym("nb"), 1]], vec![sym("j"), sym("i64"), 0]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("u<"), sym("j"), sym("kp")],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("x"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("la"), sym("j"), 8, 0]],
                                                            vec![sym("y"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8, 0]],
                                                            vec![true, sym("i64"), vec![sym("-"), vec![sym("-"), sym("x"), sym("y")], sym("borrow")]]
                                                        ],
                                                        vec![sym("storex"), sym("i64"), sym("lo"), sym("j"), 8, 0, true],
                                                        vec![
                                                            sym("set!"),
                                                            sym("borrow"),
                                                            vec![
                                                                sym("shr"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("and"), vec![sym("xor"), sym("x"), -1], sym("y")],
                                                                    vec![sym("and"), vec![sym("xor"), vec![sym("xor"), sym("x"), sym("y")], -1], true]
                                                                ],
                                                                63
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("i"), vec![sym("shl"), sym("kp"), 1]]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("u<"), sym("i"), sym("nb")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("d"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("-"),
                                                                vec![
                                                                    sym("-"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("la"), sym("i"), 4, 0]],
                                                                    vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("lb"), sym("i"), 4, 0]]
                                                                ],
                                                                sym("borrow")
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, vec![sym("trunc"), sym("i32"), sym("d")]],
                                                    vec![sym("set!"), sym("borrow"), vec![sym("shr"), sym("d"), 63]],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("rp"), sym("ptr"), vec![sym("ptr+"), sym("la"), vec![sym("shl"), sym("i"), 2]]],
                                                    vec![sym("op"), sym("ptr"), vec![sym("ptr+"), sym("lo"), vec![sym("shl"), sym("i"), 2]]],
                                                    vec![sym("rn"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("na"), sym("i")], 1]],
                                                    vec![sym("j"), sym("i64"), 0]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("u<"), sym("j"), sym("rn")],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("x"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("rp"), sym("j"), 8, 0]],
                                                            vec![true, sym("i64"), vec![sym("-"), sym("x"), sym("borrow")]]
                                                        ],
                                                        vec![sym("storex"), sym("i64"), sym("op"), sym("j"), 8, 0, true],
                                                        vec![
                                                            sym("set!"),
                                                            sym("borrow"),
                                                            vec![sym("shr"), vec![sym("and"), vec![sym("xor"), sym("x"), -1], true], 63]
                                                        ],
                                                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), vec![sym("shl"), sym("rn"), 1]]]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("u<"), sym("i"), sym("na")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("d"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("-"),
                                                                vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("la"), sym("i"), 4, 0]],
                                                                sym("borrow")
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, vec![sym("trunc"), sym("i32"), sym("d")]],
                                                    vec![sym("set!"), sym("borrow"), vec![sym("shr"), sym("d"), 63]],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ]
                                            ],
                                            vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_neg",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("w"), 7], 0],
                                            vec![
                                                sym("let-mv"),
                                                vec![vec![sym("d"), sym("i64")], vec![sym("ov"), sym("b1")]],
                                                vec![sym("sub-ovf"), 0, sym("w")],
                                                vec![sym("if"), vec![sym("not"), sym("ov")], vec![sym("ret"), vec![sym("i64->val"), sym("d")]]]
                                            ]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("bx"), sym("val"), vec![sym("call"), "rt_to_big", sym("x")]],
                                                vec![sym("ob0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("bx")], 6]],
                                                vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob0")], 16]],
                                                vec![
                                                    sym("sg"),
                                                    sym("i64"),
                                                    vec![sym("-"), 0, vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob0")], 8]]
                                                ],
                                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_alloc_big", sym("nl"), sym("sg")]],
                                                vec![
                                                    sym("lb"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("bx")], 6], 24]]
                                                ],
                                                vec![
                                                    sym("lo"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 6], 24]]
                                                ],
                                                vec![sym("i"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("u<"), sym("i"), sym("nl")],
                                                vec![
                                                    sym("store"),
                                                    sym("i32"),
                                                    sym("lo"),
                                                    vec![sym("*"), sym("i"), 4],
                                                    vec![sym("load"), sym("i32"), sym("lb"), vec![sym("*"), sym("i"), 4]]
                                                ],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                            ],
                                            vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_f64_both",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5], vec![sym("ret"), 0]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 0],
                                                    248
                                                ],
                                                216
                                            ],
                                            vec![sym("ret"), 0]
                                        ],
                                        vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5], vec![sym("ret"), 0]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 5]], 0],
                                                    248
                                                ],
                                                216
                                            ],
                                            vec![sym("ret"), 0]
                                        ],
                                        vec![sym("ret"), 1]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_add2",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![
                                                sym("let-mv"),
                                                vec![vec![sym("s"), sym("i64")], vec![sym("ov"), sym("b1")]],
                                                vec![sym("add-ovf"), sym("wa"), sym("wb")],
                                                vec![sym("if"), vec![sym("not"), sym("ov")], vec![sym("ret"), vec![sym("i64->val"), sym("s")]]]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_w1n_add_slow", sym("a"), sym("b")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_add_slow",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![
                                                sym("=="),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("or"), vec![sym("val->i64"), sym("a")], vec![sym("val->i64"), sym("b")]],
                                                    7
                                                ],
                                                0
                                            ],
                                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                                        ],
                                        vec![
                                            sym("tailcall"),
                                            "rt_i64_to_val",
                                            vec![
                                                sym("+"),
                                                vec![sym("sar"), vec![sym("val->i64"), sym("a")], 3],
                                                vec![sym("sar"), vec![sym("val->i64"), sym("b")], 3]
                                            ]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_w1n_add_gen", sym("a"), sym("b")]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_add_gen",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                                        vec![sym("tailcall"), "rt_b_f64_add", sym("a"), sym("b")]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("ba"), sym("val"), vec![sym("call"), "rt_to_big", sym("a")]],
                                            vec![sym("bb"), sym("val"), vec![sym("call"), "rt_to_big", sym("b")]],
                                            vec![
                                                sym("sa"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("ba")], 6]],
                                                    8
                                                ]
                                            ],
                                            vec![
                                                sym("sb"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("bb")], 6]],
                                                    8
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("sa"), sym("sb")],
                                            vec![sym("tailcall"), "rt_big_add_abs", sym("ba"), sym("bb"), sym("sa")]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), vec![sym("call"), "rt_big_cmp_abs", sym("ba"), sym("bb")], 0],
                                            vec![sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("ba"), sym("sb")],
                                            vec![sym("tailcall"), "rt_big_sub_abs", sym("ba"), sym("bb"), sym("sa")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_sub2",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![
                                                sym("let-mv"),
                                                vec![vec![sym("d"), sym("i64")], vec![sym("ov"), sym("b1")]],
                                                vec![sym("sub-ovf"), sym("wa"), sym("wb")],
                                                vec![sym("if"), vec![sym("not"), sym("ov")], vec![sym("ret"), vec![sym("i64->val"), sym("d")]]]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_w1n_sub_slow", sym("a"), sym("b")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_sub_slow",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![
                                                sym("=="),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("or"), vec![sym("val->i64"), sym("a")], vec![sym("val->i64"), sym("b")]],
                                                    7
                                                ],
                                                0
                                            ],
                                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                                        ],
                                        vec![
                                            sym("tailcall"),
                                            "rt_i64_to_val",
                                            vec![
                                                sym("-"),
                                                vec![sym("sar"), vec![sym("val->i64"), sym("a")], 3],
                                                vec![sym("sar"), vec![sym("val->i64"), sym("b")], 3]
                                            ]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_w1n_sub_gen", sym("a"), sym("b")]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_sub_gen",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                                        vec![sym("tailcall"), "rt_b_f64_sub", sym("a"), sym("b")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("rhs"), sym("val"), vec![sym("call"), "rt_neg", sym("b")]],
                                                vec![sym("ba"), sym("val"), vec![sym("call"), "rt_to_big", sym("a")]],
                                                vec![sym("bb"), sym("val"), vec![sym("call"), "rt_to_big", sym("rhs")]],
                                                vec![
                                                    sym("sb"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("load"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("bb")], 6]],
                                                        8
                                                    ]
                                                ]
                                            ],
                                            vec![sym("tailcall"), "rt_w1n_add_big_signed", sym("ba"), sym("bb"), sym("sb")]
                                        ]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("bb"), sym("val"), vec![sym("call"), "rt_to_big", sym("b")]],
                                            vec![sym("ba"), sym("val"), vec![sym("call"), "rt_to_big", sym("a")]],
                                            vec![
                                                sym("bsign"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("bb")], 6]],
                                                    8
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("tailcall"),
                                            "rt_w1n_add_big_signed",
                                            sym("ba"),
                                            sym("bb"),
                                            vec![
                                                sym("select"),
                                                vec![sym("=="), vec![sym("val->i64"), sym("b")], 0],
                                                sym("bsign"),
                                                vec![sym("-"), 0, sym("bsign")]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_add_big_signed",
                                    vec![vec![sym("ba"), sym("val")], vec![sym("bb"), sym("val")], vec![sym("sb"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("sa"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("ba")], 6]],
                                                    8
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("sa"), sym("sb")],
                                            vec![sym("tailcall"), "rt_big_add_abs", sym("ba"), sym("bb"), sym("sa")]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), vec![sym("call"), "rt_big_cmp_abs", sym("ba"), sym("bb")], 0],
                                            vec![sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("ba"), sym("sb")]
                                        ],
                                        vec![sym("tailcall"), "rt_big_sub_abs", sym("ba"), sym("bb"), sym("sa")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_mul2",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![
                                                sym("let-mv"),
                                                vec![vec![sym("p"), sym("i64")], vec![sym("ov"), sym("b1")]],
                                                vec![sym("mul-ovf"), vec![sym("sar"), sym("wa"), 3], sym("wb")],
                                                vec![sym("if"), vec![sym("not"), sym("ov")], vec![sym("ret"), vec![sym("i64->val"), sym("p")]]]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_w1n_mul_slow", sym("a"), sym("b")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_mul_slow",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                                vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]],
                                                vec![sym("ta"), sym("i64"), vec![sym("and"), sym("wa"), 7]],
                                                vec![sym("tb"), sym("i64"), vec![sym("and"), sym("wb"), 7]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("or"), sym("ta"), sym("tb")], 0],
                                                vec![
                                                    sym("tailcall"),
                                                    "rt_w1n_mul_fix",
                                                    vec![sym("sar"), sym("wa"), 3],
                                                    vec![sym("sar"), sym("wb"), 3]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("=="), sym("ta"), 6], vec![sym("=="), sym("tb"), 0]],
                                                vec![sym("tailcall"), "rt_w1n_mul_big_fix", sym("a"), vec![sym("sar"), sym("wb"), 3]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("=="), sym("ta"), 0], vec![sym("=="), sym("tb"), 6]],
                                                vec![sym("tailcall"), "rt_w1n_mul_big_fix", sym("b"), vec![sym("sar"), sym("wa"), 3]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("=="), sym("ta"), 6], vec![sym("=="), sym("tb"), 6]],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("na"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 6]], 16]
                                                        ],
                                                        vec![
                                                            sym("nb"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 6]], 16]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("u<="), sym("na"), 4],
                                                            vec![sym("u<="), sym("nb"), 4],
                                                            vec![sym("or"), vec![sym("u>"), sym("na"), 2], vec![sym("u>"), sym("nb"), 2]]
                                                        ],
                                                        vec![sym("tailcall"), "rt_w1n_mul_big_small", sym("a"), sym("b"), sym("na"), sym("nb")]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("or"), vec![sym("u>"), sym("na"), 2], vec![sym("u>"), sym("nb"), 2]],
                                                            vec![sym("u<="), vec![sym("+"), sym("na"), sym("nb")], 134217700]
                                                        ],
                                                        vec![sym("tailcall"), "rt_w1n_mul_big64", sym("a"), sym("b")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_w1n_mul_gen", sym("a"), sym("b")]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_mul_gen",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                                        vec![sym("tailcall"), "rt_b_f64_mul", sym("a"), sym("b")]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("ba"), sym("val"), vec![sym("call"), "rt_to_big", sym("a")]],
                                            vec![sym("bb"), sym("val"), vec![sym("call"), "rt_to_big", sym("b")]],
                                            vec![sym("oa0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("ba")], 6]],
                                            vec![sym("ob0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("bb")], 6]],
                                            vec![sym("na"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oa0")], 16]],
                                            vec![sym("nb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob0")], 16]],
                                            vec![sym("sa"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oa0")], 8]],
                                            vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob0")], 8]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![sym("call-void"), "rt_w1n_sb_charge", vec![sym("+"), vec![sym("*"), sym("na"), sym("nb")], 1]]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("out"),
                                                    sym("val"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_alloc_big",
                                                        vec![sym("+"), sym("na"), sym("nb")],
                                                        vec![sym("*"), sym("sa"), sym("sb")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("pa"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("ba")], 6]]
                                                ],
                                                vec![
                                                    sym("pb"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("bb")], 6]]
                                                ],
                                                vec![
                                                    sym("po"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 6]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("<="), sym("na"), 2],
                                                    vec![sym("<="), sym("nb"), 2],
                                                    vec![sym(">="), vec![sym("+"), sym("na"), sym("nb")], 2]
                                                ],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("x"), sym("i64"), vec![sym("call"), "rt_w1n_big_u64", sym("pa"), sym("na")]],
                                                        vec![sym("y"), sym("i64"), vec![sym("call"), "rt_w1n_big_u64", sym("pb"), sym("nb")]],
                                                        vec![sym("lo"), sym("i64"), vec![sym("*"), sym("x"), sym("y")]]
                                                    ],
                                                    vec![sym("store"), sym("i64"), sym("po"), 24, sym("lo")],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), vec![sym("+"), sym("na"), sym("nb")], 4],
                                                        vec![sym("store"), sym("i64"), sym("po"), 32, vec![sym("umulh"), sym("x"), sym("y")]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), vec![sym("+"), sym("na"), sym("nb")], 3],
                                                            vec![
                                                                sym("store"),
                                                                sym("i32"),
                                                                sym("po"),
                                                                32,
                                                                vec![sym("trunc"), sym("i32"), vec![sym("umulh"), sym("x"), sym("y")]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("i"), sym("i64"), 0]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("u<"), sym("i"), sym("na")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("ai"),
                                                                sym("i64"),
                                                                vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("pa"), sym("i"), 4, 24]]
                                                            ],
                                                            vec![
                                                                sym("loi"),
                                                                sym("ptr"),
                                                                vec![sym("ptr+"), sym("po"), vec![sym("+"), vec![sym("shl"), sym("i"), 2], 24]]
                                                            ],
                                                            vec![sym("j"), sym("i64"), 0],
                                                            vec![sym("carry"), sym("i64"), 0]
                                                        ],
                                                        vec![
                                                            sym("while"),
                                                            vec![sym("u<"), sym("j"), sym("nb")],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![
                                                                        sym("bj"),
                                                                        sym("i64"),
                                                                        vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("pb"), sym("j"), 4, 24]]
                                                                    ],
                                                                    vec![
                                                                        sym("cur"),
                                                                        sym("i64"),
                                                                        vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("loi"), sym("j"), 4, 0]]
                                                                    ],
                                                                    vec![
                                                                        sym("prod"),
                                                                        sym("i64"),
                                                                        vec![sym("+"), vec![sym("+"), vec![sym("*"), sym("ai"), sym("bj")], sym("cur")], sym("carry")]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("storex"),
                                                                    sym("i32"),
                                                                    sym("loi"),
                                                                    sym("j"),
                                                                    4,
                                                                    0,
                                                                    vec![sym("trunc"), sym("i32"), sym("prod")]
                                                                ],
                                                                vec![sym("set!"), sym("carry"), vec![sym("shr"), sym("prod"), 32]],
                                                                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("storex"),
                                                            sym("i32"),
                                                            sym("loi"),
                                                            sym("j"),
                                                            4,
                                                            0,
                                                            vec![sym("trunc"), sym("i32"), sym("carry")]
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ]
                                            ],
                                            vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_mul_fix",
                                    vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("sign"),
                                                sym("i64"),
                                                vec![sym("select"), vec![sym("<"), vec![sym("xor"), sym("x"), sym("y")], 0], -1, 1]
                                            ],
                                            vec![
                                                sym("ux"),
                                                sym("i64"),
                                                vec![sym("select"), vec![sym("<"), sym("x"), 0], vec![sym("-"), 0, sym("x")], sym("x")]
                                            ],
                                            vec![
                                                sym("uy"),
                                                sym("i64"),
                                                vec![sym("select"), vec![sym("<"), sym("y"), 0], vec![sym("-"), 0, sym("y")], sym("y")]
                                            ],
                                            vec![sym("lo"), sym("i64"), vec![sym("*"), sym("ux"), sym("uy")]],
                                            vec![sym("hi"), sym("i64"), vec![sym("umulh"), sym("ux"), sym("uy")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("hi"), 0],
                                            vec![sym("tailcall"), "rt_w1n_signed_u64", sym("lo"), sym("sign")]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("nl"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("hi"), 4294967296], 3, 4]],
                                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_alloc_big", sym("nl"), sym("sign")]],
                                                vec![
                                                    sym("po"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 6]]
                                                ]
                                            ],
                                            vec![sym("store"), sym("i64"), sym("po"), 24, sym("lo")],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("nl"), 3],
                                                vec![sym("store"), sym("i32"), sym("po"), 32, vec![sym("trunc"), sym("i32"), sym("hi")]],
                                                vec![sym("store"), sym("i64"), sym("po"), 32, sym("hi")]
                                            ],
                                            vec![sym("ret"), sym("out")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_mul_big_fix",
                                    vec![vec![sym("a"), sym("val")], vec![sym("y"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("if"), vec![sym("=="), sym("y"), 0], vec![sym("ret"), vec![sym("i64->val"), 0]]],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("oa"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 6]]
                                            ],
                                            vec![sym("na"), sym("i64"), vec![sym("load"), sym("i64"), sym("oa"), 16]],
                                            vec![sym("sa"), sym("i64"), vec![sym("load"), sym("i64"), sym("oa"), 8]],
                                            vec![
                                                sym("u"),
                                                sym("i64"),
                                                vec![sym("select"), vec![sym("<"), sym("y"), 0], vec![sym("-"), 0, sym("y")], sym("y")]
                                            ],
                                            vec![sym("np"), sym("i64"), vec![sym("shr"), sym("na"), 1]],
                                            vec![
                                                sym("out"),
                                                sym("val"),
                                                vec![
                                                    sym("call"),
                                                    "rt_w1n_alloc_big_raw",
                                                    vec![sym("+"), sym("na"), 3],
                                                    vec![sym("select"), vec![sym("<"), sym("y"), 0], vec![sym("-"), 0, sym("sa")], sym("sa")]
                                                ]
                                            ],
                                            vec![
                                                sym("la"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], 18]]
                                            ],
                                            vec![
                                                sym("lo"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 18]]
                                            ],
                                            vec![sym("j"), sym("i64"), 0],
                                            vec![sym("carry"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("u<"), sym("j"), sym("np")],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("x"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("la"), sym("j"), 8, 0]],
                                                    vec![sym("pl"), sym("i64"), vec![sym("*"), sym("x"), sym("u")]],
                                                    vec![sym("ph"), sym("i64"), vec![sym("umulh"), sym("x"), sym("u")]],
                                                    vec![true, sym("i64"), vec![sym("+"), sym("pl"), sym("carry")]]
                                                ],
                                                vec![sym("storex"), sym("i64"), sym("lo"), sym("j"), 8, 0, true],
                                                vec![
                                                    sym("set!"),
                                                    sym("carry"),
                                                    vec![sym("+"), sym("ph"), vec![sym("select"), vec![sym("u<"), true, sym("pl")], 1, 0]]
                                                ],
                                                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("na"), 1], 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("storex"), sym("i64"), sym("lo"), sym("np"), 8, 0, sym("carry")],
                                                vec![
                                                    sym("storex"),
                                                    sym("i32"),
                                                    sym("lo"),
                                                    vec![sym("+"), sym("na"), 2],
                                                    4,
                                                    0,
                                                    vec![sym("trunc"), sym("i32"), 0]
                                                ]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![
                                                        sym("x"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("loadx"), sym("i32"), sym("la"), vec![sym("-"), sym("na"), 1], 4, 0]
                                                        ]
                                                    ],
                                                    vec![sym("pl"), sym("i64"), vec![sym("*"), sym("x"), sym("u")]],
                                                    vec![sym("ph"), sym("i64"), vec![sym("umulh"), sym("x"), sym("u")]],
                                                    vec![true, sym("i64"), vec![sym("+"), sym("pl"), sym("carry")]]
                                                ],
                                                vec![sym("storex"), sym("i64"), sym("lo"), sym("np"), 8, 0, true],
                                                vec![
                                                    sym("storex"),
                                                    sym("i64"),
                                                    sym("lo"),
                                                    vec![sym("+"), sym("na"), 1],
                                                    4,
                                                    0,
                                                    vec![sym("+"), sym("ph"), vec![sym("select"), vec![sym("u<"), true, sym("pl")], 1, 0]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_mul_big_small",
                                    vec![
                                        vec![sym("a"), sym("val")],
                                        vec![sym("b"), sym("val")],
                                        vec![sym("na"), sym("i64")],
                                        vec![sym("nb"), sym("i64")]
                                    ],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("nw"),
                                                sym("i64"),
                                                vec![sym("shr"), vec![sym("+"), vec![sym("+"), sym("na"), sym("nb")], 1], 1]
                                            ],
                                            vec![
                                                sym("out"),
                                                sym("val"),
                                                vec![
                                                    sym("call"),
                                                    "rt_w1n_alloc_big_raw",
                                                    vec![sym("shl"), sym("nw"), 1],
                                                    vec![
                                                        sym("*"),
                                                        vec![
                                                            sym("load"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 6]],
                                                            8
                                                        ],
                                                        vec![
                                                            sym("load"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 6]],
                                                            8
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("la"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], 18]]
                                            ],
                                            vec![
                                                sym("lb"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], 18]]
                                            ],
                                            vec![
                                                sym("lo"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 18]]
                                            ],
                                            vec![sym("x0"), sym("i64"), 0],
                                            vec![sym("x1"), sym("i64"), 0],
                                            vec![sym("y0"), sym("i64"), 0],
                                            vec![sym("y1"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("na"), 1],
                                            vec![
                                                sym("set!"),
                                                sym("x0"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("la"), 0]]
                                            ],
                                            vec![sym("set!"), sym("x0"), vec![sym("load"), sym("i64"), sym("la"), 0]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("na"), 3],
                                            vec![
                                                sym("set!"),
                                                sym("x1"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("la"), 8]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("na"), 4],
                                            vec![sym("set!"), sym("x1"), vec![sym("load"), sym("i64"), sym("la"), 8]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("nb"), 1],
                                            vec![
                                                sym("set!"),
                                                sym("y0"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lb"), 0]]
                                            ],
                                            vec![sym("set!"), sym("y0"), vec![sym("load"), sym("i64"), sym("lb"), 0]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("nb"), 3],
                                            vec![
                                                sym("set!"),
                                                sym("y1"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lb"), 8]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("nb"), 4],
                                            vec![sym("set!"), sym("y1"), vec![sym("load"), sym("i64"), sym("lb"), 8]]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("p00l"), sym("i64"), vec![sym("*"), sym("x0"), sym("y0")]],
                                                vec![sym("p00h"), sym("i64"), vec![sym("umulh"), sym("x0"), sym("y0")]],
                                                vec![sym("p01l"), sym("i64"), vec![sym("*"), sym("x0"), sym("y1")]],
                                                vec![sym("p01h"), sym("i64"), vec![sym("umulh"), sym("x0"), sym("y1")]],
                                                vec![sym("p10l"), sym("i64"), vec![sym("*"), sym("x1"), sym("y0")]],
                                                vec![sym("p10h"), sym("i64"), vec![sym("umulh"), sym("x1"), sym("y0")]],
                                                vec![sym("p11l"), sym("i64"), vec![sym("*"), sym("x1"), sym("y1")]],
                                                vec![sym("p11h"), sym("i64"), vec![sym("umulh"), sym("x1"), sym("y1")]],
                                                vec![sym("t1"), sym("i64"), vec![sym("+"), sym("p00h"), sym("p01l")]],
                                                vec![sym("r1"), sym("i64"), vec![sym("+"), sym("t1"), sym("p10l")]],
                                                vec![
                                                    sym("c1"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("+"),
                                                        vec![sym("select"), vec![sym("u<"), sym("t1"), sym("p00h")], 1, 0],
                                                        vec![sym("select"), vec![sym("u<"), sym("r1"), sym("t1")], 1, 0]
                                                    ]
                                                ],
                                                vec![sym("t2"), sym("i64"), vec![sym("+"), sym("p01h"), sym("p10h")]],
                                                vec![sym("t3"), sym("i64"), vec![sym("+"), sym("t2"), sym("c1")]],
                                                vec![sym("r2"), sym("i64"), vec![sym("+"), sym("t3"), sym("p11l")]],
                                                vec![
                                                    sym("r3"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("+"),
                                                        sym("p11h"),
                                                        vec![
                                                            sym("+"),
                                                            vec![sym("select"), vec![sym("u<"), sym("t2"), sym("p01h")], 1, 0],
                                                            vec![
                                                                sym("+"),
                                                                vec![sym("select"), vec![sym("u<"), sym("t3"), sym("t2")], 1, 0],
                                                                vec![sym("select"), vec![sym("u<"), sym("r2"), sym("t3")], 1, 0]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("store"), sym("i64"), sym("lo"), 0, sym("p00l")],
                                            vec![sym("store"), sym("i64"), sym("lo"), 8, sym("r1")],
                                            vec![
                                                sym("if"),
                                                vec![sym("u>"), sym("nw"), 2],
                                                vec![sym("store"), sym("i64"), sym("lo"), 16, sym("r2")]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u>"), sym("nw"), 3],
                                                vec![sym("store"), sym("i64"), sym("lo"), 24, sym("r3")]
                                            ],
                                            vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_mul_big64",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("oa"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 6]]
                                            ],
                                            vec![
                                                sym("ob"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 6]]
                                            ],
                                            vec![sym("na"), sym("i64"), vec![sym("load"), sym("i64"), sym("oa"), 16]],
                                            vec![sym("nb"), sym("i64"), vec![sym("load"), sym("i64"), sym("ob"), 16]],
                                            vec![sym("pa_n"), sym("i64"), vec![sym("shr"), vec![sym("+"), sym("na"), 1], 1]],
                                            vec![sym("pb_n"), sym("i64"), vec![sym("shr"), vec![sym("+"), sym("nb"), 1], 1]],
                                            vec![sym("bf"), sym("i64"), vec![sym("shr"), sym("nb"), 1]],
                                            vec![
                                                sym("out"),
                                                sym("val"),
                                                vec![
                                                    sym("call"),
                                                    "rt_alloc_big",
                                                    vec![sym("shl"), vec![sym("+"), sym("pa_n"), sym("pb_n")], 1],
                                                    vec![
                                                        sym("*"),
                                                        vec![sym("load"), sym("i64"), sym("oa"), 8],
                                                        vec![sym("load"), sym("i64"), sym("ob"), 8]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("la"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], 18]]
                                            ],
                                            vec![
                                                sym("lb"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], 18]]
                                            ],
                                            vec![
                                                sym("lo"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 18]]
                                            ],
                                            vec![sym("i"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("u<"), sym("i"), sym("pa_n")],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![
                                                        sym("x"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("select"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("=="), vec![sym("+"), sym("i"), 1], sym("pa_n")],
                                                                vec![sym("!="), vec![sym("and"), sym("na"), 1], 0]
                                                            ],
                                                            vec![
                                                                sym("zext"),
                                                                sym("i64"),
                                                                vec![sym("loadx"), sym("i32"), sym("la"), vec![sym("-"), sym("na"), 1], 4, 0]
                                                            ],
                                                            vec![sym("loadx"), sym("i64"), sym("la"), sym("i"), 8, 0]
                                                        ]
                                                    ],
                                                    vec![sym("row"), sym("ptr"), vec![sym("ptr+"), sym("lo"), vec![sym("shl"), sym("i"), 3]]],
                                                    vec![sym("j"), sym("i64"), 0],
                                                    vec![sym("carry"), sym("i64"), 0]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("u<"), sym("j"), sym("bf")],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("y"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8, 0]],
                                                            vec![sym("pl"), sym("i64"), vec![sym("*"), sym("x"), sym("y")]],
                                                            vec![sym("ph"), sym("i64"), vec![sym("umulh"), sym("x"), sym("y")]],
                                                            vec![
                                                                sym("s1"),
                                                                sym("i64"),
                                                                vec![sym("+"), sym("pl"), vec![sym("loadx"), sym("i64"), sym("row"), sym("j"), 8, 0]]
                                                            ],
                                                            vec![sym("s2"), sym("i64"), vec![sym("+"), sym("s1"), sym("carry")]]
                                                        ],
                                                        vec![sym("storex"), sym("i64"), sym("row"), sym("j"), 8, 0, sym("s2")],
                                                        vec![
                                                            sym("set!"),
                                                            sym("carry"),
                                                            vec![
                                                                sym("+"),
                                                                sym("ph"),
                                                                vec![
                                                                    sym("+"),
                                                                    vec![sym("select"), vec![sym("u<"), sym("s1"), sym("pl")], 1, 0],
                                                                    vec![sym("select"), vec![sym("u<"), sym("s2"), sym("s1")], 1, 0]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("and"), sym("nb"), 1], 0],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![
                                                                sym("y"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("zext"),
                                                                    sym("i64"),
                                                                    vec![sym("loadx"), sym("i32"), sym("lb"), vec![sym("-"), sym("nb"), 1], 4, 0]
                                                                ]
                                                            ],
                                                            vec![sym("pl"), sym("i64"), vec![sym("*"), sym("x"), sym("y")]],
                                                            vec![sym("ph"), sym("i64"), vec![sym("umulh"), sym("x"), sym("y")]],
                                                            vec![
                                                                sym("s1"),
                                                                sym("i64"),
                                                                vec![sym("+"), sym("pl"), vec![sym("loadx"), sym("i64"), sym("row"), sym("j"), 8, 0]]
                                                            ],
                                                            vec![sym("s2"), sym("i64"), vec![sym("+"), sym("s1"), sym("carry")]]
                                                        ],
                                                        vec![sym("storex"), sym("i64"), sym("row"), sym("j"), 8, 0, sym("s2")],
                                                        vec![
                                                            sym("set!"),
                                                            sym("carry"),
                                                            vec![
                                                                sym("+"),
                                                                sym("ph"),
                                                                vec![
                                                                    sym("+"),
                                                                    vec![sym("select"), vec![sym("u<"), sym("s1"), sym("pl")], 1, 0],
                                                                    vec![sym("select"), vec![sym("u<"), sym("s2"), sym("s1")], 1, 0]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                    ]
                                                ],
                                                vec![sym("storex"), sym("i64"), sym("row"), sym("j"), 8, 0, sym("carry")],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_big_u64",
                                    vec![vec![sym("p"), sym("ptr")], vec![sym("n"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("n"), 2],
                                        vec![sym("ret"), vec![sym("load"), sym("i64"), sym("p"), 24]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("n"), 1],
                                        vec![sym("ret"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 24]]]
                                    ],
                                    vec![sym("ret"), 0]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_signed_u64",
                                    vec![vec![sym("u"), sym("i64")], vec![sym("sign"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![sym("if"), vec![sym(">="), sym("sign"), 0], vec![sym("tailcall"), "rt_u64_to_val", sym("u")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<="), sym("u"), 1152921504606846976],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), vec![sym("-"), 0, sym("u")], 3]]]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("out"), sym("val"), vec![sym("call"), "rt_alloc_big", 2, -1]]],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 6]],
                                            24,
                                            sym("u")
                                        ],
                                        vec![sym("ret"), sym("out")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_divmod_big",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")], vec![sym("is_mod"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), sym("is_mod"), 0],
                                            vec![sym("=="), vec![sym("call"), "rt_f64_both", sym("a"), sym("b")], 1]
                                        ],
                                        vec![sym("tailcall"), "rt_b_f64_div", sym("a"), sym("b")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("val->i64"), sym("b")], 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("ta"), sym("i64"), vec![sym("and"), vec![sym("val->i64"), sym("a")], 7]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("!="), sym("ta"), 0], vec![sym("!="), sym("ta"), 6]],
                                                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                            ],
                                            vec![sym("call-void"), "rt_div_zero"],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("ba"), sym("val"), vec![sym("call"), "rt_to_big", sym("a")]],
                                            vec![sym("bb"), sym("val"), vec![sym("call"), "rt_to_big", sym("b")]],
                                            vec![sym("oa0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("ba")], 6]],
                                            vec![sym("ob0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("bb")], 6]],
                                            vec![sym("sa"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oa0")], 8]],
                                            vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob0")], 8]],
                                            vec![sym("na"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oa0")], 16]],
                                            vec![sym("nb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob0")], 16]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("and"),
                                                vec![sym(">"), sym("na"), 1],
                                                vec![
                                                    sym("=="),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("load"),
                                                            sym("i32"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("oa0"), 24]],
                                                            vec![sym("*"), vec![sym("-"), sym("na"), 1], 4]
                                                        ]
                                                    ],
                                                    0
                                                ]
                                            ],
                                            vec![sym("set!"), sym("na"), vec![sym("-"), sym("na"), 1]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("and"),
                                                vec![sym(">"), sym("nb"), 1],
                                                vec![
                                                    sym("=="),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("load"),
                                                            sym("i32"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("ob0"), 24]],
                                                            vec![sym("*"), vec![sym("-"), sym("nb"), 1], 4]
                                                        ]
                                                    ],
                                                    0
                                                ]
                                            ],
                                            vec![sym("set!"), sym("nb"), vec![sym("-"), sym("nb"), 1]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("<="), sym("nb"), 0],
                                                vec![
                                                    sym("and"),
                                                    vec![sym("=="), sym("nb"), 1],
                                                    vec![
                                                        sym("=="),
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("ob0"), 24]], 0]
                                                        ],
                                                        0
                                                    ]
                                                ]
                                            ],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_div_zero"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("<="), sym("na"), 2],
                                                vec![sym("<="), sym("nb"), 2],
                                                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![
                                                        sym("ua"),
                                                        sym("i64"),
                                                        vec![sym("call"), "rt_w1n_big_u64", vec![sym("i64->ptr"), sym("oa0")], sym("na")]
                                                    ],
                                                    vec![
                                                        sym("ub"),
                                                        sym("i64"),
                                                        vec![sym("call"), "rt_w1n_big_u64", vec![sym("i64->ptr"), sym("ob0")], sym("nb")]
                                                    ],
                                                    vec![sym("q"), sym("i64"), vec![sym("udiv"), sym("ua"), sym("ub")]],
                                                    vec![sym("r"), sym("i64"), vec![sym("-"), sym("ua"), vec![sym("*"), sym("q"), sym("ub")]]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("is_mod"), 0],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("sa"), sym("sb")],
                                                        vec![sym("tailcall"), "rt_u64_to_val", sym("q")],
                                                        vec![
                                                            sym("tailcall"),
                                                            "rt_w1n_signed_u64",
                                                            vec![sym("+"), sym("q"), vec![sym("select"), vec![sym("!="), sym("r"), 0], 1, 0]],
                                                            -1
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym("!="), sym("r"), 0], vec![sym("!="), sym("sa"), sym("sb")]],
                                                    vec![sym("set!"), sym("r"), vec![sym("-"), sym("ub"), sym("r")]]
                                                ],
                                                vec![sym("tailcall"), "rt_w1n_signed_u64", sym("r"), sym("sb")]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![
                                                sym("call-void"),
                                                "rt_w1n_sb_charge",
                                                vec![
                                                    sym("if"),
                                                    vec![sym("or"), vec![sym("=="), sym("nb"), 1], vec![sym("u<"), sym("na"), sym("nb")]],
                                                    vec![sym("+"), sym("na"), 1],
                                                    vec![
                                                        sym("+"),
                                                        vec![sym("*"), vec![sym("-"), vec![sym("+"), sym("na"), 1], sym("nb")], sym("nb")],
                                                        vec![sym("+"), sym("na"), 1]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("q_big"),
                                                    sym("val"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("is_mod"), 0],
                                                        vec![sym("call"), "rt_alloc_big", sym("na"), 1],
                                                        vec![sym("i64->val"), 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("r_big"),
                                                    sym("val"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("is_mod"), 0],
                                                        vec![sym("call"), "rt_alloc_big", vec![sym("+"), sym("nb"), 1], 1],
                                                        vec![sym("i64->val"), 0]
                                                    ]
                                                ],
                                                vec![sym("rem_nz"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![
                                                        sym("la"),
                                                        sym("ptr"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("ba")], 6], 24]]
                                                    ],
                                                    vec![
                                                        sym("lb"),
                                                        sym("ptr"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("bb")], 6], 24]]
                                                    ],
                                                    vec![
                                                        sym("lq"),
                                                        sym("ptr"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("q_big")], 6], 24]]
                                                    ],
                                                    vec![
                                                        sym("lr"),
                                                        sym("ptr"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("r_big")], 6], 24]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("nb"), 1],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("d0"),
                                                                sym("i64"),
                                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lb"), 0]]
                                                            ],
                                                            vec![sym("rem"), sym("i64"), 0],
                                                            vec![sym("k"), sym("i64"), sym("na")]
                                                        ],
                                                        vec![
                                                            sym("while"),
                                                            vec![sym(">"), sym("k"), 0],
                                                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![
                                                                        sym("cur"),
                                                                        sym("i64"),
                                                                        vec![
                                                                            sym("or"),
                                                                            vec![sym("shl"), sym("rem"), 32],
                                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("la"), vec![sym("*"), sym("k"), 4]]]
                                                                        ]
                                                                    ],
                                                                    vec![sym("qdigit"), sym("i64"), vec![sym("udiv"), sym("cur"), sym("d0")]]
                                                                ],
                                                                vec![sym("set!"), sym("rem"), vec![sym("-"), sym("cur"), vec![sym("*"), sym("qdigit"), sym("d0")]]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("=="), sym("is_mod"), 0],
                                                                    vec![
                                                                        sym("store"),
                                                                        sym("i32"),
                                                                        sym("lq"),
                                                                        vec![sym("*"), sym("k"), 4],
                                                                        vec![sym("trunc"), sym("i32"), sym("qdigit")]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("if"), vec![sym("!="), sym("rem"), 0], vec![sym("set!"), sym("rem_nz"), 1]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("is_mod"), 0],
                                                            vec![sym("store"), sym("i32"), sym("lr"), 0, vec![sym("trunc"), sym("i32"), sym("rem")]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("u<"), sym("na"), sym("nb")],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("ci"), sym("i64"), 0]],
                                                            vec![
                                                                sym("while"),
                                                                vec![sym("u<"), sym("ci"), sym("na")],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![vec![sym("w"), sym("i32"), vec![sym("load"), sym("i32"), sym("la"), vec![sym("*"), sym("ci"), 4]]]],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("!="), vec![sym("zext"), sym("i64"), sym("w")], 0],
                                                                        vec![sym("set!"), sym("rem_nz"), 1]
                                                                    ],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("!="), sym("is_mod"), 0],
                                                                        vec![sym("store"), sym("i32"), sym("lr"), vec![sym("*"), sym("ci"), 4], sym("w")]
                                                                    ]
                                                                ],
                                                                vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![sym("u_buf"), sym("val"), vec![None]],
                                                                vec![sym("v_buf"), sym("val"), vec![None]],
                                                                vec![sym("lu_i"), sym("i64"), 0],
                                                                vec![sym("lv_i"), sym("i64"), 0]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("<="), sym("na"), 31],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("set!"), sym("lu_i"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                                                                    vec![sym("set!"), sym("lv_i"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                                                                ],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![
                                                                        sym("set!"),
                                                                        sym("u_buf"),
                                                                        vec![sym("call"), "rt_str_alloc", vec![sym("shl"), vec![sym("+"), sym("na"), 1], 2]]
                                                                    ],
                                                                    vec![sym("set!"), sym("v_buf"), vec![sym("call"), "rt_str_alloc", vec![sym("shl"), sym("nb"), 2]]],
                                                                    vec![
                                                                        sym("set!"),
                                                                        sym("lu_i"),
                                                                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("u_buf")], 2], 16]
                                                                    ],
                                                                    vec![
                                                                        sym("set!"),
                                                                        sym("lv_i"),
                                                                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("v_buf")], 2], 16]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![
                                                                        sym("la2"),
                                                                        sym("ptr"),
                                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("ba")], 6], 24]]
                                                                    ],
                                                                    vec![
                                                                        sym("lb2"),
                                                                        sym("ptr"),
                                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("bb")], 6], 24]]
                                                                    ],
                                                                    vec![
                                                                        sym("lq2"),
                                                                        sym("ptr"),
                                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("q_big")], 6], 24]]
                                                                    ],
                                                                    vec![
                                                                        sym("lr2"),
                                                                        sym("ptr"),
                                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("r_big")], 6], 24]]
                                                                    ],
                                                                    vec![sym("lu"), sym("ptr"), vec![sym("i64->ptr"), sym("lu_i")]],
                                                                    vec![sym("lv"), sym("ptr"), vec![sym("i64->ptr"), sym("lv_i")]],
                                                                    vec![
                                                                        sym("top_b"),
                                                                        sym("i64"),
                                                                        vec![
                                                                            sym("zext"),
                                                                            sym("i64"),
                                                                            vec![sym("load"), sym("i32"), sym("lb2"), vec![sym("*"), vec![sym("-"), sym("nb"), 1], 4]]
                                                                        ]
                                                                    ],
                                                                    vec![sym("s"), sym("i64"), vec![sym("-"), vec![sym("clz"), sym("top_b")], 32]]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("=="), sym("s"), 0],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![vec![sym("ki"), sym("i64"), 0]],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![sym("u<"), sym("ki"), sym("nb")],
                                                                            vec![
                                                                                sym("store"),
                                                                                sym("i32"),
                                                                                sym("lv"),
                                                                                vec![sym("*"), sym("ki"), 4],
                                                                                vec![sym("load"), sym("i32"), sym("lb2"), vec![sym("*"), sym("ki"), 4]]
                                                                            ],
                                                                            vec![sym("set!"), sym("ki"), vec![sym("+"), sym("ki"), 1]]
                                                                        ],
                                                                        vec![sym("set!"), sym("ki"), 0],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![sym("u<"), sym("ki"), sym("na")],
                                                                            vec![
                                                                                sym("store"),
                                                                                sym("i32"),
                                                                                sym("lu"),
                                                                                vec![sym("*"), sym("ki"), 4],
                                                                                vec![sym("load"), sym("i32"), sym("la2"), vec![sym("*"), sym("ki"), 4]]
                                                                            ],
                                                                            vec![sym("set!"), sym("ki"), vec![sym("+"), sym("ki"), 1]]
                                                                        ],
                                                                        vec![
                                                                            sym("store"),
                                                                            sym("i32"),
                                                                            sym("lu"),
                                                                            vec![sym("*"), sym("na"), 4],
                                                                            vec![sym("trunc"), sym("i32"), 0]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![
                                                                            vec![sym("rs"), sym("i64"), vec![sym("-"), 32, sym("s")]],
                                                                            vec![sym("carry"), sym("i64"), 0],
                                                                            vec![sym("ki"), sym("i64"), 0]
                                                                        ],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![sym("u<"), sym("ki"), sym("nb")],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![
                                                                                    vec![
                                                                                        sym("w"),
                                                                                        sym("i64"),
                                                                                        vec![
                                                                                            sym("zext"),
                                                                                            sym("i64"),
                                                                                            vec![sym("load"), sym("i32"), sym("lb2"), vec![sym("*"), sym("ki"), 4]]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("store"),
                                                                                    sym("i32"),
                                                                                    sym("lv"),
                                                                                    vec![sym("*"), sym("ki"), 4],
                                                                                    vec![sym("trunc"), sym("i32"), vec![sym("or"), vec![sym("shl"), sym("w"), sym("s")], sym("carry")]]
                                                                                ],
                                                                                vec![sym("set!"), sym("carry"), vec![sym("shr"), sym("w"), sym("rs")]],
                                                                                vec![sym("set!"), sym("ki"), vec![sym("+"), sym("ki"), 1]]
                                                                            ]
                                                                        ],
                                                                        vec![sym("set!"), sym("carry"), 0],
                                                                        vec![sym("set!"), sym("ki"), 0],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![sym("u<"), sym("ki"), sym("na")],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![
                                                                                    vec![
                                                                                        sym("w"),
                                                                                        sym("i64"),
                                                                                        vec![
                                                                                            sym("zext"),
                                                                                            sym("i64"),
                                                                                            vec![sym("load"), sym("i32"), sym("la2"), vec![sym("*"), sym("ki"), 4]]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("store"),
                                                                                    sym("i32"),
                                                                                    sym("lu"),
                                                                                    vec![sym("*"), sym("ki"), 4],
                                                                                    vec![sym("trunc"), sym("i32"), vec![sym("or"), vec![sym("shl"), sym("w"), sym("s")], sym("carry")]]
                                                                                ],
                                                                                vec![sym("set!"), sym("carry"), vec![sym("shr"), sym("w"), sym("rs")]],
                                                                                vec![sym("set!"), sym("ki"), vec![sym("+"), sym("ki"), 1]]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("store"),
                                                                            sym("i32"),
                                                                            sym("lu"),
                                                                            vec![sym("*"), sym("na"), 4],
                                                                            vec![sym("trunc"), sym("i32"), sym("carry")]
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![
                                                                        vec![
                                                                            sym("vn1"),
                                                                            sym("i64"),
                                                                            vec![
                                                                                sym("zext"),
                                                                                sym("i64"),
                                                                                vec![sym("load"), sym("i32"), sym("lv"), vec![sym("*"), vec![sym("-"), sym("nb"), 1], 4]]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("vn2"),
                                                                            sym("i64"),
                                                                            vec![
                                                                                sym("zext"),
                                                                                sym("i64"),
                                                                                vec![sym("load"), sym("i32"), sym("lv"), vec![sym("*"), vec![sym("-"), sym("nb"), 2], 4]]
                                                                            ]
                                                                        ],
                                                                        vec![sym("j"), sym("i64"), vec![sym("-"), sym("na"), sym("nb")]]
                                                                    ],
                                                                    vec![
                                                                        sym("while"),
                                                                        vec![sym(">="), sym("j"), 0],
                                                                        vec![
                                                                            sym("let*"),
                                                                            vec![
                                                                                vec![
                                                                                    sym("luj"),
                                                                                    sym("ptr"),
                                                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("lu_i"), vec![sym("shl"), sym("j"), 2]]]
                                                                                ],
                                                                                vec![
                                                                                    sym("u2"),
                                                                                    sym("i64"),
                                                                                    vec![
                                                                                        sym("zext"),
                                                                                        sym("i64"),
                                                                                        vec![sym("load"), sym("i32"), sym("luj"), vec![sym("*"), sym("nb"), 4]]
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("u1"),
                                                                                    sym("i64"),
                                                                                    vec![
                                                                                        sym("zext"),
                                                                                        sym("i64"),
                                                                                        vec![sym("load"), sym("i32"), sym("luj"), vec![sym("*"), vec![sym("-"), sym("nb"), 1], 4]]
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("u0"),
                                                                                    sym("i64"),
                                                                                    vec![
                                                                                        sym("zext"),
                                                                                        sym("i64"),
                                                                                        vec![sym("load"), sym("i32"), sym("luj"), vec![sym("*"), vec![sym("-"), sym("nb"), 2], 4]]
                                                                                    ]
                                                                                ],
                                                                                vec![sym("num"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("u2"), 32], sym("u1")]],
                                                                                vec![sym("qhat"), sym("i64"), vec![sym("udiv"), sym("num"), sym("vn1")]],
                                                                                vec![sym("rhat"), sym("i64"), vec![sym("-"), sym("num"), vec![sym("*"), sym("qhat"), sym("vn1")]]]
                                                                            ],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("u>="), sym("qhat"), 4294967296],
                                                                                vec![
                                                                                    sym("progn"),
                                                                                    vec![sym("set!"), sym("qhat"), 4294967295],
                                                                                    vec![sym("set!"), sym("rhat"), vec![sym("-"), sym("num"), vec![sym("*"), sym("qhat"), sym("vn1")]]]
                                                                                ]
                                                                            ],
                                                                            vec![
                                                                                sym("while"),
                                                                                vec![
                                                                                    sym("and"),
                                                                                    vec![sym("u<"), sym("rhat"), 4294967296],
                                                                                    vec![
                                                                                        sym("u>"),
                                                                                        vec![sym("*"), sym("qhat"), sym("vn2")],
                                                                                        vec![sym("or"), vec![sym("shl"), sym("rhat"), 32], sym("u0")]
                                                                                    ]
                                                                                ],
                                                                                vec![sym("set!"), sym("qhat"), vec![sym("-"), sym("qhat"), 1]],
                                                                                vec![sym("set!"), sym("rhat"), vec![sym("+"), sym("rhat"), sym("vn1")]]
                                                                            ],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![
                                                                                    vec![sym("mcarry"), sym("i64"), 0],
                                                                                    vec![sym("sborrow"), sym("i64"), 0],
                                                                                    vec![sym("mi"), sym("i64"), 0]
                                                                                ],
                                                                                vec![
                                                                                    sym("let"),
                                                                                    vec![vec![sym("pn"), sym("i64"), vec![sym("shr"), sym("nb"), 1]], vec![sym("pj"), sym("i64"), 0]],
                                                                                    vec![
                                                                                        sym("while"),
                                                                                        vec![sym("u<"), sym("pj"), sym("pn")],
                                                                                        vec![
                                                                                            sym("let*"),
                                                                                            vec![
                                                                                                vec![sym("vw"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("lv"), sym("pj"), 8, 0]],
                                                                                                vec![sym("pl"), sym("i64"), vec![sym("*"), sym("qhat"), sym("vw")]],
                                                                                                vec![sym("ph"), sym("i64"), vec![sym("umulh"), sym("qhat"), sym("vw")]],
                                                                                                vec![sym("plo"), sym("i64"), vec![sym("+"), sym("pl"), sym("mcarry")]],
                                                                                                vec![sym("uw"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("luj"), sym("pj"), 8, 0]],
                                                                                                vec![sym("dw"), sym("i64"), vec![sym("-"), vec![sym("-"), sym("uw"), sym("plo")], sym("sborrow")]]
                                                                                            ],
                                                                                            vec![
                                                                                                sym("set!"),
                                                                                                sym("mcarry"),
                                                                                                vec![sym("+"), sym("ph"), vec![sym("select"), vec![sym("u<"), sym("plo"), sym("pl")], 1, 0]]
                                                                                            ],
                                                                                            vec![
                                                                                                sym("set!"),
                                                                                                sym("sborrow"),
                                                                                                vec![
                                                                                                    sym("shr"),
                                                                                                    vec![
                                                                                                        sym("or"),
                                                                                                        vec![sym("and"), vec![sym("xor"), sym("uw"), -1], sym("plo")],
                                                                                                        vec![sym("and"), vec![sym("xor"), vec![sym("xor"), sym("uw"), sym("plo")], -1], sym("dw")]
                                                                                                    ],
                                                                                                    63
                                                                                                ]
                                                                                            ],
                                                                                            vec![sym("storex"), sym("i64"), sym("luj"), sym("pj"), 8, 0, sym("dw")],
                                                                                            vec![sym("set!"), sym("pj"), vec![sym("+"), sym("pj"), 1]]
                                                                                        ]
                                                                                    ],
                                                                                    vec![sym("set!"), sym("mi"), vec![sym("shl"), sym("pn"), 1]]
                                                                                ],
                                                                                vec![
                                                                                    sym("while"),
                                                                                    vec![sym("u<"), sym("mi"), sym("nb")],
                                                                                    vec![
                                                                                        sym("let*"),
                                                                                        vec![
                                                                                            vec![
                                                                                                sym("vi"),
                                                                                                sym("i64"),
                                                                                                vec![
                                                                                                    sym("zext"),
                                                                                                    sym("i64"),
                                                                                                    vec![sym("load"), sym("i32"), sym("lv"), vec![sym("*"), sym("mi"), 4]]
                                                                                                ]
                                                                                            ],
                                                                                            vec![sym("p"), sym("i64"), vec![sym("+"), vec![sym("*"), sym("qhat"), sym("vi")], sym("mcarry")]],
                                                                                            vec![sym("plo"), sym("i64"), vec![sym("and"), sym("p"), 4294967295]],
                                                                                            vec![
                                                                                                sym("uji"),
                                                                                                sym("i64"),
                                                                                                vec![
                                                                                                    sym("zext"),
                                                                                                    sym("i64"),
                                                                                                    vec![sym("load"), sym("i32"), sym("luj"), vec![sym("*"), sym("mi"), 4]]
                                                                                                ]
                                                                                            ],
                                                                                            vec![sym("sub"), sym("i64"), vec![sym("-"), vec![sym("-"), sym("uji"), sym("plo")], sym("sborrow")]]
                                                                                        ],
                                                                                        vec![sym("set!"), sym("mcarry"), vec![sym("shr"), sym("p"), 32]],
                                                                                        vec![sym("set!"), sym("sborrow"), vec![sym("select"), vec![sym("<"), sym("sub"), 0], 1, 0]],
                                                                                        vec![
                                                                                            sym("store"),
                                                                                            sym("i32"),
                                                                                            sym("luj"),
                                                                                            vec![sym("*"), sym("mi"), 4],
                                                                                            vec![sym("trunc"), sym("i32"), sym("sub")]
                                                                                        ],
                                                                                        vec![sym("set!"), sym("mi"), vec![sym("+"), sym("mi"), 1]]
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("let"),
                                                                                    vec![
                                                                                        vec![
                                                                                            sym("tsub"),
                                                                                            sym("i64"),
                                                                                            vec![
                                                                                                sym("-"),
                                                                                                vec![
                                                                                                    sym("-"),
                                                                                                    vec![
                                                                                                        sym("zext"),
                                                                                                        sym("i64"),
                                                                                                        vec![sym("load"), sym("i32"), sym("luj"), vec![sym("*"), sym("nb"), 4]]
                                                                                                    ],
                                                                                                    sym("mcarry")
                                                                                                ],
                                                                                                sym("sborrow")
                                                                                            ]
                                                                                        ]
                                                                                    ],
                                                                                    vec![
                                                                                        sym("store"),
                                                                                        sym("i32"),
                                                                                        sym("luj"),
                                                                                        vec![sym("*"), sym("nb"), 4],
                                                                                        vec![sym("trunc"), sym("i32"), sym("tsub")]
                                                                                    ],
                                                                                    vec![
                                                                                        sym("if"),
                                                                                        vec![sym("<"), sym("tsub"), 0],
                                                                                        vec![
                                                                                            sym("let"),
                                                                                            vec![vec![sym("ac"), sym("i64"), 0], vec![sym("ai"), sym("i64"), 0]],
                                                                                            vec![sym("set!"), sym("qhat"), vec![sym("-"), sym("qhat"), 1]],
                                                                                            vec![
                                                                                                sym("while"),
                                                                                                vec![sym("u<"), sym("ai"), sym("nb")],
                                                                                                vec![
                                                                                                    sym("let"),
                                                                                                    vec![
                                                                                                        vec![
                                                                                                            sym("sm"),
                                                                                                            sym("i64"),
                                                                                                            vec![
                                                                                                                sym("+"),
                                                                                                                vec![
                                                                                                                    sym("+"),
                                                                                                                    vec![
                                                                                                                        sym("zext"),
                                                                                                                        sym("i64"),
                                                                                                                        vec![sym("load"), sym("i32"), sym("luj"), vec![sym("*"), sym("ai"), 4]]
                                                                                                                    ],
                                                                                                                    vec![
                                                                                                                        sym("zext"),
                                                                                                                        sym("i64"),
                                                                                                                        vec![sym("load"), sym("i32"), sym("lv"), vec![sym("*"), sym("ai"), 4]]
                                                                                                                    ]
                                                                                                                ],
                                                                                                                sym("ac")
                                                                                                            ]
                                                                                                        ]
                                                                                                    ],
                                                                                                    vec![
                                                                                                        sym("store"),
                                                                                                        sym("i32"),
                                                                                                        sym("luj"),
                                                                                                        vec![sym("*"), sym("ai"), 4],
                                                                                                        vec![sym("trunc"), sym("i32"), sym("sm")]
                                                                                                    ],
                                                                                                    vec![sym("set!"), sym("ac"), vec![sym("shr"), sym("sm"), 32]],
                                                                                                    vec![sym("set!"), sym("ai"), vec![sym("+"), sym("ai"), 1]]
                                                                                                ]
                                                                                            ],
                                                                                            vec![
                                                                                                sym("store"),
                                                                                                sym("i32"),
                                                                                                sym("luj"),
                                                                                                vec![sym("*"), sym("nb"), 4],
                                                                                                vec![
                                                                                                    sym("trunc"),
                                                                                                    sym("i32"),
                                                                                                    vec![
                                                                                                        sym("+"),
                                                                                                        vec![
                                                                                                            sym("zext"),
                                                                                                            sym("i64"),
                                                                                                            vec![sym("load"), sym("i32"), sym("luj"), vec![sym("*"), sym("nb"), 4]]
                                                                                                        ],
                                                                                                        sym("ac")
                                                                                                    ]
                                                                                                ]
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("=="), sym("is_mod"), 0],
                                                                                vec![
                                                                                    sym("store"),
                                                                                    sym("i32"),
                                                                                    sym("lq2"),
                                                                                    vec![sym("*"), sym("j"), 4],
                                                                                    vec![sym("trunc"), sym("i32"), sym("qhat")]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        vec![sym("set!"), sym("j"), vec![sym("-"), sym("j"), 1]]
                                                                    ],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("!="), sym("is_mod"), 0],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("=="), sym("s"), 0],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![vec![sym("ri"), sym("i64"), 0]],
                                                                                vec![
                                                                                    sym("while"),
                                                                                    vec![sym("u<"), sym("ri"), sym("nb")],
                                                                                    vec![
                                                                                        sym("store"),
                                                                                        sym("i32"),
                                                                                        sym("lr2"),
                                                                                        vec![sym("*"), sym("ri"), 4],
                                                                                        vec![sym("load"), sym("i32"), sym("lu"), vec![sym("*"), sym("ri"), 4]]
                                                                                    ],
                                                                                    vec![sym("set!"), sym("ri"), vec![sym("+"), sym("ri"), 1]]
                                                                                ]
                                                                            ],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![
                                                                                    vec![sym("ls"), sym("i64"), vec![sym("-"), 32, sym("s")]],
                                                                                    vec![sym("ri"), sym("i64"), 0],
                                                                                    vec![sym("nbm1"), sym("i64"), vec![sym("-"), sym("nb"), 1]]
                                                                                ],
                                                                                vec![
                                                                                    sym("while"),
                                                                                    vec![sym("u<"), sym("ri"), sym("nbm1")],
                                                                                    vec![
                                                                                        sym("let"),
                                                                                        vec![
                                                                                            vec![
                                                                                                sym("w0"),
                                                                                                sym("i64"),
                                                                                                vec![
                                                                                                    sym("zext"),
                                                                                                    sym("i64"),
                                                                                                    vec![sym("load"), sym("i32"), sym("lu"), vec![sym("*"), sym("ri"), 4]]
                                                                                                ]
                                                                                            ],
                                                                                            vec![
                                                                                                sym("w1"),
                                                                                                sym("i64"),
                                                                                                vec![
                                                                                                    sym("zext"),
                                                                                                    sym("i64"),
                                                                                                    vec![sym("load"), sym("i32"), sym("lu"), vec![sym("*"), vec![sym("+"), sym("ri"), 1], 4]]
                                                                                                ]
                                                                                            ]
                                                                                        ],
                                                                                        vec![
                                                                                            sym("store"),
                                                                                            sym("i32"),
                                                                                            sym("lr2"),
                                                                                            vec![sym("*"), sym("ri"), 4],
                                                                                            vec![
                                                                                                sym("trunc"),
                                                                                                sym("i32"),
                                                                                                vec![sym("or"), vec![sym("shr"), sym("w0"), sym("s")], vec![sym("shl"), sym("w1"), sym("ls")]]
                                                                                            ]
                                                                                        ],
                                                                                        vec![sym("set!"), sym("ri"), vec![sym("+"), sym("ri"), 1]]
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("let"),
                                                                                    vec![
                                                                                        vec![
                                                                                            sym("wlast"),
                                                                                            sym("i64"),
                                                                                            vec![
                                                                                                sym("zext"),
                                                                                                sym("i64"),
                                                                                                vec![sym("load"), sym("i32"), sym("lu"), vec![sym("*"), sym("nbm1"), 4]]
                                                                                            ]
                                                                                        ]
                                                                                    ],
                                                                                    vec![
                                                                                        sym("store"),
                                                                                        sym("i32"),
                                                                                        sym("lr2"),
                                                                                        vec![sym("*"), sym("nbm1"), 4],
                                                                                        vec![sym("trunc"), sym("i32"), vec![sym("shr"), sym("wlast"), sym("s")]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("!="), sym("sa"), sym("sb")],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![vec![sym("ri"), sym("i64"), 0]],
                                                                                vec![
                                                                                    sym("while"),
                                                                                    vec![sym("u<"), sym("ri"), sym("nb")],
                                                                                    vec![
                                                                                        sym("if"),
                                                                                        vec![
                                                                                            sym("!="),
                                                                                            vec![
                                                                                                sym("zext"),
                                                                                                sym("i64"),
                                                                                                vec![sym("load"), sym("i32"), sym("lu"), vec![sym("*"), sym("ri"), 4]]
                                                                                            ],
                                                                                            0
                                                                                        ],
                                                                                        vec![sym("progn"), vec![sym("set!"), sym("rem_nz"), 1], vec![sym("break")]]
                                                                                    ],
                                                                                    vec![sym("set!"), sym("ri"), vec![sym("+"), sym("ri"), 1]]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("is_mod"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("qv"), sym("val"), vec![sym("call"), "rt_big_norm", sym("q_big")]]],
                                                        vec![sym("if"), vec![sym("=="), sym("sa"), sym("sb")], vec![sym("ret"), sym("qv")]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("rem_nz"), 0],
                                                            vec![sym("set!"), sym("qv"), vec![sym("call"), "rt_add2", sym("qv"), vec![sym("i64->val"), 8]]]
                                                        ],
                                                        vec![sym("tailcall"), "rt_neg", sym("qv")]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("rv"), sym("val"), vec![sym("call"), "rt_big_norm", sym("r_big")]]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), vec![sym("val->i64"), sym("rv")], 0],
                                                            vec![sym("ret"), vec![sym("i64->val"), 0]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("sa"), sym("sb")],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym(">="), sym("sb"), 0],
                                                                vec![sym("ret"), sym("rv")],
                                                                vec![sym("tailcall"), "rt_neg", sym("rv")]
                                                            ],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("br"), sym("val"), vec![sym("call"), "rt_to_big", sym("rv")]]],
                                                                vec![sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("br"), sym("sb")]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_div2",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                vec![sym("!="), sym("wb"), 0]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("not"),
                                                    vec![sym("and"), vec![sym("=="), sym("wa"), -9223372036854775808], vec![sym("=="), sym("wb"), -8]]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("q"), sym("i64"), vec![sym("sdiv"), sym("wa"), sym("wb")]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("<"), vec![sym("xor"), sym("wa"), sym("wb")], 0],
                                                            vec![sym("!="), sym("wa"), vec![sym("*"), sym("q"), sym("wb")]]
                                                        ],
                                                        vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                                    ],
                                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("q"), 3]]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), vec![sym("and"), sym("wa"), 7], 6],
                                                vec![sym("=="), vec![sym("and"), sym("wb"), 7], 0],
                                                vec![sym("!="), sym("wb"), 0],
                                                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                                            ],
                                            vec![sym("tailcall"), "rt_w1n_div_big_fixnum", sym("a"), sym("b")]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 0]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_div_big_fixnum",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("divisor"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("b")], 3]],
                                            vec![
                                                sym("d"),
                                                sym("i64"),
                                                vec![
                                                    sym("select"),
                                                    vec![sym("<"), sym("divisor"), 0],
                                                    vec![sym("-"), 0, sym("divisor")],
                                                    sym("divisor")
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u>"), sym("d"), 4294967295],
                                            vec![sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 0]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("na"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("load"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 6]],
                                                        16
                                                    ]
                                                ],
                                                vec![
                                                    sym("neg"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("select"),
                                                        vec![
                                                            sym("<"),
                                                            vec![
                                                                sym("xor"),
                                                                vec![
                                                                    sym("load"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 6]],
                                                                    8
                                                                ],
                                                                sym("divisor")
                                                            ],
                                                            0
                                                        ],
                                                        1,
                                                        0
                                                    ]
                                                ],
                                                vec![
                                                    sym("out"),
                                                    sym("val"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_w1n_alloc_big_raw",
                                                        sym("na"),
                                                        vec![sym("select"), vec![sym("!="), sym("neg"), 0], -1, 1]
                                                    ]
                                                ],
                                                vec![
                                                    sym("la"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], 18]]
                                                ],
                                                vec![
                                                    sym("lq"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 18]]
                                                ],
                                                vec![sym("rem"), sym("i64"), 0],
                                                vec![sym("k"), sym("i64"), sym("na")]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym(">"), sym("k"), 0],
                                                vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![
                                                            sym("cur"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("or"),
                                                                vec![sym("shl"), sym("rem"), 32],
                                                                vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("la"), sym("k"), 4, 0]]
                                                            ]
                                                        ],
                                                        vec![sym("q"), sym("i64"), vec![sym("udiv"), sym("cur"), sym("d")]]
                                                    ],
                                                    vec![sym("set!"), sym("rem"), vec![sym("-"), sym("cur"), vec![sym("*"), sym("q"), sym("d")]]],
                                                    vec![sym("storex"), sym("i32"), sym("lq"), sym("k"), 4, 0, vec![sym("trunc"), sym("i32"), sym("q")]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("!="), sym("neg"), 0], vec![sym("!="), sym("rem"), 0]],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("i"), sym("i64"), 0]],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("u<"), sym("i"), sym("na")],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![
                                                                    sym("v"),
                                                                    sym("i64"),
                                                                    vec![
                                                                        sym("+"),
                                                                        vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("lq"), sym("i"), 4, 0]],
                                                                        1
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![sym("storex"), sym("i32"), sym("lq"), sym("i"), 4, 0, vec![sym("trunc"), sym("i32"), sym("v")]],
                                                            vec![sym("if"), vec![sym("u<"), sym("v"), 4294967296], vec![sym("break")]],
                                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_mod2",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                vec![sym("!="), sym("wb"), 0]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("not"),
                                                    vec![sym("and"), vec![sym("=="), sym("wa"), -9223372036854775808], vec![sym("=="), sym("wb"), -8]]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("r"), sym("i64"), vec![sym("srem"), sym("wa"), sym("wb")]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("r"), 0],
                                                            vec![sym("<"), vec![sym("xor"), sym("r"), sym("wb")], 0]
                                                        ],
                                                        vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), sym("wb")]]
                                                    ],
                                                    vec![sym("ret"), vec![sym("i64->val"), sym("r")]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), vec![sym("and"), sym("wa"), 7], 6],
                                                vec![sym("=="), vec![sym("and"), sym("wb"), 7], 0],
                                                vec![sym("!="), sym("wb"), 0],
                                                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                                            ],
                                            vec![sym("tailcall"), "rt_w1n_mod_big_fixnum", sym("a"), sym("b")]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 1]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_mod_big_fixnum",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("p"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 6]]
                                            ],
                                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 16]],
                                            vec![sym("divisor"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("b")], 3]],
                                            vec![
                                                sym("d"),
                                                sym("i64"),
                                                vec![
                                                    sym("select"),
                                                    vec![sym("<"), sym("divisor"), 0],
                                                    vec![sym("-"), 0, sym("divisor")],
                                                    sym("divisor")
                                                ]
                                            ],
                                            vec![sym("r"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u<="), sym("d"), 4294967295],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("k"), sym("i64"), sym("n")]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym(">"), sym("k"), 0],
                                                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]],
                                                    vec![
                                                        sym("set!"),
                                                        sym("r"),
                                                        vec![
                                                            sym("urem"),
                                                            vec![
                                                                sym("or"),
                                                                vec![sym("shl"), sym("r"), 32],
                                                                vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("p"), sym("k"), 4, 24]]
                                                            ],
                                                            sym("d")
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("n"), 2],
                                                vec![
                                                    sym("set!"),
                                                    sym("r"),
                                                    vec![sym("urem"), vec![sym("load"), sym("i64"), sym("p"), 24], sym("d")]
                                                ],
                                                vec![sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 1]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("r"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("sa"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 8]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<"), vec![sym("xor"), sym("sa"), sym("divisor")], 0],
                                                    vec![sym("set!"), sym("r"), vec![sym("-"), sym("d"), sym("r")]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<"), sym("divisor"), 0],
                                                    vec![sym("set!"), sym("r"), vec![sym("-"), 0, sym("r")]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("r"), 3]]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_cmp",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("if"), vec![sym("<"), sym("wa"), sym("wb")], vec![sym("ret"), -1]],
                                                vec![sym("if"), vec![sym(">"), sym("wa"), sym("wb")], vec![sym("ret"), 1]],
                                                vec![sym("ret"), 0]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_w1n_cmp_slow", sym("a"), sym("b")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_cmp_slow",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]],
                                            vec![sym("ta"), sym("i64"), vec![sym("and"), sym("wa"), 7]],
                                            vec![sym("tb"), sym("i64"), vec![sym("and"), sym("wb"), 7]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("ta"), 5],
                                                vec![sym("=="), sym("tb"), 5],
                                                vec![
                                                    sym("=="),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 0],
                                                        248
                                                    ],
                                                    216
                                                ],
                                                vec![
                                                    sym("=="),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 5]], 0],
                                                        248
                                                    ],
                                                    216
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("fa"),
                                                        sym("f64"),
                                                        vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 8]
                                                    ],
                                                    vec![
                                                        sym("fb"),
                                                        sym("f64"),
                                                        vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 5]], 8]
                                                    ]
                                                ],
                                                vec![sym("if"), vec![sym("not"), vec![sym("f-ord"), sym("fa"), sym("fb")]], vec![sym("ret"), 2]],
                                                vec![sym("if"), vec![sym("f<"), sym("fa"), sym("fb")], vec![sym("ret"), -1]],
                                                vec![sym("if"), vec![sym("f>"), sym("fa"), sym("fb")], vec![sym("ret"), 1]],
                                                vec![sym("ret"), 0]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("=="), sym("ta"), 6], vec![sym("=="), sym("tb"), 6]],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("sa"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 6]], 8]
                                                    ],
                                                    vec![
                                                        sym("sb"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 6]], 8]
                                                    ]
                                                ],
                                                vec![sym("if"), vec![sym("!="), sym("sa"), sym("sb")], vec![sym("ret"), sym("sa")]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                                    vec![
                                                        sym("call-void"),
                                                        "rt_w1n_sb_charge",
                                                        vec![
                                                            sym("+"),
                                                            vec![
                                                                sym("shr"),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 6]], 16],
                                                                6
                                                            ],
                                                            1
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">="), sym("sa"), 0],
                                                    vec![sym("tailcall"), "rt_big_cmp_abs", sym("a"), sym("b")]
                                                ],
                                                vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_big_cmp_abs", sym("a"), sym("b")]]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("=="), sym("ta"), 0], vec![sym("=="), sym("tb"), 6]],
                                            vec![
                                                sym("ret"),
                                                vec![
                                                    sym("-"),
                                                    0,
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 6]], 8]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("=="), sym("ta"), 6], vec![sym("=="), sym("tb"), 0]],
                                            vec![
                                                sym("ret"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 6]], 8]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_err_not_num"],
                                        vec![sym("ret"), 0]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_cmp_i",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                                    ],
                                    vec![sym("tailcall"), "rt_cmp", sym("a"), sym("b")]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_lt",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("c"), sym("i64"), vec![sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                                        vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("c"), -1], vec![sym("true")], vec![None]]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_gt",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("c"), sym("i64"), vec![sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                                        vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("c"), 1], vec![sym("true")], vec![None]]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_le",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("c"), sym("i64"), vec![sym("call"), "rt_cmp_i", sym("a"), sym("b")]]],
                                        vec![
                                            sym("ret"),
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("=="), sym("c"), -1], vec![sym("=="), sym("c"), 0]],
                                                vec![sym("true")],
                                                vec![None]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_ge",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("c"), sym("i64"), vec![sym("call"), "rt_cmp_i", sym("a"), sym("b")]]],
                                        vec![
                                            sym("ret"),
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("=="), sym("c"), 1], vec![sym("=="), sym("c"), 0]],
                                                vec![sym("true")],
                                                vec![None]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_num_eq",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("c"), sym("i64"), vec![sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                                        vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("c"), 0], vec![sym("true")], vec![None]]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_add",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wa"), sym("wb")]]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_sub",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("-"), sym("wa"), sym("wb")]]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_mul",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("*"), vec![sym("sar"), sym("wa"), 3], sym("wb")]]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_div",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("wb"), 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_div_zero"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("ax"), sym("i64"), vec![sym("sar"), sym("wa"), 3]],
                                                vec![sym("bx"), sym("i64"), vec![sym("sar"), sym("wb"), 3]],
                                                vec![sym("q"), sym("i64"), vec![sym("sdiv"), sym("ax"), sym("bx")]],
                                                vec![sym("r"), sym("i64"), vec![sym("srem"), sym("ax"), sym("bx")]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("!="), sym("r"), 0],
                                                    vec![sym("<"), vec![sym("xor"), sym("r"), sym("bx")], 0]
                                                ],
                                                vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                            ],
                                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("q"), 3]]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_mod",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("wb"), 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_div_zero"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("ax"), sym("i64"), vec![sym("sar"), sym("wa"), 3]],
                                                vec![sym("bx"), sym("i64"), vec![sym("sar"), sym("wb"), 3]],
                                                vec![sym("r"), sym("i64"), vec![sym("srem"), sym("ax"), sym("bx")]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("!="), sym("r"), 0],
                                                    vec![sym("<"), vec![sym("xor"), sym("r"), sym("bx")], 0]
                                                ],
                                                vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), sym("bx")]]
                                            ],
                                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("r"), 3]]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_lt",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("ret"),
                                            vec![sym("if"), vec![sym("<"), sym("wa"), sym("wb")], vec![sym("true")], vec![None]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_gt",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("ret"),
                                            vec![sym("if"), vec![sym(">"), sym("wa"), sym("wb")], vec![sym("true")], vec![None]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_le",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("ret"),
                                            vec![sym("if"), vec![sym("<="), sym("wa"), sym("wb")], vec![sym("true")], vec![None]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_ge",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("ret"),
                                            vec![sym("if"), vec![sym(">="), sym("wa"), sym("wb")], vec![sym("true")], vec![None]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_eq",
                                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("ret"),
                                            vec![sym("if"), vec![sym("=="), sym("wa"), sym("wb")], vec![sym("true")], vec![None]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_fx_sub_v",
                                    vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("av"), sym("i64"), vec![sym("ptr->i64"), sym("argv")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("argc"), 1],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("w0"),
                                                        sym("i64"),
                                                        vec![sym("val->i64"), vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], 0, 8, 0]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("and"), sym("w0"), 7], 0],
                                                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                                ],
                                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("-"), 0, sym("w0")]]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("argc"), 2],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("w0"),
                                                        sym("i64"),
                                                        vec![sym("val->i64"), vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], 0, 8, 0]]
                                                    ],
                                                    vec![
                                                        sym("w1"),
                                                        sym("i64"),
                                                        vec![sym("val->i64"), vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], 1, 8, 0]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("w0"), sym("w1")], 7], 0],
                                                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                                ],
                                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("-"), sym("w0"), sym("w1")]]]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_err_arity"],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_number_to_string",
                                    vec![vec![sym("n"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("n")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("w"), 7], 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<="), sym("w"), 72],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("tbl"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_byte_strs"]]]],
                                                        vec![
                                                            sym("ret"),
                                                            vec![
                                                                sym("i64->val"),
                                                                vec![sym("or"), vec![sym("+"), sym("tbl"), vec![sym("+"), vec![sym("*"), sym("w"), 3], 1152]], 2]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("mask"), sym("i64"), vec![sym("sar"), sym("w"), 63]],
                                                        vec![sym("x"), sym("i64"), vec![sym("sar"), sym("w"), 3]]
                                                    ],
                                                    vec![
                                                        sym("tailcall"),
                                                        "rt_w1n_fmt_u64",
                                                        vec![sym("-"), vec![sym("xor"), sym("x"), sym("mask")], sym("mask")],
                                                        vec![sym("and"), sym("mask"), 1]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("w"), 7], 6],
                                            vec![sym("tailcall"), "rt_w1n_fmt_big", sym("n")]
                                        ],
                                        vec![sym("tailcall"), "rt_w1n_fmt_bad"]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_fmt_bad",
                                    None,
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard"), sym("noreturn")],
                                    vec![sym("call-void"), "rt_err_not_num"],
                                    vec![sym("ret"), vec![None]]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_fmt_u64_d8",
                                    vec![vec![sym("u"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("tbl"),
                                                sym("ptr"),
                                                vec![
                                                    sym("i64->ptr"),
                                                    vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14]
                                                ]
                                            ],
                                            vec![sym("q"), sym("i64"), vec![sym("shr"), vec![sym("umulh"), sym("u"), 3777893186295716171], 11]],
                                            vec![sym("r"), sym("i64"), vec![sym("-"), sym("u"), vec![sym("*"), sym("q"), 10000]]],
                                            vec![sym("rhi"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("r"), 5243], 19]],
                                            vec![sym("rlo"), sym("i64"), vec![sym("-"), sym("r"), vec![sym("*"), sym("rhi"), 100]]],
                                            vec![
                                                sym("lo4"),
                                                sym("i64"),
                                                vec![
                                                    sym("or"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i16"), sym("tbl"), sym("rhi"), 2, 0]],
                                                    vec![
                                                        sym("shl"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i16"), sym("tbl"), sym("rlo"), 2, 0]],
                                                        16
                                                    ]
                                                ]
                                            ],
                                            vec![sym("digits"), sym("i64"), 0],
                                            vec![sym("slen"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("q"), 10],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("set!"),
                                                    sym("digits"),
                                                    vec![sym("or"), vec![sym("+"), sym("q"), 48], vec![sym("shl"), sym("lo4"), 8]]
                                                ],
                                                vec![sym("set!"), sym("slen"), 5]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("qhi"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("q"), 5243], 19]],
                                                    vec![sym("qlo"), sym("i64"), vec![sym("-"), sym("q"), vec![sym("*"), sym("qhi"), 100]]],
                                                    vec![
                                                        sym("ql2"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i16"), sym("tbl"), sym("qlo"), 2, 0]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("qhi"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("set!"), sym("digits"), vec![sym("or"), sym("ql2"), vec![sym("shl"), sym("lo4"), 16]]],
                                                        vec![sym("set!"), sym("slen"), 6]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("u<"), sym("qhi"), 10],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("set!"),
                                                                sym("digits"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("or"), vec![sym("+"), sym("qhi"), 48], vec![sym("shl"), sym("ql2"), 8]],
                                                                    vec![sym("shl"), sym("lo4"), 24]
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("slen"), 7]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("set!"),
                                                                sym("digits"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![
                                                                        sym("or"),
                                                                        vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i16"), sym("tbl"), sym("qhi"), 2, 0]],
                                                                        vec![sym("shl"), sym("ql2"), 16]
                                                                    ],
                                                                    vec![sym("shl"), sym("lo4"), 32]
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("slen"), 8]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("hp"), sym("i64"), vec![sym("hp-get")]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("slen"), 8],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("end"), sym("i64"), vec![sym("+"), sym("hp"), 32]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("u<"), sym("end"), sym("hp")],
                                                            vec![sym("u>"), sym("end"), vec![sym("hl-get")]]
                                                        ],
                                                        vec![sym("tailcall"), "rt_w1n_fmt_u64_long", sym("u"), 0]
                                                    ],
                                                    vec![sym("hp-set"), sym("end")],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("hp")]]],
                                                        vec![sym("store"), sym("i64"), sym("p"), 0, 8208],
                                                        vec![sym("store"), sym("i64"), sym("p"), 8, 8],
                                                        vec![sym("store"), sym("i64"), sym("p"), 16, sym("digits")],
                                                        vec![sym("store"), sym("i64"), sym("p"), 24, 0],
                                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp"), 2]]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("end"), sym("i64"), vec![sym("+"), sym("hp"), 24]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("u<"), sym("end"), sym("hp")],
                                                            vec![sym("u>"), sym("end"), vec![sym("hl-get")]]
                                                        ],
                                                        vec![sym("tailcall"), "rt_w1n_fmt_u64_long", sym("u"), 0]
                                                    ],
                                                    vec![sym("hp-set"), sym("end")],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("hp")]]],
                                                        vec![sym("store"), sym("i64"), sym("p"), 0, 6160],
                                                        vec![sym("store"), sym("i64"), sym("p"), 8, sym("slen")],
                                                        vec![sym("store"), sym("i64"), sym("p"), 16, sym("digits")],
                                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp"), 2]]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_fmt_u64",
                                    vec![vec![sym("u"), sym("i64")], vec![sym("neg"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>="), sym("u"), 10000],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("=="), sym("neg"), 0], vec![sym("u<"), sym("u"), 100000000]],
                                            vec![sym("tailcall"), "rt_w1n_fmt_u64_d8", sym("u")],
                                            vec![sym("tailcall"), "rt_w1n_fmt_u64_long", sym("u"), sym("neg")]
                                        ]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("tbl"),
                                                sym("ptr"),
                                                vec![
                                                    sym("i64->ptr"),
                                                    vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14]
                                                ]
                                            ],
                                            vec![sym("digits"), sym("i64"), 0],
                                            vec![sym("len"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("u"), 10],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("digits"), vec![sym("+"), sym("u"), 48]],
                                                vec![sym("set!"), sym("len"), 1]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("q"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("u"), 5243], 19]],
                                                    vec![sym("r"), sym("i64"), vec![sym("-"), sym("u"), vec![sym("*"), sym("q"), 100]]],
                                                    vec![
                                                        sym("lo"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i16"), sym("tbl"), sym("r"), 2, 0]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("q"), 0],
                                                    vec![sym("progn"), vec![sym("set!"), sym("digits"), sym("lo")], vec![sym("set!"), sym("len"), 2]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("u<"), sym("q"), 10],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("set!"),
                                                                sym("digits"),
                                                                vec![sym("or"), vec![sym("+"), sym("q"), 48], vec![sym("shl"), sym("lo"), 8]]
                                                            ],
                                                            vec![sym("set!"), sym("len"), 3]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("set!"),
                                                                sym("digits"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i16"), sym("tbl"), sym("q"), 2, 0]],
                                                                    vec![sym("shl"), sym("lo"), 16]
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("len"), 4]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("neg"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("digits"), vec![sym("or"), vec![sym("shl"), sym("digits"), 8], 45]],
                                                vec![sym("set!"), sym("len"), vec![sym("+"), sym("len"), 1]]
                                            ]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("hp"), sym("i64"), vec![sym("hp-get")]],
                                                vec![sym("end"), sym("i64"), vec![sym("+"), sym("hp"), 24]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("or"),
                                                    vec![sym("u<"), sym("end"), sym("hp")],
                                                    vec![sym("u>"), sym("end"), vec![sym("hl-get")]]
                                                ],
                                                vec![sym("tailcall"), "rt_w1n_fmt_short_slow", sym("digits"), sym("len")]
                                            ],
                                            vec![sym("hp-set"), sym("end")],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("hp")]]],
                                                vec![sym("store"), sym("i64"), sym("p"), 0, 6160],
                                                vec![sym("store"), sym("i64"), sym("p"), 8, sym("len")],
                                                vec![sym("store"), sym("i64"), sym("p"), 16, sym("digits")],
                                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp"), 2]]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_fmt_short_slow",
                                    vec![vec![sym("digits"), sym("i64")], vec![sym("len"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("len")]]],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                                            16,
                                            sym("digits")
                                        ],
                                        vec![sym("ret"), sym("s")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_fmt_u64_long",
                                    vec![vec![sym("u"), sym("i64")], vec![sym("neg"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 32]],
                                            vec![
                                                sym("tbl_i"),
                                                sym("i64"),
                                                vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14]
                                            ],
                                            vec![sym("m10k"), sym("i64"), 3777893186295716171],
                                            vec![sym("wp"), sym("ptr"), vec![sym("ptr+"), sym("buf"), 24]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("u>="), sym("u"), 10000],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("q"), sym("i64"), vec![sym("shr"), vec![sym("umulh"), sym("u"), sym("m10k")], 11]],
                                                    vec![sym("r"), sym("i64"), vec![sym("-"), sym("u"), vec![sym("*"), sym("q"), 10000]]],
                                                    vec![sym("rhi"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("r"), 5243], 19]],
                                                    vec![sym("rlo"), sym("i64"), vec![sym("-"), sym("r"), vec![sym("*"), sym("rhi"), 100]]]
                                                ],
                                                vec![sym("set!"), sym("u"), sym("q")],
                                                vec![sym("set!"), sym("wp"), vec![sym("ptr+"), sym("wp"), -4]],
                                                vec![
                                                    sym("store"),
                                                    sym("i16"),
                                                    sym("wp"),
                                                    0,
                                                    vec![
                                                        sym("load"),
                                                        sym("i16"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("tbl_i"), vec![sym("shl"), sym("rhi"), 1]]],
                                                        0
                                                    ]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i16"),
                                                    sym("wp"),
                                                    2,
                                                    vec![
                                                        sym("load"),
                                                        sym("i16"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("tbl_i"), vec![sym("shl"), sym("rlo"), 1]]],
                                                        0
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u>="), sym("u"), 100],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("q"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("u"), 5243], 19]],
                                                    vec![sym("r"), sym("i64"), vec![sym("-"), sym("u"), vec![sym("*"), sym("q"), 100]]]
                                                ],
                                                vec![sym("set!"), sym("u"), sym("q")],
                                                vec![sym("set!"), sym("wp"), vec![sym("ptr+"), sym("wp"), -2]],
                                                vec![
                                                    sym("store"),
                                                    sym("i16"),
                                                    sym("wp"),
                                                    0,
                                                    vec![
                                                        sym("load"),
                                                        sym("i16"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("tbl_i"), vec![sym("shl"), sym("r"), 1]]],
                                                        0
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u>="), sym("u"), 10],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("wp"), vec![sym("ptr+"), sym("wp"), -2]],
                                                vec![
                                                    sym("store"),
                                                    sym("i16"),
                                                    sym("wp"),
                                                    0,
                                                    vec![
                                                        sym("load"),
                                                        sym("i16"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("tbl_i"), vec![sym("shl"), sym("u"), 1]]],
                                                        0
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("wp"), vec![sym("ptr+"), sym("wp"), -1]],
                                                vec![
                                                    sym("store"),
                                                    sym("i8"),
                                                    sym("wp"),
                                                    0,
                                                    vec![sym("trunc"), sym("i8"), vec![sym("+"), sym("u"), 48]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("neg"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("wp"), vec![sym("ptr+"), sym("wp"), -1]],
                                                vec![sym("store"), sym("i8"), sym("wp"), 0, vec![sym("trunc"), sym("i8"), 45]]
                                            ]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("src_i"), sym("i64"), vec![sym("ptr->i64"), sym("wp")]],
                                                vec![
                                                    sym("len"),
                                                    sym("i64"),
                                                    vec![sym("-"), vec![sym("+"), vec![sym("ptr->i64"), sym("buf")], 24], sym("src_i")]
                                                ],
                                                vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("len"), 24], -8]],
                                                vec![sym("hp0"), sym("i64"), vec![sym("hp-get")]],
                                                vec![sym("hlim"), sym("i64"), vec![sym("hl-get")]],
                                                vec![sym("hnxt"), sym("i64"), vec![sym("+"), sym("hp0"), sym("totb")]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("u>="), sym("hnxt"), sym("hp0")],
                                                    vec![sym("u<="), sym("hnxt"), sym("hlim")]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]]],
                                                    vec![sym("hp-set"), sym("hnxt")],
                                                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16]],
                                                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("len")],
                                                    vec![
                                                        sym("store"),
                                                        sym("i64"),
                                                        sym("pp"),
                                                        16,
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("src_i")], 0]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">"), sym("len"), 8],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            sym("pp"),
                                                            24,
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("src_i")], 8]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">"), sym("len"), 16],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            sym("pp"),
                                                            32,
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("src_i")], 16]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("store"),
                                                        sym("i8"),
                                                        sym("pp"),
                                                        vec![sym("+"), 16, sym("len")],
                                                        vec![sym("trunc"), sym("i8"), 0]
                                                    ],
                                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp0"), 2]]]
                                                ]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("len")]],
                                                    vec![
                                                        sym("dst"),
                                                        sym("ptr"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]]
                                                    ]
                                                ],
                                                vec![sym("memcpy"), sym("dst"), vec![sym("i64->ptr"), sym("src_i")], sym("len")],
                                                vec![sym("ret"), sym("out")]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_fmt_big",
                                    vec![vec![sym("n"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("obj"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("n")], 6]]
                                            ],
                                            vec![sym("sign"), sym("i64"), vec![sym("load"), sym("i64"), sym("obj"), 8]],
                                            vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), sym("obj"), 16]]
                                        ],
                                        vec![sym("if"), vec![sym("<="), sym("nl"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_zero_str"]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![
                                                sym("call-void"),
                                                "rt_w1n_sb_charge",
                                                vec![sym("+"), vec![sym("*"), sym("nl"), sym("nl")], vec![sym("+"), sym("nl"), 1]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<="), sym("nl"), 2],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![
                                                        sym("p"),
                                                        sym("ptr"),
                                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("n")], 6]]
                                                    ],
                                                    vec![
                                                        sym("lo"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 24]]
                                                    ],
                                                    vec![
                                                        sym("hi"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("nl"), 2],
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 28]],
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("u"), sym("i64"), vec![sym("or"), sym("lo"), vec![sym("shl"), sym("hi"), 32]]]
                                                ],
                                                vec![sym("if"), vec![sym("=="), sym("u"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_zero_str"]]],
                                                vec![
                                                    sym("tailcall"),
                                                    "rt_w1n_fmt_u64",
                                                    sym("u"),
                                                    vec![sym("select"), vec![sym("<"), sym("sign"), 0], 1, 0]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym(">"), sym("nl"), 32],
                                                vec![sym("<="), sym("nl"), 256],
                                                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("floor"), sym("i64"), vec![sym("tc-load"), sym("stack-limit")]],
                                                    vec![sym("fp"), sym("i64"), vec![sym("fp-get")]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("!="), sym("floor"), 0],
                                                        vec![sym("u>"), sym("fp"), sym("floor")],
                                                        vec![sym("u>"), vec![sym("-"), sym("fp"), sym("floor")], 8192]
                                                    ],
                                                    vec![sym("tailcall"), "rt_w1n_fmt_big_stack", sym("n"), sym("nl"), sym("sign")]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("maxd"), sym("i64"), vec![sym("+"), vec![sym("*"), sym("nl"), 10], 16]],
                                                vec![sym("digits"), sym("val"), vec![None]],
                                                vec![sym("use_stk"), sym("i64"), vec![sym("select"), vec![sym("<="), sym("nl"), 32], 1, 0]],
                                                vec![sym("work"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                                                vec![sym("buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 352]]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("use_stk"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("limbs"), sym("val"), vec![sym("call"), "rt_alloc_big", sym("nl"), 1]]],
                                                    vec![sym("set!"), sym("digits"), vec![sym("call"), "rt_str_alloc", sym("maxd")]],
                                                    vec![sym("set!"), sym("work"), vec![sym("+"), vec![sym("val->i64"), sym("limbs")], 18]],
                                                    vec![sym("set!"), sym("buf"), vec![sym("+"), vec![sym("val->i64"), sym("digits")], 14]]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("wp"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("call"),
                                                            "rt_w1n_fmt_big_digits",
                                                            sym("n"),
                                                            sym("nl"),
                                                            sym("sign"),
                                                            vec![sym("i64->ptr"), sym("work")],
                                                            vec![sym("i64->ptr"), sym("buf")],
                                                            sym("maxd")
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("if"), vec![sym("<"), sym("wp"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_zero_str"]]],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("out_len"), sym("i64"), vec![sym("-"), sym("maxd"), sym("wp")]],
                                                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("out_len")]],
                                                        vec![
                                                            sym("src"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), sym("use_stk"), 0],
                                                                sym("buf"),
                                                                vec![sym("+"), vec![sym("val->i64"), sym("digits")], 14]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("dst"),
                                                            sym("ptr"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 14]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("memcpy"),
                                                        sym("dst"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("src"), sym("wp")]],
                                                        sym("out_len")
                                                    ],
                                                    vec![sym("ret"), sym("out")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_fmt_big_stack",
                                    vec![vec![sym("n"), sym("val")], vec![sym("nl"), sym("i64")], vec![sym("sign"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("work"), sym("ptr"), vec![sym("alloca"), 1024]],
                                            vec![sym("buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 2576]]],
                                            vec![sym("cap"), sym("i64"), vec![sym("+"), vec![sym("*"), sym("nl"), 10], 16]],
                                            vec![
                                                sym("wp"),
                                                sym("i64"),
                                                vec![
                                                    sym("call"),
                                                    "rt_w1n_fmt_big_digits",
                                                    sym("n"),
                                                    sym("nl"),
                                                    sym("sign"),
                                                    sym("work"),
                                                    vec![sym("i64->ptr"), sym("buf")],
                                                    sym("cap")
                                                ]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("<"), sym("wp"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_zero_str"]]],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("len"), sym("i64"), vec![sym("-"), sym("cap"), sym("wp")]],
                                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("len")]]
                                            ],
                                            vec![
                                                sym("memcpy"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 14]],
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("buf"), sym("wp")]],
                                                sym("len")
                                            ],
                                            vec![sym("ret"), sym("out")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_fmt_big_digits",
                                    vec![
                                        vec![sym("n"), sym("val")],
                                        vec![sym("nl"), sym("i64")],
                                        vec![sym("sign"), sym("i64")],
                                        vec![sym("work"), sym("ptr")],
                                        vec![sym("digits"), sym("ptr")],
                                        vec![sym("maxd"), sym("i64")]
                                    ],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![
                                        sym("memcpy"),
                                        sym("work"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("n")], 18]],
                                        vec![sym("shl"), sym("nl"), 2]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("cur_n"), sym("i64"), sym("nl")],
                                            vec![sym("wp"), sym("i64"), sym("maxd")],
                                            vec![
                                                sym("tbl"),
                                                sym("ptr"),
                                                vec![
                                                    sym("i64->ptr"),
                                                    vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14]
                                                ]
                                            ],
                                            vec![sym("m1e9"), sym("i64"), 4835703278458517],
                                            vec![sym("m25"), sym("i64"), 2951479051793528259]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym(">"), sym("cur_n"), 0],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("!="),
                                                    vec![sym("loadx"), sym("i32"), sym("work"), vec![sym("-"), sym("cur_n"), 1], 4, 0],
                                                    0
                                                ],
                                                vec![sym("break")],
                                                vec![sym("set!"), sym("cur_n"), vec![sym("-"), sym("cur_n"), 1]]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("<="), sym("cur_n"), 0], vec![sym("ret"), -1]],
                                        vec![
                                            sym("while"),
                                            vec![sym(">"), sym("cur_n"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("rem"), sym("i64"), 0], vec![sym("di"), sym("i64"), sym("cur_n")]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym(">"), sym("di"), 0],
                                                    vec![sym("set!"), sym("di"), vec![sym("-"), sym("di"), 1]],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![
                                                                sym("cur"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("shl"), sym("rem"), 32],
                                                                    vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("work"), sym("di"), 4, 0]]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("q"),
                                                                sym("i64"),
                                                                vec![sym("shr"), vec![sym("umulh"), vec![sym("shr"), sym("cur"), 9], sym("m1e9")], 9]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("rem"), vec![sym("-"), sym("cur"), vec![sym("*"), sym("q"), 1000000000]]],
                                                        vec![
                                                            sym("storex"),
                                                            sym("i32"),
                                                            sym("work"),
                                                            sym("di"),
                                                            4,
                                                            0,
                                                            vec![sym("trunc"), sym("i32"), sym("q")]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym(">"), sym("cur_n"), 0],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("!="),
                                                            vec![sym("loadx"), sym("i32"), sym("work"), vec![sym("-"), sym("cur_n"), 1], 4, 0],
                                                            0
                                                        ],
                                                        vec![sym("break")],
                                                        vec![sym("set!"), sym("cur_n"), vec![sym("-"), sym("cur_n"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("cur_n"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("k"), sym("i64"), 0]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<"), sym("wp"), 9],
                                                            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), -1]]
                                                        ],
                                                        vec![
                                                            sym("while"),
                                                            vec![sym("<"), sym("k"), 4],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![
                                                                        sym("q"),
                                                                        sym("i64"),
                                                                        vec![sym("shr"), vec![sym("umulh"), vec![sym("shr"), sym("rem"), 2], sym("m25")], 2]
                                                                    ],
                                                                    vec![sym("r"), sym("i64"), vec![sym("-"), sym("rem"), vec![sym("*"), sym("q"), 100]]]
                                                                ],
                                                                vec![sym("set!"), sym("rem"), sym("q")],
                                                                vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), 2]],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i16"),
                                                                    sym("digits"),
                                                                    sym("wp"),
                                                                    vec![sym("loadx"), sym("i16"), sym("tbl"), sym("r"), 2, 0]
                                                                ],
                                                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), 1]],
                                                        vec![
                                                            sym("store"),
                                                            sym("i8"),
                                                            sym("digits"),
                                                            sym("wp"),
                                                            vec![sym("trunc"), sym("i8"), vec![sym("+"), sym("rem"), 48]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("while"),
                                                            vec![sym("u>="), sym("rem"), 100],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("<"), sym("wp"), 2],
                                                                vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), -1]]
                                                            ],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![
                                                                        sym("q"),
                                                                        sym("i64"),
                                                                        vec![sym("shr"), vec![sym("umulh"), vec![sym("shr"), sym("rem"), 2], sym("m25")], 2]
                                                                    ],
                                                                    vec![sym("r"), sym("i64"), vec![sym("-"), sym("rem"), vec![sym("*"), sym("q"), 100]]]
                                                                ],
                                                                vec![sym("set!"), sym("rem"), sym("q")],
                                                                vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), 2]],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i16"),
                                                                    sym("digits"),
                                                                    sym("wp"),
                                                                    vec![sym("loadx"), sym("i16"), sym("tbl"), sym("r"), 2, 0]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("u>="), sym("rem"), 10],
                                                            vec![
                                                                sym("progn"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("<"), sym("wp"), 2],
                                                                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), -1]]
                                                                ],
                                                                vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), 2]],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i16"),
                                                                    sym("digits"),
                                                                    sym("wp"),
                                                                    vec![sym("loadx"), sym("i16"), sym("tbl"), sym("rem"), 2, 0]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym(">"), sym("rem"), 0],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("<="), sym("wp"), 0],
                                                                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), -1]]
                                                                    ],
                                                                    vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), 1]],
                                                                    vec![
                                                                        sym("store"),
                                                                        sym("i8"),
                                                                        sym("digits"),
                                                                        sym("wp"),
                                                                        vec![sym("trunc"), sym("i8"), vec![sym("+"), sym("rem"), 48]]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("sign"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<="), sym("wp"), 0],
                                                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), -1]]
                                                ],
                                                vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), 1]],
                                                vec![sym("store"), sym("i8"), sym("digits"), sym("wp"), vec![sym("trunc"), sym("i8"), 45]]
                                            ]
                                        ],
                                        vec![sym("ret"), sym("wp")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_cstr_to_num",
                                    vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                        vec![sym("call-void"), "rt_w1n_s2n_ws_fuel", sym("buf"), sym("n")]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("fast"), sym("i64"), vec![sym("call"), "rt_w1n_parse_fixnum_fast", sym("buf"), sym("n")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("fast"), 7], 0],
                                            vec![sym("ret"), vec![sym("i64->val"), sym("fast")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("n"), 67108864],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("i"), sym("i64"), vec![sym("shr"), sym("fast"), 2]],
                                                vec![sym("neg"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("fast"), 1], 1]],
                                                vec![
                                                    sym("saw_sign"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("neg"), 0],
                                                        1,
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym(">"), sym("i"), 0],
                                                                vec![
                                                                    sym("=="),
                                                                    vec![
                                                                        sym("zext"),
                                                                        sym("i64"),
                                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], vec![sym("-"), sym("i"), 1]]
                                                                    ],
                                                                    43
                                                                ]
                                                            ],
                                                            1,
                                                            0
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("start"), sym("i64"), vec![sym("-"), sym("i"), sym("saw_sign")]],
                                                vec![sym("sublen"), sym("i64"), vec![sym("-"), sym("n"), sym("start")]],
                                                vec![sym("tmp"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("sublen")]]
                                            ],
                                            vec![
                                                sym("memcpy"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("tmp")], 2], 16]],
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("buf"), sym("start")]],
                                                sym("sublen")
                                            ],
                                            vec![sym("tailcall"), "rt_b_string_to_number", sym("tmp")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_string_to_number",
                                    vec![vec![sym("s"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![
                                                sym("call-void"),
                                                "rt_w1n_s2n_ws_fuel",
                                                vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                                            ]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("os0"), sym("i64"), vec![sym("-"), sym("ws"), 2]],
                                                vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os0")], 8]],
                                                vec![
                                                    sym("fast"),
                                                    sym("i64"),
                                                    vec![sym("call"), "rt_w1n_parse_fixnum_fast", vec![sym("+"), sym("os0"), 16], sym("slen")]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("and"), sym("fast"), 7], 0],
                                                vec![sym("ret"), vec![sym("i64->val"), sym("fast")]]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("i"), sym("i64"), vec![sym("shr"), sym("fast"), 2]],
                                                    vec![sym("neg"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("fast"), 1], 1]],
                                                    vec![sym("rem"), sym("i64"), vec![sym("-"), sym("slen"), sym("i")]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("rem"), 67108864],
                                                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym(">"), sym("rem"), 18],
                                                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("os0"), 16]]],
                                                            vec![sym("e"), sym("i64"), sym("i")]
                                                        ],
                                                        vec![
                                                            sym("while"),
                                                            vec![sym("<="), vec![sym("+"), sym("e"), 8], sym("slen")],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("v0"),
                                                                        sym("i64"),
                                                                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("e")], 3472328296227680304]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("!="),
                                                                        vec![
                                                                            sym("and"),
                                                                            vec![sym("or"), sym("v0"), vec![sym("+"), sym("v0"), 434041037028460038]],
                                                                            -1085102592571150096
                                                                        ],
                                                                        0
                                                                    ],
                                                                    vec![sym("break")]
                                                                ],
                                                                vec![sym("set!"), sym("e"), vec![sym("+"), sym("e"), 8]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("while"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("<"), sym("e"), sym("slen")],
                                                                vec![
                                                                    sym("u<="),
                                                                    vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("e")]], 48],
                                                                    9
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("e"), vec![sym("+"), sym("e"), 1]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym(">"), vec![sym("-"), sym("e"), sym("i")], 18],
                                                            vec![sym("tailcall"), "rt_w1n_s2n_big", sym("s"), sym("i"), sym("e"), sym("neg")]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("acc"), sym("val"), vec![sym("i64->val"), 0]]],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("<"), sym("i"), sym("slen")],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                                            vec![sym("call-void"), "rt_w1n_sb_charge", 2]
                                                        ],
                                                        vec![
                                                            sym("let*"),
                                                            vec![
                                                                vec![
                                                                    sym("sp"),
                                                                    sym("ptr"),
                                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]]
                                                                ],
                                                                vec![sym("start"), sym("i64"), sym("i")],
                                                                vec![
                                                                    sym("end"),
                                                                    sym("i64"),
                                                                    vec![
                                                                        sym("select"),
                                                                        vec![sym("<"), vec![sym("-"), sym("slen"), sym("i")], 18],
                                                                        sym("slen"),
                                                                        vec![sym("+"), sym("i"), 18]
                                                                    ]
                                                                ],
                                                                vec![sym("chunk"), sym("i64"), 0]
                                                            ],
                                                            vec![
                                                                sym("while"),
                                                                vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("end")],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![
                                                                        vec![
                                                                            sym("v0"),
                                                                            sym("i64"),
                                                                            vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![
                                                                            sym("!="),
                                                                            vec![
                                                                                sym("and"),
                                                                                vec![sym("or"), sym("v0"), vec![sym("+"), sym("v0"), 434041037028460038]],
                                                                                -1085102592571150096
                                                                            ],
                                                                            0
                                                                        ],
                                                                        vec![sym("break")]
                                                                    ],
                                                                    vec![
                                                                        sym("let*"),
                                                                        vec![
                                                                            vec![
                                                                                sym("v1"),
                                                                                sym("i64"),
                                                                                vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                            ],
                                                                            vec![
                                                                                sym("v2"),
                                                                                sym("i64"),
                                                                                vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                            ],
                                                                            vec![sym("d8"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("v2"), 42949672960001], 32]]
                                                                        ],
                                                                        vec![sym("set!"), sym("chunk"), vec![sym("+"), vec![sym("*"), sym("chunk"), 100000000], sym("d8")]],
                                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("while"),
                                                                vec![sym("<"), sym("i"), sym("end")],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![
                                                                        vec![
                                                                            sym("d"),
                                                                            sym("i64"),
                                                                            vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                        ]
                                                                    ],
                                                                    vec![sym("if"), vec![sym("u>"), sym("d"), 9], vec![sym("break")]],
                                                                    vec![sym("set!"), sym("chunk"), vec![sym("+"), vec![sym("*"), sym("chunk"), 10], sym("d")]],
                                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                                ]
                                                            ],
                                                            vec![sym("if"), vec![sym("=="), sym("i"), sym("start")], vec![sym("break")]],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), vec![sym("val->i64"), sym("acc")], 0],
                                                                vec![sym("set!"), sym("acc"), vec![sym("i64->val"), vec![sym("shl"), sym("chunk"), 3]]],
                                                                vec![
                                                                    sym("let*"),
                                                                    vec![
                                                                        vec![sym("k"), sym("i64"), vec![sym("-"), sym("i"), sym("start")]],
                                                                        vec![
                                                                            sym("pow10"),
                                                                            sym("ptr"),
                                                                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_pow10_u64"]]]
                                                                        ],
                                                                        vec![sym("power"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("pow10"), sym("k"), 8, 0]],
                                                                        vec![
                                                                            sym("scaled"),
                                                                            sym("val"),
                                                                            vec![sym("call"), "rt_mul2", sym("acc"), vec![sym("i64->val"), vec![sym("shl"), sym("power"), 3]]]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("!="), sym("chunk"), 0],
                                                                        vec![
                                                                            sym("set!"),
                                                                            sym("acc"),
                                                                            vec![
                                                                                sym("call"),
                                                                                "rt_add2",
                                                                                sym("scaled"),
                                                                                vec![sym("i64->val"), vec![sym("shl"), sym("chunk"), 3]]
                                                                            ]
                                                                        ],
                                                                        vec![sym("set!"), sym("acc"), sym("scaled")]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![sym("if"), vec![sym("<"), sym("i"), sym("end")], vec![sym("break")]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("neg"), 0],
                                                            vec![sym("!="), vec![sym("val->i64"), sym("acc")], 0]
                                                        ],
                                                        vec![sym("tailcall"), "rt_neg", sym("acc")],
                                                        vec![sym("ret"), sym("acc")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_s2n_big",
                                    vec![
                                        vec![sym("s"), sym("val")],
                                        vec![sym("i0"), sym("i64")],
                                        vec![sym("e"), sym("i64")],
                                        vec![sym("neg"), sym("i64")]
                                    ],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("d"), sym("i64"), vec![sym("-"), sym("e"), sym("i0")]],
                                            vec![sym("np"), sym("i64"), vec![sym("+"), vec![sym("shr"), vec![sym("*"), sym("d"), 1701], 15], 3]],
                                            vec![
                                                sym("out"),
                                                sym("val"),
                                                vec![
                                                    sym("call"),
                                                    "rt_alloc_big",
                                                    vec![sym("shl"), sym("np"), 1],
                                                    vec![sym("select"), vec![sym("!="), sym("neg"), 0], -1, 1]
                                                ]
                                            ],
                                            vec![
                                                sym("pow10"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_pow10_u64"]]]
                                            ],
                                            vec![sym("cur_p"), sym("i64"), 0],
                                            vec![sym("i"), sym("i64"), sym("i0")],
                                            vec![
                                                sym("k"),
                                                sym("i64"),
                                                vec![sym("-"), sym("d"), vec![sym("*"), 18, vec![sym("udiv"), vec![sym("-"), sym("d"), 1], 18]]]
                                            ]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("i"), sym("e")],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![
                                                        sym("sp"),
                                                        sym("ptr"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]]
                                                    ],
                                                    vec![
                                                        sym("lp"),
                                                        sym("ptr"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 18]]
                                                    ],
                                                    vec![sym("cend"), sym("i64"), vec![sym("+"), sym("i"), sym("k")]],
                                                    vec![sym("chunk"), sym("i64"), 0]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("cend")],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![
                                                                sym("v0"),
                                                                sym("i64"),
                                                                vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304]
                                                            ],
                                                            vec![
                                                                sym("v1"),
                                                                sym("i64"),
                                                                vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                            ],
                                                            vec![
                                                                sym("v2"),
                                                                sym("i64"),
                                                                vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("set!"),
                                                            sym("chunk"),
                                                            vec![
                                                                sym("+"),
                                                                vec![sym("*"), sym("chunk"), 100000000],
                                                                vec![sym("shr"), vec![sym("*"), sym("v2"), 42949672960001], 32]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<"), sym("i"), sym("cend")],
                                                    vec![
                                                        sym("set!"),
                                                        sym("chunk"),
                                                        vec![
                                                            sym("+"),
                                                            vec![sym("*"), sym("chunk"), 10],
                                                            vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("m"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("pow10"), sym("k"), 8, 0]],
                                                        vec![sym("j"), sym("i64"), 0],
                                                        vec![sym("carry"), sym("i64"), sym("chunk")]
                                                    ],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("u<"), sym("j"), sym("cur_p")],
                                                        vec![
                                                            sym("let*"),
                                                            vec![
                                                                vec![sym("x"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("lp"), sym("j"), 8, 0]],
                                                                vec![sym("pl"), sym("i64"), vec![sym("*"), sym("x"), sym("m")]],
                                                                vec![sym("ph"), sym("i64"), vec![sym("umulh"), sym("x"), sym("m")]],
                                                                vec![true, sym("i64"), vec![sym("+"), sym("pl"), sym("carry")]]
                                                            ],
                                                            vec![sym("storex"), sym("i64"), sym("lp"), sym("j"), 8, 0, true],
                                                            vec![
                                                                sym("set!"),
                                                                sym("carry"),
                                                                vec![sym("+"), sym("ph"), vec![sym("select"), vec![sym("u<"), true, sym("pl")], 1, 0]]
                                                            ],
                                                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("carry"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("storex"), sym("i64"), sym("lp"), sym("cur_p"), 8, 0, sym("carry")],
                                                            vec![sym("set!"), sym("cur_p"), vec![sym("+"), sym("cur_p"), 1]]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("k"), 18]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_int",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                                            vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("=="), sym("tg"), 0], vec![sym("=="), sym("tg"), 6]],
                                            vec![sym("ret"), sym("x")]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 2],
                                            vec![sym("tailcall"), "rt_b_string_to_number", sym("x")]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 5],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("hdr"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), vec![sym("and"), sym("hdr"), 248], 216],
                                                    vec![sym("tailcall"), "rt_b_f64_to_int", sym("x")]
                                                ]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_err_expects", vec![sym("data"), "rt_d_ef_int"], sym("w")],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_f64_unbox",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("f64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                                            vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 0],
                                            vec![sym("ret"), vec![sym("i64->f64"), vec![sym("sar"), sym("w"), 3]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 5],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("=="),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                                        248
                                                    ],
                                                    216
                                                ],
                                                vec![
                                                    sym("ret"),
                                                    vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                                                ]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_w1n_f64_unbox_slow", sym("x")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_f64_unbox_slow",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("f64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("w"), 7], 6],
                                            vec![
                                                sym("progn"),
                                                vec![sym("call-void"), "rt_err_not_num"],
                                                vec![sym("ret"), vec![sym("bits->f64"), 0]]
                                            ]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 6]],
                                                vec![sym("sign"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]],
                                                vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]],
                                                vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 24]]]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym(">"), sym("nl"), 0],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("!="),
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i32"), sym("lp"), vec![sym("*"), vec![sym("-"), sym("nl"), 1], 4]]
                                                        ],
                                                        0
                                                    ],
                                                    vec![sym("break")],
                                                    vec![sym("set!"), sym("nl"), vec![sym("-"), sym("nl"), 1]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), sym("nl"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("zbits"),
                                                            sym("i64"),
                                                            vec![sym("if"), vec![sym("<"), sym("sign"), 0], -9223372036854775808, 0]
                                                        ]
                                                    ],
                                                    vec![sym("ret"), vec![sym("bits->f64"), sym("zbits")]]
                                                ]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("top_idx"), sym("i64"), vec![sym("-"), sym("nl"), 1]],
                                                    vec![
                                                        sym("l0"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i32"), sym("lp"), vec![sym("*"), sym("top_idx"), 4]]
                                                        ]
                                                    ],
                                                    vec![sym("hi64"), sym("i64"), vec![sym("shl"), sym("l0"), 32]],
                                                    vec![sym("lo32"), sym("i64"), 0],
                                                    vec![sym("sticky"), sym("i64"), 0]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">="), sym("top_idx"), 1],
                                                    vec![
                                                        sym("set!"),
                                                        sym("hi64"),
                                                        vec![
                                                            sym("or"),
                                                            sym("hi64"),
                                                            vec![
                                                                sym("zext"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i32"), sym("lp"), vec![sym("*"), vec![sym("-"), sym("top_idx"), 1], 4]]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">="), sym("top_idx"), 2],
                                                    vec![
                                                        sym("set!"),
                                                        sym("lo32"),
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i32"), sym("lp"), vec![sym("*"), vec![sym("-"), sym("top_idx"), 2], 4]]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("si"), sym("i64"), vec![sym("-"), sym("top_idx"), 2]]],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym(">"), sym("si"), 0],
                                                        vec![sym("set!"), sym("si"), vec![sym("-"), sym("si"), 1]],
                                                        vec![
                                                            sym("set!"),
                                                            sym("sticky"),
                                                            vec![
                                                                sym("or"),
                                                                sym("sticky"),
                                                                vec![
                                                                    sym("zext"),
                                                                    sym("i64"),
                                                                    vec![sym("load"), sym("i32"), sym("lp"), vec![sym("*"), sym("si"), 4]]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("lz"), sym("i64"), vec![sym("clz"), sym("hi64")]],
                                                        vec![
                                                            sym("norm64"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym(">"), sym("lz"), 0],
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("shl"), sym("hi64"), sym("lz")],
                                                                    vec![sym("shr"), sym("lo32"), vec![sym("-"), 32, sym("lz")]]
                                                                ],
                                                                sym("hi64")
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("rem_lo32"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym(">"), sym("lz"), 0],
                                                                vec![sym("and"), vec![sym("shl"), sym("lo32"), sym("lz")], 4294967295],
                                                                sym("lo32")
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("exp"),
                                                            sym("i64"),
                                                            vec![sym("-"), vec![sym("+"), vec![sym("shl"), sym("top_idx"), 5], 31], sym("lz")]
                                                        ],
                                                        vec![sym("mant"), sym("i64"), vec![sym("shr"), sym("norm64"), 11]],
                                                        vec![sym("rem11"), sym("i64"), vec![sym("and"), sym("norm64"), 2047]],
                                                        vec![sym("rnd"), sym("i64"), vec![sym("shr"), sym("rem11"), 10]],
                                                        vec![
                                                            sym("stk"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("or"),
                                                                vec![sym("and"), sym("rem11"), 1023],
                                                                vec![sym("or"), sym("rem_lo32"), sym("sticky")]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("rnd"), 0],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("or"),
                                                                vec![sym("!="), sym("stk"), 0],
                                                                vec![sym("!="), vec![sym("and"), sym("mant"), 1], 0]
                                                            ],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("set!"), sym("mant"), vec![sym("+"), sym("mant"), 1]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("!="), vec![sym("shr"), sym("mant"), 53], 0],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![sym("set!"), sym("mant"), vec![sym("shr"), sym("mant"), 1]],
                                                                        vec![sym("set!"), sym("exp"), vec![sym("+"), sym("exp"), 1]]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("bexp"), sym("i64"), vec![sym("+"), sym("exp"), 1023]],
                                                            vec![
                                                                sym("fbits"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym(">="), sym("bexp"), 2047],
                                                                    9218868437227405312,
                                                                    vec![sym("or"), vec![sym("shl"), sym("bexp"), 52], vec![sym("and"), sym("mant"), 4503599627370495]]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<"), sym("sign"), 0],
                                                            vec![sym("set!"), sym("fbits"), vec![sym("xor"), sym("fbits"), -9223372036854775808]]
                                                        ],
                                                        vec![sym("ret"), vec![sym("bits->f64"), sym("fbits")]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_f64p",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                                        vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 5], vec![sym("ret"), vec![None]]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("=="),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                                    248
                                                ],
                                                216
                                            ],
                                            vec![sym("ret"), vec![sym("true")]],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_f64_sqrt",
                                    vec![vec![sym("a"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("fa"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("a")]]],
                                        vec![sym("tailcall"), "rt_f64_box", vec![sym("fsqrt"), sym("fa")]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_f64_to_int",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("f"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("x")]],
                                            vec![sym("bits"), sym("i64"), vec![sym("f64->bits"), sym("f")]],
                                            vec![sym("abs_bits"), sym("i64"), vec![sym("and"), sym("bits"), 9223372036854775807]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u>="), sym("abs_bits"), 4890909195324358656],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("bits"), -4332462841530417152],
                                                    vec![sym("tailcall"), "rt_i64_to_val", -9223372036854775808]
                                                ],
                                                vec![sym("call-void"), "rt_err_f64_int"],
                                                vec![sym("ret"), vec![None]]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_i64_to_val", vec![sym("f64->i64"), sym("f")]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_f64_pow10",
                                    vec![vec![sym("e"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("f64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<="), sym("e"), 22],
                                        vec![
                                            sym("ret"),
                                            vec![
                                                sym("loadx"),
                                                sym("f64"),
                                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_f64_pow10"]]],
                                                sym("e"),
                                                8,
                                                0
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("res"), sym("f64"), vec![sym("bits->f64"), 4607182418800017408]],
                                            vec![sym("cur"), sym("f64"), vec![sym("bits->f64"), 4621819117588971520]],
                                            vec![sym("n"), sym("i64"), sym("e")]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym(">"), sym("n"), 0],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("and"), sym("n"), 1], 0],
                                                vec![sym("set!"), sym("res"), vec![sym("fmul"), sym("res"), sym("cur")]]
                                            ],
                                            vec![sym("set!"), sym("n"), vec![sym("shr"), sym("n"), 1]],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("n"), 0],
                                                vec![sym("set!"), sym("cur"), vec![sym("fmul"), sym("cur"), sym("cur")]]
                                            ]
                                        ],
                                        vec![sym("ret"), sym("res")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_f64",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                                            vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 0],
                                            vec![sym("tailcall"), "rt_f64_box", vec![sym("i64->f64"), vec![sym("sar"), sym("w"), 3]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 5],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("!="),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                                            248
                                                        ],
                                                        216
                                                    ],
                                                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                                ],
                                                vec![sym("ret"), sym("x")]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 6],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("f"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("x")]]],
                                                vec![sym("tailcall"), "rt_f64_box", sym("f")]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("=="), sym("tg"), 2], vec![sym("tailcall"), "rt_f64_parse_str", sym("x")]],
                                        vec![sym("call-void"), "rt_err_not_num"],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_ryu_ent_mv",
                                    vec![vec![sym("q"), sym("i64")], vec![sym("is_inv"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("i64"), sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("q"), 64],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("base"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("is_inv"), 0],
                                                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w1n_ryu_hot_pos"]],
                                                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w1n_ryu_hot_inv"]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("p"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("base"), vec![sym("shl"), sym("q"), 4]]]
                                                ]
                                            ],
                                            vec![
                                                sym("ret"),
                                                vec![sym("load"), sym("i64"), sym("p"), 0],
                                                vec![sym("load"), sym("i64"), sym("p"), 8]
                                            ]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_w1n_ryu_ent_cold", sym("q"), sym("is_inv")]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_ryu_ent_cold",
                                    vec![vec![sym("q"), sym("i64")], vec![sym("is_inv"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("i64"), sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("rem"), sym("i64"), 0],
                                            vec![sym("blo"), sym("i64"), 0],
                                            vec![sym("bhi"), sym("i64"), 0],
                                            vec![sym("delta"), sym("i64"), 0],
                                            vec![sym("corr"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("is_inv"), 0],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("bsp_a"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_bsp"]]],
                                                    vec![sym("bsp_p"), sym("ptr"), vec![sym("i64->ptr"), sym("bsp_a")]],
                                                    vec![sym("bi"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("q"), 2521], 16]],
                                                    vec![sym("bq"), sym("i64"), vec![sym("*"), sym("bi"), 26]]
                                                ],
                                                vec![sym("set!"), sym("rem"), vec![sym("-"), sym("q"), sym("bq")]],
                                                vec![
                                                    sym("set!"),
                                                    sym("blo"),
                                                    vec![sym("load"), sym("i64"), sym("bsp_p"), vec![sym("*"), sym("bi"), 16]]
                                                ],
                                                vec![
                                                    sym("set!"),
                                                    sym("bhi"),
                                                    vec![sym("load"), sym("i64"), sym("bsp_p"), vec![sym("+"), vec![sym("*"), sym("bi"), 16], 8]]
                                                ],
                                                vec![sym("if"), vec![sym("=="), sym("rem"), 0], vec![sym("ret"), sym("blo"), sym("bhi")]],
                                                vec![
                                                    sym("set!"),
                                                    sym("delta"),
                                                    vec![
                                                        sym("-"),
                                                        vec![sym("shr"), vec![sym("*"), sym("q"), 1217359], 19],
                                                        vec![sym("shr"), vec![sym("*"), sym("bq"), 1217359], 19]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("csp_a"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_csp"]]],
                                                        vec![
                                                            sym("cw"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("load"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), sym("csp_a")],
                                                                vec![sym("*"), vec![sym("shr"), sym("q"), 5], 8]
                                                            ]
                                                        ],
                                                        vec![sym("sh"), sym("i64"), vec![sym("shl"), vec![sym("and"), sym("q"), 31], 1]]
                                                    ],
                                                    vec![sym("set!"), sym("corr"), vec![sym("and"), vec![sym("shr"), sym("cw"), sym("sh")], 3]]
                                                ]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("binv_a"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_binv"]]],
                                                    vec![sym("binv_p"), sym("ptr"), vec![sym("i64->ptr"), sym("binv_a")]],
                                                    vec![
                                                        sym("bi"),
                                                        sym("i64"),
                                                        vec![sym("shr"), vec![sym("*"), vec![sym("+"), sym("q"), 25], 2521], 16]
                                                    ],
                                                    vec![sym("bq"), sym("i64"), vec![sym("*"), sym("bi"), 26]]
                                                ],
                                                vec![sym("set!"), sym("rem"), vec![sym("-"), sym("bq"), sym("q")]],
                                                vec![
                                                    sym("set!"),
                                                    sym("blo"),
                                                    vec![sym("load"), sym("i64"), sym("binv_p"), vec![sym("*"), sym("bi"), 16]]
                                                ],
                                                vec![
                                                    sym("set!"),
                                                    sym("bhi"),
                                                    vec![sym("load"), sym("i64"), sym("binv_p"), vec![sym("+"), vec![sym("*"), sym("bi"), 16], 8]]
                                                ],
                                                vec![sym("if"), vec![sym("=="), sym("rem"), 0], vec![sym("ret"), sym("blo"), sym("bhi")]],
                                                vec![
                                                    sym("set!"),
                                                    sym("delta"),
                                                    vec![
                                                        sym("-"),
                                                        vec![sym("shr"), vec![sym("*"), sym("bq"), 1217359], 19],
                                                        vec![sym("shr"), vec![sym("*"), sym("q"), 1217359], 19]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("blo"), 0],
                                                    vec![sym("set!"), sym("bhi"), vec![sym("-"), sym("bhi"), 1]]
                                                ],
                                                vec![sym("set!"), sym("blo"), vec![sym("-"), sym("blo"), 1]],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("cinv_a"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_cinv"]]],
                                                        vec![
                                                            sym("cw"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("load"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), sym("cinv_a")],
                                                                vec![sym("*"), vec![sym("shr"), sym("q"), 5], 8]
                                                            ]
                                                        ],
                                                        vec![sym("sh"), sym("i64"), vec![sym("shl"), vec![sym("and"), sym("q"), 31], 1]]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("corr"),
                                                        vec![sym("+"), vec![sym("and"), vec![sym("shr"), sym("cw"), sym("sh")], 3], 1]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("p5_p"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_p5"]]]
                                                ],
                                                vec![sym("p5"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("p5_p"), sym("rem"), 8, 0]],
                                                vec![sym("p0_lo"), sym("i64"), vec![sym("*"), sym("blo"), sym("p5")]],
                                                vec![sym("p0_hi"), sym("i64"), vec![sym("umulh"), sym("blo"), sym("p5")]],
                                                vec![sym("p1_lo"), sym("i64"), vec![sym("*"), sym("bhi"), sym("p5")]],
                                                vec![sym("p1_hi"), sym("i64"), vec![sym("umulh"), sym("bhi"), sym("p5")]],
                                                vec![sym("mid"), sym("i64"), vec![sym("+"), sym("p0_hi"), sym("p1_lo")]],
                                                vec![sym("carry"), sym("i64"), vec![sym("if"), vec![sym("u<"), sym("mid"), sym("p0_hi")], 1, 0]],
                                                vec![sym("top"), sym("i64"), vec![sym("+"), sym("p1_hi"), sym("carry")]],
                                                vec![sym("sh_inv"), sym("i64"), vec![sym("-"), 64, sym("delta")]],
                                                vec![
                                                    sym("r_lo"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("shr"), sym("p0_lo"), sym("delta")],
                                                        vec![sym("shl"), sym("mid"), sym("sh_inv")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("r_hi"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("shr"), sym("mid"), sym("delta")],
                                                        vec![sym("shl"), sym("top"), sym("sh_inv")]
                                                    ]
                                                ],
                                                vec![sym("f_lo"), sym("i64"), vec![sym("+"), sym("r_lo"), sym("corr")]],
                                                vec![
                                                    sym("f_hi"),
                                                    sym("i64"),
                                                    vec![sym("+"), sym("r_hi"), vec![sym("if"), vec![sym("u<"), sym("f_lo"), sym("r_lo")], 1, 0]]
                                                ]
                                            ],
                                            vec![sym("ret"), sym("f_lo"), sym("f_hi")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_ryu_shorten",
                                    vec![
                                        vec![sym("vr_in"), sym("i64")],
                                        vec![sym("vp_in"), sym("i64")],
                                        vec![sym("vm_in"), sym("i64")],
                                        vec![sym("jf_in"), sym("i64")],
                                        vec![sym("buf"), sym("ptr")]
                                    ],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("jf_in"), 3072], 0],
                                        vec![
                                            sym("tailcall"),
                                            "rt_ryu_shorten_slow",
                                            sym("vr_in"),
                                            sym("vp_in"),
                                            sym("vm_in"),
                                            sym("jf_in"),
                                            sym("buf")
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("vr"), sym("i64"), sym("vr_in")],
                                            vec![sym("vp"), sym("i64"), sym("vp_in")],
                                            vec![sym("vm"), sym("i64"), sym("vm_in")],
                                            vec![sym("jf"), sym("i64"), sym("jf_in")],
                                            vec![sym("round_up"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("=="), 1, 1],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("qvp"),
                                                        sym("i64"),
                                                        vec![sym("shr"), vec![sym("umulh"), sym("vp"), -3689348814741910323], 3]
                                                    ],
                                                    vec![
                                                        sym("qvm"),
                                                        sym("i64"),
                                                        vec![sym("shr"), vec![sym("umulh"), sym("vm"), -3689348814741910323], 3]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<="), sym("qvp"), sym("qvm")],
                                                    vec![
                                                        sym("tailcall"),
                                                        "rt_ryu_emit_digits",
                                                        vec![
                                                            sym("+"),
                                                            sym("vr"),
                                                            vec![sym("select"), vec![sym("=="), sym("vr"), sym("vm")], 1, sym("round_up")]
                                                        ],
                                                        vec![sym("sar"), sym("jf"), 16],
                                                        vec![sym("and"), vec![sym("shr"), sym("jf"), 8], 1],
                                                        sym("buf")
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), vec![sym("-"), sym("jf"), sym("jf_in")], 131072],
                                                    vec![
                                                        sym("tailcall"),
                                                        "rt_w1n_ryu_shorten_long",
                                                        sym("vr"),
                                                        sym("vp"),
                                                        sym("vm"),
                                                        sym("jf"),
                                                        sym("buf")
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("qvr"),
                                                            sym("i64"),
                                                            vec![sym("shr"), vec![sym("umulh"), sym("vr"), -3689348814741910323], 3]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("round_up"),
                                                        vec![
                                                            sym("select"),
                                                            vec![sym("u>="), vec![sym("-"), sym("vr"), vec![sym("*"), sym("qvr"), 10]], 5],
                                                            1,
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("vr"), sym("qvr")],
                                                    vec![sym("set!"), sym("vp"), sym("qvp")],
                                                    vec![sym("set!"), sym("vm"), sym("qvm")],
                                                    vec![sym("set!"), sym("jf"), vec![sym("+"), sym("jf"), 65536]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("ret"), 0]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_ryu_shorten_long",
                                    vec![
                                        vec![sym("vr_in"), sym("i64")],
                                        vec![sym("vp_in"), sym("i64")],
                                        vec![sym("vm_in"), sym("i64")],
                                        vec![sym("jf_in"), sym("i64")],
                                        vec![sym("buf"), sym("ptr")]
                                    ],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("vr"), sym("i64"), sym("vr_in")],
                                            vec![sym("vp"), sym("i64"), sym("vp_in")],
                                            vec![sym("vm"), sym("i64"), sym("vm_in")],
                                            vec![sym("jf"), sym("i64"), sym("jf_in")],
                                            vec![sym("round_up"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("=="), 1, 1],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("qvp"),
                                                        sym("i64"),
                                                        vec![sym("shr"), vec![sym("umulh"), sym("vp"), -6067343680855748867], 26]
                                                    ],
                                                    vec![
                                                        sym("qvm"),
                                                        sym("i64"),
                                                        vec![sym("shr"), vec![sym("umulh"), sym("vm"), -6067343680855748867], 26]
                                                    ]
                                                ],
                                                vec![sym("if"), vec![sym("u<="), sym("qvp"), sym("qvm")], vec![sym("break")]],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("qvr"),
                                                            sym("i64"),
                                                            vec![sym("shr"), vec![sym("umulh"), sym("vr"), -6067343680855748867], 26]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("round_up"),
                                                        vec![
                                                            sym("select"),
                                                            vec![sym("u>="), vec![sym("-"), sym("vr"), vec![sym("*"), sym("qvr"), 100000000]], 50000000],
                                                            1,
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("vr"), sym("qvr")],
                                                    vec![sym("set!"), sym("vp"), sym("qvp")],
                                                    vec![sym("set!"), sym("vm"), sym("qvm")],
                                                    vec![sym("set!"), sym("jf"), vec![sym("+"), sym("jf"), 524288]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("qvp"),
                                                    sym("i64"),
                                                    vec![sym("shr"), vec![sym("umulh"), sym("vp"), 3777893186295716171], 11]
                                                ],
                                                vec![
                                                    sym("qvm"),
                                                    sym("i64"),
                                                    vec![sym("shr"), vec![sym("umulh"), sym("vm"), 3777893186295716171], 11]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u>"), sym("qvp"), sym("qvm")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("qvr"),
                                                            sym("i64"),
                                                            vec![sym("shr"), vec![sym("umulh"), sym("vr"), 3777893186295716171], 11]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("round_up"),
                                                        vec![
                                                            sym("select"),
                                                            vec![sym("u>="), vec![sym("-"), sym("vr"), vec![sym("*"), sym("qvr"), 10000]], 5000],
                                                            1,
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("vr"), sym("qvr")],
                                                    vec![sym("set!"), sym("vp"), sym("qvp")],
                                                    vec![sym("set!"), sym("vm"), sym("qvm")],
                                                    vec![sym("set!"), sym("jf"), vec![sym("+"), sym("jf"), 262144]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("qvp"),
                                                    sym("i64"),
                                                    vec![sym("shr"), vec![sym("umulh"), vec![sym("shr"), sym("vp"), 2], 2951479051793528259], 2]
                                                ],
                                                vec![
                                                    sym("qvm"),
                                                    sym("i64"),
                                                    vec![sym("shr"), vec![sym("umulh"), vec![sym("shr"), sym("vm"), 2], 2951479051793528259], 2]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u>"), sym("qvp"), sym("qvm")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("qvr"),
                                                            sym("i64"),
                                                            vec![sym("shr"), vec![sym("umulh"), vec![sym("shr"), sym("vr"), 2], 2951479051793528259], 2]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("round_up"),
                                                        vec![
                                                            sym("select"),
                                                            vec![sym("u>="), vec![sym("-"), sym("vr"), vec![sym("*"), sym("qvr"), 100]], 50],
                                                            1,
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("vr"), sym("qvr")],
                                                    vec![sym("set!"), sym("vp"), sym("qvp")],
                                                    vec![sym("set!"), sym("vm"), sym("qvm")],
                                                    vec![sym("set!"), sym("jf"), vec![sym("+"), sym("jf"), 131072]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("qvp"),
                                                    sym("i64"),
                                                    vec![sym("shr"), vec![sym("umulh"), sym("vp"), -3689348814741910323], 3]
                                                ],
                                                vec![
                                                    sym("qvm"),
                                                    sym("i64"),
                                                    vec![sym("shr"), vec![sym("umulh"), sym("vm"), -3689348814741910323], 3]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u>"), sym("qvp"), sym("qvm")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("qvr"),
                                                            sym("i64"),
                                                            vec![sym("shr"), vec![sym("umulh"), sym("vr"), -3689348814741910323], 3]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("round_up"),
                                                        vec![
                                                            sym("select"),
                                                            vec![sym("u>="), vec![sym("-"), sym("vr"), vec![sym("*"), sym("qvr"), 10]], 5],
                                                            1,
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("vr"), sym("qvr")],
                                                    vec![sym("set!"), sym("vp"), sym("qvp")],
                                                    vec![sym("set!"), sym("vm"), sym("qvm")],
                                                    vec![sym("set!"), sym("jf"), vec![sym("+"), sym("jf"), 65536]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("tailcall"),
                                            "rt_ryu_emit_digits",
                                            vec![
                                                sym("+"),
                                                sym("vr"),
                                                vec![sym("select"), vec![sym("=="), sym("vr"), sym("vm")], 1, sym("round_up")]
                                            ],
                                            vec![sym("sar"), sym("jf"), 16],
                                            vec![sym("and"), vec![sym("shr"), sym("jf"), 8], 1],
                                            sym("buf")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_ryu_shorten_slow",
                                    vec![
                                        vec![sym("vr_in"), sym("i64")],
                                        vec![sym("vp_in"), sym("i64")],
                                        vec![sym("vm_in"), sym("i64")],
                                        vec![sym("jf"), sym("i64")],
                                        vec![sym("buf"), sym("ptr")]
                                    ],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("vr"), sym("i64"), sym("vr_in")],
                                            vec![sym("vp"), sym("i64"), sym("vp_in")],
                                            vec![sym("vm"), sym("i64"), sym("vm_in")],
                                            vec![sym("even"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("jf"), 9], 1]],
                                            vec![sym("vr_tz"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("jf"), 10], 1]],
                                            vec![sym("vm_tz"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("jf"), 11], 1]],
                                            vec![sym("removed"), sym("i64"), 0],
                                            vec![sym("last_rem"), sym("i64"), 0],
                                            vec![sym("m10"), sym("i64"), -3689348814741910323]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("=="), 1, 1],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("qvp"),
                                                        sym("i64"),
                                                        vec![sym("shr"), vec![sym("umulh"), sym("vp"), -6067343680855748867], 26]
                                                    ],
                                                    vec![
                                                        sym("qvm"),
                                                        sym("i64"),
                                                        vec![sym("shr"), vec![sym("umulh"), sym("vm"), -6067343680855748867], 26]
                                                    ]
                                                ],
                                                vec![sym("if"), vec![sym("u<="), sym("qvp"), sym("qvm")], vec![sym("break")]],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![
                                                            sym("qvr"),
                                                            sym("i64"),
                                                            vec![sym("shr"), vec![sym("umulh"), sym("vr"), -6067343680855748867], 26]
                                                        ],
                                                        vec![sym("rvr"), sym("i64"), vec![sym("-"), sym("vr"), vec![sym("*"), sym("qvr"), 100000000]]],
                                                        vec![sym("top"), sym("i64"), vec![sym("udiv"), sym("rvr"), 10000000]]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("vm_tz"),
                                                        vec![
                                                            sym("select"),
                                                            vec![sym("=="), sym("vm"), vec![sym("*"), sym("qvm"), 100000000]],
                                                            sym("vm_tz"),
                                                            0
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("vr_tz"),
                                                        vec![
                                                            sym("select"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("=="), sym("last_rem"), 0],
                                                                vec![sym("=="), sym("rvr"), vec![sym("*"), sym("top"), 10000000]]
                                                            ],
                                                            sym("vr_tz"),
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("last_rem"), sym("top")],
                                                    vec![sym("set!"), sym("vr"), sym("qvr")],
                                                    vec![sym("set!"), sym("vp"), sym("qvp")],
                                                    vec![sym("set!"), sym("vm"), sym("qvm")],
                                                    vec![sym("set!"), sym("removed"), vec![sym("+"), sym("removed"), 8]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("=="), 1, 1],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("qvp"), sym("i64"), vec![sym("shr"), vec![sym("umulh"), sym("vp"), sym("m10")], 3]],
                                                    vec![sym("qvm"), sym("i64"), vec![sym("shr"), vec![sym("umulh"), sym("vm"), sym("m10")], 3]]
                                                ],
                                                vec![sym("if"), vec![sym("u<="), sym("qvp"), sym("qvm")], vec![sym("break")]],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("vm_rem"), sym("i64"), vec![sym("-"), sym("vm"), vec![sym("*"), sym("qvm"), 10]]],
                                                        vec![sym("qvr"), sym("i64"), vec![sym("shr"), vec![sym("umulh"), sym("vr"), sym("m10")], 3]],
                                                        vec![sym("vr_rem"), sym("i64"), vec![sym("-"), sym("vr"), vec![sym("*"), sym("qvr"), 10]]]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("vm_tz"),
                                                        vec![sym("select"), vec![sym("=="), sym("vm_rem"), 0], sym("vm_tz"), 0]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("vr_tz"),
                                                        vec![sym("select"), vec![sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0]
                                                    ],
                                                    vec![sym("set!"), sym("last_rem"), sym("vr_rem")],
                                                    vec![sym("set!"), sym("vr"), sym("qvr")],
                                                    vec![sym("set!"), sym("vp"), sym("qvp")],
                                                    vec![sym("set!"), sym("vm"), sym("qvm")],
                                                    vec![sym("set!"), sym("removed"), vec![sym("+"), sym("removed"), 1]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("vm_tz"), 0],
                                            vec![
                                                sym("while"),
                                                vec![sym("=="), 1, 1],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("qvm"), sym("i64"), vec![sym("shr"), vec![sym("umulh"), sym("vm"), sym("m10")], 3]],
                                                        vec![sym("vm_rem"), sym("i64"), vec![sym("-"), sym("vm"), vec![sym("*"), sym("qvm"), 10]]]
                                                    ],
                                                    vec![sym("if"), vec![sym("!="), sym("vm_rem"), 0], vec![sym("break")]],
                                                    vec![
                                                        sym("set!"),
                                                        sym("vr_tz"),
                                                        vec![sym("select"), vec![sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0]
                                                    ],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("qvr"), sym("i64"), vec![sym("shr"), vec![sym("umulh"), sym("vr"), sym("m10")], 3]],
                                                            vec![sym("vr_rem"), sym("i64"), vec![sym("-"), sym("vr"), vec![sym("*"), sym("qvr"), 10]]],
                                                            vec![sym("qvp"), sym("i64"), vec![sym("shr"), vec![sym("umulh"), sym("vp"), sym("m10")], 3]]
                                                        ],
                                                        vec![sym("set!"), sym("last_rem"), sym("vr_rem")],
                                                        vec![sym("set!"), sym("vr"), sym("qvr")],
                                                        vec![sym("set!"), sym("vp"), sym("qvp")],
                                                        vec![sym("set!"), sym("vm"), sym("qvm")],
                                                        vec![sym("set!"), sym("removed"), vec![sym("+"), sym("removed"), 1]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("vr_tz"), 0],
                                                vec![sym("=="), sym("last_rem"), 5],
                                                vec![sym("=="), vec![sym("and"), sym("vr"), 1], 0]
                                            ],
                                            vec![sym("set!"), sym("last_rem"), 4]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("=="), sym("vr"), sym("vm")],
                                                    vec![sym("or"), vec![sym("=="), sym("even"), 0], vec![sym("=="), sym("vm_tz"), 0]]
                                                ],
                                                vec![sym("u>="), sym("last_rem"), 5]
                                            ],
                                            vec![sym("set!"), sym("vr"), vec![sym("+"), sym("vr"), 1]]
                                        ],
                                        vec![
                                            sym("tailcall"),
                                            "rt_ryu_emit_digits",
                                            sym("vr"),
                                            vec![sym("+"), vec![sym("sar"), sym("jf"), 16], sym("removed")],
                                            vec![sym("and"), vec![sym("shr"), sym("jf"), 8], 1],
                                            sym("buf")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_f64_to_str_raw",
                                    vec![vec![sym("f"), sym("f64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("bits"), sym("i64"), vec![sym("f64->bits"), sym("f")]],
                                            vec![sym("sign"), sym("i64"), vec![sym("shr"), sym("bits"), 63]],
                                            vec![sym("abs_bits"), sym("i64"), vec![sym("and"), sym("bits"), 9223372036854775807]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u>="), vec![sym("-"), sym("abs_bits"), 1], 9218868437227405311],
                                            vec![sym("tailcall"), "rt_w1n_f64_str_special", sym("abs_bits"), sym("sign")]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                                                vec![sym("chk"), sym("i64"), vec![sym("+"), sym("cur"), 48]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("u>="), sym("chk"), sym("cur")],
                                                    vec![sym("u<="), sym("chk"), vec![sym("hl-get")]]
                                                ],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![
                                                            sym("len"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("call"),
                                                                "rt_ryu_format",
                                                                sym("abs_bits"),
                                                                sym("sign"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]
                                                            ]
                                                        ],
                                                        vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("len"), 24], -8]],
                                                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]
                                                    ],
                                                    vec![sym("hp-set"), vec![sym("+"), sym("cur"), sym("totb")]],
                                                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16]],
                                                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("len")],
                                                    vec![sym("store"), sym("i64"), sym("pp"), vec![sym("+"), 16, sym("len")], 0],
                                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_w1n_f64_str_slow", sym("abs_bits"), sym("sign")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_f64_str_special",
                                    vec![vec![sym("abs_bits"), sym("i64")], vec![sym("sign"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>"), sym("abs_bits"), 9218868437227405312],
                                        vec![sym("ret"), vec![sym("data"), "rt_d_nan"]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("abs_bits"), 9218868437227405312],
                                        vec![
                                            sym("ret"),
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("sign"), 0],
                                                vec![sym("data"), "rt_d_neg_inf"],
                                                vec![sym("data"), "rt_d_inf"]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("sign"), 0],
                                            vec![sym("data"), "rt_d_neg_zero"],
                                            vec![sym("data"), "rt_d_pos_zero"]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_f64_str_slow",
                                    vec![vec![sym("abs_bits"), sym("i64")], vec![sym("sign"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("buf"), sym("ptr"), vec![sym("ptr+"), vec![sym("alloca"), 48], 8]],
                                            vec![sym("buf_i"), sym("i64"), vec![sym("ptr->i64"), sym("buf")]],
                                            vec![
                                                sym("len"),
                                                sym("i64"),
                                                vec![sym("call"), "rt_ryu_format", sym("abs_bits"), sym("sign"), sym("buf")]
                                            ],
                                            vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("len")]],
                                            vec![sym("src"), sym("ptr"), vec![sym("i64->ptr"), sym("buf_i")]]
                                        ],
                                        vec![
                                            sym("memcpy"),
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 14]],
                                            sym("src"),
                                            sym("len")
                                        ],
                                        vec![sym("ret"), sym("out")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_b_f64_to_str",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                                            vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 5],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), 0], 248], 216],
                                                    vec![sym("tailcall"), "rt_f64_to_str_raw", vec![sym("load"), sym("f64"), sym("p"), 8]]
                                                ],
                                                vec![sym("tailcall"), "rt_w1n_fmt_bad"]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 0],
                                            vec![sym("tailcall"), "rt_f64_to_str_raw", vec![sym("i64->f64"), vec![sym("sar"), sym("w"), 3]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 6],
                                            vec![sym("tailcall"), "rt_w1n_f64_str_big", sym("x")]
                                        ],
                                        vec![sym("tailcall"), "rt_w1n_fmt_bad"]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_f64_str_big",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("tailcall"), "rt_f64_to_str_raw", vec![sym("call"), "rt_f64_unbox", sym("x")]]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_el_core",
                                    vec![vec![sym("w0"), sym("i64")], vec![sym("q"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("lz"), sym("i64"), vec![sym("clz"), sym("w0")]],
                                            vec![sym("w"), sym("i64"), vec![sym("shl"), sym("w0"), sym("lz")]],
                                            vec![sym("exp2_base"), sym("i64"), 0],
                                            vec![sym("elo"), sym("i64"), 0],
                                            vec![sym("ehi"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">="), sym("q"), 0],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("k"),
                                                        sym("i64"),
                                                        vec![sym("+"), vec![sym("shr"), vec![sym("*"), sym("q"), 1217359], 19], 1]
                                                    ]
                                                ],
                                                vec![
                                                    sym("set!"),
                                                    sym("exp2_base"),
                                                    vec![sym("+"), vec![sym("-"), vec![sym("+"), sym("k"), sym("q")], sym("lz")], 10]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<"), sym("q"), 64],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("ep"),
                                                                sym("ptr"),
                                                                vec![
                                                                    sym("i64->ptr"),
                                                                    vec![
                                                                        sym("+"),
                                                                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w1n_ryu_hot_pos"]],
                                                                        vec![sym("shl"), sym("q"), 4]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("elo"), vec![sym("load"), sym("i64"), sym("ep"), 0]],
                                                        vec![sym("set!"), sym("ehi"), vec![sym("load"), sym("i64"), sym("ep"), 8]]
                                                    ],
                                                    vec![
                                                        sym("let-mv"),
                                                        vec![vec![sym("rlo"), sym("i64")], vec![sym("rhi"), sym("i64")]],
                                                        vec![sym("call"), "rt_w1n_ryu_ent_cold", sym("q"), 0],
                                                        vec![sym("set!"), sym("elo"), sym("rlo")],
                                                        vec![sym("set!"), sym("ehi"), sym("rhi")]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("ae"), sym("i64"), vec![sym("-"), 0, sym("q")]],
                                                    vec![
                                                        sym("k"),
                                                        sym("i64"),
                                                        vec![sym("+"), vec![sym("shr"), vec![sym("*"), sym("ae"), 1217359], 19], 1]
                                                    ]
                                                ],
                                                vec![
                                                    sym("set!"),
                                                    sym("exp2_base"),
                                                    vec![sym("-"), vec![sym("-"), vec![sym("-"), 11, sym("lz")], sym("ae")], sym("k")]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<"), sym("ae"), 64],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("ep"),
                                                                sym("ptr"),
                                                                vec![
                                                                    sym("i64->ptr"),
                                                                    vec![
                                                                        sym("+"),
                                                                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w1n_ryu_hot_inv"]],
                                                                        vec![sym("shl"), sym("ae"), 4]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("elo"), vec![sym("load"), sym("i64"), sym("ep"), 0]],
                                                        vec![sym("set!"), sym("ehi"), vec![sym("load"), sym("i64"), sym("ep"), 8]]
                                                    ],
                                                    vec![
                                                        sym("let-mv"),
                                                        vec![vec![sym("rlo"), sym("i64")], vec![sym("rhi"), sym("i64")]],
                                                        vec![sym("call"), "rt_w1n_ryu_ent_cold", sym("ae"), 1],
                                                        vec![sym("set!"), sym("elo"), sym("rlo")],
                                                        vec![sym("set!"), sym("ehi"), sym("rhi")]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("hi_w"),
                                                    sym("i64"),
                                                    vec![sym("or"), vec![sym("shl"), sym("ehi"), 3], vec![sym("shr"), sym("elo"), 61]]
                                                ],
                                                vec![sym("lo_w"), sym("i64"), vec![sym("shl"), sym("elo"), 3]],
                                                vec![sym("p0_hi"), sym("i64"), vec![sym("umulh"), sym("w"), sym("lo_w")]],
                                                vec![sym("p1_lo"), sym("i64"), vec![sym("*"), sym("w"), sym("hi_w")]],
                                                vec![sym("p1_hi"), sym("i64"), vec![sym("umulh"), sym("w"), sym("hi_w")]],
                                                vec![sym("mid_sum"), sym("i64"), vec![sym("+"), sym("p1_lo"), sym("p0_hi")]],
                                                vec![
                                                    sym("carry"),
                                                    sym("i64"),
                                                    vec![sym("select"), vec![sym("u<"), sym("mid_sum"), sym("p1_lo")], 1, 0]
                                                ],
                                                vec![sym("upper"), sym("i64"), vec![sym("+"), sym("p1_hi"), sym("carry")]],
                                                vec![sym("u_low9"), sym("i64"), vec![sym("and"), sym("upper"), 511]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("=="), sym("u_low9"), 511], vec![sym("u>="), sym("mid_sum"), -16]],
                                                vec![sym("ret"), -1]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("=="), sym("u_low9"), 0], vec![sym("u<"), sym("mid_sum"), 16]],
                                                vec![sym("ret"), -1]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("msb"), sym("i64"), vec![sym("shr"), sym("upper"), 63]],
                                                    vec![sym("bexp"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("exp2_base"), sym("msb")], 1075]]
                                                ],
                                                vec![sym("if"), vec![sym("<="), sym("bexp"), 0], vec![sym("ret"), -1]],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("mant"), sym("i64"), vec![sym("shr"), sym("upper"), vec![sym("+"), 9, sym("msb")]]],
                                                        vec![sym("half_bit"), sym("i64"), vec![sym("and"), sym("mant"), 1]]
                                                    ],
                                                    vec![sym("set!"), sym("mant"), vec![sym("shr"), vec![sym("+"), sym("mant"), sym("half_bit")], 1]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), vec![sym("shr"), sym("mant"), 53], 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("set!"), sym("mant"), vec![sym("shr"), sym("mant"), 1]],
                                                            vec![sym("set!"), sym("bexp"), vec![sym("+"), sym("bexp"), 1]]
                                                        ]
                                                    ],
                                                    vec![sym("if"), vec![sym(">="), sym("bexp"), 2047], vec![sym("ret"), 9218868437227405312]],
                                                    vec![
                                                        sym("ret"),
                                                        vec![sym("or"), vec![sym("shl"), sym("bexp"), 52], vec![sym("and"), sym("mant"), 4503599627370495]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_el_scan",
                                    vec![vec![sym("s"), sym("val")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                                            vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os")], 8]],
                                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]]],
                                            vec![sym("i"), sym("i64"), 0],
                                            vec![sym("neg"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("i"), sym("slen")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("=="), sym("c"), 32],
                                                        vec![sym("=="), sym("c"), 10],
                                                        vec![sym("=="), sym("c"), 9],
                                                        vec![sym("=="), sym("c"), 13]
                                                    ],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                    vec![sym("break")]
                                                ]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym(">="), sym("i"), sym("slen")], vec![sym("ret"), -1]],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("c0"),
                                                    sym("i64"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("c0"), 45],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("neg"), 1],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("c0"), 43],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("w"), sym("i64"), 0],
                                                vec![sym("nd"), sym("i64"), 0],
                                                vec![sym("exp_adj"), sym("i64"), 0],
                                                vec![sym("trunc_f"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("i"), sym("slen")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("d"),
                                                            sym("i64"),
                                                            vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                                        vec![sym("break")]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("!="), sym("nd"), 0], vec![sym("!="), sym("d"), 0]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<"), sym("nd"), 19],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("set!"), sym("w"), vec![sym("+"), vec![sym("*"), sym("w"), 10], sym("d")]],
                                                                vec![sym("set!"), sym("nd"), vec![sym("+"), sym("nd"), 1]]
                                                            ],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("set!"), sym("exp_adj"), vec![sym("+"), sym("exp_adj"), 1]],
                                                                vec![sym("if"), vec![sym("!="), sym("d"), 0], vec![sym("set!"), sym("trunc_f"), 1]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("<"), sym("i"), sym("slen")],
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]],
                                                        46
                                                    ]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("<"), sym("i"), sym("slen")],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![
                                                                    sym("d"),
                                                                    sym("i64"),
                                                                    vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                                                vec![sym("break")]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("or"), vec![sym("!="), sym("nd"), 0], vec![sym("!="), sym("d"), 0]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("<"), sym("nd"), 19],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![sym("set!"), sym("w"), vec![sym("+"), vec![sym("*"), sym("w"), 10], sym("d")]],
                                                                        vec![sym("set!"), sym("nd"), vec![sym("+"), sym("nd"), 1]],
                                                                        vec![sym("set!"), sym("exp_adj"), vec![sym("-"), sym("exp_adj"), 1]]
                                                                    ],
                                                                    vec![sym("if"), vec![sym("!="), sym("d"), 0], vec![sym("set!"), sym("trunc_f"), 1]]
                                                                ],
                                                                vec![sym("set!"), sym("exp_adj"), vec![sym("-"), sym("exp_adj"), 1]]
                                                            ],
                                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("e_val"),
                                                        sym("i64"),
                                                        vec![sym("call"), "rt_w1n_scan_dec_exp", vec![sym("+"), sym("os"), 16], sym("slen"), sym("i")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("q"), sym("i64"), vec![sym("+"), sym("exp_adj"), sym("e_val")]]],
                                                    vec![sym("if"), vec![sym("=="), sym("w"), 0], vec![sym("ret"), -1]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">"), sym("q"), 308],
                                                        vec![
                                                            sym("ret"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), sym("neg"), 0],
                                                                vec![sym("xor"), 9218868437227405312, -9223372036854775808],
                                                                9218868437227405312
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("q"), -342],
                                                        vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("neg"), 0], -9223372036854775808, 0]]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("res"), sym("i64"), vec![sym("call"), "rt_el_core", sym("w"), sym("q")]]],
                                                        vec![sym("if"), vec![sym("=="), sym("res"), -1], vec![sym("ret"), -1]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("trunc_f"), 0],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("res2"),
                                                                        sym("i64"),
                                                                        vec![sym("call"), "rt_el_core", vec![sym("+"), sym("w"), 1], sym("q")]
                                                                    ]
                                                                ],
                                                                vec![sym("if"), vec![sym("!="), sym("res"), sym("res2")], vec![sym("ret"), -1]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("neg"), 0],
                                                            vec![sym("set!"), sym("res"), vec![sym("xor"), sym("res"), -9223372036854775808]]
                                                        ],
                                                        vec![sym("ret"), sym("res")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_big_bitlen",
                                    vec![vec![sym("x"), sym("val")]],
                                    sym("->"),
                                    vec![sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                                            vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tg"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("v"), sym("i64"), vec![sym("sar"), sym("w"), 3]]],
                                                vec![sym("if"), vec![sym("<="), sym("v"), 0], vec![sym("ret"), 0]],
                                                vec![sym("ret"), vec![sym("-"), 64, vec![sym("clz"), sym("v")]]]
                                            ]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 6]],
                                                vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]],
                                                vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 24]]]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym(">"), sym("nl"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("top"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("zext"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i32"), sym("lp"), vec![sym("*"), vec![sym("-"), sym("nl"), 1], 4]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("top"), 0],
                                                        vec![
                                                            sym("ret"),
                                                            vec![
                                                                sym("+"),
                                                                vec![sym("shl"), vec![sym("-"), sym("nl"), 1], 5],
                                                                vec![sym("-"), 64, vec![sym("clz"), sym("top")]]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("nl"), vec![sym("-"), sym("nl"), 1]]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("ret"), 0]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_big_shl",
                                    vec![vec![sym("x"), sym("val")], vec![sym("shift"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("<="), sym("shift"), 0],
                                            vec![sym("=="), vec![sym("val->i64"), sym("x")], 0]
                                        ],
                                        vec![sym("ret"), sym("x")]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("bx"), sym("val"), vec![sym("call"), "rt_to_big", sym("x")]],
                                            vec![sym("ob0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("bx")], 6]],
                                            vec![sym("nx"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob0")], 16]],
                                            vec![sym("sx"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob0")], 8]],
                                            vec![sym("ws"), sym("i64"), vec![sym("shr"), sym("shift"), 5]],
                                            vec![sym("bs"), sym("i64"), vec![sym("and"), sym("shift"), 31]],
                                            vec![sym("out_n"), sym("i64"), vec![sym("+"), sym("nx"), vec![sym("+"), sym("ws"), 1]]],
                                            vec![sym("out"), sym("val"), vec![sym("call"), "rt_alloc_big", sym("out_n"), sym("sx")]],
                                            vec![
                                                sym("lx"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("bx")], 6], 24]]
                                            ],
                                            vec![
                                                sym("lo"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 6], 24]]
                                            ],
                                            vec![sym("i"), sym("i64"), 0],
                                            vec![sym("carry"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("bs"), 0],
                                            vec![
                                                sym("while"),
                                                vec![sym("u<"), sym("i"), sym("nx")],
                                                vec![
                                                    sym("store"),
                                                    sym("i32"),
                                                    sym("lo"),
                                                    vec![sym("*"), vec![sym("+"), sym("i"), sym("ws")], 4],
                                                    vec![sym("load"), sym("i32"), sym("lx"), vec![sym("*"), sym("i"), 4]]
                                                ],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("while"),
                                                    vec![sym("u<"), sym("i"), sym("nx")],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![
                                                                sym("v"),
                                                                sym("i64"),
                                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lx"), vec![sym("*"), sym("i"), 4]]]
                                                            ],
                                                            vec![sym("nv"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("v"), sym("bs")], sym("carry")]]
                                                        ],
                                                        vec![
                                                            sym("store"),
                                                            sym("i32"),
                                                            sym("lo"),
                                                            vec![sym("*"), vec![sym("+"), sym("i"), sym("ws")], 4],
                                                            vec![sym("trunc"), sym("i32"), sym("nv")]
                                                        ],
                                                        vec![sym("set!"), sym("carry"), vec![sym("shr"), sym("v"), vec![sym("-"), 32, sym("bs")]]],
                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i32"),
                                                    sym("lo"),
                                                    vec![sym("*"), vec![sym("+"), sym("nx"), sym("ws")], 4],
                                                    vec![sym("trunc"), sym("i32"), sym("carry")]
                                                ]
                                            ]
                                        ],
                                        vec![sym("tailcall"), "rt_big_norm", sym("out")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_big_pow",
                                    vec![vec![sym("base"), sym("i64")], vec![sym("exp"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("acc"), sym("val"), vec![sym("i64->val"), 8]],
                                            vec![sym("b"), sym("val"), vec![sym("i64->val"), vec![sym("shl"), sym("base"), 3]]],
                                            vec![sym("n"), sym("i64"), sym("exp")]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym(">"), sym("n"), 0],
                                            vec![sym("call-void"), "rt_w1n_sb_charge", 1],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("and"), sym("n"), 1], 0],
                                                vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_mul2", sym("acc"), sym("b")]]
                                            ],
                                            vec![sym("set!"), sym("n"), vec![sym("shr"), sym("n"), 1]],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("n"), 0],
                                                vec![sym("set!"), sym("b"), vec![sym("call"), "rt_mul2", sym("b"), sym("b")]]
                                            ]
                                        ],
                                        vec![sym("ret"), sym("acc")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_f64_ldexp",
                                    vec![vec![sym("x_in"), sym("f64")], vec![sym("k_in"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("f64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("x"), sym("f64"), sym("x_in")],
                                            vec![sym("k"), sym("i64"), sym("k_in")],
                                            vec![sym("two64"), sym("f64"), vec![sym("bits->f64"), 4895412794951729152]],
                                            vec![sym("two"), sym("f64"), vec![sym("bits->f64"), 4611686018427387904]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym(">="), sym("k"), 64],
                                            vec![sym("set!"), sym("x"), vec![sym("fdiv"), sym("x"), sym("two64")]],
                                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 64]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym(">="), sym("k"), 1],
                                            vec![sym("set!"), sym("x"), vec![sym("fdiv"), sym("x"), sym("two")]],
                                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<="), sym("k"), -64],
                                            vec![sym("set!"), sym("x"), vec![sym("fmul"), sym("x"), sym("two64")]],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 64]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<="), sym("k"), -1],
                                            vec![sym("set!"), sym("x"), vec![sym("fmul"), sym("x"), sym("two")]],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                        ],
                                        vec![sym("ret"), sym("x")]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_f64_parse_exact",
                                    vec![vec![sym("s"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("os0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                                            vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os0")], 8]],
                                            vec![sym("sp0"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("os0"), 16]]],
                                            vec![sym("i"), sym("i64"), 0],
                                            vec![sym("neg"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("i"), sym("slen")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp0"), sym("i")]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("=="), sym("c"), 32],
                                                        vec![sym("=="), sym("c"), 10],
                                                        vec![sym("=="), sym("c"), 9],
                                                        vec![sym("=="), sym("c"), 13]
                                                    ],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                    vec![sym("break")]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("i"), sym("slen")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c0"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp0"), sym("i")]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("c0"), 45],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("set!"), sym("neg"), 1],
                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("c0"), 43],
                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("sig"), sym("i64"), 0],
                                                vec![sym("frac_len"), sym("i64"), 0],
                                                vec![sym("saw_nz"), sym("i64"), 0],
                                                vec![sym("saw_digit"), sym("i64"), 0],
                                                vec![sym("sticky_800"), sym("i64"), 0],
                                                vec![sym("j"), sym("i64"), sym("i")]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("j"), sym("slen")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("d"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("-"),
                                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp0"), sym("j")]],
                                                                48
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                                        vec![sym("break")]
                                                    ],
                                                    vec![sym("set!"), sym("saw_digit"), 1],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("!="), sym("saw_nz"), 0], vec![sym("!="), sym("d"), 0]],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("set!"), sym("saw_nz"), 1],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym(">="), sym("sig"), 800],
                                                                vec![sym("if"), vec![sym("!="), sym("d"), 0], vec![sym("set!"), sym("sticky_800"), 1]]
                                                            ],
                                                            vec![sym("set!"), sym("sig"), vec![sym("+"), sym("sig"), 1]]
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("<"), sym("j"), sym("slen")],
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp0"), sym("j")]],
                                                        46
                                                    ]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("<"), sym("j"), sym("slen")],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![
                                                                    sym("d"),
                                                                    sym("i64"),
                                                                    vec![
                                                                        sym("-"),
                                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp0"), sym("j")]],
                                                                        48
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                                                vec![sym("break")]
                                                            ],
                                                            vec![sym("set!"), sym("saw_digit"), 1],
                                                            vec![sym("set!"), sym("frac_len"), vec![sym("+"), sym("frac_len"), 1]],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("or"), vec![sym("!="), sym("saw_nz"), 0], vec![sym("!="), sym("d"), 0]],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("set!"), sym("saw_nz"), 1],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym(">="), sym("sig"), 800],
                                                                        vec![sym("if"), vec![sym("!="), sym("d"), 0], vec![sym("set!"), sym("sticky_800"), 1]]
                                                                    ],
                                                                    vec![sym("set!"), sym("sig"), vec![sym("+"), sym("sig"), 1]]
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("e_val"),
                                                        sym("i64"),
                                                        vec![sym("call"), "rt_w1n_scan_dec_exp", vec![sym("+"), sym("os0"), 16], sym("slen"), sym("j")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("saw_nz"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("z_neg"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("and"), vec![sym("!="), sym("neg"), 0], vec![sym("!="), sym("saw_digit"), 0]],
                                                                    1,
                                                                    0
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("tailcall"),
                                                            "rt_f64_box",
                                                            vec![sym("bits->f64"), vec![sym("if"), vec![sym("!="), sym("z_neg"), 0], -9223372036854775808, 0]]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("keep_sig"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("sig"), 800], 801, sym("sig")]],
                                                        vec![sym("e"), sym("i64"), vec![sym("-"), sym("e_val"), sym("frac_len")]],
                                                        vec![
                                                            sym("e_adj"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym(">"), sym("sig"), 800],
                                                                vec![sym("+"), sym("e"), vec![sym("-"), sym("sig"), 801]],
                                                                sym("e")
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), vec![sym("+"), vec![sym("-"), sym("keep_sig"), 1], sym("e_adj")], 309],
                                                        vec![
                                                            sym("tailcall"),
                                                            "rt_f64_box",
                                                            vec![
                                                                sym("bits->f64"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("!="), sym("neg"), 0],
                                                                    vec![sym("xor"), 9218868437227405312, -9223372036854775808],
                                                                    9218868437227405312
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<="), vec![sym("+"), sym("keep_sig"), sym("e_adj")], -326],
                                                        vec![
                                                            sym("tailcall"),
                                                            "rt_f64_box",
                                                            vec![sym("bits->f64"), vec![sym("if"), vec![sym("!="), sym("neg"), 0], -9223372036854775808, 0]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("digbuf"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("keep_sig")]],
                                                            vec![
                                                                sym("sp"),
                                                                sym("ptr"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]]
                                                            ],
                                                            vec![
                                                                sym("dp"),
                                                                sym("ptr"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("digbuf")], 2], 16]]
                                                            ],
                                                            vec![sym("k"), sym("i64"), sym("i")],
                                                            vec![sym("wp"), sym("i64"), 0],
                                                            vec![sym("nz2"), sym("i64"), 0],
                                                            vec![sym("max_fill"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("sig"), 800], 800, sym("sig")]]
                                                        ],
                                                        vec![
                                                            sym("while"),
                                                            vec![sym("and"), vec![sym("<"), sym("k"), sym("slen")], vec![sym("<"), sym("wp"), sym("max_fill")]],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("d"),
                                                                        sym("i64"),
                                                                        vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("k")]], 48]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                                                    vec![sym("break")]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("or"), vec![sym("!="), sym("nz2"), 0], vec![sym("!="), sym("d"), 0]],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![sym("set!"), sym("nz2"), 1],
                                                                        vec![
                                                                            sym("store"),
                                                                            sym("i8"),
                                                                            sym("dp"),
                                                                            sym("wp"),
                                                                            vec![sym("trunc"), sym("i8"), vec![sym("+"), sym("d"), 48]]
                                                                        ],
                                                                        vec![sym("set!"), sym("wp"), vec![sym("+"), sym("wp"), 1]]
                                                                    ]
                                                                ],
                                                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("<"), sym("k"), sym("slen")],
                                                                vec![
                                                                    sym("=="),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("k")]],
                                                                    46
                                                                ],
                                                                vec![sym("<"), sym("wp"), sym("max_fill")]
                                                            ],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]],
                                                                vec![
                                                                    sym("while"),
                                                                    vec![sym("and"), vec![sym("<"), sym("k"), sym("slen")], vec![sym("<"), sym("wp"), sym("max_fill")]],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![
                                                                            vec![
                                                                                sym("d"),
                                                                                sym("i64"),
                                                                                vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("k")]], 48]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                                                            vec![sym("break")]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("or"), vec![sym("!="), sym("nz2"), 0], vec![sym("!="), sym("d"), 0]],
                                                                            vec![
                                                                                sym("progn"),
                                                                                vec![sym("set!"), sym("nz2"), 1],
                                                                                vec![
                                                                                    sym("store"),
                                                                                    sym("i8"),
                                                                                    sym("dp"),
                                                                                    sym("wp"),
                                                                                    vec![sym("trunc"), sym("i8"), vec![sym("+"), sym("d"), 48]]
                                                                                ],
                                                                                vec![sym("set!"), sym("wp"), vec![sym("+"), sym("wp"), 1]]
                                                                            ]
                                                                        ],
                                                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym(">"), sym("sig"), 800],
                                                            vec![
                                                                sym("store"),
                                                                sym("i8"),
                                                                sym("dp"),
                                                                800,
                                                                vec![sym("trunc"), sym("i8"), vec![sym("if"), vec![sym("!="), sym("sticky_800"), 0], 49, 48]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("let*"),
                                                            vec![
                                                                vec![sym("dval"), sym("val"), vec![sym("call"), "rt_b_string_to_number", sym("digbuf")]],
                                                                vec![sym("num"), sym("val"), sym("dval")],
                                                                vec![sym("den"), sym("val"), vec![sym("i64->val"), 8]]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym(">="), sym("e_adj"), 0],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![vec![sym("p10"), sym("val"), vec![sym("call"), "rt_big_pow", 10, sym("e_adj")]]],
                                                                    vec![sym("set!"), sym("num"), vec![sym("call"), "rt_mul2", sym("dval"), sym("p10")]]
                                                                ],
                                                                vec![sym("set!"), sym("den"), vec![sym("call"), "rt_big_pow", 10, vec![sym("-"), 0, sym("e_adj")]]]
                                                            ],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![sym("bl_n"), sym("i64"), vec![sym("call"), "rt_big_bitlen", sym("num")]],
                                                                    vec![sym("bl_d"), sym("i64"), vec![sym("call"), "rt_big_bitlen", sym("den")]],
                                                                    vec![sym("k0"), sym("i64"), vec![sym("-"), 52, vec![sym("-"), sym("bl_n"), sym("bl_d")]]],
                                                                    vec![sym("nn"), sym("val"), sym("num")],
                                                                    vec![sym("dd"), sym("val"), sym("den")]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym(">="), sym("k0"), 0],
                                                                    vec![sym("set!"), sym("nn"), vec![sym("call"), "rt_big_shl", sym("num"), sym("k0")]],
                                                                    vec![
                                                                        sym("set!"),
                                                                        sym("dd"),
                                                                        vec![sym("call"), "rt_big_shl", sym("den"), vec![sym("-"), 0, sym("k0")]]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("let*"),
                                                                    vec![
                                                                        vec![sym("q0"), sym("val"), vec![sym("call"), "rt_div2", sym("nn"), sym("dd")]],
                                                                        vec![
                                                                            sym("k1"),
                                                                            sym("i64"),
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![
                                                                                    sym("<"),
                                                                                    vec![sym("call"), "rt_cmp", sym("q0"), vec![sym("i64->val"), vec![sym("shl"), 4503599627370496, 3]]],
                                                                                    0
                                                                                ],
                                                                                vec![sym("+"), sym("k0"), 1],
                                                                                sym("k0")
                                                                            ]
                                                                        ],
                                                                        vec![sym("kf"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("k1"), 1074], 1074, sym("k1")]],
                                                                        vec![sym("nn2"), sym("val"), sym("num")],
                                                                        vec![sym("dd2"), sym("val"), sym("den")]
                                                                    ],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym(">="), sym("kf"), 0],
                                                                        vec![sym("set!"), sym("nn2"), vec![sym("call"), "rt_big_shl", sym("num"), sym("kf")]],
                                                                        vec![
                                                                            sym("set!"),
                                                                            sym("dd2"),
                                                                            vec![sym("call"), "rt_big_shl", sym("den"), vec![sym("-"), 0, sym("kf")]]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("let*"),
                                                                        vec![
                                                                            vec![sym("q"), sym("val"), vec![sym("call"), "rt_div2", sym("nn2"), sym("dd2")]],
                                                                            vec![sym("rem"), sym("val"), vec![sym("call"), "rt_mod2", sym("nn2"), sym("dd2")]],
                                                                            vec![sym("r2"), sym("val"), vec![sym("call"), "rt_mul2", sym("rem"), vec![sym("i64->val"), 16]]],
                                                                            vec![sym("c"), sym("i64"), vec![sym("call"), "rt_cmp", sym("r2"), sym("dd2")]]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![
                                                                                sym("or"),
                                                                                vec![sym(">"), sym("c"), 0],
                                                                                vec![
                                                                                    sym("and"),
                                                                                    vec![sym("=="), sym("c"), 0],
                                                                                    vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_val_to_i64", sym("q")], 1], 0]
                                                                                ]
                                                                            ],
                                                                            vec![sym("set!"), sym("q"), vec![sym("call"), "rt_add2", sym("q"), vec![sym("i64->val"), 8]]]
                                                                        ],
                                                                        vec![
                                                                            sym("let*"),
                                                                            vec![
                                                                                vec![sym("qi"), sym("i64"), vec![sym("call"), "rt_val_to_i64", sym("q")]],
                                                                                vec![sym("bl_q"), sym("i64"), vec![sym("-"), 64, vec![sym("clz"), sym("qi")]]],
                                                                                vec![
                                                                                    sym("res"),
                                                                                    sym("f64"),
                                                                                    vec![
                                                                                        sym("if"),
                                                                                        vec![sym(">"), vec![sym("-"), sym("bl_q"), sym("kf")], 1024],
                                                                                        vec![sym("bits->f64"), 9218868437227405312],
                                                                                        vec![sym("call"), "rt_f64_ldexp", vec![sym("i64->f64"), sym("qi")], sym("kf")]
                                                                                    ]
                                                                                ],
                                                                                vec![sym("rbits"), sym("i64"), vec![sym("f64->bits"), sym("res")]]
                                                                            ],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("!="), sym("neg"), 0],
                                                                                vec![sym("set!"), sym("rbits"), vec![sym("xor"), sym("rbits"), -9223372036854775808]]
                                                                            ],
                                                                            vec![sym("tailcall"), "rt_f64_box", vec![sym("bits->f64"), sym("rbits")]]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_f64_parse_fast_raw",
                                    vec![vec![sym("buf"), sym("i64")], vec![sym("slen"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("i64"), sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">"), sym("slen"), 0], vec![sym("<="), sym("slen"), 32]],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]],
                                                vec![
                                                    sym("first"),
                                                    sym("i64"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), 0]]
                                                ],
                                                vec![
                                                    sym("neg"),
                                                    sym("i64"),
                                                    vec![sym("select"), vec![sym("=="), sym("first"), 45], -9223372036854775808, 0]
                                                ],
                                                vec![
                                                    sym("is_d0"),
                                                    sym("i64"),
                                                    vec![sym("select"), vec![sym("u<"), vec![sym("-"), sym("first"), 48], 10], 1, 0]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("or"),
                                                    vec![sym("!="), sym("is_d0"), 0],
                                                    vec![sym("=="), sym("first"), 45],
                                                    vec![sym("=="), sym("first"), 43]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("i"), sym("i64"), vec![sym("select"), vec![sym("!="), sym("is_d0"), 0], 0, 1]],
                                                        vec![sym("w"), sym("i64"), 0],
                                                        vec![sym("sig"), sym("i64"), 0],
                                                        vec![sym("saw_digit"), sym("i64"), 0],
                                                        vec![sym("exp"), sym("i64"), 0],
                                                        vec![sym("in_frac"), sym("i64"), 0],
                                                        vec![sym("bad"), sym("i64"), 0]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("i"), sym("slen")],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("d0"),
                                                                        sym("i64"),
                                                                        vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym("u<"), sym("d0"), 10],
                                                                        vec![sym("<"), vec![sym("+"), sym("i"), 1], sym("slen")],
                                                                        vec![
                                                                            sym("=="),
                                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), vec![sym("+"), sym("i"), 1]]],
                                                                            46
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![sym("set!"), sym("saw_digit"), 1],
                                                                        vec![sym("set!"), sym("w"), sym("d0")],
                                                                        vec![sym("set!"), sym("sig"), vec![sym("select"), vec![sym("!="), sym("d0"), 0], 1, 0]],
                                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 2]],
                                                                        vec![sym("set!"), sym("in_frac"), 1]
                                                                    ],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![
                                                                                sym("and"),
                                                                                vec![sym("<"), sym("i"), sym("slen")],
                                                                                vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                            ],
                                                                            vec![sym("set!"), sym("saw_digit"), 1],
                                                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                                        ],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![
                                                                                sym("and"),
                                                                                vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("slen")],
                                                                                vec![sym("<="), sym("sig"), 11]
                                                                            ],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![
                                                                                    vec![
                                                                                        sym("v0"),
                                                                                        sym("i64"),
                                                                                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304]
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![
                                                                                        sym("!="),
                                                                                        vec![
                                                                                            sym("and"),
                                                                                            vec![sym("or"), sym("v0"), vec![sym("+"), sym("v0"), 434041037028460038]],
                                                                                            -1085102592571150096
                                                                                        ],
                                                                                        0
                                                                                    ],
                                                                                    vec![sym("break")]
                                                                                ],
                                                                                vec![
                                                                                    sym("let*"),
                                                                                    vec![
                                                                                        vec![
                                                                                            sym("v1"),
                                                                                            sym("i64"),
                                                                                            vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                                        ],
                                                                                        vec![
                                                                                            sym("v2"),
                                                                                            sym("i64"),
                                                                                            vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                                        ],
                                                                                        vec![sym("d8"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("v2"), 42949672960001], 32]]
                                                                                    ],
                                                                                    vec![sym("set!"), sym("saw_digit"), 1],
                                                                                    vec![sym("set!"), sym("w"), vec![sym("+"), vec![sym("*"), sym("w"), 100000000], sym("d8")]],
                                                                                    vec![sym("set!"), sym("sig"), vec![sym("+"), sym("sig"), 8]],
                                                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![sym("<"), sym("i"), sym("slen")],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![
                                                                                    vec![
                                                                                        sym("d"),
                                                                                        sym("i64"),
                                                                                        vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                                    ]
                                                                                ],
                                                                                vec![sym("if"), vec![sym("u>="), sym("d"), 10], vec![sym("break")]],
                                                                                vec![sym("set!"), sym("saw_digit"), 1],
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![sym(">="), sym("sig"), 19],
                                                                                    vec![sym("progn"), vec![sym("set!"), sym("bad"), 1], vec![sym("break")]]
                                                                                ],
                                                                                vec![sym("set!"), sym("w"), vec![sym("+"), vec![sym("*"), sym("w"), 10], sym("d")]],
                                                                                vec![sym("set!"), sym("sig"), vec![sym("+"), sym("sig"), 1]],
                                                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![
                                                                                sym("and"),
                                                                                vec![sym("=="), sym("bad"), 0],
                                                                                vec![sym("<"), sym("i"), sym("slen")],
                                                                                vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 46]
                                                                            ],
                                                                            vec![
                                                                                sym("progn"),
                                                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                                                vec![sym("set!"), sym("in_frac"), 1]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), sym("in_frac"), 0],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![vec![sym("frac_start"), sym("i64"), sym("i")]],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("=="), sym("sig"), 0],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![
                                                                                sym("and"),
                                                                                vec![sym("<"), sym("i"), sym("slen")],
                                                                                vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                            ],
                                                                            vec![sym("set!"), sym("saw_digit"), 1],
                                                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![vec![sym("sig_rem"), sym("i64"), vec![sym("-"), 19, sym("sig")]]],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![
                                                                                sym("and"),
                                                                                vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("slen")],
                                                                                vec![sym(">="), sym("sig_rem"), 8]
                                                                            ],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![
                                                                                    vec![
                                                                                        sym("v0"),
                                                                                        sym("i64"),
                                                                                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304]
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![
                                                                                        sym("!="),
                                                                                        vec![
                                                                                            sym("and"),
                                                                                            vec![sym("or"), sym("v0"), vec![sym("+"), sym("v0"), 434041037028460038]],
                                                                                            -1085102592571150096
                                                                                        ],
                                                                                        0
                                                                                    ],
                                                                                    vec![sym("break")]
                                                                                ],
                                                                                vec![
                                                                                    sym("let*"),
                                                                                    vec![
                                                                                        vec![
                                                                                            sym("v1"),
                                                                                            sym("i64"),
                                                                                            vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                                        ],
                                                                                        vec![
                                                                                            sym("v2"),
                                                                                            sym("i64"),
                                                                                            vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                                        ],
                                                                                        vec![sym("d8"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("v2"), 42949672960001], 32]]
                                                                                    ],
                                                                                    vec![sym("set!"), sym("saw_digit"), 1],
                                                                                    vec![sym("set!"), sym("w"), vec![sym("+"), vec![sym("*"), sym("w"), 100000000], sym("d8")]],
                                                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]],
                                                                                    vec![sym("set!"), sym("sig_rem"), vec![sym("-"), sym("sig_rem"), 8]]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![
                                                                                sym("and"),
                                                                                vec![sym("<="), vec![sym("+"), sym("i"), 4], sym("slen")],
                                                                                vec![sym(">="), sym("sig_rem"), 4]
                                                                            ],
                                                                            vec![
                                                                                sym("let*"),
                                                                                vec![
                                                                                    vec![
                                                                                        sym("ch4"),
                                                                                        sym("i64"),
                                                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), sym("i")]]
                                                                                    ],
                                                                                    vec![sym("mask4"), sym("i64"), 4042322160],
                                                                                    vec![sym("ascii4"), sym("i64"), 808464432]
                                                                                ],
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![
                                                                                        sym("=="),
                                                                                        vec![
                                                                                            sym("or"),
                                                                                            vec![sym("xor"), vec![sym("and"), sym("ch4"), sym("mask4")], sym("ascii4")],
                                                                                            vec![
                                                                                                sym("xor"),
                                                                                                vec![sym("and"), vec![sym("+"), sym("ch4"), 101058054], sym("mask4")],
                                                                                                sym("ascii4")
                                                                                            ]
                                                                                        ],
                                                                                        0
                                                                                    ],
                                                                                    vec![
                                                                                        sym("let*"),
                                                                                        vec![
                                                                                            vec![sym("v0"), sym("i64"), vec![sym("and"), sym("ch4"), 252645135]],
                                                                                            vec![
                                                                                                sym("v1"),
                                                                                                sym("i64"),
                                                                                                vec![
                                                                                                    sym("+"),
                                                                                                    vec![sym("*"), vec![sym("and"), sym("v0"), 16711935], 10],
                                                                                                    vec![sym("and"), vec![sym("shr"), sym("v0"), 8], 16711935]
                                                                                                ]
                                                                                            ],
                                                                                            vec![
                                                                                                sym("d4"),
                                                                                                sym("i64"),
                                                                                                vec![
                                                                                                    sym("+"),
                                                                                                    vec![sym("*"), vec![sym("and"), sym("v1"), 65535], 100],
                                                                                                    vec![sym("shr"), sym("v1"), 16]
                                                                                                ]
                                                                                            ]
                                                                                        ],
                                                                                        vec![sym("set!"), sym("saw_digit"), 1],
                                                                                        vec![sym("set!"), sym("w"), vec![sym("+"), vec![sym("*"), sym("w"), 10000], sym("d4")]],
                                                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 4]],
                                                                                        vec![sym("set!"), sym("sig_rem"), vec![sym("-"), sym("sig_rem"), 4]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![sym("<"), sym("i"), sym("slen")],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![
                                                                                    vec![
                                                                                        sym("d"),
                                                                                        sym("i64"),
                                                                                        vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                                    ]
                                                                                ],
                                                                                vec![sym("if"), vec![sym("u>="), sym("d"), 10], vec![sym("break")]],
                                                                                vec![sym("set!"), sym("saw_digit"), 1],
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![sym("<="), sym("sig_rem"), 0],
                                                                                    vec![sym("progn"), vec![sym("set!"), sym("bad"), 1], vec![sym("break")]]
                                                                                ],
                                                                                vec![sym("set!"), sym("w"), vec![sym("+"), vec![sym("*"), sym("w"), 10], sym("d")]],
                                                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                                                vec![sym("set!"), sym("sig_rem"), vec![sym("-"), sym("sig_rem"), 1]]
                                                                            ]
                                                                        ],
                                                                        vec![sym("set!"), sym("exp"), vec![sym("-"), sym("frac_start"), sym("i")]]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("and"), vec![sym("=="), sym("bad"), 0], vec![sym("<"), sym("i"), sym("slen")]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("=="),
                                                                        vec![sym("or"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 32],
                                                                        101
                                                                    ],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![
                                                                            vec![sym("e_neg"), sym("i64"), 0],
                                                                            vec![sym("e_val"), sym("i64"), 0],
                                                                            vec![sym("e_dig"), sym("i64"), 0]
                                                                        ],
                                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("<"), sym("i"), sym("slen")],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![
                                                                                    vec![
                                                                                        sym("ce1"),
                                                                                        sym("i64"),
                                                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]]
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![sym("=="), sym("ce1"), 45],
                                                                                    vec![
                                                                                        sym("progn"),
                                                                                        vec![sym("set!"), sym("e_neg"), 1],
                                                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                                                    ],
                                                                                    vec![
                                                                                        sym("if"),
                                                                                        vec![sym("=="), sym("ce1"), 43],
                                                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![sym("<"), sym("i"), sym("slen")],
                                                                            vec![
                                                                                sym("let"),
                                                                                vec![
                                                                                    vec![
                                                                                        sym("d"),
                                                                                        sym("i64"),
                                                                                        vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                                    ]
                                                                                ],
                                                                                vec![sym("if"), vec![sym("u>="), sym("d"), 10], vec![sym("break")]],
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![sym(">="), sym("e_dig"), 4],
                                                                                    vec![sym("progn"), vec![sym("set!"), sym("bad"), 1], vec![sym("break")]]
                                                                                ],
                                                                                vec![sym("set!"), sym("e_val"), vec![sym("+"), vec![sym("*"), sym("e_val"), 10], sym("d")]],
                                                                                vec![sym("set!"), sym("e_dig"), vec![sym("+"), sym("e_dig"), 1]],
                                                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("=="), sym("e_dig"), 0],
                                                                            vec![sym("set!"), sym("bad"), 1],
                                                                            vec![
                                                                                sym("set!"),
                                                                                sym("exp"),
                                                                                vec![
                                                                                    sym("+"),
                                                                                    sym("exp"),
                                                                                    vec![sym("select"), vec![sym("!="), sym("e_neg"), 0], vec![sym("-"), 0, sym("e_val")], sym("e_val")]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![
                                                                    sym("and"),
                                                                    vec![sym("=="), sym("bad"), 0],
                                                                    vec![sym("=="), sym("i"), sym("slen")],
                                                                    vec![sym("!="), sym("saw_digit"), 0]
                                                                ],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("if"), vec![sym("=="), sym("w"), 0], vec![sym("ret"), sym("neg"), 1]],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![
                                                                            sym("and"),
                                                                            vec![sym("u<="), sym("w"), 9007199254740992],
                                                                            vec![sym("u<="), vec![sym("+"), sym("exp"), 22], 44]
                                                                        ],
                                                                        vec![
                                                                            sym("let"),
                                                                            vec![vec![sym("f"), sym("f64"), vec![sym("i64->f64"), sym("w")]]],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym(">"), sym("exp"), 0],
                                                                                vec![
                                                                                    sym("set!"),
                                                                                    sym("f"),
                                                                                    vec![
                                                                                        sym("fmul"),
                                                                                        sym("f"),
                                                                                        vec![
                                                                                            sym("loadx"),
                                                                                            sym("f64"),
                                                                                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_f64_pow10"]]],
                                                                                            sym("exp"),
                                                                                            8,
                                                                                            0
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![sym("<"), sym("exp"), 0],
                                                                                    vec![
                                                                                        sym("set!"),
                                                                                        sym("f"),
                                                                                        vec![
                                                                                            sym("fdiv"),
                                                                                            sym("f"),
                                                                                            vec![
                                                                                                sym("loadx"),
                                                                                                sym("f64"),
                                                                                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_f64_pow10"]]],
                                                                                                vec![sym("-"), 0, sym("exp")],
                                                                                                8,
                                                                                                0
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            vec![sym("ret"), vec![sym("or"), vec![sym("f64->bits"), sym("f")], sym("neg")], 1]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("and"), vec![sym(">="), sym("exp"), -342], vec![sym("<="), sym("exp"), 308]],
                                                                        vec![
                                                                            sym("let"),
                                                                            vec![vec![sym("res"), sym("i64"), vec![sym("call"), "rt_el_core", sym("w"), sym("exp")]]],
                                                                            vec![sym("if"), vec![sym("=="), sym("res"), -1], vec![sym("ret"), 0, 0]],
                                                                            vec![sym("ret"), vec![sym("or"), sym("res"), sym("neg")], 1]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_w1n_f64_parse_general", sym("buf"), sym("slen")]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_w1n_f64_parse_general",
                                    vec![vec![sym("buf"), sym("i64")], vec![sym("slen"), sym("i64")]],
                                    sym("->"),
                                    vec![sym("i64"), sym("i64")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("buf")]],
                                            vec![sym("i"), sym("i64"), 0],
                                            vec![sym("neg"), sym("i64"), 0],
                                            vec![sym("saw_digit"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("i"), sym("slen")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]
                                                    ]
                                                ],
                                                vec![sym("if"), vec![sym(">"), sym("c"), 32], vec![sym("break")]],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("=="), sym("c"), 32],
                                                        vec![sym("=="), sym("c"), 10],
                                                        vec![sym("=="), sym("c"), 9],
                                                        vec![sym("=="), sym("c"), 13]
                                                    ],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                    vec![sym("break")]
                                                ]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym(">="), sym("i"), sym("slen")], vec![sym("ret"), 0, 1]],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("c0"),
                                                    sym("i64"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("c0"), 45],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("neg"), 1],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("c0"), 43],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">="), vec![sym("-"), sym("slen"), sym("i")], 3],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c0n"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("u>="), vec![sym("-"), sym("c0n"), 48], 10],
                                                        vec![sym("!="), sym("c0n"), 46]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![sym("c1"), sym("i64"), vec![sym("or"), sym("c0n"), 32]],
                                                            vec![
                                                                sym("c2"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("i"), 1]]],
                                                                    32
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("c3"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("i"), 2]]],
                                                                    32
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("=="), sym("c1"), 110],
                                                                vec![sym("=="), sym("c2"), 97],
                                                                vec![sym("=="), sym("c3"), 110]
                                                            ],
                                                            vec![sym("ret"), 9221120237041090560, 1]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("=="), sym("c1"), 105],
                                                                vec![sym("=="), sym("c2"), 110],
                                                                vec![sym("=="), sym("c3"), 102]
                                                            ],
                                                            vec![
                                                                sym("ret"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("!="), sym("neg"), 0],
                                                                    vec![sym("xor"), 9218868437227405312, -9223372036854775808],
                                                                    9218868437227405312
                                                                ],
                                                                1
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("mant"), sym("i64"), 0],
                                                vec![sym("sig_cnt"), sym("i64"), 0],
                                                vec![sym("dec_exp"), sym("i64"), 0],
                                                vec![sym("trunc_f"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("i"), sym("slen")],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym(">"), sym("sig_cnt"), 0],
                                                        vec![sym("<="), sym("sig_cnt"), 11],
                                                        vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("slen")]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("v0"),
                                                                sym("i64"),
                                                                vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("=="),
                                                                vec![
                                                                    sym("and"),
                                                                    vec![sym("or"), sym("v0"), vec![sym("+"), sym("v0"), 434041037028460038]],
                                                                    -1085102592571150096
                                                                ],
                                                                0
                                                            ],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![
                                                                        sym("v1"),
                                                                        sym("i64"),
                                                                        vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                    ],
                                                                    vec![
                                                                        sym("v2"),
                                                                        sym("i64"),
                                                                        vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                    ],
                                                                    vec![sym("d8"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("v2"), 42949672960001], 32]]
                                                                ],
                                                                vec![sym("set!"), sym("mant"), vec![sym("+"), vec![sym("*"), sym("mant"), 100000000], sym("d8")]],
                                                                vec![sym("set!"), sym("sig_cnt"), vec![sym("+"), sym("sig_cnt"), 8]],
                                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]],
                                                                vec![sym("continue")]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("d"),
                                                            sym("i64"),
                                                            vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                        ]
                                                    ],
                                                    vec![sym("if"), vec![sym("u>="), sym("d"), 10], vec![sym("break")]],
                                                    vec![sym("set!"), sym("saw_digit"), 1],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("!="), sym("sig_cnt"), 0], vec![sym("!="), sym("d"), 0]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<"), sym("sig_cnt"), 19],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("set!"), sym("mant"), vec![sym("+"), vec![sym("*"), sym("mant"), 10], sym("d")]],
                                                                vec![sym("set!"), sym("sig_cnt"), vec![sym("+"), sym("sig_cnt"), 1]]
                                                            ],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("set!"), sym("dec_exp"), vec![sym("+"), sym("dec_exp"), 1]],
                                                                vec![sym("if"), vec![sym("!="), sym("d"), 0], vec![sym("set!"), sym("trunc_f"), 1]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("<"), sym("i"), sym("slen")],
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]],
                                                        46
                                                    ]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("<"), sym("i"), sym("slen")],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym(">"), sym("sig_cnt"), 0],
                                                                vec![sym("<="), sym("sig_cnt"), 11],
                                                                vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("slen")]
                                                            ],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("v0"),
                                                                        sym("i64"),
                                                                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("=="),
                                                                        vec![
                                                                            sym("and"),
                                                                            vec![sym("or"), sym("v0"), vec![sym("+"), sym("v0"), 434041037028460038]],
                                                                            -1085102592571150096
                                                                        ],
                                                                        0
                                                                    ],
                                                                    vec![
                                                                        sym("let*"),
                                                                        vec![
                                                                            vec![
                                                                                sym("v1"),
                                                                                sym("i64"),
                                                                                vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                            ],
                                                                            vec![
                                                                                sym("v2"),
                                                                                sym("i64"),
                                                                                vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                            ],
                                                                            vec![sym("d8"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("v2"), 42949672960001], 32]]
                                                                        ],
                                                                        vec![sym("set!"), sym("saw_digit"), 1],
                                                                        vec![sym("set!"), sym("mant"), vec![sym("+"), vec![sym("*"), sym("mant"), 100000000], sym("d8")]],
                                                                        vec![sym("set!"), sym("sig_cnt"), vec![sym("+"), sym("sig_cnt"), 8]],
                                                                        vec![sym("set!"), sym("dec_exp"), vec![sym("-"), sym("dec_exp"), 8]],
                                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]],
                                                                        vec![sym("continue")]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![
                                                                    sym("d"),
                                                                    sym("i64"),
                                                                    vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                ]
                                                            ],
                                                            vec![sym("if"), vec![sym("u>="), sym("d"), 10], vec![sym("break")]],
                                                            vec![sym("set!"), sym("saw_digit"), 1],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("or"), vec![sym("!="), sym("sig_cnt"), 0], vec![sym("!="), sym("d"), 0]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("<"), sym("sig_cnt"), 19],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![sym("set!"), sym("mant"), vec![sym("+"), vec![sym("*"), sym("mant"), 10], sym("d")]],
                                                                        vec![sym("set!"), sym("sig_cnt"), vec![sym("+"), sym("sig_cnt"), 1]],
                                                                        vec![sym("set!"), sym("dec_exp"), vec![sym("-"), sym("dec_exp"), 1]]
                                                                    ],
                                                                    vec![sym("if"), vec![sym("!="), sym("d"), 0], vec![sym("set!"), sym("trunc_f"), 1]]
                                                                ],
                                                                vec![sym("set!"), sym("dec_exp"), vec![sym("-"), sym("dec_exp"), 1]]
                                                            ],
                                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("<"), sym("i"), sym("slen")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("ce"),
                                                            sym("i64"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("=="), sym("ce"), 101], vec![sym("=="), sym("ce"), 69]],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("e_neg"), sym("i64"), 0], vec![sym("e_val"), sym("i64"), 0]],
                                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("<"), sym("i"), sym("slen")],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![
                                                                        vec![
                                                                            sym("ce1"),
                                                                            sym("i64"),
                                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("=="), sym("ce1"), 45],
                                                                        vec![
                                                                            sym("progn"),
                                                                            vec![sym("set!"), sym("e_neg"), 1],
                                                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("=="), sym("ce1"), 43],
                                                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("while"),
                                                                vec![sym("<"), sym("i"), sym("slen")],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![
                                                                        vec![
                                                                            sym("d"),
                                                                            sym("i64"),
                                                                            vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                        ]
                                                                    ],
                                                                    vec![sym("if"), vec![sym("u>="), sym("d"), 10], vec![sym("break")]],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("<="), sym("e_val"), 100000000000000],
                                                                        vec![sym("set!"), sym("e_val"), vec![sym("+"), vec![sym("*"), sym("e_val"), 10], sym("d")]]
                                                                    ],
                                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), sym("e_neg"), 0],
                                                                vec![sym("set!"), sym("e_val"), vec![sym("-"), 0, sym("e_val")]]
                                                            ],
                                                            vec![sym("set!"), sym("dec_exp"), vec![sym("+"), sym("dec_exp"), sym("e_val")]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("mant"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("z_neg"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("and"), vec![sym("!="), sym("neg"), 0], vec![sym("!="), sym("saw_digit"), 0]],
                                                                1,
                                                                0
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("z_neg"), 0], -9223372036854775808, 0], 1]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("<="), sym("sig_cnt"), 15],
                                                    vec![sym("<="), sym("dec_exp"), 22],
                                                    vec![sym(">="), sym("dec_exp"), -22]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("f"), sym("f64"), vec![sym("i64->f64"), sym("mant")]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">"), sym("dec_exp"), 0],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![
                                                                    sym("p"),
                                                                    sym("f64"),
                                                                    vec![
                                                                        sym("loadx"),
                                                                        sym("f64"),
                                                                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_f64_pow10"]]],
                                                                        sym("dec_exp"),
                                                                        8,
                                                                        0
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("f"), vec![sym("fmul"), sym("f"), sym("p")]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<"), sym("dec_exp"), 0],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("p"),
                                                                        sym("f64"),
                                                                        vec![
                                                                            sym("loadx"),
                                                                            sym("f64"),
                                                                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_f64_pow10"]]],
                                                                            vec![sym("-"), 0, sym("dec_exp")],
                                                                            8,
                                                                            0
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![sym("set!"), sym("f"), vec![sym("fdiv"), sym("f"), sym("p")]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("fb"), sym("i64"), vec![sym("f64->bits"), sym("f")]]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("neg"), 0],
                                                            vec![sym("set!"), sym("fb"), vec![sym("xor"), sym("fb"), -9223372036854775808]]
                                                        ],
                                                        vec![sym("ret"), sym("fb"), 1]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("dec_exp"), 308],
                                                vec![
                                                    sym("ret"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("neg"), 0],
                                                        vec![sym("xor"), 9218868437227405312, -9223372036854775808],
                                                        9218868437227405312
                                                    ],
                                                    1
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("<"), sym("dec_exp"), -342],
                                                vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("neg"), 0], -9223372036854775808, 0], 1]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("res"), sym("i64"), vec![sym("call"), "rt_el_core", sym("mant"), sym("dec_exp")]]],
                                                vec![sym("if"), vec![sym("=="), sym("res"), -1], vec![sym("ret"), 0, 0]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("trunc_f"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("res2"),
                                                                sym("i64"),
                                                                vec![sym("call"), "rt_el_core", vec![sym("+"), sym("mant"), 1], sym("dec_exp")]
                                                            ]
                                                        ],
                                                        vec![sym("if"), vec![sym("!="), sym("res"), sym("res2")], vec![sym("ret"), 0, 0]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("neg"), 0],
                                                    vec![sym("set!"), sym("res"), vec![sym("xor"), sym("res"), -9223372036854775808]]
                                                ],
                                                vec![sym("ret"), sym("res"), 1]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_f64_parse_str",
                                    vec![vec![sym("s"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                                            vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os")], 8]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![sym("call-void"), "rt_w1n_sb_charge", vec![sym("+"), vec![sym("shr"), sym("slen"), 4], 1]]
                                        ],
                                        vec![
                                            sym("let-mv"),
                                            vec![vec![sym("bits"), sym("i64")], vec![sym("ok"), sym("i64")]],
                                            vec![sym("call"), "rt_f64_parse_fast_raw", vec![sym("+"), sym("os"), 16], sym("slen")],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("ok"), 0],
                                                vec![sym("tailcall"), "rt_f64_box", vec![sym("bits->f64"), sym("bits")]]
                                            ],
                                            vec![sym("tailcall"), "rt_f64_parse_exact", sym("s")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_vref_f64s",
                                    vec![vec![sym("s"), sym("val")], vec![sym("idx"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                                            vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("hdr"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("and"), sym("hdr"), 248], 120],
                                                vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]],
                                                    vec![sym("n"), sym("i64"), vec![sym("shr"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 8], 3]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<"), sym("i"), 0],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                                                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("i"), 0],
                                                    vec![
                                                        sym("ret"),
                                                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]], 8]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("f"),
                                                            sym("f64"),
                                                            vec![
                                                                sym("load"),
                                                                sym("f64"),
                                                                vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]],
                                                                vec![sym("+"), 8, vec![sym("*"), sym("i"), 8]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("tailcall"), "rt_f64_box", sym("f")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("routine"),
                                    "rt_vref_i64s",
                                    vec![vec![sym("s"), sym("val")], vec![sym("idx"), sym("val")]],
                                    sym("->"),
                                    vec![sym("val")],
                                    vec![sym("attrs"), sym("noguard")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                                            vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                                            vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("hdr"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("and"), sym("hdr"), 248], 152],
                                                vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]],
                                                    vec![sym("n"), sym("i64"), vec![sym("shr"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 8], 3]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<"), sym("i"), 0],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                                                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("i"), 0],
                                                    vec![
                                                        sym("ret"),
                                                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]], 8]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("v"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("load"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]],
                                                                vec![sym("+"), 8, vec![sym("*"), sym("i"), 8]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("tailcall"), "rt_i64_to_val", sym("v")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        )
                    )
                )
            )
        )
    )
}

