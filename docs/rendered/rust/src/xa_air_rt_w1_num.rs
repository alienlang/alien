// [Alien pure view (rust) | 83 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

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
        16941905809032713930i128,
        1608611746708759036,
        13024893955298202172i128,
        2079081953128979843,
        6607496772837067824,
        1343575221513417750,
        17332926989895652603i128,
        1736530273035216783,
        13037379183483547984i128,
        2244412773384604712,
        1605989338741628675,
        1450417759929778918,
        9630225068416591280i128,
        1874621017369538693,
        665883850346957067,
        1211445438634777304,
        14931890668723713708i128,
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
        17965325103354776697i128,
        1278668206209430417,
        8928596168509315048,
        1978643211784836272,
        10075671573058298858i128,
        1530901034580419511,
        597001226353042382,
        1184477304306571148,
        1527430471115325346,
        1832889850782397517,
        12533209867169019542i128,
        1418129833677084982,
        5577825024675947042,
        2194449627517475473,
        11006974540203867551i128,
        1697873161311732311,
        10313493231639821582i128,
        1313665730009899186,
        12701016819766672773i128,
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
        let v = if al_truthy(&(inv)) {
            (al_div((e * 42535295865117307932921825928971026432i128), p) + 1)
        } else {
            al_div((p * 21267647932558653966460912964485513216i128), e)
        };
        let u = 18446744073709551616i128;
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
        xa_air_rt_w1n_p5div_list((p + 1), al_mod((inv * 14757395258967641293i128), 18446744073709551616i128), (p5 * 5), cons(al_div(18446744073709551615i128, p5), cons(inv, acc)))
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
        10000000000000000000i128
    ]
}

/// Builds the raw byte table of 100 pre-allocated 24-byte Alien string heap objects ("0".."99")
/// so rt_b_number_to_string returns static immutable strings with zero nursery allocation for 0..99.
pub fn xa_air_rt_w1n_i100_strs_rev(n: Val, acc: Val) -> Val {
    if (n < 0) {
        acc
    } else {
        let two = (n >= 10);
        let q = (if al_truthy(&(two)) { al_div(n, 10) } else { 0 });
        let b0 = ((if al_truthy(&(two)) { q } else { n }) + 48);
        let b1 = (if al_truthy(&(two)) { ((n - (q * 10)) + 48) } else { 0 });
        let slen = (if al_truthy(&(two)) { 2 } else { 1 });
        let __th_1 = acc;
        let __th_2 = cons(0, __th_1);
        let __th_3 = cons(0, __th_2);
        let __th_4 = cons(0, __th_3);
        let __th_5 = cons(0, __th_4);
        let __th_6 = cons(0, __th_5);
        let __th_7 = cons(0, __th_6);
        let __th_8 = cons(b1, __th_7);
        let __th_9 = cons(b0, __th_8);
        let __th_10 = cons(0, __th_9);
        let __th_11 = cons(0, __th_10);
        let __th_12 = cons(0, __th_11);
        let __th_13 = cons(0, __th_12);
        let __th_14 = cons(0, __th_13);
        let __th_15 = cons(0, __th_14);
        let __th_16 = cons(0, __th_15);
        let __th_17 = cons(slen, __th_16);
        let __th_18 = cons(0, __th_17);
        let __th_19 = cons(0, __th_18);
        let __th_20 = cons(0, __th_19);
        let __th_21 = cons(0, __th_20);
        let __th_22 = cons(0, __th_21);
        let __th_23 = cons(0, __th_22);
        let __th_24 = cons(24, __th_23);
        let __th_25 = cons(16, __th_24);
        xa_air_rt_w1n_i100_strs_rev((n - 1), __th_25)
    }
}

/// Public export returning Wave 1 Numerics static (data ...) forms: special-float/error strings,
/// cached 0..99 string table, 2-digit decimal pair table, exact f64 powers of 10, and compressed Ryu tables.
pub fn xa_air_rt_w1n_data() -> Val {
    vec![
        vec![
            sym("data"),
            "rt_d_msg_f64_int",
            "string",
            "f64->int: value is NaN, infinite, or outside the 64-bit integer range\n"
        ],
        vec![
            sym("data"),
            "rt_d_msg_bits_f64",
            "string",
            "bits->f64 expects an integer from 0 to 18446744073709551615\n"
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
        vec![sym("data"), "rt_d_w1n_i100_strs", "raw", xa_air_rt_w1n_i100_strs_rev(99, None)],
        vec![
            sym("data"),
            "rt_d_f64_pow10",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_f64_pow10_list(), None)
        ],
        vec![
            sym("data"),
            "rt_d_w1n_ryu_hot_pos",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, None, None), None)
        ],
        vec![
            sym("data"),
            "rt_d_w1n_ryu_hot_inv",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, true, None), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_pow10_u64",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_pow10_u64_list(), None)
        ],
        vec![
            sym("data"),
            "rt_d_w1n_p5div",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_p5div_list(0, 1, 1, None), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_p5",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_p5_list_loop(26, 1, None), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_bsp",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_bsp_list(), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_binv",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_binv_list(), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_csp",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_csp_list(), None)
        ],
        vec![
            sym("data"),
            "rt_d_ryu_cinv",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_cinv_list(), None)
        ]
    ]
}

/// Scan a bounded byte span once (with 8-byte SWAR chunks for long fixnums). A non-fixnum result encodes the first digit's offset and the minus flag.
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
                vec![
                    sym("c"),
                    sym("i64"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p")], 0]]
                ],
                vec![sym("mask"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![sym("u<="), sym("c"), 32],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("p"), sym("end")],
                    vec![
                        sym("set!"),
                        sym("c"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p")], 0]]
                    ],
                    vec![sym("if"), vec![sym("u>"), sym("c"), 32], vec![sym("break")]],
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
                ]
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
                    vec![sym("u<="), vec![sym("+"), sym("p"), 8], sym("end")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("v0"),
                                sym("i64"),
                                vec![
                                    sym("xor"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0],
                                    3472328296227680304
                                ]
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
                            vec![sym("set!"), sym("acc"), vec![sym("+"), vec![sym("*"), sym("acc"), 100000000], sym("d8")]],
                            vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 8]]
                        ]
                    ]
                ],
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

/// Alien-S expression for exact decimal digit count (`1..8`) of `x` (`0 <= x < 10^8`) in 3 comparisons.
pub fn xa_air_rt_w1n_dlen8(x: Val) -> Val {
    vec![
        sym("if"),
        vec![sym("u<"), x, 10000],
        vec![
            sym("if"),
            vec![sym("u<"), x, 100],
            vec![sym("if"), vec![sym("u<"), x, 10], 1, 2],
            vec![sym("if"), vec![sym("u<"), x, 1000], 3, 4]
        ],
        vec![
            sym("if"),
            vec![sym("u<"), x, 1000000],
            vec![sym("if"), vec![sym("u<"), x, 100000], 5, 6],
            vec![sym("if"), vec![sym("u<"), x, 10000000], 7, 8]
        ]
    ]
}

/// Alien-S statement storing exact `d` (`1..8`) decimal digits of `x` (`0 <= x < 10^8`) at `dst[0..d)` via SWAR8.
pub fn xa_air_rt_w1n_put_d8(dst: Val, x: Val, d: Val) -> Val {
    vec![
        sym("if"),
        vec![sym("=="), d, 1],
        vec![sym("store"), sym("i8"), dst, 0, vec![sym("trunc"), sym("i8"), vec![sym("+"), x, 48]]],
        vec![
            sym("let*"),
            append(
                xa_air_rt_w1n_swar8_binds(x, sym("sw_o")),
                vec![
                    vec![
                        sym("sw_r"),
                        sym("i64"),
                        vec![sym("shr"), sym("sw_o"), vec![sym("shl"), vec![sym("-"), 8, d], 3]]
                    ]
                ]
            ),
            vec![
                sym("if"),
                vec![sym("=="), d, 8],
                vec![sym("store"), sym("i64"), dst, 0, sym("sw_r")],
                vec![
                    sym("if"),
                    vec![sym("u>="), d, 4],
                    vec![
                        sym("let"),
                        vec![vec![sym("sh4"), sym("i64"), vec![sym("shl"), vec![sym("-"), d, 4], 3]]],
                        vec![sym("store"), sym("i32"), dst, 0, vec![sym("trunc"), sym("i32"), sym("sw_r")]],
                        vec![
                            sym("store"),
                            sym("i32"),
                            dst,
                            vec![sym("-"), d, 4],
                            vec![sym("trunc"), sym("i32"), vec![sym("shr"), sym("sw_r"), sym("sh4")]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sh2"), sym("i64"), vec![sym("shl"), vec![sym("-"), d, 2], 3]]],
                        vec![sym("store"), sym("i16"), dst, 0, vec![sym("trunc"), sym("i16"), sym("sw_r")]],
                        vec![
                            sym("store"),
                            sym("i16"),
                            dst,
                            vec![sym("-"), d, 2],
                            vec![sym("trunc"), sym("i16"), vec![sym("shr"), sym("sw_r"), sym("sh2")]]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Zip template keys and values into a (key . val) alist for xa-air-rt-pal-ffi-sub (fail-closed on arity mismatch).
// local
fn xa_air_rt_w1n_zip(keys: Val, vals: Val, acc: Val) -> Val {
    if (keys.is_none() && vals.is_none()) {
        reverse(acc)
    } else if (keys.is_none() || vals.is_none()) {
        panic!("{}", "xa-air-rt-w1n-zip: arity mismatch");
    } else {
        xa_air_rt_w1n_zip(tail(keys), tail(vals), cons(cons(head(keys), head(vals)), acc))
    }
}

/// Populate an O(1) hash map from a numeric template alist.
// local
fn xa_air_rt_w1n_fill_nmap(tbl: Val, m: Val) -> Val {
    if tbl.is_none() {
        m
    } else {
        let e = head(tbl);
        xa_air_rt_w1n_fill_nmap(tail(tbl), map_put(m, head(e), tail(e)))
    }
}

/// Look up an integer template id in the O(1) numeric template map (fail-closed on unknown id).
// local
fn xa_air_rt_w1n_num_lookup(tid: Val, nmap: Val) -> Val {
    let e = nmap.get(tid);
    if e.is_none() {
        panic!("{}", "xa-air-rt-w1n: unknown numeric template");
    } else {
        e
    }
}

/// Populate a hash map from the symbol shorthand table plus built-in $x0..$x16 tags (O(1) lookup).
// local
fn xa_air_rt_w1n_fill_smap(tbl: Val, m: Val) -> Val {
    if tbl.is_none() {
        m
    } else {
        let e = head(tbl);
        xa_air_rt_w1n_fill_smap(tail(tbl), map_put(m, head(e), tail(e)))
    }
}

/// Build the combined O(1) symbol dispatch map (built-in $x* -> fixnum tag, stbl -> (keys body)).
// local
fn xa_air_rt_w1n_make_smap(stbl: Val) -> Val {
    xa_air_rt_w1n_fill_smap(stbl, map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(HashMap::new(), sym("$x0"), 0), sym("$x1"), 1), sym("$x2"), 2), sym("$x3"), 3), sym("$x7"), 7), sym("$x8"), 8), sym("$x9"), 9), sym("$x10"), 10), sym("$x11"), 11), sym("$x12"), 12), sym("$x13"), 13), sym("$x16"), 16))
}

/// Prepend reversed acc onto tail in tail position.
// local
fn xa_air_rt_w1n_rev_prepend(acc: Val, tail_2: Val) -> Val {
    if acc.is_none() {
        tail_2
    } else {
        xa_air_rt_w1n_rev_prepend(tail(acc), cons(head(acc), tail_2))
    }
}

/// Expand ($x2 k1 v1 ...) -> ((k1 i64 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
// local
fn xa_air_rt_w1n_exp_i64_binds(xs: Val, acc: Val, rest: Val) -> Val {
    if xs.is_none() {
        xa_air_rt_w1n_rev_prepend(acc, rest)
    } else if tail(xs).is_none() {
        panic!("{}", "xa-air-rt-w1n-exp-i64-binds: odd arg count");
    } else {
        xa_air_rt_w1n_exp_i64_binds(tail(tail(xs)), cons(vec![head(xs), sym("i64"), head(tail(xs))], acc), rest)
    }
}

/// Expand ($x3 pa o1 v1 ...) -> ((store i64 pa o1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
// local
fn xa_air_rt_w1n_exp_stores(pa: Val, xs: Val, acc: Val, rest: Val) -> Val {
    if xs.is_none() {
        xa_air_rt_w1n_rev_prepend(acc, rest)
    } else if tail(xs).is_none() {
        panic!("{}", "xa-air-rt-w1n-exp-stores: odd arg count");
    } else {
        xa_air_rt_w1n_exp_stores(pa, tail(tail(xs)), cons(vec![sym("store"), sym("i64"), pa, head(xs), head(tail(xs))], acc), rest)
    }
}

/// Expand ($x7 x1 x2 ...) -> ((x1 i64) (x2 i64) ...) prepended onto rest (tail-recursive).
// local
fn xa_air_rt_w1n_exp_params(xs: Val, acc: Val, rest: Val) -> Val {
    if xs.is_none() {
        xa_air_rt_w1n_rev_prepend(acc, rest)
    } else {
        xa_air_rt_w1n_exp_params(tail(xs), cons(vec![head(xs), sym("i64")], acc), rest)
    }
}

/// Expand ($x10 k1 v1 ...) -> ((set! k1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
// local
fn xa_air_rt_w1n_exp_sets(xs: Val, acc: Val, rest: Val) -> Val {
    if xs.is_none() {
        xa_air_rt_w1n_rev_prepend(acc, rest)
    } else if tail(xs).is_none() {
        panic!("{}", "xa-air-rt-w1n-exp-sets: odd arg count");
    } else {
        xa_air_rt_w1n_exp_sets(tail(tail(xs)), cons(vec![sym("set!"), head(xs), head(tail(xs))], acc), rest)
    }
}

/// Splice rows through numeric template (keys body) onto rest (tail-recursive).
// local
fn xa_air_rt_w1n_exp_rows(keys: Val, body: Val, rows: Val, acc: Val, rest: Val) -> Val {
    if rows.is_none() {
        xa_air_rt_w1n_rev_prepend(acc, rest)
    } else {
        let sub = xa_air_rt_pal_ffi_sub(body, xa_air_rt_w1n_zip(keys, head(rows), None));
        xa_air_rt_w1n_exp_rows(keys, body, tail(rows), xa_air_rt_w1n_rev_prepend(sub, acc), rest)
    }
}

/// Zip keys with the first (len keys) elements of args, returning (alist . remaining-args); fail-closed on short chunk.
// local
fn xa_air_rt_w1n_take_zip(keys: Val, args: Val, acc: Val) -> Val {
    if keys.is_none() {
        cons(reverse(acc), args)
    } else if args.is_none() {
        panic!("{}", "xa-air-rt-w1n-take-zip: short chunk");
    } else {
        xa_air_rt_w1n_take_zip(tail(keys), tail(args), cons(cons(head(keys), head(args)), acc))
    }
}

/// Splice flat chunked args (arity = len keys) through numeric template (keys body) onto rest (tail-recursive).
/// Rejects non-empty args against a 0-key template to prevent non-termination.
// local
fn xa_air_rt_w1n_exp_chunks(keys: Val, body: Val, args: Val, acc: Val, rest: Val) -> Val {
    if args.is_none() {
        xa_air_rt_w1n_rev_prepend(acc, rest)
    } else if keys.is_none() {
        panic!("{}", "xa-air-rt-w1n-exp-chunks: zero-arity splice with args");
    } else {
        let p = xa_air_rt_w1n_take_zip(keys, args, None);
        let sub = xa_air_rt_pal_ffi_sub(body, head(p));
        xa_air_rt_w1n_exp_chunks(keys, body, tail(p), xa_air_rt_w1n_rev_prepend(sub, acc), rest)
    }
}

/// Built-in compact AIR shorthands (reusing already-interned $x* symbols):
///   ($x0 tid a...) -> numeric template tid | ($x1 tid rows) -> splice rows through tid
///   ($x2 k v...) -> ((k i64 v)...) | ($x3 pa o v...) -> ((store i64 pa o v)...) | ($x7 x...) -> ((x i64)...)
///   ($x8 (k v...) body...) -> (let* (($x2 k v...)) body...) | ($x9 (k v...) body...) -> (let (($x2 k v...)) body...)
///   ($x10 k v...) -> ((set! k v)...) | ($x11 c b...) -> (if c (progn b...))
///   ($x12 x b...) -> (if (!= x 0) b...) | ($x13 x b...) -> (if (== x 0) b...) | ($x16 c a...) -> (if c (tailcall a...))
///   (tid a...) [tid > 0] -> numeric template tid | (-tid a...) [tid > 0] -> chunk-splice tid
///   (-101 x) -> w1n-dlen8 | (-102 dst x d) -> w1n-put-d8 | (-103 r out) -> w1n-swar8-binds
/// Expand one numeric-headed form (hd . args) onto pend.
// local
fn xa_air_rt_w1n_expand_num(hd: Val, args: Val, pend: Val, nvec: Val) -> Val {
    if (hd == -101) {
        cons(xa_air_rt_w1n_dlen8(head(args)), pend)
    } else if (hd == -102) {
        cons(xa_air_rt_w1n_put_d8(head(args), head(tail(args)), head(tail(tail(args)))), pend)
    } else if (hd == -103) {
        cons(xa_air_rt_w1n_swar8_binds(head(args), head(tail(args))), pend)
    } else if (hd > 0) {
        let e = xa_air_rt_w1n_num_lookup(hd, nvec);
        cons(xa_air_rt_pal_ffi_sub(head(tail(e)), xa_air_rt_w1n_zip(head(e), args, None)), pend)
    } else if (hd < 0) {
        let e = xa_air_rt_w1n_num_lookup(al_wrap((0 - hd)), nvec);
        xa_air_rt_w1n_exp_chunks(head(e), head(tail(e)), args, None, pend)
    } else {
        panic!("{}", "xa-air-rt-w1n-expand-hd: template id 0 not allowed in body");
    }
}

/// Expand one symbol-shorthand hit (fixnum tag for built-in $x* or (keys body) pair from stbl) onto pend.
// local
fn xa_air_rt_w1n_expand_sym(hit: Val, args: Val, pend: Val, nvec: Val) -> Val {
    if pairp(hit) {
        cons(xa_air_rt_pal_ffi_sub(head(tail(hit)), xa_air_rt_w1n_zip(head(hit), args, None)), pend)
    } else {
        if (hit == 0) {
            let e = xa_air_rt_w1n_num_lookup(head(args), nvec);
            cons(xa_air_rt_pal_ffi_sub(head(tail(e)), xa_air_rt_w1n_zip(head(e), tail(args), None)), pend)
        } else if (hit == 1) {
            let e = xa_air_rt_w1n_num_lookup(head(args), nvec);
            xa_air_rt_w1n_exp_rows(head(e), head(tail(e)), head(tail(args)), None, pend)
        } else if (hit == 2) {
            xa_air_rt_w1n_exp_i64_binds(args, None, pend)
        } else if (hit == 3) {
            xa_air_rt_w1n_exp_stores(head(args), tail(args), None, pend)
        } else if (hit == 7) {
            xa_air_rt_w1n_exp_params(args, None, pend)
        } else if (hit == 8) {
            cons(cons(sym("let*"), cons(vec![cons(sym("$x2"), head(args))], tail(args))), pend)
        } else if (hit == 9) {
            cons(cons(sym("let"), cons(vec![cons(sym("$x2"), head(args))], tail(args))), pend)
        } else if (hit == 10) {
            xa_air_rt_w1n_exp_sets(args, None, pend)
        } else if (hit == 11) {
            cons(vec![sym("if"), head(args), cons(sym("progn"), tail(args))], pend)
        } else if (hit == 12) {
            cons(cons(sym("if"), cons(vec![sym("!="), head(args), 0], tail(args))), pend)
        } else if (hit == 13) {
            cons(cons(sym("if"), cons(vec![sym("=="), head(args), 0], tail(args))), pend)
        } else {
            cons(vec![sym("if"), head(args), cons(sym("tailcall"), tail(args))], pend)
        }
    }
}

/// Iterative tail-recursive S-expression walker expanding w1n template shorthands (O(1) dispatch).
// local
fn xa_air_rt_w1n_walk(pend: Val, done: Val, stk: Val, nvec: Val, smap: Val) -> Val {
    if pend.is_none() {
        let res = reverse(done);
        if stk.is_none() {
            res
        } else {
            let fr = head(stk);
            xa_air_rt_w1n_walk(head(fr), cons(res, tail(fr)), tail(stk), nvec, smap)
        }
    } else {
        let el = head(pend);
        let rest = tail(pend);
        if pairp(el) {
            let hd = head(el);
            if numberp(hd) {
                xa_air_rt_w1n_walk(xa_air_rt_w1n_expand_num(hd, tail(el), rest, nvec), done, stk, nvec, smap)
            } else if symbolp(hd) {
                let hit = smap.get(hd);
                if hit.is_none() {
                    xa_air_rt_w1n_walk(el, None, cons(cons(rest, done), stk), nvec, smap)
                } else {
                    xa_air_rt_w1n_walk(xa_air_rt_w1n_expand_sym(hit, tail(el), rest, nvec), done, stk, nvec, smap)
                }
            } else {
                xa_air_rt_w1n_walk(el, None, cons(cons(rest, done), stk), nvec, smap)
            }
        } else {
            xa_air_rt_w1n_walk(rest, cons(el, done), stk, nvec, smap)
        }
    }
}

/// Normalize a compact noguard routine header (routine name params ret body...) -> full AIR header.
// local
fn xa_air_rt_w1n_norm_hdr(r: Val) -> Val {
    let r3 = tail(tail(tail(r)));
    if (pairp(r3) && al_eq(head(r3), sym("->"))) {
        r
    } else {
        cons(
            sym("routine"),
            cons(
                head(tail(r)),
                cons(
                    head(tail(tail(r))),
                    cons(sym("->"), cons(vec![head(r3)], cons(vec![sym("attrs"), sym("noguard")], tail(r3))))
                )
            )
        )
    }
}

/// Expand one compact routine entry (full, numeric-template, or compact noguard) into full AIR.
// local
fn xa_air_rt_w1n_expand_one(it: Val, nvec: Val, smap: Val) -> Val {
    let a2 = head(tail(tail(it)));
    let a3 = tail(tail(tail(it)));
    let r = (if (pairp(a3) && al_eq(head(a3), sym("->"))) { it } else { (if numberp(a2) { {
        let e = xa_air_rt_w1n_num_lookup(a2, nvec);
        xa_air_rt_w1n_norm_hdr(xa_air_rt_pal_ffi_sub(head(tail(e)), xa_air_rt_w1n_zip(head(e), cons(head(tail(it)), a3), None)))
    } } else { xa_air_rt_w1n_norm_hdr(it) }) });
    xa_air_rt_w1n_walk(r, None, None, nvec, smap)
}

/// Tail-recursive inner loop over compact routine entries using prebuilt O(1) nvec and smap.
// local
fn xa_air_rt_w1n_expand_loop(rs: Val, nvec: Val, smap: Val, acc: Val) -> Val {
    if rs.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_w1n_expand_loop(tail(rs), nvec, smap, cons(xa_air_rt_w1n_expand_one(head(rs), nvec, smap), acc))
    }
}

/// Public helper expanding a list of compact routine entries onto acc (reversed) in tail position.
pub fn xa_air_rt_w1n_expand_list(rs: Val, ntbl: Val, stbl: Val, acc: Val) -> Val {
    let nvec = xa_air_rt_w1n_fill_nmap(ntbl, HashMap::new());
    let smap = xa_air_rt_w1n_make_smap(stbl);
    xa_air_rt_w1n_expand_loop(rs, nvec, smap, acc)
}

/// Return t if any element of parameter list `ps` is a `($x7 ...)` shorthand (zero allocation).
// local
fn xa_air_rt_w1n_params_has_x7_p(ps: Val) -> Val {
    if ps.is_none() {
        None
    } else {
        let p = head(ps);
        if (pairp(p) && al_eq(head(p), sym("$x7"))) {
            true
        } else {
            xa_air_rt_w1n_params_has_x7_p(tail(ps))
        }
    }
}

/// Expand any ($x7 x...) shorthand inside a routine parameter list without walking the body.
// local
fn xa_air_rt_w1n_exp_param_list(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        if (pairp(p) && al_eq(head(p), sym("$x7"))) {
            xa_air_rt_w1n_exp_param_list(tail(ps), xa_air_rt_w1n_rev_prepend(xa_air_rt_w1n_exp_params(tail(p), None, None), acc))
        } else {
            xa_air_rt_w1n_exp_param_list(tail(ps), cons(p, acc))
        }
    }
}

/// Build a valid lazy AIR routine header form (routine name params -> rets [attrs] (xa-lazy-rt kind it)) with zero body walk.
// local
fn xa_air_rt_w1n_lazy_one(it: Val, kind: Val, nvec: Val) -> Val {
    let nm = head(tail(it));
    let a2 = head(tail(tail(it)));
    let a3 = tail(tail(tail(it)));
    if (pairp(a3) && al_eq(head(a3), sym("->"))) {
        let rets = head(tail(a3));
        let r5 = tail(tail(a3));
        let at = if (pairp(r5) && pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs"))) {
            head(r5)
        } else {
            None
        };
        let ps = if al_truthy(&(xa_air_rt_w1n_params_has_x7_p(a2))) {
            xa_air_rt_w1n_exp_param_list(a2, None)
        } else {
            a2
        };
        let ltag = vec![sym("xa-lazy-rt"), kind, it];
        if at.is_none() {
            vec![sym("routine"), nm, ps, sym("->"), rets, ltag]
        } else {
            vec![sym("routine"), nm, ps, sym("->"), rets, at, ltag]
        }
    } else {
        let hdr3 = if numberp(a2) {
            {
                let e = xa_air_rt_w1n_num_lookup(a2, (if nvec.is_none() { HashMap::new() } else { nvec }));
                let b = head(tail(e));
                let b2 = head(tail(tail(b)));
                let b3 = tail(tail(tail(b)));
                let raw3 = if (pairp(b3) && al_eq(head(b3), sym("->"))) {
                    {
                        let r5 = tail(tail(b3));
                        let at = if (pairp(r5) && pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs"))) {
                            head(r5)
                        } else {
                            None
                        };
                        vec![b2, head(tail(b3)), at]
                    }
                } else {
                    vec![b2, vec![head(b3)], vec![sym("attrs"), sym("noguard")]]
                };
                xa_air_rt_pal_ffi_sub(raw3, xa_air_rt_w1n_zip(head(e), cons(nm, a3), None))
            }
        } else {
            vec![a2, vec![head(a3)], vec![sym("attrs"), sym("noguard")]]
        };
        let p0 = head(hdr3);
        let ps = if al_truthy(&(xa_air_rt_w1n_params_has_x7_p(p0))) {
            xa_air_rt_w1n_exp_param_list(p0, None)
        } else {
            p0
        };
        let rets = head(tail(hdr3));
        let at = head(tail(tail(hdr3)));
        let ltag = vec![sym("xa-lazy-rt"), kind, it];
        if at.is_none() {
            vec![sym("routine"), nm, ps, sym("->"), rets, ltag]
        } else {
            vec![sym("routine"), nm, ps, sym("->"), rets, at, ltag]
        }
    }
}

/// Wrap a list of compact routine entries as zero-body-walk lazy AIR routine forms (tail-recursive).
// local
fn xa_air_rt_w1n_lazy_loop(rs: Val, kind: Val, nvec: Val, acc: Val) -> Val {
    if rs.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_w1n_lazy_loop(tail(rs), kind, nvec, cons(xa_air_rt_w1n_lazy_one(head(rs), kind, nvec), acc))
    }
}

/// Public helper wrapping compact routine entries as lazy AIR forms using O(1) nmap header lookup.
pub fn xa_air_rt_w1n_lazy_list(rs: Val, kind: Val, ntbl: Val, acc: Val) -> Val {
    let nvec = (if ntbl.is_none() { None } else { xa_air_rt_w1n_fill_nmap(ntbl, HashMap::new()) });
    xa_air_rt_w1n_lazy_loop(rs, kind, nvec, acc)
}

/// Index an alist of `(key ...)` template entries into an expected O(1) symbol-keyed map.
pub fn xa_air_rt_w1n_index_tmpls(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        xa_air_rt_w1n_index_tmpls(tail(xs), map_put(m, head(head(xs)), head(xs)))
    }
}

/// Build a lazy routine shell preserving exact `params`, `rets`, and optional `(attrs ...)`.
// local
fn xa_air_rt_w1n_make_shell(nm: Val, params: Val, rets: Val, attrs: Val, kind: Val, it: Val) -> Val {
    let tag = vec![sym("xa-lazy-rt"), kind, it];
    if attrs.is_none() {
        vec![sym("routine"), nm, params, sym("->"), rets, tag]
    } else {
        vec![sym("routine"), nm, params, sym("->"), rets, attrs, tag]
    }
}

/// Public helper wrapping template-based routine parts (hamt-a, hamt-b, pvec) as lazy AIR shells
/// with exact `(params -> rets)` and `(attrs ...)` preserved from `hdr-m` (or from `it` when `hdr-m` is nil).
pub fn xa_air_rt_w1n_lazy_tmpl_parts(parts: Val, items: Val, kind: Val, hdr_m: Val, acc: Val) -> Val {
    if (!items.is_none()) {
        let it = head(items);
        let r = if al_eq(nth(3, it), sym("->")) {
            if hdr_m.is_none() {
                {
                    let r5 = tail(tail(tail(tail(tail(it)))));
                    let at = if (pairp(r5) && pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs"))) {
                        head(r5)
                    } else {
                        None
                    };
                    xa_air_rt_w1n_make_shell(nth(1, it), nth(2, it), nth(4, it), at, kind, it)
                }
            } else {
                it
            }
        } else {
            {
                let h = hdr_m.get(nth(2, it));
                let _ = if h.is_none() {
                    panic!("{}", "xa-air-rt-w1n-lazy-tmpl-parts: unknown template")
                } else {
                    None
                };
                let p0 = nth(1, h);
                let ps = (if al_eq(p0, sym("arg0")) { nth(3, it) } else { (if (pairp(p0) && al_eq(head(p0), sym("app-p3"))) { append(tail(p0), vec![nth(3, it)]) } else { (if (pairp(p0) && al_eq(head(p0), sym("app-ev"))) { append(tail(p0), vec![vec![nth(3, it), sym("val")]]) } else { p0 }) }) });
                xa_air_rt_w1n_make_shell(nth(1, it), ps, nth(2, h), nth(3, h), kind, it)
            }
        };
        xa_air_rt_w1n_lazy_tmpl_parts(parts, tail(items), kind, hdr_m, cons(r, acc))
    } else if parts.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_w1n_lazy_tmpl_parts(tail(parts), head(parts), kind, hdr_m, acc)
    }
}

/// Expand a single `(xa-lazy-rt kind it)` for `$x*` / `ffi` kinds with expected O(1) map cache (zero hit pair allocs).
// local
fn xa_air_rt_w1n_expand_x_cached(kind: Val, it: Val, cm: Val) -> Val {
    let s0 = cm.get("smap");
    let smap1 = (if s0.is_none() { xa_air_rt_w1n_make_smap(xa_air_rt_w1n_stmpl()) } else { s0 });
    let cm1 = (if s0.is_none() { map_put(cm, "smap", smap1) } else { cm });
    let src = (if al_eq(kind, sym("ffi")) { xa_air_rt_pal_ffi_expand(it) } else { it });
    if al_eq(kind, sym("w1n")) {
        let v0 = cm1.get("w1n");
        if v0.is_none() {
            let v1 = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), HashMap::new());
            cons(xa_air_rt_w1n_expand_one(src, v1, smap1), map_put(cm1, "w1n", v1))
        } else {
            cons(xa_air_rt_w1n_expand_one(src, v0, smap1), cm1)
        }
    } else if al_eq(kind, sym("w1d")) {
        let v0 = cm1.get("w1d");
        if v0.is_none() {
            let v1 = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1d_bytes_ntbl(), HashMap::new());
            cons(xa_air_rt_w1n_expand_one(src, v1, smap1), map_put(cm1, "w1d", v1))
        } else {
            cons(xa_air_rt_w1n_expand_one(src, v0, smap1), cm1)
        }
    } else if (al_eq(kind, sym("w2p")) || al_eq(kind, sym("ffi"))) {
        let v0 = cm1.get("emp");
        if v0.is_none() {
            let v1 = HashMap::new();
            cons(xa_air_rt_w1n_expand_one(src, v1, smap1), map_put(cm1, "emp", v1))
        } else {
            cons(xa_air_rt_w1n_expand_one(src, v0, smap1), cm1)
        }
    } else {
        panic!("{}", "xa-air-rt-w1n: unknown lazy routine kind");
    }
}

/// Expand a single (xa-lazy-rt kind it) marker with an immutable map cache.
/// Returns `(expanded-form . updated-cache)`, indexing each lookup table at most once (zero throwaway pairs on hits).
pub fn xa_air_rt_w1n_expand_lazy_tag_cached(ltag: Val, cache: Val) -> Val {
    let kind = head(tail(ltag));
    let it = head(tail(tail(ltag)));
    let cm = (if cache.is_none() { HashMap::new() } else { cache });
    if al_eq(kind, sym("w1f")) {
        let v0 = cm.get("w1f");
        if v0.is_none() {
            let v1 = xa_air_rt_w1f_tmpls();
            cons(xa_air_rt_w1f_expand_one(it, v1), map_put(cm, "w1f", v1))
        } else {
            cons(xa_air_rt_w1f_expand_one(it, v0), cm)
        }
    } else if (al_eq(kind, sym("hamt-a")) || al_eq(kind, sym("hamt-a3"))) {
        let v0 = cm.get("hamt-a");
        let p3 = al_eq(kind, sym("hamt-a3"));
        if v0.is_none() {
            let v1 = xa_air_rt_w1d_hamt_a_tmpls_ctx();
            cons(xa_air_rt_w1d_hamt_a_expand_one(it, v1, p3), map_put(cm, "hamt-a", v1))
        } else {
            cons(xa_air_rt_w1d_hamt_a_expand_one(it, v0, p3), cm)
        }
    } else if al_eq(kind, sym("hamt-b")) {
        let v0 = cm.get("hamt-b");
        if v0.is_none() {
            let v1 = xa_air_rt_w1d_hamt_b_tmpls();
            cons(xa_air_rt_w1d_hamt_b_expand_one(it, v1), map_put(cm, "hamt-b", v1))
        } else {
            cons(xa_air_rt_w1d_hamt_b_expand_one(it, v0), cm)
        }
    } else if al_eq(kind, sym("pvec")) {
        let v0 = cm.get("pvec");
        if v0.is_none() {
            let v1 = xa_air_rt_w1d_pvec_tmpls();
            cons(xa_air_rt_w1d_pvec_expand_one(it, v1), map_put(cm, "pvec", v1))
        } else {
            cons(xa_air_rt_w1d_pvec_expand_one(it, v0), cm)
        }
    } else if al_eq(kind, sym("parse-one")) {
        cons(head(xa_std_parse_lisp(it)), cm)
    } else if al_eq(kind, sym("x64-ew")) {
        cons(xa_air_rt_w1d_x64_ew_expand_one(it), cm)
    } else {
        xa_air_rt_w1n_expand_x_cached(kind, it, cm)
    }
}

/// Expand a single (xa-lazy-rt kind it) marker into its full AIR routine form.
pub fn xa_air_rt_w1n_expand_lazy_tag(ltag: Val) -> Val {
    head(xa_air_rt_w1n_expand_lazy_tag_cached(ltag, None))
}

/// Public helper extracting the lazy tag (xa-lazy-rt kind it) from a routine form, or nil if already expanded.
pub fn xa_air_rt_w1n_form_lazy_tag(f: Val) -> Val {
    if (pairp(f) && al_eq(head(f), sym("routine"))) {
        let r5 = tail(tail(tail(tail(tail(f)))));
        if r5.is_none() {
            None
        } else {
            let b0 = if (pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs"))) {
                (if pairp(tail(r5)) { head(tail(r5)) } else { None })
            } else {
                head(r5)
            };
            if (pairp(b0) && al_eq(head(b0), sym("xa-lazy-rt"))) {
                b0
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Cached variant of `xa-air-rt-w1n-expand-if-lazy`: returns `(expanded-form . updated-cache)`.
pub fn xa_air_rt_w1n_expand_if_lazy_cached(f: Val, cache: Val) -> Val {
    let lt = xa_air_rt_w1n_form_lazy_tag(f);
    if lt.is_none() {
        cons(f, cache)
    } else {
        xa_air_rt_w1n_expand_lazy_tag_cached(lt, cache)
    }
}

/// If `f` is a lazy compact routine form, expand it into full AIR; otherwise return `f` unchanged.
pub fn xa_air_rt_w1n_expand_if_lazy(f: Val) -> Val {
    head(xa_air_rt_w1n_expand_if_lazy_cached(f, None))
}

/// Cached variant of `xa-air-rt-w1n-expand-lazy-body`: returns `(expanded-body . updated-cache)`.
pub fn xa_air_rt_w1n_expand_lazy_body_cached(b: Val, cache: Val) -> Val {
    if (pairp(b) && pairp(head(b)) && al_eq(head(head(b)), sym("xa-lazy-rt"))) {
        let res = xa_air_rt_w1n_expand_lazy_tag_cached(head(b), cache);
        let full = head(res);
        let r5 = tail(tail(tail(tail(tail(full)))));
        cons(
            if (pairp(r5) && pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs"))) {
                tail(r5)
            } else {
                r5
            },
            tail(res)
        )
    } else {
        cons(b, cache)
    }
}

/// If raw routine body `b` is a lazy marker `((xa-lazy-rt kind it))`, expand and return its full AIR body list.
pub fn xa_air_rt_w1n_expand_lazy_body(b: Val) -> Val {
    head(xa_air_rt_w1n_expand_lazy_body_cached(b, None))
}

/// Tail loop expanding lazy routine forms in `fs` while building smap and nvecs at most once on demand.
// local
fn xa_air_rt_w1n_expand_lazy_forms_loop(fs: Val, acc: Val, cache: Val) -> Val {
    if fs.is_none() {
        reverse(acc)
    } else {
        let f = head(fs);
        let lt = xa_air_rt_w1n_form_lazy_tag(f);
        if lt.is_none() {
            xa_air_rt_w1n_expand_lazy_forms_loop(tail(fs), cons(f, acc), cache)
        } else {
            let res = xa_air_rt_w1n_expand_lazy_tag_cached(lt, cache);
            xa_air_rt_w1n_expand_lazy_forms_loop(tail(fs), cons(head(res), acc), tail(res))
        }
    }
}

/// Expand any lazy routine forms in `fs` onto `acc` (reversed) in tail position.
pub fn xa_air_rt_w1n_expand_lazy_forms(fs: Val, acc: Val) -> Val {
    xa_air_rt_w1n_expand_lazy_forms_loop(fs, acc, None)
}

/// Numeric AIR routine/sub-form templates (part 1).
// local
fn xa_air_rt_w1n_ntmpl_1() -> Val {
    vec![
        vec![
            0,
            vec![sym("__name__"), sym("__slow__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                sym("val"),
                vec![
                    sym("$x9"),
                    vec![sym("wa"), vec![sym("val->i64"), sym("a")], sym("wb"), vec![sym("val->i64"), sym("b")]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("fa"), sym("f64"), vec![sym("f"), 0.0]],
                            vec![sym("fb"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("$x1"),
                            20,
                            vec![vec![sym("wa"), sym("fa"), sym("__slow__")], vec![sym("wb"), sym("fb"), sym("__slow__")]]
                        ],
                        sym("__body__")
                    ]
                ]
            ]
        ],
        vec![
            1,
            vec![sym("__name__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                sym("val"),
                vec![
                    sym("let"),
                    vec![
                        vec![sym("fa"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("a")]],
                        vec![sym("fb"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("b")]]
                    ],
                    sym("__body__")
                ]
            ]
        ],
        vec![
            2,
            vec![sym("__name__"), sym("__op__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("a"), sym("val")]],
                sym("val"),
                vec![
                    sym("let"),
                    vec![vec![sym("fa"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("a")]]],
                    vec![sym("$x27"), vec![sym("__op__"), sym("fa")]]
                ]
            ]
        ],
        vec![
            3,
            vec![sym("__name__"), sym("__mode__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("x"), sym("f64")]],
                sym("f64"),
                vec![sym("tailcall"), "rt_soft_f64_round", sym("x"), sym("__mode__")]
            ]
        ],
        vec![
            4,
            vec![sym("__name__"), sym("__ty__"), sym("__n__"), sym("__c0__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("a"), sym("__ty__")], vec![sym("b"), sym("__ty__")], vec![sym("c"), sym("__ty__")]],
                sym("__ty__"),
                vec![
                    sym("impl"),
                    vec![
                        sym("$x1"),
                        sym("__c0__"),
                        vec![
                            vec![sym("x86-64"), sym("__n__"), 0],
                            vec![sym("wasm32"), sym("__n__"), 2],
                            vec![sym("portable"), sym("__n__"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            5,
            vec![sym("__name__"), sym("__fn__"), sym("__ty__"), sym("__n__"), sym("__w__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("$x7"), sym("buf")]],
                sym("i64"),
                vec![
                    sym("$x9"),
                    vec![sym("i"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("__n__")],
                        vec![
                            sym("$x9"),
                            vec![sym("off"), vec![sym("*"), sym("i"), sym("__w__")]],
                            vec![
                                sym("store"),
                                sym("__ty__"),
                                vec![sym("i64->ptr"), sym("buf")],
                                sym("off"),
                                vec![
                                    sym("call"),
                                    sym("__fn__"),
                                    vec![sym("load"), sym("__ty__"), vec![sym("i64->ptr"), sym("buf")], sym("off")],
                                    vec![sym("load"), sym("__ty__"), vec![sym("i64->ptr"), sym("buf")], vec![sym("+"), sym("off"), 16]],
                                    vec![sym("load"), sym("__ty__"), vec![sym("i64->ptr"), sym("buf")], vec![sym("+"), sym("off"), 32]]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("buf")]
            ]
        ],
        vec![
            6,
            vec![sym("__name__"), sym("__tg__"), sym("__v__"), sym("__ty__"), sym("__fn__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("s"), sym("val")], vec![sym("idx"), sym("val")]],
                sym("val"),
                vec![
                    sym("$x9"),
                    vec![sym("ws"), vec![sym("val->i64"), sym("s")], sym("wi"), vec![sym("val->i64"), sym("idx")]],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                        vec![sym("call-void"), "rt_err_not_num"],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                        vec![sym("call-void"), "rt_err_type"],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("hdr"), vec![sym("$x6"), vec![sym("-"), sym("ws"), 5], 0]],
                        vec![
                            sym("$x11"),
                            vec![sym("!="), vec![sym("and"), sym("hdr"), 248], sym("__tg__")],
                            vec![sym("call-void"), "rt_err_type"],
                            vec![sym("ret"), vec![None]]
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("i"),
                                vec![sym("sar"), sym("wi"), 3],
                                sym("n"),
                                vec![sym("shr"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 8], 3]
                            ],
                            vec![sym("$x15"), vec![sym("<"), sym("i"), 0], sym("i"), vec![sym("+"), sym("i"), sym("n")]],
                            vec![
                                sym("$x11"),
                                vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                                vec![sym("call-void"), "rt_prim_oob"],
                                vec![sym("ret"), vec![None]]
                            ],
                            vec![
                                sym("$x13"),
                                sym("i"),
                                vec![
                                    sym("ret"),
                                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]], 8]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("__v__"),
                                        sym("__ty__"),
                                        vec![
                                            sym("load"),
                                            sym("__ty__"),
                                            vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]],
                                            vec![sym("+"), 8, vec![sym("*"), sym("i"), 8]]
                                        ]
                                    ]
                                ],
                                vec![sym("tailcall"), sym("__fn__"), sym("__v__")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            7,
            vec![sym("__name__"), sym("__params__"), sym("__n__"), sym("__fn__"), sym("__a__")],
            vec![
                sym("routine"),
                sym("__name__"),
                sym("__params__"),
                sym("->"),
                vec![sym("f64")],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("__n__"), 1]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("has_avx"), vec![sym("$x6"), vec![sym("sym-addr"), "rt_has_avx2_fma"], 0]],
                    vec![
                        sym("$x16"),
                        vec![sym("<"), sym("__n__"), 16384],
                        sym("__fn__"),
                        vec![sym("$x1"), 25, sym("__a__")],
                        0,
                        sym("__n__"),
                        sym("has_avx")
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ch"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("__n__"), 2], -8]],
                            vec![
                                sym("c0"),
                                sym("f64"),
                                vec![sym("call"), sym("__fn__"), vec![sym("$x1"), 25, sym("__a__")], 0, sym("ch"), sym("has_avx")]
                            ],
                            vec![
                                sym("c1"),
                                sym("f64"),
                                vec![
                                    sym("call"),
                                    sym("__fn__"),
                                    vec![sym("$x1"), 25, sym("__a__")],
                                    sym("ch"),
                                    sym("ch"),
                                    sym("has_avx")
                                ]
                            ],
                            vec![
                                sym("c2"),
                                sym("f64"),
                                vec![
                                    sym("call"),
                                    sym("__fn__"),
                                    vec![sym("$x1"), 25, sym("__a__")],
                                    vec![sym("*"), sym("ch"), 2],
                                    sym("ch"),
                                    sym("has_avx")
                                ]
                            ],
                            vec![sym("s3"), sym("i64"), vec![sym("*"), sym("ch"), 3]],
                            vec![
                                sym("c3"),
                                sym("f64"),
                                vec![
                                    sym("call"),
                                    sym("__fn__"),
                                    vec![sym("$x1"), 25, sym("__a__")],
                                    sym("s3"),
                                    vec![sym("-"), sym("__n__"), sym("s3")],
                                    sym("has_avx")
                                ]
                            ]
                        ],
                        vec![
                            sym("ret"),
                            vec![sym("fadd"), vec![sym("fadd"), sym("c0"), sym("c1")], vec![sym("fadd"), sym("c2"), sym("c3")]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            8,
            vec![sym("__name__"), sym("__a__"), sym("__b__"), sym("__c0__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("$x7"), sym("w0"), sym("q")]],
                sym("i64"),
                vec![sym("$x1"), 25, sym("__a__")],
                vec![
                    sym("$x8"),
                    vec![
                        sym("lz"),
                        vec![sym("clz"), sym("w0")],
                        sym("w"),
                        vec![sym("shl"), sym("w0"), sym("lz")],
                        sym("exp2_base"),
                        0,
                        sym("elo"),
                        0,
                        sym("ehi"),
                        0
                    ],
                    vec![sym("if"), vec![sym(">="), sym("q"), 0], sym("__b__"), sym("__c0__")],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("hi_w"),
                            vec![sym("$x28"), sym("ehi"), 3, vec![sym("shr"), sym("elo"), 61]],
                            sym("lo_w"),
                            vec![sym("shl"), sym("elo"), 3],
                            sym("p0_hi"),
                            vec![sym("umulh"), sym("w"), sym("lo_w")],
                            sym("p1_lo"),
                            vec![sym("*"), sym("w"), sym("hi_w")],
                            sym("p1_hi"),
                            vec![sym("umulh"), sym("w"), sym("hi_w")],
                            sym("mid_sum"),
                            vec![sym("+"), sym("p1_lo"), sym("p0_hi")],
                            sym("carry"),
                            vec![sym("$x25"), vec![sym("u<"), sym("mid_sum"), sym("p1_lo")]],
                            sym("upper"),
                            vec![sym("+"), sym("p1_hi"), sym("carry")],
                            sym("u_low9"),
                            vec![sym("and"), sym("upper"), 511]
                        ],
                        vec![
                            sym("$x14"),
                            vec![sym("and"), vec![sym("=="), sym("u_low9"), 511], vec![sym("u>="), sym("mid_sum"), -16]],
                            -1
                        ],
                        vec![
                            sym("$x14"),
                            vec![sym("and"), vec![sym("=="), sym("u_low9"), 0], vec![sym("u<"), sym("mid_sum"), 16]],
                            -1
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("msb"),
                                vec![sym("shr"), sym("upper"), 63],
                                sym("bexp"),
                                vec![sym("$x40"), sym("exp2_base"), sym("msb"), 1075]
                            ],
                            vec![sym("$x14"), vec![sym("<="), sym("bexp"), 0], -1],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("mant"),
                                    vec![sym("shr"), sym("upper"), vec![sym("+"), 9, sym("msb")]],
                                    sym("half_bit"),
                                    vec![sym("and"), sym("mant"), 1]
                                ],
                                vec![sym("set!"), sym("mant"), vec![sym("shr"), vec![sym("+"), sym("mant"), sym("half_bit")], 1]],
                                vec![
                                    sym("$x11"),
                                    vec![sym("!="), vec![sym("shr"), sym("mant"), 53], 0],
                                    vec![sym("set!"), sym("mant"), vec![sym("shr"), sym("mant"), 1]],
                                    vec![sym("$x23"), sym("bexp"), 1]
                                ],
                                vec![sym("$x14"), vec![sym(">="), sym("bexp"), 2047], 9218868437227405312],
                                vec![
                                    sym("ret"),
                                    vec![sym("$x28"), sym("bexp"), 52, vec![sym("and"), sym("mant"), 4503599627370495]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            9,
            vec![sym("__name__"), sym("__params__"), sym("__ty__"), sym("__a__"), sym("__ret__")],
            vec![
                sym("routine"),
                sym("__name__"),
                sym("__params__"),
                sym("->"),
                vec![sym("__ty__")],
                vec![sym("attrs"), sym("noguard"), sym("noreturn")],
                sym("__a__"),
                vec![sym("ret"), sym("__ret__")]
            ]
        ],
        vec![
            10,
            vec![sym("__name__"), sym("__params__"), sym("__n__"), sym("__a__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__name__"),
                sym("__params__"),
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("__n__"), 1]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("totb"),
                            vec![sym("+"), 16, vec![sym("*"), sym("__n__"), 8]],
                            sym("p"),
                            vec![sym("call"), "rt_alloc", sym("totb")]
                        ],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                        vec![sym("$x1"), 25, sym("__a__")]
                    ],
                    vec![sym("$x3"), sym("pp"), 0, vec![sym("$x28"), sym("totb"), 8, 56], 8, sym("__n__")],
                    vec![sym("$x1"), 25, sym("__body__")]
                ]
            ]
        ]
    ]
}

/// Numeric AIR routine/sub-form templates (part 2).
// local
fn xa_air_rt_w1n_ntmpl_2() -> Val {
    vec![
        vec![
            20,
            vec![sym("__w__"), sym("__f__"), sym("__slow__")],
            vec![
                vec![
                    sym("$x13"),
                    vec![sym("and"), sym("__w__"), 7],
                    vec![sym("set!"), sym("__f__"), vec![sym("i64->f64"), vec![sym("sar"), sym("__w__"), 3]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), vec![sym("and"), sym("__w__"), 7], 5],
                            vec![sym("=="), vec![sym("$x42"), sym("__w__")], 216]
                        ],
                        vec![
                            sym("set!"),
                            sym("__f__"),
                            vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("__w__"), 5]], 8]
                        ],
                        vec![sym("tailcall"), sym("__slow__"), sym("a"), sym("b")]
                    ]
                ]
            ]
        ],
        vec![21, vec![sym("__op__")], vec![sym("$x27"), vec![sym("__op__"), sym("fa"), sym("fb")]]],
        vec![
            22,
            vec![sym("__op__")],
            vec![
                sym("ret"),
                vec![sym("if"), vec![sym("__op__"), sym("fa"), sym("fb")], vec![sym("true")], vec![None]]
            ]
        ],
        vec![
            23,
            vec![sym("__a__"), sym("__n__"), sym("__mode__")],
            vec![
                vec![
                    sym("__a__"),
                    vec![
                        sym("ret"),
                        vec![
                            sym("bits->f64"),
                            vec![
                                sym("call"),
                                "rt_fmx_soft_core",
                                vec![sym("f64->bits"), sym("a")],
                                vec![sym("f64->bits"), sym("b")],
                                vec![sym("f64->bits"), sym("c")],
                                52,
                                sym("__n__"),
                                sym("__mode__")
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            24,
            vec![sym("__a__"), sym("__n__"), sym("__mode__")],
            vec![
                vec![
                    sym("__a__"),
                    vec![
                        sym("ret"),
                        vec![
                            sym("bits->f32"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call"),
                                    "rt_fmx_soft_core",
                                    vec![sym("zext"), sym("i64"), vec![sym("f32->bits"), sym("a")]],
                                    vec![sym("zext"), sym("i64"), vec![sym("f32->bits"), sym("b")]],
                                    vec![sym("zext"), sym("i64"), vec![sym("f32->bits"), sym("c")]],
                                    23,
                                    sym("__n__"),
                                    sym("__mode__")
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![25, vec![sym("__v__")], vec![sym("__v__")]],
        vec![
            26,
            vec![
                sym("__a__"),
                sym("__r1__"),
                sym("__r2__"),
                sym("__r3__"),
                sym("__p1__"),
                sym("__p2__"),
                sym("__v__")
            ],
            vec![
                vec![
                    sym("$x2"),
                    sym("__r1__"),
                    vec![sym("$x19"), sym("__a__"), 109951163, 40],
                    sym("__r2__"),
                    vec![sym("$x20"), sym("__r1__"), vec![sym("$x18"), sym("__a__"), sym("__r1__"), 10000], 32],
                    sym("__r3__"),
                    vec![sym("and"), vec![sym("$x19"), sym("__r2__"), 10486, 20], 545460846719],
                    sym("__p1__"),
                    vec![sym("+"), vec![sym("shl"), sym("__r2__"), 16], vec![sym("*"), sym("__r3__"), -6553599]],
                    sym("__p2__"),
                    vec![sym("and"), vec![sym("$x19"), sym("__p1__"), 103, 10], 4222189076152335],
                    sym("__v__"),
                    vec![
                        sym("$x40"),
                        vec![sym("shl"), sym("__p1__"), 8],
                        vec![sym("*"), sym("__p2__"), -2559],
                        3472328296227680304
                    ]
                ]
            ]
        ],
        vec![
            27,
            vec![sym("__a__"), sym("__v__")],
            vec![
                vec![
                    sym("$x1"),
                    26,
                    vec![vec![sym("__a__"), sym("sw_h"), sym("sw_v"), sym("sw_t"), sym("sw_w"), sym("sw_d"), sym("__v__")]]
                ]
            ]
        ],
        vec![
            33,
            vec![sym("__w__"), sym("__fn__")],
            vec![
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("__w__"), 7], 5],
                        vec![sym("!="), vec![sym("$x42"), sym("__w__")], 56]
                    ],
                    sym("__fn__"),
                    sym("__w__")
                ]
            ]
        ],
        vec![
            36,
            vec![sym("__a__"), sym("__r2__"), sym("__r1__"), sym("__r__")],
            vec![
                vec![
                    sym("$x2"),
                    sym("__r2__"),
                    vec![sym("*"), sym("__a__"), sym("ehi")],
                    sym("__r1__"),
                    vec![sym("umulh"), sym("__a__"), sym("ehi")],
                    sym("__r__"),
                    vec![sym("+"), sym("__r2__"), vec![sym("umulh"), sym("__a__"), sym("elo")]]
                ]
            ]
        ],
        vec![
            52,
            vec![sym("__a__"), sym("__b__"), sym("__n__")],
            vec![
                vec![
                    sym("$x9"),
                    vec![sym("qvp"), sym("__a__"), sym("qvm"), sym("__b__")],
                    vec![
                        sym("$x11"),
                        vec![sym("u>"), sym("qvp"), sym("qvm")],
                        vec![sym("$x10"), sym("vp"), sym("qvp"), sym("vm"), sym("qvm")],
                        vec![sym("$x23"), sym("jf"), sym("__n__")]
                    ]
                ]
            ]
        ],
        vec![
            55,
            vec![sym("__fn__"), sym("__tg__"), sym("__len__"), sym("__body__")],
            vec![
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u<"), sym("end"), sym("hp")],
                        vec![sym("u>"), sym("end"), vec![sym("hl-get")]]
                    ],
                    sym("__fn__")
                ],
                vec![sym("hp-set"), sym("end")],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("hp")]]],
                    vec![sym("$x3"), sym("p"), 0, sym("__tg__"), 8, sym("__len__")],
                    vec![sym("$x1"), 25, sym("__body__")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp"), 2]]]
                ]
            ]
        ],
        vec![
            63,
            vec![sym("__a__")],
            vec![
                vec![sym("store"), sym("i8"), sym("buf"), sym("out"), sym("__a__")],
                vec![sym("$x23"), sym("out"), 1]
            ]
        ],
        vec![
            65,
            vec![sym("__a__"), sym("__b__")],
            vec![
                vec![
                    sym("$x14"),
                    vec![sym("u>"), sym("__a__"), sym("inf")],
                    vec![sym("or"), sym("__b__"), sym("quiet")]
                ]
            ]
        ],
        vec![
            66,
            vec![sym("__a__"), sym("__b__")],
            vec![
                vec![
                    sym("$x14"),
                    vec![
                        sym("and"),
                        vec![sym("u>"), sym("__a__"), sym("inf")],
                        vec![sym("=="), vec![sym("and"), sym("__b__"), sym("quiet")], 0]
                    ],
                    vec![sym("or"), sym("__b__"), sym("quiet")]
                ]
            ]
        ],
        vec![
            67,
            vec![sym("__a__"), sym("__b__")],
            vec![vec![sym("$x14"), vec![sym("u>"), sym("__a__"), sym("inf")], sym("__b__")]]
        ],
        vec![
            80,
            vec![sym("__a__"), sym("__b__"), sym("__c0__"), sym("__c1__"), sym("__op__")],
            vec![
                vec![
                    sym("while"),
                    vec![sym("__a__"), sym("k"), sym("__b__")],
                    vec![sym("set!"), sym("x"), vec![sym("__c0__"), sym("x"), sym("__c1__")]],
                    vec![sym("set!"), sym("k"), vec![sym("__op__"), sym("k"), sym("__b__")]]
                ]
            ]
        ]
    ]
}

/// Symbol shorthand AIR templates (part 1).
// local
fn xa_air_rt_w1n_stmpl_1() -> Val {
    vec![
        vec![
            sym("$x4"),
            vec![sym("__dp__"), sym("__n__"), sym("__v__")],
            vec![
                sym("store"),
                sym("i8"),
                sym("__dp__"),
                sym("__n__"),
                vec![sym("trunc"), sym("i8"), sym("__v__")]
            ]
        ],
        vec![
            sym("$x5"),
            vec![sym("__p__"), sym("__a__")],
            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("__p__"), sym("__a__")]]
        ],
        vec![
            sym("$x6"),
            vec![sym("__p__"), sym("__a__")],
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("__p__")], sym("__a__")]
        ],
        vec![
            sym("$x14"),
            vec![sym("__a__"), sym("__b__")],
            vec![sym("if"), sym("__a__"), vec![sym("ret"), sym("__b__")]]
        ],
        vec![
            sym("$x15"),
            vec![sym("__a__"), sym("__b__"), sym("__c0__")],
            vec![sym("if"), sym("__a__"), vec![sym("set!"), sym("__b__"), sym("__c0__")]]
        ],
        vec![
            sym("$x17"),
            vec![sym("__a__"), sym("__b__"), sym("__c0__")],
            vec![sym("shr"), vec![sym("umulh"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        vec![
            sym("$x18"),
            vec![sym("__a__"), sym("__b__"), sym("__c0__")],
            vec![sym("-"), sym("__a__"), vec![sym("*"), sym("__b__"), sym("__c0__")]]
        ],
        vec![
            sym("$x19"),
            vec![sym("__a__"), sym("__b__"), sym("__c0__")],
            vec![sym("shr"), vec![sym("*"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        vec![
            sym("$x20"),
            vec![sym("__a__"), sym("__b__"), sym("__c0__")],
            vec![sym("or"), sym("__a__"), vec![sym("shl"), sym("__b__"), sym("__c0__")]]
        ],
        vec![
            sym("$x21"),
            vec![sym("__a__"), sym("__b__"), sym("__c0__")],
            vec![sym("and"), vec![sym("shr"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        vec![
            sym("$x22"),
            vec![sym("__a__"), sym("__b__"), sym("__c0__")],
            vec![sym("+"), vec![sym("*"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        vec![
            sym("$x23"),
            vec![sym("__v__"), sym("__a__")],
            vec![sym("set!"), sym("__v__"), vec![sym("+"), sym("__v__"), sym("__a__")]]
        ],
        vec![
            sym("$x24"),
            vec![sym("__v__"), sym("__a__")],
            vec![sym("set!"), sym("__v__"), vec![sym("-"), sym("__v__"), sym("__a__")]]
        ],
        vec![sym("$x25"), vec![sym("__a__")], vec![sym("select"), sym("__a__"), 1, 0]],
        vec![sym("$x27"), vec![sym("__a__")], vec![sym("tailcall"), "rt_f64_box", sym("__a__")]],
        vec![
            sym("$x28"),
            vec![sym("__a__"), sym("__b__"), sym("__c0__")],
            vec![sym("or"), vec![sym("shl"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        vec![
            sym("$x29"),
            vec![sym("__p__"), sym("__a__")],
            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("__p__"), sym("__a__")]]
        ],
        vec![
            sym("$x30"),
            vec![sym("__a__")],
            vec![
                sym("load"),
                sym("i16"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("tbl_i"), vec![sym("shl"), sym("__a__"), 1]]],
                0
            ]
        ],
        vec![
            sym("$x31"),
            vec![sym("__a__"), sym("__dp__"), sym("__n__")],
            vec![
                sym("let*"),
                vec![vec![sym("$x1"), 27, vec![vec![sym("__a__"), sym("d8_w")]]]],
                vec![sym("store"), sym("i64"), sym("__dp__"), sym("__n__"), sym("d8_w")]
            ]
        ],
        vec![
            sym("$x32"),
            vec![sym("__a__"), sym("__dp__")],
            vec![
                sym("if"),
                vec![sym("u<"), sym("__a__"), 100],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("__a__"), 10],
                    vec![sym("$x4"), sym("__dp__"), 0, vec![sym("+"), sym("__a__"), 48]],
                    vec![sym("store"), sym("i16"), sym("__dp__"), 0, vec![sym("$x30"), sym("__a__")]]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("d4_h"),
                        vec![sym("$x19"), sym("__a__"), 5243, 19],
                        sym("d4_l"),
                        vec![sym("$x18"), sym("__a__"), sym("d4_h"), 100]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("d4_h"), 10],
                        vec![
                            sym("progn"),
                            vec![sym("$x4"), sym("__dp__"), 0, vec![sym("+"), sym("d4_h"), 48]],
                            vec![sym("store"), sym("i16"), sym("__dp__"), 1, vec![sym("$x30"), sym("d4_l")]]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i16"), sym("__dp__"), 0, vec![sym("$x30"), sym("d4_h")]],
                            vec![sym("store"), sym("i16"), sym("__dp__"), 2, vec![sym("$x30"), sym("d4_l")]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x33"),
            vec![sym("__a__"), sym("__op__")],
            vec![
                sym("if"),
                vec![sym("u<"), sym("__a__"), 10000],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("__a__"), 100],
                    vec![sym("__op__"), vec![sym("u<"), sym("__a__"), 10], 1, 2],
                    vec![sym("__op__"), vec![sym("u<"), sym("__a__"), 1000], 3, 4]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("__a__"), 1000000],
                    vec![sym("__op__"), vec![sym("u<"), sym("__a__"), 100000], 5, 6],
                    vec![sym("__op__"), vec![sym("u<"), sym("__a__"), 10000000], 7, 8]
                ]
            ]
        ],
        vec![
            sym("$x34"),
            vec![sym("__a__")],
            vec![
                sym("if"),
                vec![sym("u<"), sym("__a__"), 100],
                vec![sym("select"), vec![sym("u<"), sym("__a__"), 10], 1, 2],
                vec![sym("select"), vec![sym("u<"), sym("__a__"), 1000], 3, 4]
            ]
        ],
        vec![
            sym("$x35"),
            vec![sym("__r__"), sym("__r1__"), sym("__r2__")],
            vec![
                sym("or"),
                vec![sym("shr"), sym("__r__"), sym("jj")],
                vec![
                    sym("shl"),
                    vec![sym("+"), sym("__r1__"), vec![sym("$x25"), vec![sym("u<"), sym("__r__"), sym("__r2__")]]],
                    sym("sh")
                ]
            ]
        ],
        vec![
            sym("$x37"),
            vec![sym("__v__"), sym("__w__")],
            vec![
                sym("while"),
                vec![sym("or"), vec![sym(">"), sym("__v__"), 0], vec![sym("=="), sym("__w__"), 24]],
                vec![
                    sym("$x9"),
                    vec![sym("q"), vec![sym("$x17"), sym("__v__"), sym("m10"), 3]],
                    vec![sym("$x24"), sym("__w__"), 1],
                    vec![
                        sym("$x4"),
                        sym("digs"),
                        sym("__w__"),
                        vec![sym("+"), vec![sym("$x18"), sym("__v__"), sym("q"), 10], 48]
                    ],
                    vec![sym("set!"), sym("__v__"), sym("q")]
                ]
            ]
        ],
        vec![
            sym("$x39"),
            vec![sym("__fn__"), sym("__n__"), sym("__body__")],
            vec![
                sym("$x8"),
                vec![sym("cur"), vec![sym("hp-get")], sym("nxt"), vec![sym("+"), sym("cur"), sym("totb")]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u<"), sym("nxt"), sym("cur")],
                        vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                    ],
                    sym("__fn__")
                ],
                vec![sym("hp-set"), sym("nxt")],
                vec![
                    sym("$x3"),
                    vec![sym("i64->ptr"), sym("cur")],
                    0,
                    vec![sym("$x28"), sym("totb"), 8, 56],
                    8,
                    sym("__n__")
                ],
                vec![sym("$x1"), 25, sym("__body__")]
            ]
        ],
        vec![
            sym("$x40"),
            vec![sym("__a__"), sym("__b__"), sym("__c0__")],
            vec![sym("+"), vec![sym("+"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        vec![
            sym("$x42"),
            vec![sym("__w__")],
            vec![sym("and"), vec![sym("$x6"), vec![sym("-"), sym("__w__"), 5], 0], 248]
        ],
        vec![
            sym("$x45"),
            vec![sym("__p__"), sym("__a__"), sym("__v__")],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
        ],
        vec![
            sym("$x48"),
            vec![sym("__p__"), sym("__a__"), sym("__v__")],
            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
        ],
        vec![
            sym("$x50"),
            vec![sym("__p__"), sym("__a__"), sym("__v__")],
            vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
        ],
        vec![
            sym("$x51"),
            vec![sym("__p__"), sym("__a__"), sym("__v__")],
            vec![sym("store"), sym("i32"), vec![sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
        ]
    ]
}

/// Compact f64 ops and u64 format routines (part 1).
// local
fn xa_air_rt_w1n_grpa_1() -> Val {
    vec![
        vec![sym("routine"), "rt_b_f64_add", 0, "rt_w1n_f64_add_slow", vec![sym("$x0"), 21, sym("fadd")]],
        vec![sym("routine"), "rt_w1n_f64_add_slow", 1, vec![sym("$x0"), 21, sym("fadd")]],
        vec![sym("routine"), "rt_b_f64_sub", 0, "rt_w1n_f64_sub_slow", vec![sym("$x0"), 21, sym("fsub")]],
        vec![sym("routine"), "rt_w1n_f64_sub_slow", 1, vec![sym("$x0"), 21, sym("fsub")]],
        vec![sym("routine"), "rt_b_f64_mul", 0, "rt_w1n_f64_mul_slow", vec![sym("$x0"), 21, sym("fmul")]],
        vec![sym("routine"), "rt_w1n_f64_mul_slow", 1, vec![sym("$x0"), 21, sym("fmul")]],
        vec![sym("routine"), "rt_b_f64_div", 0, "rt_w1n_f64_div_slow", vec![sym("$x0"), 21, sym("fdiv")]],
        vec![sym("routine"), "rt_w1n_f64_div_slow", 1, vec![sym("$x0"), 21, sym("fdiv")]],
        vec![sym("routine"), "rt_b_f64_lt", 0, "rt_w1n_f64_lt_slow", vec![sym("$x0"), 22, sym("f<")]],
        vec![sym("routine"), "rt_w1n_f64_lt_slow", 1, vec![sym("$x0"), 22, sym("f<")]],
        vec![sym("routine"), "rt_b_f64_gt", 0, "rt_w1n_f64_gt_slow", vec![sym("$x0"), 22, sym("f>")]],
        vec![sym("routine"), "rt_w1n_f64_gt_slow", 1, vec![sym("$x0"), 22, sym("f>")]],
        vec![sym("routine"), "rt_b_f64_eq", 0, "rt_w1n_f64_eq_slow", vec![sym("$x0"), 22, sym("f==")]],
        vec![sym("routine"), "rt_w1n_f64_eq_slow", 1, vec![sym("$x0"), 22, sym("f==")]],
        vec![
            sym("routine"),
            "rt_b_f64_vec_sum_u",
            vec![vec![sym("v"), sym("val")]],
            sym("f64"),
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![sym("$x1"), 33, vec![vec![sym("w"), "rt_w1n_err_not_f64v_f64"]]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("n"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                        ]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![sym(">="), sym("n"), 16384],
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                        ],
                        "rt_w1n_f64_sum_u_big",
                        sym("v"),
                        sym("n")
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_f64_sum_chunk",
                        sym("v"),
                        0,
                        sym("n"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_f64_sum_u_big",
            7,
            vec![vec![sym("v"), sym("val")], vec![sym("n"), sym("i64")]],
            sym("n"),
            "rt_w1d_f64_sum_chunk",
            vec![vec![sym("v")]]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_dot_u",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("f64"),
            vec![
                sym("$x9"),
                vec![sym("wa"), vec![sym("val->i64"), sym("a")], sym("wb"), vec![sym("val->i64"), sym("b")]],
                vec![
                    sym("$x1"),
                    33,
                    vec![vec![sym("wa"), "rt_w1n_err_not_f64v_f64"], vec![sym("wb"), "rt_w1n_err_not_f64v_f64"]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("na"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 8]
                        ]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("!="),
                            sym("na"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 5]], 8]
                        ],
                        "rt_w1n_prim_oob_f64"
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![sym(">="), sym("na"), 16384],
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                        ],
                        "rt_w1n_f64_dot_u_big",
                        sym("a"),
                        sym("b"),
                        sym("na")
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_f64_dot_chunk",
                        sym("a"),
                        sym("b"),
                        0,
                        sym("na"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_f64_dot_u_big",
            7,
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")], vec![sym("na"), sym("i64")]],
            sym("na"),
            "rt_w1d_f64_dot_chunk",
            vec![vec![sym("a")], vec![sym("b")]]
        ],
        vec![
            sym("routine"),
            "rt_w1n_err_not_f64v_f64",
            9,
            vec![vec![sym("w"), sym("i64")]],
            sym("f64"),
            vec![sym("call-void"), "rt_err_not_f64v", sym("w")],
            vec![sym("f"), 0.0]
        ],
        vec![
            sym("routine"),
            "rt_w1n_prim_oob_f64",
            9,
            None,
            sym("f64"),
            vec![sym("call-void"), "rt_prim_oob"],
            vec![sym("f"), 0.0]
        ],
        vec![
            sym("routine"),
            "rt_w1n_err_not_f64_val",
            9,
            vec![vec![sym("w"), sym("i64")]],
            sym("val"),
            vec![sym("call-void"), "rt_err_not_f64", sym("w")],
            vec![None]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_axpy_u",
            vec![vec![sym("sc"), sym("f64")], vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
            sym("val"),
            vec![
                sym("$x9"),
                vec![sym("wx"), vec![sym("val->i64"), sym("x")], sym("wy"), vec![sym("val->i64"), sym("y")]],
                vec![
                    sym("$x1"),
                    33,
                    vec![vec![sym("wx"), "rt_w1d_err_not_f64v_val"], vec![sym("wy"), "rt_w1d_err_not_f64v_val"]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("nx"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wx"), 5]], 8]
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym("!="), sym("nx"), vec![sym("$x6"), vec![sym("-"), sym("wy"), 5], 8]],
                        "rt_prim_oob_val"
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        "rt_w1n_f64_vec_axpy_u_slow",
                        sym("sc"),
                        sym("x"),
                        sym("y"),
                        sym("nx")
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("totb"),
                            vec![sym("+"), 16, vec![sym("shl"), sym("nx"), 3]],
                            sym("cur"),
                            vec![sym("hp-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("cur"), sym("totb")]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym("u<"), sym("nxt"), sym("cur")],
                                vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                            ],
                            "rt_w1n_f64_vec_axpy_u_slow",
                            sym("sc"),
                            sym("x"),
                            sym("y"),
                            sym("nx")
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("$x3"),
                            vec![sym("i64->ptr"), sym("cur")],
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56],
                            8,
                            sym("nx")
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("has_avx"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                                ]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_f64_axpy_lanes",
                                vec![sym("+"), sym("cur"), 16],
                                vec![sym("+"), sym("wx"), 11],
                                vec![sym("+"), sym("wy"), 11],
                                vec![sym("if"), vec![sym("!="), sym("has_avx"), 0], vec![sym("shr"), sym("nx"), 2], 0],
                                vec![sym("if"), vec![sym("!="), sym("has_avx"), 0], vec![sym("and"), sym("nx"), 3], sym("nx")],
                                sym("sc"),
                                vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_f64_vec_axpy_u_slow",
            10,
            vec![
                vec![sym("sc"), sym("f64")],
                vec![sym("x"), sym("val")],
                vec![sym("y"), sym("val")],
                vec![sym("nx"), sym("i64")]
            ],
            sym("nx"),
            vec![
                vec![
                    vec![
                        sym("has_avx"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                    ]
                ]
            ],
            vec![
                vec![
                    vec![
                        sym("tailcall"),
                        "rt_w1d_f64_axpy_lanes",
                        vec![sym("+"), sym("p"), 16],
                        vec![sym("+"), vec![sym("val->i64"), sym("x")], 11],
                        vec![sym("+"), vec![sym("val->i64"), sym("y")], 11],
                        vec![sym("if"), vec![sym("!="), sym("has_avx"), 0], vec![sym("shr"), sym("nx"), 2], 0],
                        vec![sym("if"), vec![sym("!="), sym("has_avx"), 0], vec![sym("and"), sym("nx"), 3], sym("nx")],
                        sym("sc"),
                        vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_f64_vec_axpy_u",
            vec![vec![sym("sc"), sym("f64")], vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
            sym("val"),
            vec![
                sym("$x16"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                "rt_b_f64_vec_axpy_u",
                sym("sc"),
                sym("x"),
                sym("y")
            ],
            vec![
                sym("$x9"),
                vec![sym("wx"), vec![sym("val->i64"), sym("x")], sym("wy"), vec![sym("val->i64"), sym("y")]],
                vec![
                    sym("$x1"),
                    33,
                    vec![vec![sym("wx"), "rt_w1d_err_not_f64v_val"], vec![sym("wy"), "rt_w1d_err_not_f64v_val"]]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("oy"),
                        vec![sym("-"), sym("wy"), 5],
                        sym("ns"),
                        vec![sym("tc-load"), sym("nursery-start")],
                        sym("ab"),
                        vec![sym("tc-load"), sym("arena-base")],
                        sym("ne"),
                        vec![sym("tc-load"), sym("nursery-end")],
                        sym("lo"),
                        vec![sym("select"), vec![sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("and"),
                            vec![sym("or"), vec![sym("u<"), sym("oy"), sym("lo")], vec![sym("u>="), sym("oy"), sym("ne")]],
                            vec![
                                sym("or"),
                                vec![sym("!="), sym("ab"), 0],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![
                                    sym("and"),
                                    vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 0],
                                    vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 3]
                                ],
                                vec![sym("u<"), sym("oy"), vec![sym("tc-load"), sym("old-start")]],
                                vec![sym("u>="), sym("oy"), vec![sym("tc-load"), sym("old-bump")]]
                            ]
                        ],
                        "rt_b_f64_vec_axpy_u",
                        sym("sc"),
                        sym("x"),
                        sym("y")
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("nx"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wx"), 5]], 8],
                            sym("has_avx"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                        ],
                        vec![sym("$x16"), vec![sym("!="), sym("nx"), vec![sym("$x6"), sym("oy"), 8]], "rt_prim_oob_val"],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_f64_axpy_lanes",
                            vec![sym("+"), sym("wy"), 11],
                            vec![sym("+"), sym("wx"), 11],
                            vec![sym("+"), sym("wy"), 11],
                            vec![sym("if"), vec![sym("!="), sym("has_avx"), 0], vec![sym("shr"), sym("nx"), 2], 0],
                            vec![sym("if"), vec![sym("!="), sym("has_avx"), 0], vec![sym("and"), sym("nx"), 3], sym("nx")],
                            sym("sc"),
                            sym("y")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_scale_u",
            vec![vec![sym("v"), sym("val")], vec![sym("sc"), sym("f64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![sym("$x1"), 33, vec![vec![sym("wv"), "rt_w1d_err_not_f64v_val"]]],
                vec![
                    sym("$x8"),
                    vec![
                        sym("n"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 8],
                        sym("totb"),
                        vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        "rt_w1n_f64_vec_scale_u_slow",
                        sym("v"),
                        sym("sc"),
                        sym("n")
                    ],
                    vec![
                        sym("$x39"),
                        vec![sym("tailcall"), "rt_w1n_f64_vec_scale_u_slow", sym("v"), sym("sc"), sym("n")],
                        sym("n"),
                        vec![
                            vec![
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_f64_scale_lanes",
                                    vec![sym("+"), sym("cur"), 16],
                                    vec![sym("+"), sym("wv"), 11],
                                    sym("n"),
                                    sym("sc")
                                ]
                            ],
                            vec![vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact f64 ops and u64 format routines (part 2).
// local
fn xa_air_rt_w1n_grpa_2() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1n_f64_vec_scale_u_slow",
            10,
            vec![vec![sym("v"), sym("val")], vec![sym("sc"), sym("f64")], vec![sym("n"), sym("i64")]],
            sym("n"),
            None,
            vec![
                vec![
                    vec![
                        sym("call-void"),
                        "rt_w1d_f64_scale_lanes",
                        vec![sym("+"), sym("p"), 16],
                        vec![sym("+"), vec![sym("val->i64"), sym("v")], 11],
                        sym("n"),
                        sym("sc")
                    ]
                ],
                vec![vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_fmt_u64_d8",
            vec![vec![sym("$x7"), sym("u"), sym("neg")]],
            sym("val"),
            vec![
                sym("if"),
                vec![sym("u<"), sym("u"), 1000000],
                vec![
                    sym("$x8"),
                    vec![
                        sym("tbl_i"),
                        vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14],
                        sym("q"),
                        vec![sym("$x19"), sym("u"), 109951163, 40],
                        sym("r"),
                        vec![sym("$x18"), sym("u"), sym("q"), 10000],
                        sym("rhi"),
                        vec![sym("$x19"), sym("r"), 5243, 19],
                        sym("rlo"),
                        vec![sym("$x18"), sym("r"), sym("rhi"), 100],
                        sym("lo4"),
                        vec![
                            sym("$x20"),
                            vec![sym("zext"), sym("i64"), vec![sym("$x30"), sym("rhi")]],
                            vec![sym("zext"), sym("i64"), vec![sym("$x30"), sym("rlo")]],
                            16
                        ],
                        sym("out_d"),
                        0,
                        sym("slen"),
                        0
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("q"), 10],
                        vec![
                            sym("progn"),
                            vec![
                                sym("$x10"),
                                sym("out_d"),
                                vec![sym("$x20"), vec![sym("+"), sym("q"), 48], sym("lo4"), 8],
                                sym("slen"),
                                5
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("$x10"),
                                sym("out_d"),
                                vec![
                                    sym("$x20"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i16"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tbl_i"), vec![sym("shl"), sym("q"), 1]]],
                                            0
                                        ]
                                    ],
                                    sym("lo4"),
                                    16
                                ],
                                sym("slen"),
                                6
                            ]
                        ]
                    ],
                    vec![
                        sym("$x12"),
                        sym("neg"),
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("out_d"), vec![sym("$x28"), sym("out_d"), 8, 45]],
                            vec![sym("$x23"), sym("slen"), 1]
                        ]
                    ],
                    vec![
                        sym("$x8"),
                        vec![sym("hp"), vec![sym("hp-get")], sym("end"), vec![sym("+"), sym("hp"), 24]],
                        vec![
                            sym("$x1"),
                            55,
                            vec![
                                vec![
                                    vec![sym("tailcall"), "rt_w1n_fmt_short_slow", sym("out_d"), sym("slen")],
                                    6160,
                                    sym("slen"),
                                    vec![vec![vec![sym("store"), sym("i64"), sym("p"), 16, sym("out_d")]]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![vec![sym("$x1"), 27, vec![vec![sym("u"), sym("sw_o")]]]],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("u"), 10000000],
                        vec![
                            sym("$x9"),
                            vec![sym("digits"), vec![sym("shr"), sym("sw_o"), 8], sym("hp"), vec![sym("hp-get")]],
                            vec![
                                sym("$x13"),
                                sym("neg"),
                                vec![
                                    sym("let"),
                                    vec![vec![sym("end"), sym("i64"), vec![sym("+"), sym("hp"), 24]]],
                                    vec![
                                        sym("$x1"),
                                        55,
                                        vec![
                                            vec![
                                                vec![sym("tailcall"), "rt_w1n_fmt_short_slow", sym("digits"), 7],
                                                6160,
                                                7,
                                                vec![vec![vec![sym("store"), sym("i64"), sym("p"), 16, sym("digits")]]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![
                                        sym("out_d"),
                                        vec![sym("or"), vec![sym("shl"), sym("digits"), 8], 45],
                                        sym("end"),
                                        vec![sym("+"), sym("hp"), 32]
                                    ],
                                    vec![
                                        sym("$x1"),
                                        55,
                                        vec![
                                            vec![
                                                vec![sym("tailcall"), "rt_w1n_fmt_short_slow", sym("out_d"), 8],
                                                8208,
                                                8,
                                                vec![
                                                    vec![vec![sym("store"), sym("i64"), sym("p"), 16, sym("out_d")]],
                                                    vec![vec![sym("store"), sym("i64"), sym("p"), 24, 0]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x8"),
                            vec![sym("hp"), vec![sym("hp-get")], sym("end"), vec![sym("+"), sym("hp"), 32]],
                            vec![
                                sym("$x13"),
                                sym("neg"),
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("$x1"),
                                        55,
                                        vec![
                                            vec![
                                                vec![sym("tailcall"), "rt_w1n_fmt_short_slow", sym("sw_o"), 8],
                                                8208,
                                                8,
                                                vec![
                                                    vec![vec![sym("store"), sym("i64"), sym("p"), 16, sym("sw_o")]],
                                                    vec![vec![sym("store"), sym("i64"), sym("p"), 24, 0]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("$x1"),
                                        55,
                                        vec![
                                            vec![
                                                vec![sym("tailcall"), "rt_w1n_fmt_neg8_slow", sym("sw_o")],
                                                8208,
                                                9,
                                                vec![
                                                    vec![vec![sym("store"), sym("i64"), sym("p"), 24, 0]],
                                                    vec![vec![sym("store"), sym("i8"), sym("p"), 16, vec![sym("trunc"), sym("i8"), 45]]],
                                                    vec![vec![sym("store"), sym("i64"), sym("p"), 17, sym("sw_o")]]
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
            "rt_w1n_fmt_u64_long",
            vec![vec![sym("$x7"), sym("u"), sym("neg")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![
                    sym("q1"),
                    vec![sym("$x17"), sym("u"), -6067343680855748867, 26],
                    sym("r0"),
                    vec![sym("-"), sym("u"), vec![sym("*"), sym("q1"), 100000000]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("q1"), 10000],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("q1"), 100000000],
                        vec![sym("tailcall"), "rt_w1n_fmt_u64_d16", sym("q1"), sym("r0"), sym("neg")],
                        vec![sym("tailcall"), "rt_w1n_fmt_u64_d20", sym("q1"), sym("r0"), sym("neg")]
                    ]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("hi_len"),
                        vec![sym("$x34"), sym("q1")],
                        sym("tot_len"),
                        vec![sym("$x40"), sym("hi_len"), 8, sym("neg")],
                        sym("hp"),
                        vec![sym("hp-get")],
                        sym("end"),
                        vec![sym("+"), sym("hp"), 32]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![sym("u<"), sym("end"), sym("hp")],
                            vec![sym("u>"), sym("end"), vec![sym("hl-get")]]
                        ],
                        "rt_w1n_fmt_d16_slow",
                        sym("q1"),
                        sym("r0"),
                        sym("hi_len"),
                        sym("neg")
                    ],
                    vec![sym("hp-set"), sym("end")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("hp")]],
                            vec![sym("p0"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), 16, sym("neg")]]],
                            vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("p0"), sym("hi_len")]],
                            vec![
                                sym("tbl_i"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14]
                            ]
                        ],
                        vec![sym("$x3"), sym("p"), 0, 8208, 8, sym("tot_len"), 24, 0],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("neg"), 0],
                            vec![sym("store"), sym("i8"), sym("p"), 16, vec![sym("trunc"), sym("i8"), 45]]
                        ],
                        vec![sym("$x32"), sym("q1"), sym("p0")],
                        vec![sym("$x31"), sym("r0"), sym("dst"), 0],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp"), 2]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_fmt_u64_d16",
            vec![vec![sym("$x7"), sym("q1"), sym("r0"), sym("neg")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![
                    sym("qa"),
                    vec![sym("$x19"), sym("q1"), 109951163, 40],
                    sym("qb"),
                    vec![sym("$x18"), sym("q1"), sym("qa"), 10000],
                    sym("qal"),
                    vec![sym("$x34"), sym("qa")],
                    sym("tot_len"),
                    vec![sym("$x40"), sym("qal"), 12, sym("neg")],
                    sym("totb"),
                    vec![sym("select"), vec![sym("u<="), sym("tot_len"), 15], 32, 40],
                    sym("hp"),
                    vec![sym("hp-get")],
                    sym("end"),
                    vec![sym("+"), sym("hp"), sym("totb")]
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("u<"), sym("end"), sym("hp")],
                        vec![sym("u>"), sym("end"), vec![sym("hl-get")]]
                    ],
                    "rt_w1n_fmt_d16_slow",
                    sym("q1"),
                    sym("r0"),
                    vec![sym("+"), sym("qal"), 4],
                    sym("neg")
                ],
                vec![sym("hp-set"), sym("end")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("hp")]],
                        vec![sym("p0"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), 16, sym("neg")]]],
                        vec![sym("pb"), sym("ptr"), vec![sym("ptr+"), sym("p0"), sym("qal")]],
                        vec![
                            sym("tbl_i"),
                            sym("i64"),
                            vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14]
                        ]
                    ],
                    vec![
                        sym("$x3"),
                        sym("p"),
                        0,
                        vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16],
                        8,
                        sym("tot_len"),
                        vec![sym("-"), sym("totb"), 8],
                        0
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("neg"), 0],
                        vec![sym("store"), sym("i8"), sym("p"), 16, vec![sym("trunc"), sym("i8"), 45]]
                    ],
                    vec![sym("$x32"), sym("qa"), sym("p0")],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("qbh"),
                            vec![sym("$x19"), sym("qb"), 5243, 19],
                            sym("qbl"),
                            vec![sym("$x18"), sym("qb"), sym("qbh"), 100]
                        ],
                        vec![sym("store"), sym("i16"), sym("pb"), 0, vec![sym("$x30"), sym("qbh")]],
                        vec![sym("store"), sym("i16"), sym("pb"), 2, vec![sym("$x30"), sym("qbl")]]
                    ],
                    vec![sym("$x31"), sym("r0"), sym("pb"), 4],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp"), 2]]]
                ]
            ]
        ]
    ]
}

/// Compact f64 ops and u64 format routines (part 3).
// local
fn xa_air_rt_w1n_grpa_3() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1n_fmt_u64_d20",
            vec![vec![sym("$x7"), sym("q1"), sym("r0"), sym("neg")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![
                    sym("q2"),
                    vec![sym("shr"), vec![sym("umulh"), sym("q1"), -6067343680855748867], 26],
                    sym("r1"),
                    vec![sym("$x18"), sym("q1"), sym("q2"), 100000000],
                    sym("tlen"),
                    vec![sym("$x34"), sym("q2")],
                    sym("tot_len"),
                    vec![sym("$x40"), sym("tlen"), 16, sym("neg")],
                    sym("hp"),
                    vec![sym("hp-get")],
                    sym("end"),
                    vec![sym("+"), sym("hp"), 40]
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("u<"), sym("end"), sym("hp")],
                        vec![sym("u>"), sym("end"), vec![sym("hl-get")]]
                    ],
                    "rt_w1n_fmt_d20_slow",
                    sym("q2"),
                    sym("r1"),
                    sym("r0"),
                    sym("tlen"),
                    sym("neg")
                ],
                vec![sym("hp-set"), sym("end")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("hp")]],
                        vec![sym("p0"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), 16, sym("neg")]]],
                        vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("p0"), sym("tlen")]]
                    ],
                    vec![sym("$x3"), sym("p"), 0, 10256, 8, sym("tot_len"), 32, 0],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("neg"), 0],
                        vec![sym("store"), sym("i8"), sym("p"), 16, vec![sym("trunc"), sym("i8"), 45]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("tbl_i"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14]
                            ]
                        ],
                        vec![sym("$x32"), sym("q2"), sym("p0")],
                        vec![sym("$x31"), sym("r1"), sym("dst"), 0],
                        vec![sym("$x31"), sym("r0"), sym("dst"), 8]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp"), 2]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_fmt_d16_slow",
            vec![vec![sym("$x7"), sym("q1"), sym("r0"), sym("hi_len"), sym("neg")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tot_len"), sym("i64"), vec![sym("$x40"), sym("hi_len"), 8, sym("neg")]],
                    vec![sym("s"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("tot_len")]],
                    vec![
                        sym("p"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]]
                    ],
                    vec![sym("p0"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), 16, sym("neg")]]],
                    vec![
                        sym("tbl_i"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("neg"), 0],
                    vec![sym("store"), sym("i8"), sym("p"), 16, vec![sym("trunc"), sym("i8"), 45]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("q1"), 10000],
                    vec![sym("$x32"), sym("q1"), sym("p0")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("$x2"),
                                sym("qa"),
                                vec![sym("$x19"), sym("q1"), 109951163, 40],
                                sym("qb"),
                                vec![sym("$x18"), sym("q1"), sym("qa"), 10000],
                                sym("qbh"),
                                vec![sym("$x19"), sym("qb"), 5243, 19],
                                sym("qbl"),
                                vec![sym("$x18"), sym("qb"), sym("qbh"), 100]
                            ],
                            vec![sym("pb"), sym("ptr"), vec![sym("ptr+"), sym("p0"), vec![sym("-"), sym("hi_len"), 4]]]
                        ],
                        vec![sym("$x32"), sym("qa"), sym("p0")],
                        vec![sym("store"), sym("i16"), sym("pb"), 0, vec![sym("$x30"), sym("qbh")]],
                        vec![sym("store"), sym("i16"), sym("pb"), 2, vec![sym("$x30"), sym("qbl")]]
                    ]
                ],
                vec![sym("$x31"), sym("r0"), vec![sym("ptr+"), sym("p0"), sym("hi_len")], 0],
                vec![sym("ret"), sym("s")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_fmt_d20_slow",
            vec![vec![sym("$x7"), sym("q2"), sym("r1"), sym("r0"), sym("tlen"), sym("neg")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tot_len"), sym("i64"), vec![sym("$x40"), sym("tlen"), 16, sym("neg")]],
                    vec![sym("s"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("tot_len")]],
                    vec![
                        sym("p"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]]
                    ],
                    vec![sym("p0"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), 16, sym("neg")]]],
                    vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("p0"), sym("tlen")]],
                    vec![
                        sym("tbl_i"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("neg"), 0],
                    vec![sym("store"), sym("i8"), sym("p"), 16, vec![sym("trunc"), sym("i8"), 45]]
                ],
                vec![sym("$x32"), sym("q2"), sym("p0")],
                vec![sym("$x31"), sym("r1"), sym("dst"), 0],
                vec![sym("$x31"), sym("r0"), sym("dst"), 8],
                vec![sym("ret"), sym("s")]
            ]
        ]
    ]
}

/// Compact Ryu formatting routines (part 1).
// local
fn xa_air_rt_w1n_grpb_1() -> Val {
    vec![vec![sym("routine"), "rt_ryu_format", vec![vec![sym("$x7"), sym("abs_bits"), sym("sign")], vec![sym("buf"), sym("ptr")]], sym("i64"), vec![
        sym("$x9"),
        vec![sym("ieee_exp"), vec![sym("shr"), sym("abs_bits"), 52]],
        vec![
            sym("$x16"),
            vec![sym("u>="), vec![sym("-"), sym("ieee_exp"), 872], 421],
            "rt_ryu",
            sym("abs_bits"),
            sym("sign"),
            sym("buf")
        ],
        vec![
            sym("$x8"),
            vec![
                sym("ieee_mant"),
                vec![sym("and"), sym("abs_bits"), 4503599627370495],
                sym("m2"),
                vec![sym("or"), sym("ieee_mant"), 4503599627370496],
                sym("e2"),
                vec![sym("-"), sym("ieee_exp"), 1077],
                sym("mm_shift"),
                vec![sym("select"), vec![sym("!="), sym("ieee_mant"), 0], 1, 0],
                sym("even"),
                vec![sym("xor"), vec![sym("and"), sym("ieee_mant"), 1], 1],
                sym("mv"),
                vec![sym("shl"), sym("m2"), 2],
                sym("ix"),
                0,
                sym("tbl"),
                0,
                sym("jf"),
                vec![
                    sym("$x28"),
                    sym("sign"),
                    8,
                    vec![sym("$x20"), vec![sym("shl"), sym("even"), 9], sym("mm_shift"), 13]
                ]
            ],
            vec![
                sym("if"),
                vec![sym(">="), sym("e2"), 0],
                vec![
                    sym("$x9"),
                    vec![
                        sym("q"),
                        vec![
                            sym("-"),
                            vec![sym("$x19"), sym("e2"), 78913, 18],
                            vec![sym("select"), vec![sym(">"), sym("e2"), 3], 1, 0]
                        ]
                    ],
                    vec![
                        sym("$x10"),
                        sym("ix"),
                        sym("q"),
                        sym("tbl"),
                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w1n_ryu_hot_inv"]],
                        sym("jf"),
                        vec![
                            sym("or"),
                            sym("jf"),
                            vec![
                                sym("$x20"),
                                vec![
                                    sym("+"),
                                    vec![sym("-"), vec![sym("+"), vec![sym("$x19"), sym("q"), 1217359, 19], sym("q")], sym("e2")],
                                    61
                                ],
                                sym("q"),
                                16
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
                                vec![
                                    sym("$x2"),
                                    sym("inv"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 0],
                                    sym("lim"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 8]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u<="), vec![sym("*"), sym("mv"), -3689348814741910323], 3689348814741910323],
                                vec![
                                    sym("$x15"),
                                    vec![sym("u<="), vec![sym("*"), sym("mv"), sym("inv")], sym("lim")],
                                    sym("jf"),
                                    vec![sym("or"), sym("jf"), 1024]
                                ],
                                vec![
                                    sym("$x12"),
                                    sym("even"),
                                    vec![
                                        sym("$x15"),
                                        vec![
                                            sym("u<="),
                                            vec![sym("*"), vec![sym("-"), sym("mv"), vec![sym("+"), 1, sym("mm_shift")]], sym("inv")],
                                            sym("lim")
                                        ],
                                        sym("jf"),
                                        vec![sym("or"), sym("jf"), 2048]
                                    ],
                                    vec![
                                        sym("$x15"),
                                        vec![sym("u<="), vec![sym("*"), vec![sym("+"), sym("mv"), 2], sym("inv")], sym("lim")],
                                        sym("jf"),
                                        vec![sym("or"), sym("jf"), 4096]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("ae2"),
                        vec![sym("-"), 0, sym("e2")],
                        sym("q"),
                        vec![
                            sym("-"),
                            vec![sym("$x19"), sym("ae2"), 732923, 20],
                            vec![sym("select"), vec![sym(">"), sym("ae2"), 1], 1, 0]
                        ],
                        sym("ii"),
                        vec![sym("-"), sym("ae2"), sym("q")]
                    ],
                    vec![
                        sym("$x10"),
                        sym("ix"),
                        sym("ii"),
                        sym("tbl"),
                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w1n_ryu_hot_pos"]],
                        sym("jf"),
                        vec![
                            sym("or"),
                            sym("jf"),
                            vec![
                                sym("$x20"),
                                vec![sym("+"), vec![sym("-"), sym("q"), vec![sym("$x19"), sym("ii"), 1217359, 19]], 60],
                                vec![sym("+"), sym("q"), sym("e2")],
                                16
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
                                sym("$x13"),
                                vec![sym("and"), sym("mv"), vec![sym("-"), vec![sym("shl"), 1, sym("q")], 1]],
                                vec![sym("set!"), sym("jf"), vec![sym("or"), sym("jf"), 1024]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("ep"),
                        sym("ptr"),
                        vec![sym("ptr+"), vec![sym("i64->ptr"), sym("tbl")], vec![sym("shl"), sym("ix"), 4]]
                    ],
                    vec![
                        sym("$x2"),
                        sym("elo"),
                        vec![sym("load"), sym("i64"), sym("ep"), 0],
                        sym("ehi"),
                        vec![sym("load"), sym("i64"), sym("ep"), 8],
                        sym("jj"),
                        vec![sym("and"), sym("jf"), 63],
                        sym("sh"),
                        vec![sym("-"), 64, sym("jj")]
                    ],
                    vec![sym("$x1"), 36, vec![vec![sym("mv"), sym("rl"), sym("rh"), sym("rm")]]],
                    vec![
                        sym("$x2"),
                        sym("vr"),
                        vec![sym("$x35"), sym("rm"), sym("rh"), sym("rl")],
                        sym("mp"),
                        vec![sym("+"), sym("mv"), 2]
                    ],
                    vec![sym("$x1"), 36, vec![vec![sym("mp"), sym("pl"), sym("ph"), sym("pm")]]],
                    vec![
                        sym("$x2"),
                        sym("vp"),
                        vec![
                            sym("-"),
                            vec![sym("$x35"), sym("pm"), sym("ph"), sym("pl")],
                            vec![sym("$x21"), sym("jf"), 12, 1]
                        ],
                        sym("mn"),
                        vec![sym("-"), sym("mv"), vec![sym("+"), 1, vec![sym("$x21"), sym("jf"), 13, 1]]]
                    ],
                    vec![sym("$x1"), 36, vec![vec![sym("mn"), sym("nl"), sym("nh"), sym("nm")]]]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1n_ryu_shorten",
                    sym("vr"),
                    sym("vp"),
                    vec![sym("$x35"), sym("nm"), sym("nh"), sym("nl")],
                    sym("jf"),
                    sym("buf")
                ]
            ]
        ]
    ]], vec![sym("routine"), "rt_ryu", vec![vec![sym("$x7"), sym("abs_bits"), sym("sign")], vec![sym("buf"), sym("ptr")]], sym("i64"), vec![
        sym("$x8"),
        vec![
            sym("ieee_exp"),
            vec![sym("shr"), sym("abs_bits"), 52],
            sym("ieee_mant"),
            vec![sym("and"), sym("abs_bits"), 4503599627370495],
            sym("m2"),
            vec![
                sym("select"),
                vec![sym("=="), sym("ieee_exp"), 0],
                sym("ieee_mant"),
                vec![sym("or"), sym("ieee_mant"), 4503599627370496]
            ],
            sym("e2"),
            vec![sym("-"), vec![sym("select"), vec![sym("=="), sym("ieee_exp"), 0], 1, sym("ieee_exp")], 1077],
            sym("mm_shift"),
            vec![
                sym("select"),
                vec![sym("or"), vec![sym("!="), sym("ieee_mant"), 0], vec![sym("u<="), sym("ieee_exp"), 1]],
                1,
                0
            ],
            sym("even"),
            vec![sym("xor"), vec![sym("and"), sym("ieee_mant"), 1], 1],
            sym("mv"),
            vec![sym("shl"), sym("m2"), 2],
            sym("ix"),
            0,
            sym("jf"),
            vec![
                sym("$x28"),
                sym("sign"),
                8,
                vec![sym("$x20"), vec![sym("shl"), sym("even"), 9], sym("mm_shift"), 13]
            ]
        ],
        vec![
            sym("if"),
            vec![sym(">="), sym("e2"), 0],
            vec![
                sym("$x9"),
                vec![
                    sym("q"),
                    vec![
                        sym("-"),
                        vec![sym("$x19"), sym("e2"), 78913, 18],
                        vec![sym("select"), vec![sym(">"), sym("e2"), 3], 1, 0]
                    ]
                ],
                vec![
                    sym("$x10"),
                    sym("ix"),
                    sym("q"),
                    sym("jf"),
                    vec![
                        sym("or"),
                        sym("jf"),
                        vec![
                            sym("$x20"),
                            vec![
                                sym("+"),
                                vec![sym("-"), vec![sym("+"), vec![sym("$x19"), sym("q"), 1217359, 19], sym("q")], sym("e2")],
                                61
                            ],
                            sym("q"),
                            16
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
                            vec![
                                sym("$x2"),
                                sym("inv"),
                                vec![sym("load"), sym("i64"), sym("dp"), 0],
                                sym("lim"),
                                vec![sym("load"), sym("i64"), sym("dp"), 8]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<="), vec![sym("*"), sym("mv"), -3689348814741910323], 3689348814741910323],
                            vec![
                                sym("$x15"),
                                vec![sym("u<="), vec![sym("*"), sym("mv"), sym("inv")], sym("lim")],
                                sym("jf"),
                                vec![sym("or"), sym("jf"), 1024]
                            ],
                            vec![
                                sym("$x12"),
                                sym("even"),
                                vec![
                                    sym("$x15"),
                                    vec![
                                        sym("u<="),
                                        vec![sym("*"), vec![sym("-"), sym("mv"), vec![sym("+"), 1, sym("mm_shift")]], sym("inv")],
                                        sym("lim")
                                    ],
                                    sym("jf"),
                                    vec![sym("or"), sym("jf"), 2048]
                                ],
                                vec![
                                    sym("$x15"),
                                    vec![sym("u<="), vec![sym("*"), vec![sym("+"), sym("mv"), 2], sym("inv")], sym("lim")],
                                    sym("jf"),
                                    vec![sym("or"), sym("jf"), 4096]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("ae2"),
                    vec![sym("-"), 0, sym("e2")],
                    sym("q"),
                    vec![
                        sym("-"),
                        vec![sym("$x19"), sym("ae2"), 732923, 20],
                        vec![sym("select"), vec![sym(">"), sym("ae2"), 1], 1, 0]
                    ],
                    sym("ii"),
                    vec![sym("-"), sym("ae2"), sym("q")]
                ],
                vec![
                    sym("$x10"),
                    sym("ix"),
                    sym("ii"),
                    sym("jf"),
                    vec![
                        sym("or"),
                        sym("jf"),
                        vec![
                            sym("$x20"),
                            vec![sym("+"), vec![sym("-"), sym("q"), vec![sym("$x19"), sym("ii"), 1217359, 19]], 60],
                            vec![sym("+"), sym("q"), sym("e2")],
                            16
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
                            sym("$x13"),
                            vec![sym("and"), sym("mv"), vec![sym("-"), vec![sym("shl"), 1, sym("q")], 1]],
                            vec![sym("set!"), sym("jf"), vec![sym("or"), sym("jf"), 1024]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let-mv"),
            vec![vec![sym("elo"), sym("i64")], vec![sym("ehi"), sym("i64")]],
            vec![
                sym("call"),
                "rt_ryu_ent_mv",
                sym("ix"),
                vec![sym("select"), vec![sym(">="), sym("e2"), 0], 1, 0]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("jj"),
                        vec![sym("and"), sym("jf"), 63],
                        sym("sh"),
                        vec![sym("-"), 64, sym("jj")]
                    ],
                    vec![sym("$x1"), 36, vec![vec![sym("mv"), sym("rl"), sym("rh"), sym("rm")]]],
                    vec![
                        sym("$x2"),
                        sym("vr"),
                        vec![sym("$x35"), sym("rm"), sym("rh"), sym("rl")],
                        sym("mp"),
                        vec![sym("+"), sym("mv"), 2]
                    ],
                    vec![sym("$x1"), 36, vec![vec![sym("mp"), sym("pl"), sym("ph"), sym("pm")]]],
                    vec![
                        sym("$x2"),
                        sym("vp"),
                        vec![
                            sym("-"),
                            vec![sym("$x35"), sym("pm"), sym("ph"), sym("pl")],
                            vec![sym("$x21"), sym("jf"), 12, 1]
                        ],
                        sym("mn"),
                        vec![sym("-"), sym("mv"), vec![sym("+"), 1, vec![sym("$x21"), sym("jf"), 13, 1]]]
                    ],
                    vec![sym("$x1"), 36, vec![vec![sym("mn"), sym("nl"), sym("nh"), sym("nm")]]]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1n_ryu_shorten",
                    sym("vr"),
                    sym("vp"),
                    vec![sym("$x35"), sym("nm"), sym("nh"), sym("nl")],
                    sym("jf"),
                    sym("buf")
                ]
            ]
        ]
    ]]]
}

/// Compact Ryu formatting routines (part 2).
// local
fn xa_air_rt_w1n_grpb_2() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_ryu_emit_digits",
            vec![vec![sym("$x7"), sym("vr"), sym("e10_tot"), sym("sign")], vec![sym("buf"), sym("ptr")]],
            sym("i64"),
            vec![
                sym("$x16"),
                vec![sym("u>="), sym("vr"), 100000000],
                "rt_w1n_ryu_emit_long",
                sym("vr"),
                sym("e10_tot"),
                sym("sign"),
                sym("buf")
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("olen"),
                    vec![sym("$x33"), sym("vr"), sym("select")],
                    sym("exp"),
                    vec![sym("-"), vec![sym("+"), sym("e10_tot"), sym("olen")], 1]
                ],
                vec![
                    sym("$x16"),
                    vec![sym("u>="), vec![sym("+"), sym("exp"), 4], 19],
                    "rt_w1n_ryu_emit_sci",
                    sym("vr"),
                    sym("olen"),
                    sym("exp"),
                    sym("sign"),
                    sym("buf")
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p"), sym("ptr"), vec![sym("ptr+"), sym("buf"), sym("sign")]],
                        vec![sym("$x1"), 27, vec![vec![sym("vr"), sym("sw_o")]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("exp"), 15],
                        vec![
                            sym("$x9"),
                            vec![sym("int_d"), vec![sym("+"), sym("exp"), 1]],
                            vec![
                                sym("if"),
                                vec![sym("u<="), sym("olen"), sym("int_d")],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("$x3"),
                                        sym("p"),
                                        vec![sym("-"), sym("olen"), 8],
                                        sym("sw_o"),
                                        sym("olen"),
                                        3472328296227680304,
                                        vec![sym("+"), sym("olen"), 8],
                                        3472328296227680304
                                    ],
                                    vec![sym("store"), sym("i16"), sym("p"), sym("int_d"), vec![sym("trunc"), sym("i16"), 12334]],
                                    vec![
                                        sym("$x12"),
                                        sym("sign"),
                                        vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                                    ],
                                    vec![sym("ret"), vec![sym("$x40"), sym("sign"), sym("int_d"), 2]]
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![sym("d0"), vec![sym("shr"), sym("sw_o"), vec![sym("shl"), vec![sym("-"), 8, sym("olen")], 3]]],
                                    vec![
                                        sym("$x3"),
                                        sym("p"),
                                        0,
                                        sym("d0"),
                                        vec![sym("+"), sym("int_d"), 1],
                                        vec![sym("shr"), sym("d0"), vec![sym("shl"), sym("int_d"), 3]]
                                    ],
                                    vec![sym("$x4"), sym("p"), sym("int_d"), 46],
                                    vec![
                                        sym("$x12"),
                                        sym("sign"),
                                        vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                                    ],
                                    vec![sym("ret"), vec![sym("$x40"), sym("sign"), sym("olen"), 1]]
                                ]
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("$x3"),
                                sym("p"),
                                0,
                                3472328296227680304,
                                vec![sym("-"), vec![sym("-"), vec![sym("+"), sym("olen"), 1], sym("exp")], 8],
                                sym("sw_o")
                            ],
                            vec![sym("store"), sym("i16"), sym("p"), 0, vec![sym("trunc"), sym("i16"), 11824]],
                            vec![
                                sym("$x12"),
                                sym("sign"),
                                vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                            ],
                            vec![sym("ret"), vec![sym("-"), vec![sym("$x40"), sym("sign"), sym("olen"), 1], sym("exp")]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_ryu_emit_sci",
            vec![
                vec![sym("$x7"), sym("vr"), sym("olen"), sym("exp"), sym("sign")],
                vec![sym("buf"), sym("ptr")]
            ],
            sym("i64"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("ptr+"), sym("buf"), sym("sign")]],
                    vec![
                        sym("$x2"),
                        sym("kk"),
                        vec![sym("select"), vec![sym("=="), sym("olen"), 1], 2, sym("olen")],
                        sym("xx"),
                        vec![sym("select"), vec![sym("=="), sym("olen"), 1], vec![sym("*"), sym("vr"), 10], sym("vr")],
                        sym("aexp"),
                        vec![sym("select"), vec![sym("<"), sym("exp"), 0], vec![sym("-"), 0, sym("exp")], sym("exp")],
                        sym("ew"),
                        vec![sym("$x20"), 101, vec![sym("select"), vec![sym("<"), sym("exp"), 0], 45, 43], 8],
                        sym("el"),
                        3
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("aexp"), 10],
                    vec![sym("set!"), sym("ew"), vec![sym("$x20"), sym("ew"), vec![sym("+"), sym("aexp"), 48], 16]],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("aexp"), 100],
                        vec![
                            sym("$x9"),
                            vec![true, vec![sym("$x19"), sym("aexp"), 103, 10]],
                            vec![
                                sym("$x10"),
                                sym("ew"),
                                vec![
                                    sym("or"),
                                    sym("ew"),
                                    vec![
                                        sym("$x20"),
                                        vec![sym("shl"), vec![sym("+"), true, 48], 16],
                                        vec![sym("+"), vec![sym("$x18"), sym("aexp"), true, 10], 48],
                                        24
                                    ]
                                ],
                                sym("el"),
                                4
                            ]
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("h"),
                                vec![sym("$x19"), sym("aexp"), 5243, 19],
                                sym("r"),
                                vec![sym("$x18"), sym("aexp"), sym("h"), 100],
                                true,
                                vec![sym("$x19"), sym("r"), 103, 10]
                            ],
                            vec![
                                sym("$x10"),
                                sym("ew"),
                                vec![
                                    sym("or"),
                                    sym("ew"),
                                    vec![
                                        sym("$x28"),
                                        vec![sym("+"), sym("h"), 48],
                                        16,
                                        vec![
                                            sym("$x20"),
                                            vec![sym("shl"), vec![sym("+"), true, 48], 24],
                                            vec![sym("+"), vec![sym("$x18"), sym("r"), true, 10], 48],
                                            32
                                        ]
                                    ]
                                ],
                                sym("el"),
                                5
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("$x2"), sym("rx"), sym("xx"), sym("rk"), sym("kk")],
                        vec![sym("re"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("kk"), 1]]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("rk"), 0],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("$x2"),
                                    sym("q"),
                                    vec![sym("$x17"), sym("rx"), -6067343680855748867, 26],
                                    sym("rr"),
                                    vec![sym("$x18"), sym("rx"), sym("q"), 100000000]
                                ],
                                vec![sym("$x1"), 27, vec![vec![sym("rr"), sym("dw")]]]
                            ],
                            vec![sym("store"), sym("i64"), sym("re"), -8, sym("dw")],
                            vec![sym("$x10"), sym("rx"), sym("q"), sym("re"), vec![sym("ptr+"), sym("re"), -8]],
                            vec![sym("$x24"), sym("rk"), 8]
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i16"),
                    sym("p"),
                    0,
                    vec![
                        sym("trunc"),
                        sym("i16"),
                        vec![sym("or"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), 1]], 11776]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("p"), vec![sym("+"), sym("kk"), 1], sym("ew")],
                vec![
                    sym("$x12"),
                    sym("sign"),
                    vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                ],
                vec![sym("ret"), vec![sym("$x40"), vec![sym("+"), sym("sign"), sym("kk")], 1, sym("el")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_ryu_emit_long",
            vec![vec![sym("$x7"), sym("vr"), sym("e10_tot"), sym("sign")], vec![sym("buf"), sym("ptr")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("hi"),
                    vec![sym("$x17"), sym("vr"), -6067343680855748867, 26],
                    sym("lo"),
                    vec![sym("-"), sym("vr"), vec![sym("*"), sym("hi"), 100000000]]
                ],
                vec![
                    sym("$x16"),
                    vec![sym("u>="), sym("hi"), 100000000],
                    "rt_w1n_ryu_emit_d17",
                    sym("vr"),
                    sym("hi"),
                    sym("lo"),
                    sym("e10_tot"),
                    sym("sign"),
                    sym("buf")
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("hi_len"),
                        vec![sym("$x33"), sym("hi"), sym("select")],
                        sym("olen"),
                        vec![sym("+"), sym("hi_len"), 8],
                        sym("exp"),
                        vec![sym("-"), vec![sym("+"), sym("e10_tot"), sym("olen")], 1]
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym("u>="), vec![sym("+"), sym("exp"), 4], 19],
                        "rt_w1n_ryu_emit_sci",
                        sym("vr"),
                        sym("olen"),
                        sym("exp"),
                        sym("sign"),
                        sym("buf")
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("p"), sym("ptr"), vec![sym("ptr+"), sym("buf"), sym("sign")]],
                            vec![
                                sym("$x1"),
                                26,
                                vec![vec![sym("hi"), sym("h1"), sym("hv"), sym("ht"), sym("hw"), sym("hd"), sym("sw_hi")]]
                            ],
                            vec![
                                sym("d_hi"),
                                sym("i64"),
                                vec![sym("shr"), sym("sw_hi"), vec![sym("shl"), vec![sym("-"), 8, sym("hi_len")], 3]]
                            ],
                            vec![
                                sym("$x1"),
                                26,
                                vec![vec![sym("lo"), sym("l1"), sym("lv"), sym("lt"), sym("lw"), sym("ld"), sym("sw_lo")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("exp"), 15],
                            vec![
                                sym("$x9"),
                                vec![sym("int_d"), vec![sym("+"), sym("exp"), 1]],
                                vec![
                                    sym("if"),
                                    vec![sym("u<="), sym("olen"), sym("int_d")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("$x3"),
                                            sym("p"),
                                            0,
                                            sym("d_hi"),
                                            sym("hi_len"),
                                            sym("sw_lo"),
                                            sym("olen"),
                                            3472328296227680304
                                        ],
                                        vec![sym("store"), sym("i16"), sym("p"), sym("int_d"), vec![sym("trunc"), sym("i16"), 12334]],
                                        vec![
                                            sym("$x12"),
                                            sym("sign"),
                                            vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                                        ],
                                        vec![sym("ret"), vec![sym("$x40"), sym("sign"), sym("int_d"), 2]]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), sym("p"), 0, sym("d_hi")],
                                        vec![
                                            sym("if"),
                                            vec![sym("u<="), sym("int_d"), sym("hi_len")],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<"), sym("int_d"), sym("hi_len")],
                                                    vec![
                                                        sym("store"),
                                                        sym("i64"),
                                                        sym("p"),
                                                        vec![sym("+"), sym("int_d"), 1],
                                                        vec![sym("shr"), sym("d_hi"), vec![sym("shl"), sym("int_d"), 3]]
                                                    ]
                                                ],
                                                vec![sym("store"), sym("i64"), sym("p"), vec![sym("+"), sym("hi_len"), 1], sym("sw_lo")]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("$x3"),
                                                    sym("p"),
                                                    sym("hi_len"),
                                                    sym("sw_lo"),
                                                    vec![sym("+"), sym("int_d"), 1],
                                                    vec![sym("shr"), sym("sw_lo"), vec![sym("shl"), vec![sym("-"), sym("int_d"), sym("hi_len")], 3]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("$x4"), sym("p"), sym("int_d"), 46],
                                        vec![
                                            sym("$x12"),
                                            sym("sign"),
                                            vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                                        ],
                                        vec![sym("ret"), vec![sym("$x40"), sym("sign"), sym("olen"), 1]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("$x3"),
                                    sym("p"),
                                    0,
                                    3472328296227680304,
                                    vec![sym("-"), 1, sym("exp")],
                                    sym("d_hi"),
                                    vec![sym("+"), vec![sym("-"), 1, sym("exp")], sym("hi_len")],
                                    sym("sw_lo")
                                ],
                                vec![sym("store"), sym("i16"), sym("p"), 0, vec![sym("trunc"), sym("i16"), 11824]],
                                vec![
                                    sym("$x12"),
                                    sym("sign"),
                                    vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                                ],
                                vec![sym("ret"), vec![sym("-"), vec![sym("$x40"), sym("sign"), sym("olen"), 1], sym("exp")]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Ryu formatting routines (part 3).
// local
fn xa_air_rt_w1n_grpb_3() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1n_ryu_emit_d17",
            vec![
                vec![sym("$x7"), sym("vr"), sym("q1"), sym("r0"), sym("e10_tot"), sym("sign")],
                vec![sym("buf"), sym("ptr")]
            ],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("exp"), vec![sym("+"), sym("e10_tot"), 16]],
                vec![
                    sym("$x16"),
                    vec![sym("u>="), vec![sym("+"), sym("exp"), 4], 19],
                    "rt_w1n_ryu_emit_sci",
                    sym("vr"),
                    17,
                    sym("exp"),
                    sym("sign"),
                    sym("buf")
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p"), sym("ptr"), vec![sym("ptr+"), sym("buf"), sym("sign")]],
                        vec![
                            sym("$x2"),
                            sym("d0"),
                            vec![sym("shr"), vec![sym("umulh"), sym("q1"), -6067343680855748867], 26],
                            sym("r1"),
                            vec![sym("$x18"), sym("q1"), sym("d0"), 100000000]
                        ],
                        vec![
                            sym("$x1"),
                            26,
                            vec![vec![sym("r1"), sym("m1"), sym("mv"), sym("mt"), sym("mw"), sym("md"), sym("sw_mid")]]
                        ],
                        vec![
                            sym("$x1"),
                            26,
                            vec![vec![sym("r0"), sym("l1"), sym("lv"), sym("lt"), sym("lw"), sym("ld"), sym("sw_lo")]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("exp"), 15],
                        vec![
                            sym("$x9"),
                            vec![sym("int_d"), vec![sym("+"), sym("exp"), 1]],
                            vec![sym("$x4"), sym("p"), 0, vec![sym("+"), sym("d0"), 48]],
                            vec![sym("store"), sym("i64"), sym("p"), 1, sym("sw_mid")],
                            vec![
                                sym("if"),
                                vec![sym("u<="), sym("int_d"), 9],
                                vec![
                                    sym("$x9"),
                                    vec![sym("mid_k"), vec![sym("-"), sym("int_d"), 1]],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("mid_k"), 8],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            sym("p"),
                                            vec![sym("+"), sym("int_d"), 1],
                                            vec![sym("shr"), sym("sw_mid"), vec![sym("shl"), sym("mid_k"), 3]]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("p"), 10, sym("sw_lo")]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("$x3"),
                                        sym("p"),
                                        9,
                                        sym("sw_lo"),
                                        vec![sym("+"), sym("int_d"), 1],
                                        vec![sym("shr"), sym("sw_lo"), vec![sym("shl"), vec![sym("-"), sym("int_d"), 9], 3]]
                                    ]
                                ]
                            ],
                            vec![sym("$x4"), sym("p"), sym("int_d"), 46],
                            vec![
                                sym("$x12"),
                                sym("sign"),
                                vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                            ],
                            vec![sym("ret"), vec![sym("+"), sym("sign"), 18]]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), sym("p"), 0, 3472328296227680304],
                            vec![sym("$x4"), sym("p"), vec![sym("-"), 1, sym("exp")], vec![sym("+"), sym("d0"), 48]],
                            vec![
                                sym("$x3"),
                                sym("p"),
                                vec![sym("-"), 2, sym("exp")],
                                sym("sw_mid"),
                                vec![sym("-"), 10, sym("exp")],
                                sym("sw_lo")
                            ],
                            vec![sym("store"), sym("i16"), sym("p"), 0, vec![sym("trunc"), sym("i16"), 11824]],
                            vec![
                                sym("$x12"),
                                sym("sign"),
                                vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]]
                            ],
                            vec![sym("ret"), vec![sym("-"), vec![sym("+"), sym("sign"), 18], sym("exp")]]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 1).
// local
fn xa_air_rt_w1n_grpc_1() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_f64_unbox",
            vec![vec![sym("x"), sym("val")]],
            sym("f64"),
            vec![
                sym("$x8"),
                vec![sym("w"), vec![sym("val->i64"), sym("x")], sym("tg"), vec![sym("and"), sym("w"), 7]],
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
            sym("f64"),
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 6],
                    vec![sym("call-void"), "rt_err_not_num"],
                    vec![sym("ret"), vec![sym("bits->f64"), 0]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("obj"),
                            vec![sym("-"), sym("w"), 6],
                            sym("sign"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8],
                            sym("nl"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]
                        ],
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
                        sym("$x8"),
                        vec![
                            sym("top_idx"),
                            vec![sym("-"), sym("nl"), 1],
                            sym("l0"),
                            vec![sym("$x29"), sym("lp"), vec![sym("*"), sym("top_idx"), 4]],
                            sym("hi64"),
                            vec![sym("shl"), sym("l0"), 32],
                            sym("lo32"),
                            0,
                            sym("sticky"),
                            0
                        ],
                        vec![
                            sym("$x15"),
                            vec![sym(">="), sym("top_idx"), 1],
                            sym("hi64"),
                            vec![
                                sym("or"),
                                sym("hi64"),
                                vec![sym("$x29"), sym("lp"), vec![sym("*"), vec![sym("-"), sym("top_idx"), 1], 4]]
                            ]
                        ],
                        vec![
                            sym("$x15"),
                            vec![sym(">="), sym("top_idx"), 2],
                            sym("lo32"),
                            vec![sym("$x29"), sym("lp"), vec![sym("*"), vec![sym("-"), sym("top_idx"), 2], 4]]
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
                                    vec![sym("or"), sym("sticky"), vec![sym("$x29"), sym("lp"), vec![sym("*"), sym("si"), 4]]]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("lz"),
                                vec![sym("clz"), sym("hi64")],
                                sym("norm64"),
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("lz"), 0],
                                    vec![
                                        sym("or"),
                                        vec![sym("shl"), sym("hi64"), sym("lz")],
                                        vec![sym("shr"), sym("lo32"), vec![sym("-"), 32, sym("lz")]]
                                    ],
                                    sym("hi64")
                                ],
                                sym("rem_lo32"),
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("lz"), 0],
                                    vec![sym("and"), vec![sym("shl"), sym("lo32"), sym("lz")], 4294967295],
                                    sym("lo32")
                                ],
                                sym("exp"),
                                vec![sym("-"), vec![sym("+"), vec![sym("shl"), sym("top_idx"), 5], 31], sym("lz")],
                                sym("mant"),
                                vec![sym("shr"), sym("norm64"), 11],
                                sym("rem11"),
                                vec![sym("and"), sym("norm64"), 2047],
                                sym("rnd"),
                                vec![sym("shr"), sym("rem11"), 10],
                                sym("stk"),
                                vec![
                                    sym("or"),
                                    vec![sym("and"), sym("rem11"), 1023],
                                    vec![sym("or"), sym("rem_lo32"), sym("sticky")]
                                ]
                            ],
                            vec![
                                sym("$x12"),
                                sym("rnd"),
                                vec![
                                    sym("$x11"),
                                    vec![
                                        sym("or"),
                                        vec![sym("!="), sym("stk"), 0],
                                        vec![sym("!="), vec![sym("and"), sym("mant"), 1], 0]
                                    ],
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
                            ],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("bexp"),
                                    vec![sym("+"), sym("exp"), 1023],
                                    sym("fbits"),
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("bexp"), 2047],
                                        9218868437227405312,
                                        vec![sym("$x28"), sym("bexp"), 52, vec![sym("and"), sym("mant"), 4503599627370495]]
                                    ]
                                ],
                                vec![
                                    sym("$x15"),
                                    vec![sym("<"), sym("sign"), 0],
                                    sym("fbits"),
                                    vec![sym("xor"), sym("fbits"), -9223372036854775808]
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
            sym("val"),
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
        vec![sym("routine"), "rt_b_f64_sqrt", 2, sym("fsqrt")],
        vec![sym("routine"), "rt_b_f64_floor", 2, sym("ffloor")],
        vec![sym("routine"), "rt_b_f64_ceil", 2, sym("fceil")],
        vec![sym("routine"), "rt_b_f64_trunc", 2, sym("ftrunc")],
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
                    vec![
                        sym("$x2"),
                        sym("bits"),
                        vec![sym("f64->bits"), sym("f")],
                        sym("abs_bits"),
                        vec![sym("and"), sym("bits"), 9223372036854775807]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("u>="), sym("abs_bits"), 4890909195324358656],
                    vec![
                        sym("$x16"),
                        vec![sym("=="), sym("bits"), -4332462841530417152],
                        "rt_i64_to_val",
                        -9223372036854775808
                    ],
                    vec![sym("call-void"), "rt_err_f64_int"],
                    vec![sym("ret"), vec![None]]
                ],
                vec![sym("tailcall"), "rt_i64_to_val", vec![sym("f64->i64"), sym("f")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_f64_pow10",
            vec![vec![sym("e"), sym("i64")]],
            sym("f64"),
            vec![
                sym("$x14"),
                vec![sym("u<="), sym("e"), 22],
                vec![
                    sym("loadx"),
                    sym("f64"),
                    vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_f64_pow10"]]],
                    sym("e"),
                    8,
                    0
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
                        sym("$x15"),
                        vec![sym("!="), vec![sym("and"), sym("n"), 1], 0],
                        sym("res"),
                        vec![sym("fmul"), sym("res"), sym("cur")]
                    ],
                    vec![sym("set!"), sym("n"), vec![sym("shr"), sym("n"), 1]],
                    vec![
                        sym("$x15"),
                        vec![sym(">"), sym("n"), 0],
                        sym("cur"),
                        vec![sym("fmul"), sym("cur"), sym("cur")]
                    ]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64",
            vec![vec![sym("x"), sym("val")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![sym("w"), vec![sym("val->i64"), sym("x")], sym("tg"), vec![sym("and"), sym("w"), 7]],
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
                        vec![vec![sym("f"), sym("f64"), vec![sym("call"), "rt_w1d_big_to_f64", sym("x")]]],
                        vec![sym("tailcall"), "rt_f64_box", sym("f")]
                    ]
                ],
                vec![sym("$x16"), vec![sym("=="), sym("tg"), 2], "rt_f64_parse_str", sym("x")],
                vec![sym("call-void"), "rt_err_not_num"],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_f64_from_i64_u",
            vec![vec![sym("x"), sym("val")]],
            sym("f64"),
            vec![
                sym("$x8"),
                vec![sym("w"), vec![sym("val->i64"), sym("x")], sym("tg"), vec![sym("and"), sym("w"), 7]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 0],
                    vec![sym("ret"), vec![sym("i64->f64"), vec![sym("sar"), sym("w"), 3]]]
                ],
                vec![sym("if"), vec![sym("=="), sym("tg"), 6], vec![sym("tailcall"), "rt_w1d_big_to_f64", sym("x")]],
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
                vec![sym("call-void"), "rt_err_not_num"],
                vec![sym("ret"), vec![sym("bits->f64"), 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_i64",
            vec![vec![sym("x"), sym("val")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![sym("w"), vec![sym("val->i64"), sym("x")], sym("tg"), vec![sym("and"), sym("w"), 7]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 0],
                    vec![sym("tailcall"), "rt_f64_box", vec![sym("i64->f64"), vec![sym("sar"), sym("w"), 3]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 6],
                    vec![
                        sym("let"),
                        vec![vec![sym("f"), sym("f64"), vec![sym("call"), "rt_w1d_big_to_f64", sym("x")]]],
                        vec![sym("tailcall"), "rt_f64_box", sym("f")]
                    ]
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
                vec![sym("call-void"), "rt_err_not_num"],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ryu_ent_mv",
            vec![vec![sym("$x7"), sym("q"), sym("is_inv")]],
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
                                sym("$x13"),
                                sym("is_inv"),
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
        ]
    ]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 2).
// local
fn xa_air_rt_w1n_grpc_2() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1n_ryu_ent_cold",
            vec![vec![sym("$x7"), sym("q"), sym("is_inv")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("rem"), 0, sym("blo"), 0, sym("bhi"), 0, sym("delta"), 0, sym("corr"), 0],
                vec![
                    sym("$x13"),
                    sym("is_inv"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("bsp_a"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_bsp"]]],
                            vec![sym("bsp_p"), sym("ptr"), vec![sym("i64->ptr"), sym("bsp_a")]],
                            vec![
                                sym("$x2"),
                                sym("bi"),
                                vec![sym("$x19"), sym("q"), 2521, 16],
                                sym("bq"),
                                vec![sym("*"), sym("bi"), 26]
                            ]
                        ],
                        vec![
                            sym("$x10"),
                            sym("rem"),
                            vec![sym("-"), sym("q"), sym("bq")],
                            sym("blo"),
                            vec![sym("load"), sym("i64"), sym("bsp_p"), vec![sym("*"), sym("bi"), 16]],
                            sym("bhi"),
                            vec![sym("load"), sym("i64"), sym("bsp_p"), vec![sym("$x22"), sym("bi"), 16, 8]]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rem"), 0], vec![sym("ret"), sym("blo"), sym("bhi")]],
                        vec![
                            sym("set!"),
                            sym("delta"),
                            vec![sym("-"), vec![sym("$x19"), sym("q"), 1217359, 19], vec![sym("$x19"), sym("bq"), 1217359, 19]]
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("csp_a"),
                                vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_csp"]],
                                sym("cw"),
                                vec![sym("$x6"), sym("csp_a"), vec![sym("*"), vec![sym("shr"), sym("q"), 5], 8]],
                                sym("sh"),
                                vec![sym("shl"), vec![sym("and"), sym("q"), 31], 1]
                            ],
                            vec![sym("set!"), sym("corr"), vec![sym("$x21"), sym("cw"), sym("sh"), 3]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("binv_a"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_binv"]]],
                            vec![sym("binv_p"), sym("ptr"), vec![sym("i64->ptr"), sym("binv_a")]],
                            vec![
                                sym("$x2"),
                                sym("bi"),
                                vec![sym("$x19"), vec![sym("+"), sym("q"), 25], 2521, 16],
                                sym("bq"),
                                vec![sym("*"), sym("bi"), 26]
                            ]
                        ],
                        vec![
                            sym("$x10"),
                            sym("rem"),
                            vec![sym("-"), sym("bq"), sym("q")],
                            sym("blo"),
                            vec![sym("load"), sym("i64"), sym("binv_p"), vec![sym("*"), sym("bi"), 16]],
                            sym("bhi"),
                            vec![sym("load"), sym("i64"), sym("binv_p"), vec![sym("$x22"), sym("bi"), 16, 8]]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rem"), 0], vec![sym("ret"), sym("blo"), sym("bhi")]],
                        vec![
                            sym("set!"),
                            sym("delta"),
                            vec![sym("-"), vec![sym("$x19"), sym("bq"), 1217359, 19], vec![sym("$x19"), sym("q"), 1217359, 19]]
                        ],
                        vec![sym("$x13"), sym("blo"), vec![sym("$x24"), sym("bhi"), 1]],
                        vec![sym("$x24"), sym("blo"), 1],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("cinv_a"),
                                vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_cinv"]],
                                sym("cw"),
                                vec![sym("$x6"), sym("cinv_a"), vec![sym("*"), vec![sym("shr"), sym("q"), 5], 8]],
                                sym("sh"),
                                vec![sym("shl"), vec![sym("and"), sym("q"), 31], 1]
                            ],
                            vec![sym("set!"), sym("corr"), vec![sym("+"), vec![sym("$x21"), sym("cw"), sym("sh"), 3], 1]]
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
                        vec![
                            sym("$x2"),
                            sym("p5"),
                            vec![sym("loadx"), sym("i64"), sym("p5_p"), sym("rem"), 8, 0],
                            sym("p0_lo"),
                            vec![sym("*"), sym("blo"), sym("p5")],
                            sym("p0_hi"),
                            vec![sym("umulh"), sym("blo"), sym("p5")],
                            sym("p1_lo"),
                            vec![sym("*"), sym("bhi"), sym("p5")],
                            sym("p1_hi"),
                            vec![sym("umulh"), sym("bhi"), sym("p5")],
                            sym("mid"),
                            vec![sym("+"), sym("p0_hi"), sym("p1_lo")],
                            sym("carry"),
                            vec![sym("if"), vec![sym("u<"), sym("mid"), sym("p0_hi")], 1, 0],
                            sym("top"),
                            vec![sym("+"), sym("p1_hi"), sym("carry")],
                            sym("sh_inv"),
                            vec![sym("-"), 64, sym("delta")],
                            sym("r_lo"),
                            vec![sym("$x20"), vec![sym("shr"), sym("p0_lo"), sym("delta")], sym("mid"), sym("sh_inv")],
                            sym("r_hi"),
                            vec![sym("$x20"), vec![sym("shr"), sym("mid"), sym("delta")], sym("top"), sym("sh_inv")],
                            sym("f_lo"),
                            vec![sym("+"), sym("r_lo"), sym("corr")],
                            sym("f_hi"),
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
            vec![vec![sym("$x7"), sym("vr"), sym("vp"), sym("vm"), sym("jf")], vec![sym("buf"), sym("ptr")]],
            sym("i64"),
            vec![
                sym("$x12"),
                vec![sym("and"), sym("jf"), 3072],
                vec![sym("tailcall"), "rt_ryu_shorten_slow", sym("vr"), sym("vp"), sym("vm"), sym("jf"), sym("buf")]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("qvp0"),
                    vec![sym("$x17"), sym("vp"), -3689348814741910323, 3],
                    sym("qvm0"),
                    vec![sym("$x17"), sym("vm"), -3689348814741910323, 3]
                ],
                vec![
                    sym("$x16"),
                    vec![sym("u<="), sym("qvp0"), sym("qvm0")],
                    "rt_ryu_emit_digits",
                    vec![sym("+"), sym("vr"), vec![sym("select"), vec![sym("=="), sym("vr"), sym("vm")], 1, 0]],
                    vec![sym("sar"), sym("jf"), 16],
                    vec![sym("$x21"), sym("jf"), 8, 1],
                    sym("buf")
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("qvp1"),
                        vec![sym("$x17"), sym("qvp0"), -3689348814741910323, 3],
                        sym("qvm1"),
                        vec![sym("$x17"), sym("qvm0"), -3689348814741910323, 3]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<="), sym("qvp1"), sym("qvm1")],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("qvr0"),
                                vec![sym("$x17"), sym("vr"), -3689348814741910323, 3],
                                sym("ru0"),
                                vec![sym("$x25"), vec![sym("u>="), vec![sym("$x18"), sym("vr"), sym("qvr0"), 10], 5]]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_ryu_emit_digits",
                                vec![
                                    sym("+"),
                                    sym("qvr0"),
                                    vec![sym("select"), vec![sym("=="), sym("qvr0"), sym("qvm0")], 1, sym("ru0")]
                                ],
                                vec![sym("+"), vec![sym("sar"), sym("jf"), 16], 1],
                                vec![sym("$x21"), sym("jf"), 8, 1],
                                sym("buf")
                            ]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("qvp2"),
                            vec![sym("$x17"), sym("qvp1"), -3689348814741910323, 3],
                            sym("qvm2"),
                            vec![sym("$x17"), sym("qvm1"), -3689348814741910323, 3]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<="), sym("qvp2"), sym("qvm2")],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("qvr1"),
                                    vec![sym("$x17"), vec![sym("shr"), sym("vr"), 2], 2951479051793528259, 2],
                                    sym("ru1"),
                                    vec![sym("$x25"), vec![sym("u>="), vec![sym("$x18"), sym("vr"), sym("qvr1"), 100], 50]]
                                ],
                                vec![
                                    sym("tailcall"),
                                    "rt_ryu_emit_digits",
                                    vec![
                                        sym("+"),
                                        sym("qvr1"),
                                        vec![sym("select"), vec![sym("=="), sym("qvr1"), sym("qvm1")], 1, sym("ru1")]
                                    ],
                                    vec![sym("+"), vec![sym("sar"), sym("jf"), 16], 2],
                                    vec![sym("$x21"), sym("jf"), 8, 1],
                                    sym("buf")
                                ]
                            ]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1n_ryu_shorten_long",
                            sym("vr"),
                            sym("qvp2"),
                            sym("qvm2"),
                            vec![sym("+"), vec![sym("and"), sym("jf"), -16], 196608],
                            sym("buf")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_ryu_shorten_long",
            vec![
                vec![sym("$x7"), sym("vr_in"), sym("vp_in"), sym("vm_in"), sym("jf_in")],
                vec![sym("buf"), sym("ptr")]
            ],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("vp"), sym("vp_in"), sym("vm"), sym("vm_in"), sym("jf"), sym("jf_in")],
                vec![
                    sym("$x1"),
                    52,
                    vec![
                        vec![
                            vec![sym("$x17"), sym("vp"), -6067343680855748867, 26],
                            vec![sym("$x17"), sym("vm"), -6067343680855748867, 26],
                            524296
                        ],
                        vec![
                            vec![sym("$x17"), sym("vp"), 3777893186295716171, 11],
                            vec![sym("$x17"), sym("vm"), 3777893186295716171, 11],
                            262148
                        ],
                        vec![
                            vec![sym("$x17"), vec![sym("shr"), sym("vp"), 2], 2951479051793528259, 2],
                            vec![sym("$x17"), vec![sym("shr"), sym("vm"), 2], 2951479051793528259, 2],
                            131074
                        ],
                        vec![
                            vec![sym("$x17"), sym("vp"), -3689348814741910323, 3],
                            vec![sym("$x17"), sym("vm"), -3689348814741910323, 3],
                            65537
                        ]
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("vr"),
                        vec![sym("$x17"), vec![sym("shr"), sym("vr_in"), 3], 2361183241434822607, 4],
                        sym("rem"),
                        vec![sym("and"), sym("jf"), 15]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("rem"), 8],
                        vec![sym("set!"), sym("vr"), vec![sym("$x17"), sym("vr"), -6067343680855748867, 26]]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("rem"), 4],
                        vec![sym("set!"), sym("vr"), vec![sym("$x17"), sym("vr"), 3777893186295716171, 11]]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("rem"), 2],
                        vec![
                            sym("set!"),
                            sym("vr"),
                            vec![sym("$x17"), vec![sym("shr"), sym("vr"), 2], 2951479051793528259, 2]
                        ]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("rem"), 1],
                        vec![sym("set!"), sym("vr"), vec![sym("$x17"), sym("vr"), -3689348814741910323, 3]]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("p10"),
                            vec![
                                sym("loadx"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_ryu_pow10_u64"]]],
                                vec![sym("+"), sym("rem"), 3],
                                8,
                                0
                            ],
                            sym("ru"),
                            vec![
                                sym("$x25"),
                                vec![
                                    sym("u>="),
                                    vec![sym("$x18"), sym("vr_in"), sym("vr"), sym("p10")],
                                    vec![sym("shr"), sym("p10"), 1]
                                ]
                            ]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_ryu_emit_digits",
                            vec![sym("+"), sym("vr"), vec![sym("select"), vec![sym("=="), sym("vr"), sym("vm")], 1, sym("ru")]],
                            vec![sym("sar"), sym("jf"), 16],
                            vec![sym("$x21"), sym("jf"), 8, 1],
                            sym("buf")
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 3).
// local
fn xa_air_rt_w1n_grpc_3() -> Val {
    vec![vec![sym("routine"), "rt_ryu_shorten_slow", vec![
        vec![sym("$x7"), sym("vr_in"), sym("vp_in"), sym("vm_in"), sym("jf")],
        vec![sym("buf"), sym("ptr")]
    ], sym("i64"), vec![
        sym("$x9"),
        vec![
            sym("vr"),
            sym("vr_in"),
            sym("vp"),
            sym("vp_in"),
            sym("vm"),
            sym("vm_in"),
            sym("even"),
            vec![sym("$x21"), sym("jf"), 9, 1],
            sym("vr_tz"),
            vec![sym("$x21"), sym("jf"), 10, 1],
            sym("vm_tz"),
            vec![sym("$x21"), sym("jf"), 11, 1],
            sym("removed"),
            0,
            sym("last_rem"),
            0,
            sym("m10"),
            -3689348814741910323
        ],
        vec![
            sym("while"),
            vec![sym("=="), 1, 1],
            vec![
                sym("$x9"),
                vec![
                    sym("qvp"),
                    vec![sym("$x17"), sym("vp"), -6067343680855748867, 26],
                    sym("qvm"),
                    vec![sym("$x17"), sym("vm"), -6067343680855748867, 26]
                ],
                vec![sym("if"), vec![sym("u<="), sym("qvp"), sym("qvm")], vec![sym("break")]],
                vec![
                    sym("$x8"),
                    vec![
                        sym("qvr"),
                        vec![sym("$x17"), sym("vr"), -6067343680855748867, 26],
                        sym("rvr"),
                        vec![sym("$x18"), sym("vr"), sym("qvr"), 100000000],
                        sym("top"),
                        vec![sym("$x19"), sym("rvr"), 112589991, 50]
                    ],
                    vec![
                        sym("$x10"),
                        sym("vm_tz"),
                        vec![
                            sym("select"),
                            vec![sym("=="), sym("vm"), vec![sym("*"), sym("qvm"), 100000000]],
                            sym("vm_tz"),
                            0
                        ],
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
                        ],
                        sym("last_rem"),
                        sym("top"),
                        sym("vr"),
                        sym("qvr"),
                        sym("vp"),
                        sym("qvp"),
                        sym("vm"),
                        sym("qvm")
                    ],
                    vec![sym("$x23"), sym("removed"), 8]
                ]
            ]
        ],
        vec![
            sym("$x9"),
            vec![
                sym("qvp4"),
                vec![sym("$x17"), sym("vp"), 3777893186295716171, 11],
                sym("qvm4"),
                vec![sym("$x17"), sym("vm"), 3777893186295716171, 11]
            ],
            vec![
                sym("if"),
                vec![sym("u>"), sym("qvp4"), sym("qvm4")],
                vec![
                    sym("$x8"),
                    vec![
                        sym("qvr4"),
                        vec![sym("$x17"), sym("vr"), 3777893186295716171, 11],
                        sym("rvr4"),
                        vec![sym("$x18"), sym("vr"), sym("qvr4"), 10000],
                        sym("top4"),
                        vec![sym("$x19"), sym("rvr4"), 67109, 26]
                    ],
                    vec![
                        sym("$x10"),
                        sym("vm_tz"),
                        vec![sym("select"), vec![sym("=="), sym("vm"), vec![sym("*"), sym("qvm4"), 10000]], sym("vm_tz"), 0],
                        sym("vr_tz"),
                        vec![
                            sym("select"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("last_rem"), 0],
                                vec![sym("=="), sym("rvr4"), vec![sym("*"), sym("top4"), 1000]]
                            ],
                            sym("vr_tz"),
                            0
                        ],
                        sym("last_rem"),
                        sym("top4"),
                        sym("vr"),
                        sym("qvr4"),
                        sym("vp"),
                        sym("qvp4"),
                        sym("vm"),
                        sym("qvm4")
                    ],
                    vec![sym("$x23"), sym("removed"), 4]
                ]
            ]
        ],
        vec![
            sym("while"),
            vec![sym("=="), 1, 1],
            vec![
                sym("$x9"),
                vec![
                    sym("qvp"),
                    vec![sym("$x17"), sym("vp"), sym("m10"), 3],
                    sym("qvm"),
                    vec![sym("$x17"), sym("vm"), sym("m10"), 3]
                ],
                vec![sym("if"), vec![sym("u<="), sym("qvp"), sym("qvm")], vec![sym("break")]],
                vec![
                    sym("$x8"),
                    vec![
                        sym("vm_rem"),
                        vec![sym("$x18"), sym("vm"), sym("qvm"), 10],
                        sym("qvr"),
                        vec![sym("$x17"), sym("vr"), sym("m10"), 3],
                        sym("vr_rem"),
                        vec![sym("$x18"), sym("vr"), sym("qvr"), 10]
                    ],
                    vec![
                        sym("$x10"),
                        sym("vm_tz"),
                        vec![sym("select"), vec![sym("=="), sym("vm_rem"), 0], sym("vm_tz"), 0],
                        sym("vr_tz"),
                        vec![sym("select"), vec![sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0],
                        sym("last_rem"),
                        sym("vr_rem"),
                        sym("vr"),
                        sym("qvr"),
                        sym("vp"),
                        sym("qvp"),
                        sym("vm"),
                        sym("qvm")
                    ],
                    vec![sym("set!"), sym("removed"), vec![sym("+"), sym("removed"), 1]]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            sym("vm_tz"),
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("$x8"),
                    vec![
                        sym("qvm"),
                        vec![sym("$x17"), sym("vm"), sym("m10"), 3],
                        sym("vm_rem"),
                        vec![sym("$x18"), sym("vm"), sym("qvm"), 10]
                    ],
                    vec![sym("$x12"), sym("vm_rem"), vec![sym("break")]],
                    vec![
                        sym("set!"),
                        sym("vr_tz"),
                        vec![sym("select"), vec![sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("qvr"),
                            vec![sym("$x17"), sym("vr"), sym("m10"), 3],
                            sym("vr_rem"),
                            vec![sym("$x18"), sym("vr"), sym("qvr"), 10],
                            sym("qvp"),
                            vec![sym("$x17"), sym("vp"), sym("m10"), 3]
                        ],
                        vec![
                            sym("$x10"),
                            sym("last_rem"),
                            sym("vr_rem"),
                            sym("vr"),
                            sym("qvr"),
                            sym("vp"),
                            sym("qvp"),
                            sym("vm"),
                            sym("qvm")
                        ],
                        vec![sym("set!"), sym("removed"), vec![sym("+"), sym("removed"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x15"),
            vec![
                sym("and"),
                vec![sym("!="), sym("vr_tz"), 0],
                vec![sym("=="), sym("last_rem"), 5],
                vec![sym("=="), vec![sym("and"), sym("vr"), 1], 0]
            ],
            sym("last_rem"),
            4
        ],
        vec![
            sym("$x15"),
            vec![
                sym("or"),
                vec![
                    sym("and"),
                    vec![sym("=="), sym("vr"), sym("vm")],
                    vec![sym("or"), vec![sym("=="), sym("even"), 0], vec![sym("=="), sym("vm_tz"), 0]]
                ],
                vec![sym("u>="), sym("last_rem"), 5]
            ],
            sym("vr"),
            vec![sym("+"), sym("vr"), 1]
        ],
        vec![
            sym("tailcall"),
            "rt_ryu_emit_digits",
            sym("vr"),
            vec![sym("+"), vec![sym("sar"), sym("jf"), 16], sym("removed")],
            vec![sym("$x21"), sym("jf"), 8, 1],
            sym("buf")
        ]
    ]], vec![
        sym("routine"),
        "rt_f64_to_str_raw",
        vec![vec![sym("f"), sym("f64")]],
        sym("val"),
        vec![
            sym("$x8"),
            vec![
                sym("bits"),
                vec![sym("f64->bits"), sym("f")],
                sym("sign"),
                vec![sym("shr"), sym("bits"), 63],
                sym("abs_bits"),
                vec![sym("and"), sym("bits"), 9223372036854775807]
            ],
            vec![
                sym("$x16"),
                vec![sym("u>="), vec![sym("-"), sym("abs_bits"), 1], 9218868437227405311],
                "rt_w1n_f64_str_special",
                sym("abs_bits"),
                sym("sign")
            ],
            vec![
                sym("$x8"),
                vec![sym("cur"), vec![sym("hp-get")], sym("chk"), vec![sym("+"), sym("cur"), 48]],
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
                                sym("$x2"),
                                sym("len"),
                                vec![
                                    sym("call"),
                                    "rt_ryu_format",
                                    sym("abs_bits"),
                                    sym("sign"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]
                                ],
                                sym("totb"),
                                vec![sym("and"), vec![sym("+"), sym("len"), 24], -8]
                            ],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]
                        ],
                        vec![sym("hp-set"), vec![sym("+"), sym("cur"), sym("totb")]],
                        vec![
                            sym("$x3"),
                            sym("pp"),
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16],
                            8,
                            sym("len"),
                            vec![sym("+"), 16, sym("len")],
                            0
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ],
            vec![sym("tailcall"), "rt_w1n_f64_str_slow", sym("abs_bits"), sym("sign")]
        ]
    ], vec![
        sym("routine"),
        "rt_w1n_f64_str_special",
        vec![vec![sym("$x7"), sym("abs_bits"), sym("sign")]],
        sym("val"),
        vec![
            sym("$x14"),
            vec![sym("u>"), sym("abs_bits"), 9218868437227405312],
            vec![sym("data"), "rt_d_nan"]
        ],
        vec![
            sym("$x14"),
            vec![sym("=="), sym("abs_bits"), 9218868437227405312],
            vec![sym("$x12"), sym("sign"), vec![sym("data"), "rt_d_neg_inf"], vec![sym("data"), "rt_d_inf"]]
        ],
        vec![
            sym("ret"),
            vec![
                sym("$x12"),
                sym("sign"),
                vec![sym("data"), "rt_d_neg_zero"],
                vec![sym("data"), "rt_d_pos_zero"]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1n_f64_str_slow",
        vec![vec![sym("$x7"), sym("abs_bits"), sym("sign")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let*"),
            vec![
                vec![sym("buf"), sym("ptr"), vec![sym("ptr+"), vec![sym("alloca"), 48], 8]],
                vec![
                    sym("$x2"),
                    sym("buf_i"),
                    vec![sym("ptr->i64"), sym("buf")],
                    sym("len"),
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
    ]]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 4).
// local
fn xa_air_rt_w1n_grpc_4() -> Val {
    vec![vec![
        sym("routine"),
        "rt_b_f64_to_str",
        vec![vec![sym("x"), sym("val")]],
        sym("val"),
        vec![
            sym("$x8"),
            vec![sym("w"), vec![sym("val->i64"), sym("x")], sym("tg"), vec![sym("and"), sym("w"), 7]],
            vec![
                sym("if"),
                vec![sym("=="), sym("tg"), 5],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]]],
                    vec![
                        sym("$x16"),
                        vec![sym("=="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), 0], 248], 216],
                        "rt_f64_to_str_raw",
                        vec![sym("load"), sym("f64"), sym("p"), 8]
                    ],
                    vec![sym("tailcall"), "rt_w1n_fmt_bad"]
                ]
            ],
            vec![
                sym("$x16"),
                vec![sym("=="), sym("tg"), 0],
                "rt_f64_to_str_raw",
                vec![sym("i64->f64"), vec![sym("sar"), sym("w"), 3]]
            ],
            vec![sym("$x16"), vec![sym("=="), sym("tg"), 6], "rt_w1n_f64_str_big", sym("x")],
            vec![sym("tailcall"), "rt_w1n_fmt_bad"]
        ]
    ], vec![
        sym("routine"),
        "rt_w1n_f64_str_big",
        vec![vec![sym("x"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("tailcall"), "rt_f64_to_str_raw", vec![sym("call"), "rt_f64_unbox", sym("x")]]
    ], vec![
        sym("routine"),
        "rt_el_core",
        8,
        vec![
            vec![
                vec![
                    sym("$x16"),
                    vec![sym("u>="), vec![sym("+"), sym("q"), 63], 127],
                    "rt_w1n_el_core_cold",
                    sym("w0"),
                    sym("q")
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("k"), sym("i64"), vec![sym("+"), vec![sym("$x19"), sym("q"), 1217359, 19], 1]],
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
            vec![
                sym("$x10"),
                sym("exp2_base"),
                vec![sym("+"), vec![sym("-"), vec![sym("+"), sym("k"), sym("q")], sym("lz")], 10],
                sym("elo"),
                vec![sym("load"), sym("i64"), sym("ep"), 0],
                sym("ehi"),
                vec![sym("load"), sym("i64"), sym("ep"), 8]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("ae"),
                    vec![sym("-"), 0, sym("q")],
                    sym("k"),
                    vec![sym("+"), vec![sym("$x19"), sym("ae"), 1217359, 19], 1]
                ],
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
            vec![
                sym("$x10"),
                sym("exp2_base"),
                vec![sym("-"), vec![sym("-"), vec![sym("-"), 11, sym("lz")], sym("ae")], sym("k")],
                sym("elo"),
                vec![sym("load"), sym("i64"), sym("ep"), 0],
                sym("ehi"),
                vec![sym("load"), sym("i64"), sym("ep"), 8]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_el_scan",
        vec![vec![sym("s"), sym("val")]],
        sym("i64"),
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("os"),
                    vec![sym("-"), vec![sym("val->i64"), sym("s")], 2],
                    sym("slen"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os")], 8]
                ],
                vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]]],
                vec![sym("$x2"), sym("i"), 0, sym("neg"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("slen")],
                vec![
                    sym("$x9"),
                    vec![sym("c"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
                sym("$x9"),
                vec![sym("c0"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
                sym("$x9"),
                vec![sym("w"), 0, sym("nd"), 0, sym("exp_adj"), 0, sym("trunc_f"), 0],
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
                                    vec![sym("set!"), sym("w"), vec![sym("$x22"), sym("w"), 10, sym("d")]],
                                    vec![sym("set!"), sym("nd"), vec![sym("+"), sym("nd"), 1]]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("$x23"), sym("exp_adj"), 1],
                                    vec![sym("$x15"), vec![sym("!="), sym("d"), 0], sym("trunc_f"), 1]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("and"),
                        vec![sym("<"), sym("i"), sym("slen")],
                        vec![
                            sym("=="),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]],
                            46
                        ]
                    ],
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
                                        vec![sym("set!"), sym("w"), vec![sym("$x22"), sym("w"), 10, sym("d")]],
                                        vec![sym("set!"), sym("nd"), vec![sym("+"), sym("nd"), 1]],
                                        vec![sym("$x24"), sym("exp_adj"), 1]
                                    ],
                                    vec![sym("$x15"), vec![sym("!="), sym("d"), 0], sym("trunc_f"), 1]
                                ],
                                vec![sym("$x24"), sym("exp_adj"), 1]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("e_val"),
                        vec![sym("call"), "rt_w1n_scan_dec_exp", vec![sym("+"), sym("os"), 16], sym("slen"), sym("i")]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("q"), vec![sym("+"), sym("exp_adj"), sym("e_val")]],
                        vec![sym("if"), vec![sym("=="), sym("w"), 0], vec![sym("ret"), -1]],
                        vec![
                            sym("$x14"),
                            vec![sym(">"), sym("q"), 308],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("neg"), 0],
                                vec![sym("xor"), 9218868437227405312, -9223372036854775808],
                                9218868437227405312
                            ]
                        ],
                        vec![
                            sym("$x14"),
                            vec![sym("<"), sym("q"), -342],
                            vec![sym("if"), vec![sym("!="), sym("neg"), 0], -9223372036854775808, 0]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("res"), vec![sym("call"), "rt_el_core", sym("w"), sym("q")]],
                            vec![sym("if"), vec![sym("=="), sym("res"), -1], vec![sym("ret"), -1]],
                            vec![
                                sym("$x12"),
                                sym("trunc_f"),
                                vec![
                                    sym("$x9"),
                                    vec![sym("res2"), vec![sym("call"), "rt_el_core", vec![sym("+"), sym("w"), 1], sym("q")]],
                                    vec![sym("if"), vec![sym("!="), sym("res"), sym("res2")], vec![sym("ret"), -1]]
                                ]
                            ],
                            vec![
                                sym("$x15"),
                                vec![sym("!="), sym("neg"), 0],
                                sym("res"),
                                vec![sym("xor"), sym("res"), -9223372036854775808]
                            ],
                            vec![sym("ret"), sym("res")]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_big_bitlen",
        vec![vec![sym("x"), sym("val")]],
        sym("i64"),
        vec![
            sym("$x8"),
            vec![sym("w"), vec![sym("val->i64"), sym("x")], sym("tg"), vec![sym("and"), sym("w"), 7]],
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
                    vec![
                        sym("$x2"),
                        sym("obj"),
                        vec![sym("-"), sym("w"), 6],
                        sym("nl"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]
                    ],
                    vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 24]]]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("nl"), 0],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("top"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i32"), sym("lp"), vec![sym("*"), vec![sym("-"), sym("nl"), 1], 4]]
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
    ], vec![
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
                vec![
                    sym("$x2"),
                    sym("ob0"),
                    vec![sym("-"), vec![sym("val->i64"), sym("bx")], 6],
                    sym("nx"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob0")], 16],
                    sym("sx"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob0")], 8],
                    sym("ws"),
                    vec![sym("shr"), sym("shift"), 5],
                    sym("bs"),
                    vec![sym("and"), sym("shift"), 31],
                    sym("out_n"),
                    vec![sym("+"), sym("nx"), vec![sym("+"), sym("ws"), 1]]
                ],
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
                vec![sym("$x2"), sym("i"), 0, sym("carry"), 0]
            ],
            vec![
                sym("$x13"),
                sym("bs"),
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
                            sym("$x8"),
                            vec![
                                sym("v"),
                                vec![sym("$x29"), sym("lx"), vec![sym("*"), sym("i"), 4]],
                                sym("nv"),
                                vec![sym("$x28"), sym("v"), sym("bs"), sym("carry")]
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
    ]]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 5).
// local
fn xa_air_rt_w1n_grpc_5() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_big_pow",
            vec![vec![sym("$x7"), sym("base"), sym("exp")]],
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
                        sym("$x15"),
                        vec![sym("!="), vec![sym("and"), sym("n"), 1], 0],
                        sym("acc"),
                        vec![sym("call"), "rt_mul2", sym("acc"), sym("b")]
                    ],
                    vec![sym("set!"), sym("n"), vec![sym("shr"), sym("n"), 1]],
                    vec![
                        sym("$x15"),
                        vec![sym(">"), sym("n"), 0],
                        sym("b"),
                        vec![sym("call"), "rt_mul2", sym("b"), sym("b")]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_el_core_cold",
            8,
            None,
            vec![
                sym("let"),
                vec![vec![sym("k"), sym("i64"), vec![sym("+"), vec![sym("$x19"), sym("q"), 1217359, 19], 1]]],
                vec![
                    sym("set!"),
                    sym("exp2_base"),
                    vec![sym("+"), vec![sym("-"), vec![sym("+"), sym("k"), sym("q")], sym("lz")], 10]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("rlo"), sym("i64")], vec![sym("rhi"), sym("i64")]],
                    vec![sym("call"), "rt_w1n_ryu_ent_cold", sym("q"), 0],
                    vec![sym("$x10"), sym("elo"), sym("rlo"), sym("ehi"), sym("rhi")]
                ]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("ae"),
                    vec![sym("-"), 0, sym("q")],
                    sym("k"),
                    vec![sym("+"), vec![sym("$x19"), sym("ae"), 1217359, 19], 1]
                ],
                vec![
                    sym("set!"),
                    sym("exp2_base"),
                    vec![sym("-"), vec![sym("-"), vec![sym("-"), 11, sym("lz")], sym("ae")], sym("k")]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("rlo"), sym("i64")], vec![sym("rhi"), sym("i64")]],
                    vec![sym("call"), "rt_w1n_ryu_ent_cold", sym("ae"), 1],
                    vec![sym("$x10"), sym("elo"), sym("rlo"), sym("ehi"), sym("rhi")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_f64_ldexp",
            vec![vec![sym("x_in"), sym("f64")], vec![sym("k_in"), sym("i64")]],
            sym("f64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("x"), sym("f64"), sym("x_in")],
                    vec![sym("k"), sym("i64"), sym("k_in")],
                    vec![sym("two64"), sym("f64"), vec![sym("bits->f64"), 4895412794951729152]],
                    vec![sym("two"), sym("f64"), vec![sym("bits->f64"), 4611686018427387904]]
                ],
                vec![
                    sym("$x1"),
                    80,
                    vec![
                        vec![sym(">="), 64, sym("fdiv"), sym("two64"), sym("-")],
                        vec![sym(">="), 1, sym("fdiv"), sym("two"), sym("-")]
                    ]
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
        ]
    ]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 6).
// local
fn xa_air_rt_w1n_grpc_6() -> Val {
    vec![vec![sym("routine"), "rt_f64_parse_exact", vec![vec![sym("s"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("let*"), vec![
        vec![
            sym("$x2"),
            sym("os0"),
            vec![sym("-"), vec![sym("val->i64"), sym("s")], 2],
            sym("slen"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os0")], 8]
        ],
        vec![sym("sp0"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("os0"), 16]]],
        vec![sym("$x2"), sym("i"), 0, sym("neg"), 0]
    ], vec![
        sym("while"),
        vec![sym("<"), sym("i"), sym("slen")],
        vec![
            sym("$x9"),
            vec![sym("c"), vec![sym("$x5"), sym("sp0"), sym("i")]],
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
    ], vec![
        sym("if"),
        vec![sym("<"), sym("i"), sym("slen")],
        vec![
            sym("$x9"),
            vec![sym("c0"), vec![sym("$x5"), sym("sp0"), sym("i")]],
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
    ], vec![sym("$x9"), vec![
        sym("sig"),
        0,
        sym("frac_len"),
        0,
        sym("saw_nz"),
        0,
        sym("saw_digit"),
        0,
        sym("sticky_800"),
        0,
        sym("j"),
        sym("i")
    ], vec![
        sym("while"),
        vec![sym("<"), sym("j"), sym("slen")],
        vec![
            sym("$x9"),
            vec![sym("d"), vec![sym("-"), vec![sym("$x5"), sym("sp0"), sym("j")], 48]],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                vec![sym("break")]
            ],
            vec![sym("set!"), sym("saw_digit"), 1],
            vec![
                sym("$x11"),
                vec![sym("or"), vec![sym("!="), sym("saw_nz"), 0], vec![sym("!="), sym("d"), 0]],
                vec![sym("set!"), sym("saw_nz"), 1],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("sig"), 800],
                    vec![sym("$x15"), vec![sym("!="), sym("d"), 0], sym("sticky_800"), 1]
                ],
                vec![sym("set!"), sym("sig"), vec![sym("+"), sym("sig"), 1]]
            ],
            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
        ]
    ], vec![
        sym("$x11"),
        vec![
            sym("and"),
            vec![sym("<"), sym("j"), sym("slen")],
            vec![sym("=="), vec![sym("$x5"), sym("sp0"), sym("j")], 46]
        ],
        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]],
        vec![
            sym("while"),
            vec![sym("<"), sym("j"), sym("slen")],
            vec![
                sym("$x9"),
                vec![sym("d"), vec![sym("-"), vec![sym("$x5"), sym("sp0"), sym("j")], 48]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                    vec![sym("break")]
                ],
                vec![sym("set!"), sym("saw_digit"), 1],
                vec![sym("$x23"), sym("frac_len"), 1],
                vec![
                    sym("$x11"),
                    vec![sym("or"), vec![sym("!="), sym("saw_nz"), 0], vec![sym("!="), sym("d"), 0]],
                    vec![sym("set!"), sym("saw_nz"), 1],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("sig"), 800],
                        vec![sym("$x15"), vec![sym("!="), sym("d"), 0], sym("sticky_800"), 1]
                    ],
                    vec![sym("set!"), sym("sig"), vec![sym("+"), sym("sig"), 1]]
                ],
                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
            ]
        ]
    ], vec![sym("$x9"), vec![
        sym("e_val"),
        vec![sym("call"), "rt_w1n_scan_dec_exp", vec![sym("+"), sym("os0"), 16], sym("slen"), sym("j")]
    ], vec![
        sym("$x13"),
        sym("saw_nz"),
        vec![
            sym("$x9"),
            vec![
                sym("z_neg"),
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("neg"), 0], vec![sym("!="), sym("saw_digit"), 0]],
                    1,
                    0
                ]
            ],
            vec![sym("$x27"), vec![sym("bits->f64"), vec![sym("$x12"), sym("z_neg"), -9223372036854775808, 0]]]
        ]
    ], vec![sym("$x8"), vec![
        sym("keep_sig"),
        vec![sym("if"), vec![sym(">"), sym("sig"), 800], 801, sym("sig")],
        sym("e"),
        vec![sym("-"), sym("e_val"), sym("frac_len")],
        sym("e_adj"),
        vec![
            sym("if"),
            vec![sym(">"), sym("sig"), 800],
            vec![sym("+"), sym("e"), vec![sym("-"), sym("sig"), 801]],
            sym("e")
        ]
    ], vec![
        sym("$x16"),
        vec![sym(">="), vec![sym("+"), vec![sym("-"), sym("keep_sig"), 1], sym("e_adj")], 309],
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
    ], vec![
        sym("$x16"),
        vec![sym("<="), vec![sym("+"), sym("keep_sig"), sym("e_adj")], -326],
        "rt_f64_box",
        vec![sym("bits->f64"), vec![sym("if"), vec![sym("!="), sym("neg"), 0], -9223372036854775808, 0]]
    ], vec![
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
            vec![
                sym("$x2"),
                sym("k"),
                sym("i"),
                sym("wp"),
                0,
                sym("nz2"),
                0,
                sym("max_fill"),
                vec![sym("if"), vec![sym(">"), sym("sig"), 800], 800, sym("sig")]
            ]
        ],
        vec![
            sym("while"),
            vec![sym("and"), vec![sym("<"), sym("k"), sym("slen")], vec![sym("<"), sym("wp"), sym("max_fill")]],
            vec![
                sym("$x9"),
                vec![sym("d"), vec![sym("-"), vec![sym("$x5"), sym("sp"), sym("k")], 48]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                    vec![sym("break")]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("or"), vec![sym("!="), sym("nz2"), 0], vec![sym("!="), sym("d"), 0]],
                    vec![sym("set!"), sym("nz2"), 1],
                    vec![sym("$x4"), sym("dp"), sym("wp"), vec![sym("+"), sym("d"), 48]],
                    vec![sym("set!"), sym("wp"), vec![sym("+"), sym("wp"), 1]]
                ],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
            ]
        ],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                vec![sym("<"), sym("k"), sym("slen")],
                vec![sym("=="), vec![sym("$x5"), sym("sp"), sym("k")], 46],
                vec![sym("<"), sym("wp"), sym("max_fill")]
            ],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]],
            vec![
                sym("while"),
                vec![sym("and"), vec![sym("<"), sym("k"), sym("slen")], vec![sym("<"), sym("wp"), sym("max_fill")]],
                vec![
                    sym("$x9"),
                    vec![sym("d"), vec![sym("-"), vec![sym("$x5"), sym("sp"), sym("k")], 48]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                        vec![sym("break")]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("or"), vec![sym("!="), sym("nz2"), 0], vec![sym("!="), sym("d"), 0]],
                        vec![sym("set!"), sym("nz2"), 1],
                        vec![sym("$x4"), sym("dp"), sym("wp"), vec![sym("+"), sym("d"), 48]],
                        vec![sym("set!"), sym("wp"), vec![sym("+"), sym("wp"), 1]]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym(">"), sym("sig"), 800],
            vec![sym("$x4"), sym("dp"), 800, vec![sym("$x12"), sym("sticky_800"), 49, 48]]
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
                    vec![
                        sym("$x2"),
                        sym("bl_n"),
                        vec![sym("call"), "rt_big_bitlen", sym("num")],
                        sym("bl_d"),
                        vec![sym("call"), "rt_big_bitlen", sym("den")],
                        sym("k0"),
                        vec![sym("-"), 52, vec![sym("-"), sym("bl_n"), sym("bl_d")]]
                    ],
                    vec![sym("nn"), sym("val"), sym("num")],
                    vec![sym("dd"), sym("val"), sym("den")]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("k0"), 0],
                    vec![
                        sym("$x10"),
                        sym("nn"),
                        vec![sym("call"), "rt_big_shl", sym("num"), sym("k0")],
                        sym("dd"),
                        vec![sym("call"), "rt_big_shl", sym("den"), vec![sym("-"), 0, sym("k0")]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("k1"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("<"),
                                    vec![sym("call"), "rt_cmp", sym("nn"), vec![sym("call"), "rt_big_shl", sym("dd"), 52]],
                                    0
                                ],
                                vec![sym("+"), sym("k0"), 1],
                                sym("k0")
                            ],
                            sym("kf"),
                            vec![sym("if"), vec![sym(">"), sym("k1"), 1074], 1074, sym("k1")]
                        ],
                        vec![sym("nn2"), sym("val"), sym("num")],
                        vec![sym("dd2"), sym("val"), sym("den")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("kf"), 0],
                        vec![
                            sym("$x10"),
                            sym("nn2"),
                            vec![sym("call"), "rt_big_shl", sym("num"), sym("kf")],
                            sym("dd2"),
                            vec![sym("call"), "rt_big_shl", sym("den"), vec![sym("-"), 0, sym("kf")]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("$x2"),
                                sym("bl2_n"),
                                vec![sym("call"), "rt_big_bitlen", sym("nn2")],
                                sym("bl2_d"),
                                vec![sym("call"), "rt_big_bitlen", sym("dd2")],
                                sym("nb"),
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("bl2_n"), sym("bl2_d")],
                                    vec![sym("-"), sym("bl2_n"), sym("bl2_d")],
                                    0
                                ]
                            ],
                            vec![sym("d_sh"), sym("val"), vec![sym("call"), "rt_big_shl", sym("dd2"), sym("nb")]],
                            vec![sym("r"), sym("val"), sym("nn2")],
                            vec![sym("$x2"), sym("qi"), 0, sym("bi"), sym("nb")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym(">="), sym("bi"), 0],
                            vec![sym("set!"), sym("qi"), vec![sym("shl"), sym("qi"), 1]],
                            vec![
                                sym("$x11"),
                                vec![sym(">="), vec![sym("call"), "rt_cmp", sym("r"), sym("d_sh")], 0],
                                vec![
                                    sym("$x10"),
                                    sym("r"),
                                    vec![sym("call"), "rt_sub2", sym("r"), sym("d_sh")],
                                    sym("qi"),
                                    vec![sym("or"), sym("qi"), 1]
                                ]
                            ],
                            vec![
                                sym("$x15"),
                                vec![sym(">"), sym("bi"), 0],
                                sym("r"),
                                vec![sym("call"), "rt_add2", sym("r"), sym("r")]
                            ],
                            vec![sym("$x24"), sym("bi"), 1]
                        ],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("c"),
                                vec![sym("call"), "rt_cmp", vec![sym("call"), "rt_add2", sym("r"), sym("r")], sym("d_sh")]
                            ],
                            vec![
                                sym("$x15"),
                                vec![
                                    sym("or"),
                                    vec![sym(">"), sym("c"), 0],
                                    vec![sym("and"), vec![sym("=="), sym("c"), 0], vec![sym("!="), vec![sym("and"), sym("qi"), 1], 0]]
                                ],
                                sym("qi"),
                                vec![sym("+"), sym("qi"), 1]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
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
                                sym("$x15"),
                                vec![sym("!="), sym("neg"), 0],
                                sym("rbits"),
                                vec![sym("xor"), sym("rbits"), -9223372036854775808]
                            ],
                            vec![sym("$x27"), vec![sym("bits->f64"), sym("rbits")]]
                        ]
                    ]
                ]
            ]
        ]
    ]]]]]]]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 7).
// local
fn xa_air_rt_w1n_grpc_7() -> Val {
    vec![vec![sym("routine"), "rt_f64_parse_fast_raw", vec![vec![sym("s"), sym("val")], vec![sym("slen"), sym("i64")]], sym("val"), vec![
        sym("if"),
        vec![sym("or"), vec![sym("<="), sym("slen"), 0], vec![sym(">"), sym("slen"), 32]],
        vec![sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
    ], vec![sym("let*"), vec![
        vec![
            sym("p"),
            sym("ptr"),
            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14]]
        ],
        vec![
            sym("$x2"),
            sym("first"),
            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), 0]],
            sym("is_d0"),
            vec![sym("select"), vec![sym("u<"), vec![sym("-"), sym("first"), 48], 10], 1, 0]
        ]
    ], vec![sym("if"), vec![
        sym("or"),
        vec![sym("!="), sym("is_d0"), 0],
        vec![sym("=="), sym("first"), 45],
        vec![sym("=="), sym("first"), 43]
    ], vec![sym("$x9"), vec![
        sym("i"),
        vec![sym("select"), vec![sym("!="), sym("is_d0"), 0], 0, 1],
        sym("w"),
        0,
        sym("sig"),
        0,
        sym("saw_digit"),
        0,
        sym("exp"),
        0,
        sym("in_frac"),
        0
    ], vec![
        sym("$x11"),
        vec![sym("<"), sym("i"), sym("slen")],
        vec![
            sym("$x9"),
            vec![
                sym("d0"),
                vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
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
                    vec![
                        sym("$x10"),
                        sym("saw_digit"),
                        1,
                        sym("w"),
                        sym("d0"),
                        sym("sig"),
                        vec![sym("select"), vec![sym("!="), sym("d0"), 0], 1, 0]
                    ],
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
                            sym("$x9"),
                            vec![
                                sym("v0"),
                                vec![sym("xor"), vec![sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304]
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
                                sym("$x8"),
                                vec![
                                    sym("v1"),
                                    vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v0"), 2561], 8], 71777214294589695],
                                    sym("v2"),
                                    vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v1"), 6553601], 16], 281470681808895],
                                    sym("d8"),
                                    vec![sym("shr"), vec![sym("*"), sym("v2"), 42949672960001], 32]
                                ],
                                vec![sym("$x10"), sym("saw_digit"), 1, sym("w"), vec![sym("$x22"), sym("w"), 100000000, sym("d8")]],
                                vec![sym("$x23"), sym("sig"), 8],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                            ]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("slen")],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("d"),
                                vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                            ],
                            vec![sym("if"), vec![sym("u>="), sym("d"), 10], vec![sym("break")]],
                            vec![sym("set!"), sym("saw_digit"), 1],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("sig"), 19],
                                vec![sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
                            ],
                            vec![sym("set!"), sym("w"), vec![sym("$x22"), sym("w"), 10, sym("d")]],
                            vec![sym("set!"), sym("sig"), vec![sym("+"), sym("sig"), 1]],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("and"),
                            vec![sym("<"), sym("i"), sym("slen")],
                            vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 46]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                        vec![sym("set!"), sym("in_frac"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            sym("in_frac"),
            vec![
                sym("$x9"),
                vec![sym("frac_start"), sym("i")],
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
                    sym("$x9"),
                    vec![sym("sig_rem"), vec![sym("-"), 19, sym("sig")]],
                    vec![
                        sym("while"),
                        vec![
                            sym("and"),
                            vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("slen")],
                            vec![sym(">="), sym("sig_rem"), 8]
                        ],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("v0"),
                                vec![sym("xor"), vec![sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304]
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
                                sym("$x8"),
                                vec![
                                    sym("v1"),
                                    vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v0"), 2561], 8], 71777214294589695],
                                    sym("v2"),
                                    vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v1"), 6553601], 16], 281470681808895],
                                    sym("d8"),
                                    vec![sym("shr"), vec![sym("*"), sym("v2"), 42949672960001], 32]
                                ],
                                vec![sym("$x10"), sym("saw_digit"), 1, sym("w"), vec![sym("$x22"), sym("w"), 100000000, sym("d8")]],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]],
                                vec![sym("$x24"), sym("sig_rem"), 8]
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
                            sym("$x8"),
                            vec![
                                sym("ch4"),
                                vec![sym("$x29"), sym("p"), sym("i")],
                                sym("mask4"),
                                4042322160,
                                sym("ascii4"),
                                808464432
                            ],
                            vec![
                                sym("$x13"),
                                vec![
                                    sym("or"),
                                    vec![sym("xor"), vec![sym("and"), sym("ch4"), sym("mask4")], sym("ascii4")],
                                    vec![
                                        sym("xor"),
                                        vec![sym("and"), vec![sym("+"), sym("ch4"), 101058054], sym("mask4")],
                                        sym("ascii4")
                                    ]
                                ],
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("v0"),
                                        vec![sym("and"), sym("ch4"), 252645135],
                                        sym("v1"),
                                        vec![
                                            sym("$x22"),
                                            vec![sym("and"), sym("v0"), 16711935],
                                            10,
                                            vec![sym("$x21"), sym("v0"), 8, 16711935]
                                        ],
                                        sym("d4"),
                                        vec![sym("$x22"), vec![sym("and"), sym("v1"), 65535], 100, vec![sym("shr"), sym("v1"), 16]]
                                    ],
                                    vec![sym("$x10"), sym("saw_digit"), 1, sym("w"), vec![sym("$x22"), sym("w"), 10000, sym("d4")]],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 4]],
                                    vec![sym("$x24"), sym("sig_rem"), 4]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("slen")],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("d"),
                                vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                            ],
                            vec![sym("if"), vec![sym("u>="), sym("d"), 10], vec![sym("break")]],
                            vec![sym("set!"), sym("saw_digit"), 1],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("sig_rem"), 0],
                                vec![sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
                            ],
                            vec![sym("set!"), sym("w"), vec![sym("$x22"), sym("w"), 10, sym("d")]],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![sym("$x24"), sym("sig_rem"), 1]
                        ]
                    ],
                    vec![sym("set!"), sym("exp"), vec![sym("-"), sym("frac_start"), sym("i")]]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("i"), sym("slen")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![sym("or"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 32],
                    101
                ],
                vec![
                    sym("$x9"),
                    vec![sym("e_neg"), 0, sym("e_val"), 0, sym("e_dig"), 0],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("i"), sym("slen")],
                        vec![
                            sym("$x9"),
                            vec![sym("ce1"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]]],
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
                            sym("$x9"),
                            vec![
                                sym("d"),
                                vec![sym("-"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                            ],
                            vec![sym("if"), vec![sym("u>="), sym("d"), 10], vec![sym("break")]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("e_dig"), 4],
                                vec![sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
                            ],
                            vec![sym("set!"), sym("e_val"), vec![sym("+"), vec![sym("*"), sym("e_val"), 10], sym("d")]],
                            vec![sym("$x23"), sym("e_dig"), 1],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![
                        sym("$x13"),
                        sym("e_dig"),
                        vec![sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")],
                        vec![
                            sym("$x23"),
                            sym("exp"),
                            vec![sym("select"), vec![sym("!="), sym("e_neg"), 0], vec![sym("-"), 0, sym("e_val")], sym("e_val")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("and"), vec![sym("=="), sym("i"), sym("slen")], vec![sym("!="), sym("saw_digit"), 0]],
            vec![
                sym("$x9"),
                vec![
                    sym("neg"),
                    vec![
                        sym("select"),
                        vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), 0]], 45],
                        -9223372036854775808,
                        0
                    ]
                ],
                vec![sym("$x13"), sym("w"), vec![sym("$x27"), vec![sym("bits->f64"), sym("neg")]]],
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
                                sym("$x15"),
                                vec![sym("<"), sym("exp"), 0],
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
                        ],
                        vec![
                            sym("$x27"),
                            vec![sym("bits->f64"), vec![sym("or"), vec![sym("f64->bits"), sym("f")], sym("neg")]]
                        ]
                    ]
                ],
                vec![
                    sym("$x16"),
                    vec![sym("and"), vec![sym(">="), sym("exp"), -342], vec![sym("<="), sym("exp"), 308]],
                    "rt_w1n_f64_parse_el",
                    sym("s"),
                    sym("w"),
                    sym("exp"),
                    sym("neg")
                ]
            ]
        ]
    ]]]], vec![sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]]]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 8).
// local
fn xa_air_rt_w1n_grpc_8() -> Val {
    vec![vec![sym("routine"), "rt_w1n_f64_parse_general", vec![vec![sym("s"), sym("val")], vec![sym("slen"), sym("i64")]], sym("val"), vec![sym("let"), vec![
        vec![
            sym("sp"),
            sym("ptr"),
            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14]]
        ],
        vec![sym("$x2"), sym("i"), 0, sym("neg"), 0, sym("saw_digit"), 0]
    ], vec![
        sym("while"),
        vec![sym("<"), sym("i"), sym("slen")],
        vec![
            sym("$x9"),
            vec![sym("c"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
    ], vec![sym("$x16"), vec![sym(">="), sym("i"), sym("slen")], "rt_f64_box", vec![sym("bits->f64"), 0]], vec![
        sym("$x9"),
        vec![sym("c0"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
    ], vec![
        sym("if"),
        vec![sym(">="), vec![sym("-"), sym("slen"), sym("i")], 3],
        vec![
            sym("$x9"),
            vec![sym("c0n"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("u>="), vec![sym("-"), sym("c0n"), 48], 10],
                    vec![sym("!="), sym("c0n"), 46]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("c1"),
                        vec![sym("or"), sym("c0n"), 32],
                        sym("c2"),
                        vec![sym("or"), vec![sym("$x5"), sym("sp"), vec![sym("+"), sym("i"), 1]], 32],
                        sym("c3"),
                        vec![sym("or"), vec![sym("$x5"), sym("sp"), vec![sym("+"), sym("i"), 2]], 32]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("c1"), 110],
                            vec![sym("=="), sym("c2"), 97],
                            vec![sym("=="), sym("c3"), 110]
                        ],
                        "rt_f64_box",
                        vec![sym("bits->f64"), 9221120237041090560]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("c1"), 105],
                            vec![sym("=="), sym("c2"), 110],
                            vec![sym("=="), sym("c3"), 102]
                        ],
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
                ]
            ]
        ]
    ], vec![
        sym("$x9"),
        vec![sym("mant"), 0, sym("sig_cnt"), 0, sym("dec_exp"), 0, sym("trunc_f"), 0],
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
                        sym("$x13"),
                        vec![
                            sym("and"),
                            vec![sym("or"), sym("v0"), vec![sym("+"), sym("v0"), 434041037028460038]],
                            -1085102592571150096
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("v1"),
                                vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v0"), 2561], 8], 71777214294589695],
                                sym("v2"),
                                vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v1"), 6553601], 16], 281470681808895],
                                sym("d8"),
                                vec![sym("shr"), vec![sym("*"), sym("v2"), 42949672960001], 32]
                            ],
                            vec![sym("set!"), sym("mant"), vec![sym("$x22"), sym("mant"), 100000000, sym("d8")]],
                            vec![sym("$x23"), sym("sig_cnt"), 8],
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
                            vec![sym("set!"), sym("mant"), vec![sym("$x22"), sym("mant"), 10, sym("d")]],
                            vec![sym("$x23"), sym("sig_cnt"), 1]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("$x23"), sym("dec_exp"), 1],
                            vec![sym("$x15"), vec![sym("!="), sym("d"), 0], sym("trunc_f"), 1]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ]
        ],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                vec![sym("<"), sym("i"), sym("slen")],
                vec![
                    sym("=="),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]],
                    46
                ]
            ],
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
                            sym("$x13"),
                            vec![
                                sym("and"),
                                vec![sym("or"), sym("v0"), vec![sym("+"), sym("v0"), 434041037028460038]],
                                -1085102592571150096
                            ],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("v1"),
                                    vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v0"), 2561], 8], 71777214294589695],
                                    sym("v2"),
                                    vec![sym("and"), vec![sym("shr"), vec![sym("*"), sym("v1"), 6553601], 16], 281470681808895],
                                    sym("d8"),
                                    vec![sym("shr"), vec![sym("*"), sym("v2"), 42949672960001], 32]
                                ],
                                vec![
                                    sym("$x10"),
                                    sym("saw_digit"),
                                    1,
                                    sym("mant"),
                                    vec![sym("$x22"), sym("mant"), 100000000, sym("d8")]
                                ],
                                vec![sym("$x23"), sym("sig_cnt"), 8],
                                vec![sym("$x24"), sym("dec_exp"), 8],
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
                                vec![sym("set!"), sym("mant"), vec![sym("$x22"), sym("mant"), 10, sym("d")]],
                                vec![sym("$x23"), sym("sig_cnt"), 1],
                                vec![sym("$x24"), sym("dec_exp"), 1]
                            ],
                            vec![sym("$x15"), vec![sym("!="), sym("d"), 0], sym("trunc_f"), 1]
                        ],
                        vec![sym("$x24"), sym("dec_exp"), 1]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("i"), sym("slen")],
            vec![
                sym("$x9"),
                vec![sym("ce"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("ce"), 101], vec![sym("=="), sym("ce"), 69]],
                    vec![
                        sym("$x9"),
                        vec![sym("e_neg"), 0, sym("e_val"), 0],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("i"), sym("slen")],
                            vec![
                                sym("$x9"),
                                vec![sym("ce1"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
                        vec![sym("$x15"), vec![sym("!="), sym("e_neg"), 0], sym("e_val"), vec![sym("-"), 0, sym("e_val")]],
                        vec![sym("$x23"), sym("dec_exp"), sym("e_val")]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x13"),
            sym("mant"),
            vec![
                sym("$x9"),
                vec![
                    sym("z_neg"),
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("neg"), 0], vec![sym("!="), sym("saw_digit"), 0]],
                        1,
                        0
                    ]
                ],
                vec![sym("$x27"), vec![sym("bits->f64"), vec![sym("$x12"), sym("z_neg"), -9223372036854775808, 0]]]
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
                    sym("$x9"),
                    vec![sym("fb"), vec![sym("f64->bits"), sym("f")]],
                    vec![
                        sym("$x15"),
                        vec![sym("!="), sym("neg"), 0],
                        sym("fb"),
                        vec![sym("xor"), sym("fb"), -9223372036854775808]
                    ],
                    vec![sym("$x27"), vec![sym("bits->f64"), sym("fb")]]
                ]
            ]
        ],
        vec![
            sym("$x16"),
            vec![sym(">"), sym("dec_exp"), 308],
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
        ],
        vec![
            sym("$x16"),
            vec![sym("<"), sym("dec_exp"), -342],
            "rt_f64_box",
            vec![sym("bits->f64"), vec![sym("if"), vec![sym("!="), sym("neg"), 0], -9223372036854775808, 0]]
        ],
        vec![
            sym("$x9"),
            vec![sym("res"), vec![sym("call"), "rt_el_core", sym("mant"), sym("dec_exp")]],
            vec![sym("$x16"), vec![sym("=="), sym("res"), -1], "rt_f64_parse_exact", sym("s")],
            vec![
                sym("$x12"),
                sym("trunc_f"),
                vec![
                    sym("$x9"),
                    vec![sym("res2"), vec![sym("call"), "rt_el_core", vec![sym("+"), sym("mant"), 1], sym("dec_exp")]],
                    vec![sym("$x16"), vec![sym("!="), sym("res"), sym("res2")], "rt_f64_parse_exact", sym("s")]
                ]
            ],
            vec![
                sym("$x15"),
                vec![sym("!="), sym("neg"), 0],
                sym("res"),
                vec![sym("xor"), sym("res"), -9223372036854775808]
            ],
            vec![sym("$x27"), vec![sym("bits->f64"), sym("res")]]
        ]
    ]]]]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 9).
// local
fn xa_air_rt_w1n_grpc_9() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1n_f64_parse_el",
            vec![vec![sym("s"), sym("val")], vec![sym("$x7"), sym("w"), sym("exp"), sym("neg")]],
            sym("val"),
            vec![
                sym("$x9"),
                vec![sym("res"), vec![sym("call"), "rt_el_core", sym("w"), sym("exp")]],
                vec![sym("$x16"), vec![sym("=="), sym("res"), -1], "rt_f64_parse_exact", sym("s")],
                vec![sym("$x27"), vec![sym("bits->f64"), vec![sym("or"), sym("res"), sym("neg")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_f64_parse_sb",
            vec![vec![sym("s"), sym("val")], vec![sym("slen"), sym("i64")]],
            sym("val"),
            vec![sym("call-void"), "rt_w1n_sb_charge", vec![sym("+"), vec![sym("shr"), sym("slen"), 4], 1]],
            vec![sym("tailcall"), "rt_f64_parse_fast_raw", sym("s"), sym("slen")]
        ],
        vec![
            sym("routine"),
            "rt_f64_parse_str",
            vec![vec![sym("s"), sym("val")]],
            sym("val"),
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("slen"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("s")]], 6]
                    ]
                ],
                vec![
                    sym("$x16"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    "rt_w1n_f64_parse_sb",
                    sym("s"),
                    sym("slen")
                ],
                vec![sym("tailcall"), "rt_f64_parse_fast_raw", sym("s"), sym("slen")]
            ]
        ],
        vec![sym("routine"), "rt_vref_f64s", 6, 120, sym("f"), sym("f64"), "rt_f64_box"],
        vec![sym("routine"), "rt_vref_i64s", 6, 152, sym("v"), sym("i64"), "rt_i64_to_val"],
        vec![
            sym("routine"),
            "rt_b_f64_to_bits",
            vec![vec![sym("x"), sym("val")]],
            sym("val"),
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("call-void"), "rt_err_not_f64", sym("w")],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                            248
                        ],
                        216
                    ],
                    vec![sym("call-void"), "rt_err_not_f64", sym("w")],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("u"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("shr"), sym("u"), 60], 0],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("u"), 3]]]
                    ],
                    vec![sym("tailcall"), "rt_w1d_alloc_big2", 1, sym("u")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bits_to_f64",
            vec![vec![sym("x"), sym("val")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![sym("w"), vec![sym("val->i64"), sym("x")], sym("tg"), vec![sym("and"), sym("w"), 7]],
                vec![
                    sym("$x13"),
                    sym("tg"),
                    vec![
                        sym("progn"),
                        vec![sym("$x16"), vec![sym("<"), sym("w"), 0], "rt_w1n_err_bits_f64"],
                        vec![sym("$x27"), vec![sym("bits->f64"), vec![sym("sar"), sym("w"), 3]]]
                    ]
                ],
                vec![sym("$x16"), vec![sym("=="), sym("tg"), 6], "rt_w1n_bits_f64_big", sym("x")],
                vec![sym("call-void"), "rt_err_not_num"],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_bits_f64_big",
            vec![vec![sym("x"), sym("val")]],
            sym("val"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("obj"),
                        vec![sym("-"), vec![sym("val->i64"), sym("x")], 6],
                        sym("sign"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8],
                        sym("nl"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]
                    ],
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
                vec![sym("$x16"), vec![sym(">"), sym("nl"), 2], "rt_w1n_err_bits_f64"],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("sign"), 0],
                    vec![sym("$x16"), vec![sym(">"), sym("nl"), 0], "rt_w1n_err_bits_f64"]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("lo"),
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("nl"), 1],
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lp"), 0]],
                            0
                        ],
                        sym("hi"),
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("nl"), 2],
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lp"), 4]],
                            0
                        ]
                    ],
                    vec![
                        sym("$x27"),
                        vec![sym("bits->f64"), vec![sym("or"), sym("lo"), vec![sym("shl"), sym("hi"), 32]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_err_bits_f64",
            9,
            None,
            sym("val"),
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_bits_f64"]],
            vec![None]
        ],
        vec![
            sym("routine"),
            "rt_f16_widen_bits",
            vec![vec![sym("bits"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("sign"),
                    vec![sym("shl"), vec![sym("and"), sym("bits"), 32768], 16],
                    sym("exp"),
                    vec![sym("$x21"), sym("bits"), 10, 31],
                    sym("frac"),
                    vec![sym("and"), sym("bits"), 1023]
                ],
                vec![
                    sym("$x13"),
                    sym("exp"),
                    vec![
                        sym("progn"),
                        vec![sym("$x13"), sym("frac"), vec![sym("ret"), sym("sign")]],
                        vec![
                            sym("$x9"),
                            vec![sym("shift"), vec![sym("-"), vec![sym("clz"), sym("frac")], 53]],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("or"),
                                    sym("sign"),
                                    vec![
                                        sym("$x20"),
                                        vec![sym("shl"), vec![sym("-"), 113, sym("shift")], 23],
                                        vec![sym("and"), vec![sym("shl"), sym("frac"), sym("shift")], 1023],
                                        13
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("$x14"),
                    vec![sym("=="), sym("exp"), 31],
                    vec![
                        sym("or"),
                        sym("sign"),
                        vec![
                            sym("or"),
                            2139095040,
                            vec![sym("$x13"), sym("frac"), 0, vec![sym("$x28"), sym("frac"), 13, 4194304]]
                        ]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("or"),
                        sym("sign"),
                        vec![sym("$x20"), vec![sym("shl"), vec![sym("+"), sym("exp"), 112], 23], sym("frac"), 13]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_f16_narrow_bits",
            vec![vec![sym("bits"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("sign"),
                    vec![sym("and"), vec![sym("shr"), sym("bits"), 16], 32768],
                    sym("exp"),
                    vec![sym("$x21"), sym("bits"), 23, 255],
                    sym("frac"),
                    vec![sym("and"), sym("bits"), 8388607]
                ],
                vec![
                    sym("$x14"),
                    vec![sym("and"), vec![sym("=="), sym("exp"), 255], vec![sym("!="), sym("frac"), 0]],
                    32256
                ],
                vec![sym("$x14"), vec![sym(">="), sym("exp"), 143], vec![sym("or"), sym("sign"), 31744]],
                vec![sym("if"), vec![sym("<"), sym("exp"), 102], vec![sym("ret"), sym("sign")]],
                vec![
                    sym("$x8"),
                    vec![
                        sym("he"),
                        vec![sym("-"), sym("exp"), 112],
                        sym("shift"),
                        vec![sym("if"), vec![sym(">"), sym("he"), 0], 13, vec![sym("-"), 14, sym("he")]],
                        sym("sig"),
                        vec![sym("or"), sym("frac"), 8388608],
                        sym("q"),
                        vec![sym("shr"), sym("sig"), sym("shift")],
                        sym("half"),
                        vec![sym("shl"), 1, vec![sym("-"), sym("shift"), 1]],
                        sym("rem"),
                        vec![sym("and"), sym("sig"), vec![sym("-"), vec![sym("shl"), sym("half"), 1], 1]],
                        sym("inc"),
                        vec![
                            sym("select"),
                            vec![
                                sym("or"),
                                vec![sym(">"), sym("rem"), sym("half")],
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("rem"), sym("half")],
                                    vec![sym("!="), vec![sym("and"), sym("q"), 1], 0]
                                ]
                            ],
                            1,
                            0
                        ],
                        sym("base"),
                        vec![sym("if"), vec![sym(">"), sym("he"), 0], vec![sym("shl"), vec![sym("-"), sym("he"), 1], 10], 0]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("or"), sym("sign"), vec![sym("+"), sym("base"), vec![sym("+"), sym("q"), sym("inc")]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_f16_to_f32",
            vec![vec![sym("bits"), sym("i64")]],
            sym("f32"),
            vec![
                sym("ret"),
                vec![
                    sym("bits->f32"),
                    vec![sym("trunc"), sym("i32"), vec![sym("call"), "rt_f16_widen_bits", sym("bits")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_f32_to_f16",
            vec![vec![sym("x"), sym("f32")]],
            sym("i64"),
            vec![
                sym("tailcall"),
                "rt_f16_narrow_bits",
                vec![sym("zext"), sym("i64"), vec![sym("f32->bits"), sym("x")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_f16_widen_v",
            vec![vec![sym("$x7"), sym("buf"), sym("half")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("n"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("n"), 4],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("i"),
                            vec![sym("$x13"), sym("half"), vec![sym("-"), 3, sym("n")], sym("n")],
                            sym("src"),
                            vec![sym("+"), vec![sym("shl"), sym("half"), 3], vec![sym("shl"), sym("i"), 1]],
                            sym("h"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("buf")], sym("src")]
                            ],
                            sym("f"),
                            vec![sym("call"), "rt_f16_widen_bits", sym("h")]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("buf")],
                            vec![sym("shl"), sym("i"), 2],
                            vec![sym("trunc"), sym("i32"), sym("f")]
                        ],
                        vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                    ]
                ]
            ],
            vec![sym("ret"), sym("buf")]
        ],
        vec![
            sym("routine"),
            "rt_f16_narrow_v",
            vec![vec![sym("buf"), sym("i64")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 8],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("f"),
                            vec![sym("$x29"), vec![sym("i64->ptr"), sym("buf")], vec![sym("shl"), sym("i"), 2]],
                            sym("h"),
                            vec![sym("call"), "rt_f16_narrow_bits", sym("f")]
                        ],
                        vec![
                            sym("store"),
                            sym("i16"),
                            vec![sym("i64->ptr"), sym("buf")],
                            vec![sym("shl"), sym("i"), 1],
                            vec![sym("trunc"), sym("i16"), sym("h")]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ],
            vec![sym("ret"), sym("buf")]
        ],
        vec![
            sym("routine"),
            "rt_fmx_src_word",
            vec![vec![sym("$x7"), sym("lo"), sym("hi"), sym("i")]],
            sym("i64"),
            vec![
                sym("ret"),
                vec![
                    sym("if"),
                    vec![sym("=="), sym("i"), 0],
                    sym("lo"),
                    vec![sym("if"), vec![sym("=="), sym("i"), 1], sym("hi"), 0]
                ]
            ]
        ]
    ]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 10).
// local
fn xa_air_rt_w1n_grpc_10() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_fmx_align",
            vec![vec![sym("dst"), sym("ptr")], vec![sym("$x7"), sym("lo"), sym("hi"), sym("shift")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x8"),
                vec![
                    sym("words"),
                    vec![sym("sar"), sym("shift"), 6],
                    sym("bits"),
                    vec![sym("and"), sym("shift"), 63],
                    sym("i"),
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 3],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("k"),
                            vec![sym("-"), sym("i"), sym("words")],
                            sym("here"),
                            vec![sym("shl"), vec![sym("call"), "rt_fmx_src_word", sym("lo"), sym("hi"), sym("k")], sym("bits")],
                            sym("prev"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("bits"), 0],
                                0,
                                vec![
                                    sym("shr"),
                                    vec![sym("call"), "rt_fmx_src_word", sym("lo"), sym("hi"), vec![sym("-"), sym("k"), 1]],
                                    vec![sym("-"), 64, sym("bits")]
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("dst"),
                            vec![sym("shl"), sym("i"), 3],
                            vec![sym("or"), sym("here"), sym("prev")]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("<"), sym("shift"), 0],
                vec![
                    sym("$x8"),
                    vec![
                        sym("d"),
                        vec![sym("-"), 0, sym("shift")],
                        sym("lost"),
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("d"), 128],
                            vec![sym("or"), sym("lo"), sym("hi")],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("d"), 64],
                                vec![sym("$x20"), sym("lo"), sym("hi"), vec![sym("-"), 128, sym("d")]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("d"), 64],
                                    sym("lo"),
                                    vec![sym("shl"), sym("lo"), vec![sym("-"), 64, sym("d")]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x12"),
                        sym("lost"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("dst"),
                            0,
                            vec![sym("or"), vec![sym("load"), sym("i64"), sym("dst"), 0], 1]
                        ]
                    ]
                ]
            ],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_fmx_combine",
            vec![vec![sym("x"), sym("ptr")], vec![sym("y"), sym("ptr")], vec![sym("sub"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("$x2"), sym("i"), 0, sym("carry"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 24],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("a"),
                            vec![sym("load"), sym("i64"), sym("x"), sym("i")],
                            sym("b"),
                            vec![sym("load"), sym("i64"), sym("y"), sym("i")],
                            sym("mid"),
                            vec![
                                sym("$x13"),
                                sym("sub"),
                                vec![sym("+"), sym("a"), sym("b")],
                                vec![sym("-"), sym("a"), sym("b")]
                            ],
                            sym("out"),
                            vec![
                                sym("$x13"),
                                sym("sub"),
                                vec![sym("+"), sym("mid"), sym("carry")],
                                vec![sym("-"), sym("mid"), sym("carry")]
                            ],
                            sym("wrap"),
                            vec![
                                sym("$x13"),
                                sym("sub"),
                                vec![
                                    sym("select"),
                                    vec![sym("or"), vec![sym("u<"), sym("mid"), sym("a")], vec![sym("u<"), sym("out"), sym("mid")]],
                                    1,
                                    0
                                ],
                                vec![
                                    sym("select"),
                                    vec![sym("or"), vec![sym("u<"), sym("a"), sym("b")], vec![sym("u<"), sym("mid"), sym("carry")]],
                                    1,
                                    0
                                ]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), sym("x"), sym("i"), sym("out")],
                        vec![sym("set!"), sym("carry"), sym("wrap")],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                    ]
                ]
            ],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_fmx_round",
            vec![
                vec![sym("x"), sym("ptr")],
                vec![sym("$x7"), sym("top_exp"), sym("frac"), sym("bias"), sym("sign")]
            ],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("lo"),
                    vec![sym("load"), sym("i64"), sym("x"), 0],
                    sym("mid"),
                    vec![sym("load"), sym("i64"), sym("x"), 8],
                    sym("hi"),
                    vec![sym("load"), sym("i64"), sym("x"), 16],
                    sym("lead"),
                    vec![
                        sym("$x12"),
                        sym("hi"),
                        vec![sym("-"), 191, vec![sym("clz"), sym("hi")]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("mid"), 0],
                            vec![sym("-"), 127, vec![sym("clz"), sym("mid")]],
                            vec![sym("-"), 63, vec![sym("clz"), sym("lo")]]
                        ]
                    ],
                    sym("exp"),
                    vec![sym("+"), sym("top_exp"), vec![sym("-"), sym("lead"), 190]],
                    sym("emin"),
                    vec![sym("-"), 1, sym("bias")],
                    sym("e"),
                    vec![sym("if"), vec![sym("<"), sym("exp"), sym("emin")], sym("emin"), sym("exp")],
                    sym("shift"),
                    vec![sym("-"), vec![sym("+"), 190, vec![sym("-"), sym("e"), sym("top_exp")]], sym("frac")],
                    sym("hidden"),
                    vec![sym("shl"), 1, sym("frac")]
                ],
                vec![
                    sym("$x14"),
                    vec![sym(">"), sym("exp"), sym("bias")],
                    vec![sym("$x20"), sym("sign"), vec![sym("$x22"), sym("bias"), 2, 1], sym("frac")]
                ],
                vec![sym("if"), vec![sym(">"), sym("shift"), 192], vec![sym("ret"), sym("sign")]],
                vec![
                    sym("$x8"),
                    vec![
                        sym("gidx"),
                        vec![sym("-"), sym("shift"), 1],
                        sym("word"),
                        vec![sym("sar"), sym("gidx"), 6],
                        sym("k"),
                        vec![sym("and"), sym("gidx"), 63],
                        sym("cur"),
                        vec![sym("load"), sym("i64"), sym("x"), vec![sym("shl"), sym("word"), 3]],
                        sym("above"),
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("word"), 2],
                            vec![sym("load"), sym("i64"), sym("x"), vec![sym("shl"), vec![sym("+"), sym("word"), 1], 3]],
                            0
                        ],
                        sym("q"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("k"), 63],
                            sym("above"),
                            vec![
                                sym("$x20"),
                                vec![sym("shr"), sym("cur"), vec![sym("+"), sym("k"), 1]],
                                sym("above"),
                                vec![sym("-"), 63, sym("k")]
                            ]
                        ],
                        sym("guard"),
                        vec![sym("$x21"), sym("cur"), sym("k"), 1],
                        sym("sticky"),
                        vec![
                            sym("or"),
                            vec![sym("and"), sym("cur"), vec![sym("-"), vec![sym("shl"), 1, sym("k")], 1]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("word"), 2],
                                vec![sym("or"), sym("lo"), sym("mid")],
                                vec![sym("if"), vec![sym("=="), sym("word"), 1], sym("lo"), 0]
                            ]
                        ],
                        sym("r"),
                        vec![
                            sym("+"),
                            sym("q"),
                            vec![
                                sym("and"),
                                sym("guard"),
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("or"),
                                        vec![sym("!="), sym("sticky"), 0],
                                        vec![sym("!="), vec![sym("and"), sym("q"), 1], 0]
                                    ],
                                    1,
                                    0
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("u>="), sym("r"), vec![sym("shl"), sym("hidden"), 1]],
                        vec![sym("set!"), sym("r"), vec![sym("shr"), sym("r"), 1]],
                        vec![sym("set!"), sym("e"), vec![sym("+"), sym("e"), 1]]
                    ],
                    vec![
                        sym("$x14"),
                        vec![sym(">"), sym("e"), sym("bias")],
                        vec![sym("$x20"), sym("sign"), vec![sym("$x22"), sym("bias"), 2, 1], sym("frac")]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("or"),
                            sym("sign"),
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("r"), sym("hidden")],
                                sym("r"),
                                vec![
                                    sym("$x28"),
                                    vec![sym("+"), sym("e"), sym("bias")],
                                    sym("frac"),
                                    vec![sym("and"), sym("r"), vec![sym("-"), sym("hidden"), 1]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fmx_nan",
            vec![vec![sym("$x7"), sym("a"), sym("b"), sym("c"), sym("inf"), sym("quiet"), sym("mode")]],
            sym("i64"),
            vec![sym("$x14"), vec![sym("=="), sym("mode"), 2], vec![sym("or"), sym("inf"), sym("quiet")]],
            vec![
                sym("$x8"),
                vec![
                    sym("sign"),
                    vec![sym("+"), sym("inf"), vec![sym("shl"), sym("quiet"), 1]],
                    sym("abs"),
                    vec![sym("-"), sym("sign"), 1],
                    sym("aa"),
                    vec![sym("and"), sym("a"), sym("abs")],
                    sym("bb"),
                    vec![sym("and"), sym("b"), sym("abs")],
                    sym("cc"),
                    vec![sym("and"), sym("c"), sym("abs")]
                ],
                vec![
                    sym("$x13"),
                    sym("mode"),
                    vec![
                        sym("progn"),
                        vec![
                            sym("$x1"),
                            65,
                            vec![vec![sym("aa"), sym("a")], vec![sym("bb"), sym("b")], vec![sym("cc"), sym("c")]]
                        ],
                        vec![sym("ret"), vec![sym("or"), sym("sign"), vec![sym("or"), sym("inf"), sym("quiet")]]]
                    ]
                ],
                vec![
                    sym("$x1"),
                    66,
                    vec![vec![sym("cc"), sym("c")], vec![sym("aa"), sym("a")], vec![sym("bb"), sym("b")]]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("or"),
                        vec![sym("and"), vec![sym("=="), sym("aa"), sym("inf")], vec![sym("=="), sym("bb"), 0]],
                        vec![sym("and"), vec![sym("=="), sym("aa"), 0], vec![sym("=="), sym("bb"), sym("inf")]]
                    ],
                    vec![sym("or"), sym("inf"), sym("quiet")]
                ],
                vec![
                    sym("$x1"),
                    67,
                    vec![vec![sym("cc"), sym("c")], vec![sym("aa"), sym("a")], vec![sym("bb"), sym("b")]]
                ],
                vec![sym("ret"), vec![sym("or"), sym("inf"), sym("quiet")]]
            ]
        ]
    ]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 11).
// local
fn xa_air_rt_w1n_grpc_11() -> Val {
    vec![vec![sym("routine"), "rt_fmx_soft_core", vec![vec![sym("$x7"), sym("a"), sym("b"), sym("c"), sym("frac"), sym("neg"), sym("mode")]], sym("i64"), vec![
        sym("$x8"),
        vec![
            sym("bias"),
            vec![sym("if"), vec![sym("=="), sym("frac"), 52], 1023, 127],
            sym("expmask"),
            vec![sym("$x22"), sym("bias"), 2, 1],
            sym("one"),
            vec![sym("shl"), 1, sym("frac")],
            sym("fm"),
            vec![sym("-"), sym("one"), 1],
            sym("inf"),
            vec![sym("shl"), sym("expmask"), sym("frac")],
            sym("signbit"),
            vec![sym("+"), sym("inf"), sym("one")],
            sym("aa"),
            vec![sym("and"), sym("a"), vec![sym("-"), sym("signbit"), 1]],
            sym("bb"),
            vec![sym("and"), sym("b"), vec![sym("-"), sym("signbit"), 1]],
            sym("cc"),
            vec![sym("and"), sym("c"), vec![sym("-"), sym("signbit"), 1]],
            sym("ps"),
            vec![
                sym("xor"),
                vec![sym("and"), vec![sym("xor"), sym("a"), sym("b")], sym("signbit")],
                vec![sym("$x13"), sym("neg"), 0, sym("signbit")]
            ],
            sym("cs"),
            vec![sym("and"), sym("c"), sym("signbit")]
        ],
        vec![
            sym("$x16"),
            vec![
                sym("or"),
                vec![sym("u>"), sym("aa"), sym("inf")],
                vec![sym("u>"), sym("bb"), sym("inf")],
                vec![sym("u>"), sym("cc"), sym("inf")]
            ],
            "rt_fmx_nan",
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("=="), sym("mode"), 1], vec![sym("!="), sym("neg"), 0]],
                vec![sym("xor"), sym("a"), sym("signbit")],
                sym("a")
            ],
            sym("b"),
            sym("c"),
            sym("inf"),
            vec![sym("shr"), sym("one"), 1],
            sym("mode")
        ],
        vec![
            sym("$x11"),
            vec![sym("or"), vec![sym("=="), sym("aa"), sym("inf")], vec![sym("=="), sym("bb"), sym("inf")]],
            vec![
                sym("$x16"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("aa"), 0],
                    vec![sym("=="), sym("bb"), 0],
                    vec![sym("and"), vec![sym("=="), sym("cc"), sym("inf")], vec![sym("!="), sym("ps"), sym("cs")]]
                ],
                "rt_fmx_nan",
                sym("a"),
                sym("b"),
                sym("c"),
                sym("inf"),
                vec![sym("shr"), sym("one"), 1],
                sym("mode")
            ],
            vec![sym("ret"), vec![sym("or"), sym("ps"), sym("inf")]]
        ],
        vec![sym("if"), vec![sym("=="), sym("cc"), sym("inf")], vec![sym("ret"), sym("c")]],
        vec![
            sym("$x14"),
            vec![sym("or"), vec![sym("=="), sym("aa"), 0], vec![sym("=="), sym("bb"), 0]],
            vec![sym("$x13"), sym("cc"), vec![sym("and"), sym("ps"), sym("cs")], sym("c")]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("ae"),
                    vec![sym("shr"), sym("aa"), sym("frac")],
                    sym("be"),
                    vec![sym("shr"), sym("bb"), sym("frac")],
                    sym("ce"),
                    vec![sym("shr"), sym("cc"), sym("frac")],
                    sym("as"),
                    vec![
                        sym("$x13"),
                        sym("ae"),
                        sym("aa"),
                        vec![sym("or"), sym("one"), vec![sym("and"), sym("aa"), sym("fm")]]
                    ],
                    sym("bs"),
                    vec![
                        sym("$x13"),
                        sym("be"),
                        sym("bb"),
                        vec![sym("or"), sym("one"), vec![sym("and"), sym("bb"), sym("fm")]]
                    ],
                    sym("cm"),
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("ce"), 0],
                        sym("cc"),
                        vec![sym("or"), sym("one"), vec![sym("and"), sym("cc"), sym("fm")]]
                    ],
                    sym("plo"),
                    vec![sym("*"), sym("as"), sym("bs")],
                    sym("phi"),
                    vec![sym("if"), vec![sym("=="), sym("frac"), 52], vec![sym("umulh"), sym("as"), sym("bs")], 0],
                    sym("pbit"),
                    vec![
                        sym("$x13"),
                        sym("phi"),
                        vec![sym("-"), 63, vec![sym("clz"), sym("plo")]],
                        vec![sym("-"), 127, vec![sym("clz"), sym("phi")]]
                    ],
                    sym("cbit"),
                    vec![sym("$x13"), sym("cm"), 0, vec![sym("-"), 63, vec![sym("clz"), sym("cm")]]],
                    sym("pe"),
                    vec![
                        sym("$x18"),
                        vec![
                            sym("+"),
                            vec![sym("$x13"), sym("ae"), 1, sym("ae")],
                            vec![sym("$x13"), sym("be"), 1, sym("be")]
                        ],
                        2,
                        vec![sym("+"), sym("bias"), sym("frac")]
                    ],
                    sym("qe"),
                    vec![
                        sym("-"),
                        vec![sym("if"), vec![sym("=="), sym("ce"), 0], 1, sym("ce")],
                        vec![sym("+"), sym("bias"), sym("frac")]
                    ],
                    sym("pt"),
                    vec![sym("+"), sym("pe"), sym("pbit")],
                    sym("ct"),
                    vec![sym("+"), sym("qe"), sym("cbit")],
                    sym("top_exp"),
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("cm"), 0], vec![sym(">="), sym("pt"), sym("ct")]],
                        sym("pt"),
                        sym("ct")
                    ]
                ],
                vec![sym("x"), sym("ptr"), vec![sym("alloca"), 24]],
                vec![sym("y"), sym("ptr"), vec![sym("alloca"), 24]]
            ],
            vec![
                sym("call-void"),
                "rt_fmx_align",
                sym("x"),
                sym("plo"),
                sym("phi"),
                vec![sym("+"), 190, vec![sym("-"), sym("pe"), sym("top_exp")]]
            ],
            vec![
                sym("call-void"),
                "rt_fmx_align",
                sym("y"),
                sym("cm"),
                0,
                vec![sym("+"), 190, vec![sym("-"), sym("qe"), sym("top_exp")]]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("xh"),
                    vec![sym("load"), sym("i64"), sym("x"), 16],
                    sym("yh"),
                    vec![sym("load"), sym("i64"), sym("y"), 16],
                    sym("xm"),
                    vec![sym("load"), sym("i64"), sym("x"), 8],
                    sym("ym"),
                    vec![sym("load"), sym("i64"), sym("y"), 8],
                    sym("xl"),
                    vec![sym("load"), sym("i64"), sym("x"), 0],
                    sym("yl"),
                    vec![sym("load"), sym("i64"), sym("y"), 0],
                    sym("other"),
                    vec![sym("select"), vec![sym("!="), sym("ps"), sym("cs")], 1, 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("other"), 0],
                        vec![sym("=="), sym("xh"), sym("yh")],
                        vec![sym("=="), sym("xm"), sym("ym")],
                        vec![sym("=="), sym("xl"), sym("yl")]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("other"), 0],
                        vec![
                            sym("or"),
                            vec![sym("u<"), sym("xh"), sym("yh")],
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("xh"), sym("yh")],
                                vec![
                                    sym("or"),
                                    vec![sym("u<"), sym("xm"), sym("ym")],
                                    vec![sym("and"), vec![sym("=="), sym("xm"), sym("ym")], vec![sym("u<"), sym("xl"), sym("yl")]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_fmx_combine", sym("y"), sym("x"), 1],
                    vec![
                        sym("ret"),
                        vec![sym("call"), "rt_fmx_round", sym("y"), sym("top_exp"), sym("frac"), sym("bias"), sym("cs")]
                    ]
                ],
                vec![sym("call-void"), "rt_fmx_combine", sym("x"), sym("y"), sym("other")],
                vec![
                    sym("ret"),
                    vec![sym("call"), "rt_fmx_round", sym("x"), sym("top_exp"), sym("frac"), sym("bias"), sym("ps")]
                ]
            ]
        ]
    ]], vec![sym("routine"), "rt_fma_soft_f64", 4, sym("f64"), 0, 23], vec![sym("routine"), "rt_fma_soft_f32", 4, sym("f32"), 0, 24], vec![sym("routine"), "rt_fmsub_soft_f64", 4, sym("f64"), 1, 23], vec![sym("routine"), "rt_fmsub_soft_f32", 4, sym("f32"), 1, 24], vec![sym("routine"), "rt_fma_soft_v2f64", 5, "rt_fma_soft_f64", sym("f64"), 2, 8], vec![sym("routine"), "rt_fma_soft_v4f32", 5, "rt_fma_soft_f32", sym("f32"), 4, 4], vec![
        sym("routine"),
        "rt_b_f64_fma",
        vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")], vec![sym("c"), sym("val")]],
        sym("val"),
        vec![
            sym("let*"),
            vec![
                vec![sym("x"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("a")]],
                vec![sym("y"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("b")]],
                vec![sym("z"), sym("f64"), vec![sym("call"), "rt_f64_unbox", sym("c")]]
            ],
            vec![sym("$x27"), vec![sym("fma"), sym("x"), sym("y"), sym("z")]]
        ]
    ], vec![
        sym("routine"),
        "rt_b_f32_fma",
        vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")], vec![sym("c"), sym("val")]],
        sym("val"),
        vec![
            sym("let*"),
            vec![
                vec![sym("x"), sym("f32"), vec![sym("f64->f32"), vec![sym("call"), "rt_f64_unbox", sym("a")]]],
                vec![sym("y"), sym("f32"), vec![sym("f64->f32"), vec![sym("call"), "rt_f64_unbox", sym("b")]]],
                vec![sym("z"), sym("f32"), vec![sym("f64->f32"), vec![sym("call"), "rt_f64_unbox", sym("c")]]]
            ],
            vec![sym("$x27"), vec![sym("f32->f64"), vec![sym("f32-fma"), sym("x"), sym("y"), sym("z")]]]
        ]
    ], vec![
        sym("routine"),
        "rt_b_f16_bits_to_f32",
        vec![vec![sym("h"), sym("val")]],
        sym("val"),
        vec![
            sym("$x9"),
            vec![sym("bits"), vec![sym("call"), "rt_val_to_i64", sym("h")]],
            vec![sym("$x27"), vec![sym("f32->f64"), vec![sym("call"), "rt_f16_to_f32", sym("bits")]]]
        ]
    ], vec![
        sym("routine"),
        "rt_soft_f64_round",
        vec![vec![sym("x"), sym("f64")], vec![sym("mode"), sym("i64")]],
        sym("f64"),
        vec![
            sym("$x8"),
            vec![
                sym("bx"),
                vec![sym("f64->bits"), sym("x")],
                sym("exp"),
                vec![sym("$x21"), sym("bx"), 52, 2047],
                sym("frac"),
                vec![sym("and"), sym("bx"), 4503599627370495]
            ],
            vec![
                sym("$x14"),
                vec![sym("=="), sym("exp"), 2047],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("frac"), 0],
                    vec![sym("bits->f64"), vec![sym("or"), sym("bx"), 2251799813685248]],
                    sym("x")
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym(">="), sym("exp"), 1075],
                    vec![sym("and"), vec![sym("=="), sym("exp"), 0], vec![sym("=="), sym("frac"), 0]]
                ],
                vec![sym("ret"), sym("x")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sgn"), sym("i64"), vec![sym("and"), sym("bx"), vec![sym("shl"), 1, 63]]],
                    vec![sym("m"), sym("f64"), vec![sym("bits->f64"), vec![sym("$x20"), sym("sgn"), 1075, 52]]],
                    vec![sym("r"), sym("f64"), vec![sym("fsub"), vec![sym("fadd"), sym("x"), sym("m")], sym("m")]],
                    vec![
                        sym("down"),
                        sym("b1"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("mode"), 0],
                            vec![sym("and"), vec![sym("=="), sym("mode"), 2], vec![sym("=="), sym("sgn"), 0]]
                        ]
                    ],
                    vec![
                        sym("res"),
                        sym("f64"),
                        vec![
                            sym("if"),
                            sym("down"),
                            vec![
                                sym("if"),
                                vec![sym("f>"), sym("r"), sym("x")],
                                vec![sym("fsub"), sym("r"), vec![sym("f"), 1.0]],
                                sym("r")
                            ],
                            vec![
                                sym("if"),
                                vec![sym("f<"), sym("r"), sym("x")],
                                vec![sym("fadd"), sym("r"), vec![sym("f"), 1.0]],
                                sym("r")
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![sym("bits->f64"), vec![sym("or"), vec![sym("f64->bits"), sym("res")], sym("sgn")]]
                ]
            ]
        ]
    ], vec![sym("routine"), "rt_soft_f64_floor", 3, 0], vec![sym("routine"), "rt_soft_f64_ceil", 3, 1], vec![sym("routine"), "rt_soft_f64_trunc", 3, 2], vec![
        sym("routine"),
        "rt_b_f32_to_f16_bits",
        vec![vec![sym("x"), sym("val")]],
        sym("val"),
        vec![
            sym("let*"),
            vec![
                vec![sym("f"), sym("f32"), vec![sym("f64->f32"), vec![sym("call"), "rt_f64_unbox", sym("x")]]],
                vec![sym("h"), sym("i64"), vec![sym("call"), "rt_f32_to_f16", sym("f")]]
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("h"), 3]]]
        ]
    ]]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 12).
// local
fn xa_air_rt_w1n_grpc_12() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1n_fmt_u64_long_diet",
            vec![vec![sym("$x7"), sym("u"), sym("neg")]],
            sym("val"),
            vec![
                sym("let"),
                vec![
                    vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 24]],
                    vec![sym("$x2"), sym("wp"), 24, sym("v"), sym("u")],
                    vec![
                        sym("tbl"),
                        sym("ptr"),
                        vec![
                            sym("i64->ptr"),
                            vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_digits100"]], 14]
                        ]
                    ],
                    vec![sym("m25"), sym("i64"), 2951479051793528259]
                ],
                vec![
                    sym("while"),
                    vec![sym("u>="), sym("v"), 100],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("q"),
                            vec![sym("$x17"), vec![sym("shr"), sym("v"), 2], sym("m25"), 2],
                            sym("r"),
                            vec![sym("-"), sym("v"), vec![sym("*"), sym("q"), 100]]
                        ],
                        vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), 2]],
                        vec![
                            sym("store"),
                            sym("i16"),
                            sym("tmp"),
                            sym("wp"),
                            vec![sym("loadx"), sym("i16"), sym("tbl"), sym("r"), 2, 0]
                        ],
                        vec![sym("set!"), sym("v"), sym("q")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("v"), 10],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), 2]],
                        vec![
                            sym("store"),
                            sym("i16"),
                            sym("tmp"),
                            sym("wp"),
                            vec![sym("loadx"), sym("i16"), sym("tbl"), sym("v"), 2, 0]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), 1]],
                        vec![sym("$x4"), sym("tmp"), sym("wp"), vec![sym("+"), sym("v"), 48]]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), sym("neg"), 0],
                    vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), 1]],
                    vec![sym("store"), sym("i8"), sym("tmp"), sym("wp"), vec![sym("trunc"), sym("i8"), 45]]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("len"),
                        vec![sym("-"), 24, sym("wp")],
                        sym("totb"),
                        vec![sym("and"), vec![sym("+"), sym("len"), 24], -8],
                        sym("hp"),
                        vec![sym("hp-get")],
                        sym("end"),
                        vec![sym("+"), sym("hp"), sym("totb")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("u>="), sym("end"), sym("hp")],
                            vec![sym("u<="), sym("end"), vec![sym("hl-get")]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("hp")]]],
                            vec![sym("hp-set"), sym("end")],
                            vec![
                                sym("$x3"),
                                sym("p"),
                                0,
                                vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16],
                                8,
                                sym("len"),
                                vec![sym("-"), sym("totb"), 8],
                                0
                            ],
                            vec![
                                sym("memcpy"),
                                vec![sym("ptr+"), sym("p"), 16],
                                vec![sym("ptr+"), sym("tmp"), sym("wp")],
                                sym("len")
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp"), 2]]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("tmp_i"), sym("i64"), vec![sym("ptr->i64"), sym("tmp")]],
                            vec![sym("s"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("len")]]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14]],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tmp_i"), sym("wp")]],
                            sym("len")
                        ],
                        vec![sym("ret"), sym("s")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_f64_parse_str_diet",
            vec![vec![sym("s"), sym("val")]],
            sym("val"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("os"),
                        vec![sym("-"), vec![sym("val->i64"), sym("s")], 2],
                        sym("slen"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os")], 8]
                    ],
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]]],
                    vec![sym("$x2"), sym("i"), 0, sym("neg"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("slen")],
                    vec![
                        sym("$x9"),
                        vec![sym("c"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
                        sym("$x9"),
                        vec![sym("c0"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
                    sym("if"),
                    vec![sym(">="), vec![sym("-"), sym("slen"), sym("i")], 3],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("c1"),
                            vec![
                                sym("or"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]],
                                32
                            ],
                            sym("c2"),
                            vec![sym("or"), vec![sym("$x5"), sym("sp"), vec![sym("+"), sym("i"), 1]], 32],
                            sym("c3"),
                            vec![sym("or"), vec![sym("$x5"), sym("sp"), vec![sym("+"), sym("i"), 2]], 32]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("c1"), 110],
                                vec![sym("=="), sym("c2"), 97],
                                vec![sym("=="), sym("c3"), 110]
                            ],
                            "rt_f64_box",
                            vec![sym("bits->f64"), 9221120237041090560]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("c1"), 105],
                                vec![sym("=="), sym("c2"), 110],
                                vec![sym("=="), sym("c3"), 102]
                            ],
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
                    ]
                ],
                vec![sym("tailcall"), "rt_f64_parse_exact", sym("s")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_div5_pow_p",
            vec![vec![sym("$x7"), sym("x"), sym("q")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![true, sym("x"), sym("k"), 0, sym("m5"), -3689348814741910323],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("q")],
                    vec![
                        sym("$x9"),
                        vec![sym("qt"), vec![sym("$x17"), true, sym("m5"), 2]],
                        vec![sym("if"), vec![sym("!="), true, vec![sym("*"), sym("qt"), 5]], vec![sym("ret"), 0]],
                        vec![sym("set!"), true, sym("qt")],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1n_ryu_diet_emit",
            vec![vec![sym("$x7"), sym("vr"), sym("e10_tot"), sym("sign")], vec![sym("buf"), sym("ptr")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("digs"), sym("ptr"), vec![sym("alloca"), 24]],
                    vec![
                        sym("$x2"),
                        sym("wp"),
                        24,
                        sym("v"),
                        sym("vr"),
                        sym("m10"),
                        -3689348814741910323,
                        sym("out"),
                        0
                    ]
                ],
                vec![sym("$x37"), sym("v"), sym("wp")],
                vec![
                    sym("$x8"),
                    vec![
                        sym("olen"),
                        vec![sym("-"), 24, sym("wp")],
                        sym("exp"),
                        vec![sym("-"), vec![sym("+"), sym("e10_tot"), sym("olen")], 1],
                        sym("di"),
                        0
                    ],
                    vec![
                        sym("$x12"),
                        sym("sign"),
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 45]],
                            vec![sym("set!"), sym("out"), 1]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("u>="), vec![sym("+"), sym("exp"), 4], 19],
                        vec![
                            sym("store"),
                            sym("i8"),
                            sym("buf"),
                            sym("out"),
                            vec![sym("load"), sym("i8"), sym("digs"), sym("wp")]
                        ],
                        vec![sym("$x4"), sym("buf"), vec![sym("+"), sym("out"), 1], 46],
                        vec![sym("$x23"), sym("out"), 2],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("olen"), 1],
                            vec![sym("progn"), vec![sym("$x1"), 63, vec![vec![vec![sym("trunc"), sym("i8"), 48]]]]],
                            vec![
                                sym("let"),
                                vec![vec![sym("k"), sym("i64"), 1]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), sym("olen")],
                                    vec![
                                        sym("$x1"),
                                        63,
                                        vec![vec![vec![sym("load"), sym("i8"), sym("digs"), vec![sym("+"), sym("wp"), sym("k")]]]]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                ]
                            ]
                        ],
                        vec![sym("$x4"), sym("buf"), sym("out"), 101],
                        vec![
                            sym("$x4"),
                            sym("buf"),
                            vec![sym("+"), sym("out"), 1],
                            vec![sym("if"), vec![sym("<"), sym("exp"), 0], 45, 43]
                        ],
                        vec![sym("$x23"), sym("out"), 2],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("ae"),
                                vec![sym("if"), vec![sym("<"), sym("exp"), 0], vec![sym("-"), 0, sym("exp")], sym("exp")],
                                sym("ew"),
                                24
                            ],
                            vec![sym("$x37"), sym("ae"), sym("ew")],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("ew"), 24],
                                vec![sym("$x1"), 63, vec![vec![vec![sym("load"), sym("i8"), sym("digs"), sym("ew")]]]],
                                vec![sym("$x23"), sym("ew"), 1]
                            ],
                            vec![sym("ret"), sym("out")]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("<"), sym("exp"), 0],
                        vec![sym("$x4"), sym("buf"), sym("out"), 48],
                        vec![sym("$x4"), sym("buf"), vec![sym("+"), sym("out"), 1], 46],
                        vec![sym("$x23"), sym("out"), 2],
                        vec![
                            sym("$x9"),
                            vec![sym("z"), vec![sym("-"), -1, sym("exp")]],
                            vec![
                                sym("while"),
                                vec![sym(">"), sym("z"), 0],
                                vec![sym("$x1"), 63, vec![vec![vec![sym("trunc"), sym("i8"), 48]]]],
                                vec![sym("$x24"), sym("z"), 1]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("int_d"), vec![sym("+"), sym("exp"), 1]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("di"), sym("olen")],
                            vec![
                                sym("$x11"),
                                vec![sym("and"), vec![sym(">="), sym("exp"), 0], vec![sym("=="), sym("di"), sym("int_d")]],
                                vec![sym("$x1"), 63, vec![vec![vec![sym("trunc"), sym("i8"), 46]]]]
                            ],
                            vec![
                                sym("$x1"),
                                63,
                                vec![vec![vec![sym("load"), sym("i8"), sym("digs"), vec![sym("+"), sym("wp"), sym("di")]]]]
                            ],
                            vec![sym("set!"), sym("di"), vec![sym("+"), sym("di"), 1]]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("and"), vec![sym(">="), sym("exp"), 0], vec![sym("<="), sym("olen"), sym("int_d")]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("di"), sym("int_d")],
                                vec![sym("$x1"), 63, vec![vec![vec![sym("trunc"), sym("i8"), 48]]]],
                                vec![sym("set!"), sym("di"), vec![sym("+"), sym("di"), 1]]
                            ],
                            vec![sym("$x4"), sym("buf"), sym("out"), 46],
                            vec![sym("$x4"), sym("buf"), vec![sym("+"), sym("out"), 1], 48],
                            vec![sym("$x23"), sym("out"), 2]
                        ]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ]
    ]
}

/// Compact float, vector reduction, BLAS, and diet routines (part 13).
// local
fn xa_air_rt_w1n_grpc_13() -> Val {
    vec![vec![sym("routine"), "rt_w1n_ryu_diet", vec![vec![sym("$x7"), sym("abs_bits"), sym("sign")], vec![sym("buf"), sym("ptr")]], sym("i64"), vec![
        sym("$x8"),
        vec![
            sym("ieee_exp"),
            vec![sym("shr"), sym("abs_bits"), 52],
            sym("ieee_mant"),
            vec![sym("and"), sym("abs_bits"), 4503599627370495],
            sym("m2"),
            vec![
                sym("select"),
                vec![sym("=="), sym("ieee_exp"), 0],
                sym("ieee_mant"),
                vec![sym("or"), sym("ieee_mant"), 4503599627370496]
            ],
            sym("e2"),
            vec![sym("-"), vec![sym("select"), vec![sym("=="), sym("ieee_exp"), 0], 1, sym("ieee_exp")], 1077],
            sym("mm_shift"),
            vec![
                sym("select"),
                vec![sym("or"), vec![sym("!="), sym("ieee_mant"), 0], vec![sym("u<="), sym("ieee_exp"), 1]],
                1,
                0
            ],
            sym("even"),
            vec![sym("xor"), vec![sym("and"), sym("ieee_mant"), 1], 1],
            sym("mv"),
            vec![sym("shl"), sym("m2"), 2],
            sym("ix"),
            0,
            sym("jj"),
            0,
            sym("e10"),
            0,
            sym("vr_tz"),
            0,
            sym("vm_tz"),
            0,
            sym("vp_adj"),
            0
        ],
        vec![
            sym("if"),
            vec![sym(">="), sym("e2"), 0],
            vec![
                sym("$x9"),
                vec![
                    sym("q"),
                    vec![
                        sym("-"),
                        vec![sym("$x19"), sym("e2"), 78913, 18],
                        vec![sym("select"), vec![sym(">"), sym("e2"), 3], 1, 0]
                    ]
                ],
                vec![
                    sym("$x10"),
                    sym("ix"),
                    sym("q"),
                    sym("jj"),
                    vec![
                        sym("+"),
                        vec![sym("-"), vec![sym("+"), vec![sym("$x19"), sym("q"), 1217359, 19], sym("q")], sym("e2")],
                        61
                    ],
                    sym("e10"),
                    sym("q")
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("q"), 21],
                    vec![
                        sym("$x12"),
                        vec![sym("call"), "rt_w1n_div5_pow_p", sym("mv"), 1],
                        vec![sym("set!"), sym("vr_tz"), vec![sym("call"), "rt_w1n_div5_pow_p", sym("mv"), sym("q")]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("even"), 0],
                            vec![
                                sym("$x10"),
                                sym("vm_tz"),
                                vec![
                                    sym("call"),
                                    "rt_w1n_div5_pow_p",
                                    vec![sym("-"), sym("mv"), vec![sym("+"), 1, sym("mm_shift")]],
                                    sym("q")
                                ],
                                sym("vp_adj"),
                                vec![sym("call"), "rt_w1n_div5_pow_p", vec![sym("+"), sym("mv"), 2], sym("q")]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("ae2"),
                    vec![sym("-"), 0, sym("e2")],
                    sym("q"),
                    vec![
                        sym("-"),
                        vec![sym("$x19"), sym("ae2"), 732923, 20],
                        vec![sym("select"), vec![sym(">"), sym("ae2"), 1], 1, 0]
                    ],
                    sym("ii"),
                    vec![sym("-"), sym("ae2"), sym("q")]
                ],
                vec![
                    sym("$x10"),
                    sym("ix"),
                    sym("ii"),
                    sym("jj"),
                    vec![sym("+"), vec![sym("-"), sym("q"), vec![sym("$x19"), sym("ii"), 1217359, 19]], 60],
                    sym("e10"),
                    vec![sym("+"), sym("q"), sym("e2")]
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("q"), 1],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("vr_tz"), 1],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("even"), 0],
                            vec![sym("$x10"), sym("vm_tz"), 1, sym("vp_adj"), 1]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("q"), 63],
                        vec![
                            sym("$x13"),
                            vec![sym("and"), sym("mv"), vec![sym("-"), vec![sym("shl"), 1, sym("q")], 1]],
                            vec![sym("set!"), sym("vr_tz"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let-mv"),
            vec![vec![sym("elo"), sym("i64")], vec![sym("ehi"), sym("i64")]],
            vec![
                sym("call"),
                "rt_w1n_ryu_ent_cold",
                sym("ix"),
                vec![sym("select"), vec![sym(">="), sym("e2"), 0], 1, 0]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sh"), sym("i64"), vec![sym("-"), 64, sym("jj")]],
                    vec![sym("$x1"), 36, vec![vec![sym("mv"), sym("rl"), sym("rh"), sym("rm")]]],
                    vec![
                        sym("$x2"),
                        sym("vr"),
                        vec![sym("$x35"), sym("rm"), sym("rh"), sym("rl")],
                        sym("mp"),
                        vec![sym("+"), sym("mv"), 2]
                    ],
                    vec![sym("$x1"), 36, vec![vec![sym("mp"), sym("pl"), sym("ph"), sym("pm")]]],
                    vec![
                        sym("$x2"),
                        sym("vp"),
                        vec![sym("-"), vec![sym("$x35"), sym("pm"), sym("ph"), sym("pl")], sym("vp_adj")],
                        sym("mn"),
                        vec![sym("-"), sym("mv"), vec![sym("+"), 1, sym("mm_shift")]]
                    ],
                    vec![sym("$x1"), 36, vec![vec![sym("mn"), sym("nl"), sym("nh"), sym("nm")]]],
                    vec![
                        sym("$x2"),
                        sym("vm"),
                        vec![sym("$x35"), sym("nm"), sym("nh"), sym("nl")],
                        sym("removed"),
                        0,
                        sym("last_rem"),
                        0,
                        sym("m10"),
                        -3689348814741910323
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("qvp"),
                            vec![sym("$x17"), sym("vp"), sym("m10"), 3],
                            sym("qvm"),
                            vec![sym("$x17"), sym("vm"), sym("m10"), 3]
                        ],
                        vec![sym("if"), vec![sym("u<="), sym("qvp"), sym("qvm")], vec![sym("break")]],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("vm_rem"),
                                vec![sym("$x18"), sym("vm"), sym("qvm"), 10],
                                sym("qvr"),
                                vec![sym("$x17"), sym("vr"), sym("m10"), 3],
                                sym("vr_rem"),
                                vec![sym("$x18"), sym("vr"), sym("qvr"), 10]
                            ],
                            vec![
                                sym("$x10"),
                                sym("vm_tz"),
                                vec![sym("select"), vec![sym("=="), sym("vm_rem"), 0], sym("vm_tz"), 0],
                                sym("vr_tz"),
                                vec![sym("select"), vec![sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0],
                                sym("last_rem"),
                                sym("vr_rem"),
                                sym("vr"),
                                sym("qvr"),
                                sym("vp"),
                                sym("qvp"),
                                sym("vm"),
                                sym("qvm")
                            ],
                            vec![sym("set!"), sym("removed"), vec![sym("+"), sym("removed"), 1]]
                        ]
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("vm_tz"),
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("qvm"),
                                vec![sym("$x17"), sym("vm"), sym("m10"), 3],
                                sym("vm_rem"),
                                vec![sym("$x18"), sym("vm"), sym("qvm"), 10]
                            ],
                            vec![sym("$x12"), sym("vm_rem"), vec![sym("break")]],
                            vec![
                                sym("set!"),
                                sym("vr_tz"),
                                vec![sym("select"), vec![sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0]
                            ],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("qvr"),
                                    vec![sym("$x17"), sym("vr"), sym("m10"), 3],
                                    sym("vr_rem"),
                                    vec![sym("$x18"), sym("vr"), sym("qvr"), 10],
                                    sym("qvp"),
                                    vec![sym("$x17"), sym("vp"), sym("m10"), 3]
                                ],
                                vec![
                                    sym("$x10"),
                                    sym("last_rem"),
                                    sym("vr_rem"),
                                    sym("vr"),
                                    sym("qvr"),
                                    sym("vp"),
                                    sym("qvp"),
                                    sym("vm"),
                                    sym("qvm")
                                ],
                                vec![sym("set!"), sym("removed"), vec![sym("+"), sym("removed"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("$x15"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("vr_tz"), 0],
                        vec![sym("=="), sym("last_rem"), 5],
                        vec![sym("=="), vec![sym("and"), sym("vr"), 1], 0]
                    ],
                    sym("last_rem"),
                    4
                ],
                vec![
                    sym("$x15"),
                    vec![
                        sym("or"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("vr"), sym("vm")],
                            vec![sym("or"), vec![sym("=="), sym("even"), 0], vec![sym("=="), sym("vm_tz"), 0]]
                        ],
                        vec![sym("u>="), sym("last_rem"), 5]
                    ],
                    sym("vr"),
                    vec![sym("+"), sym("vr"), 1]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1n_ryu_diet_emit",
                    sym("vr"),
                    vec![sym("+"), sym("e10"), sym("removed")],
                    sym("sign"),
                    sym("buf")
                ]
            ]
        ]
    ]]]
}

/// Combined numeric template table for w1_num routines (shared with lazy on-demand expansion).
pub fn xa_air_rt_w1n_ntbl() -> Val {
    append(xa_air_rt_w1n_ntmpl_1(), xa_air_rt_w1n_ntmpl_2())
}

/// Public shared symbol shorthand AIR template table reused across w1_num and w1_data_bytes.
pub fn xa_air_rt_w1n_stmpl() -> Val {
    xa_air_rt_w1n_stmpl_1()
}

/// Raw compact f64 ops and u64 format routine group for w1_num.
// local
fn xa_air_rt_w1n_grpa_all() -> Val {
    append(xa_air_rt_w1n_grpa_1(), append(xa_air_rt_w1n_grpa_2(), xa_air_rt_w1n_grpa_3()))
}

/// Raw compact Ryu formatting routine group for w1_num.
// local
fn xa_air_rt_w1n_grpb_all() -> Val {
    append(xa_air_rt_w1n_grpb_1(), append(xa_air_rt_w1n_grpb_2(), xa_air_rt_w1n_grpb_3()))
}

/// Raw compact float, vector reduction, BLAS, and diet routine group for w1_num.
// local
fn xa_air_rt_w1n_grpc_all() -> Val {
    append(
        xa_air_rt_w1n_grpc_1(),
        append(
            xa_air_rt_w1n_grpc_2(),
            append(
                xa_air_rt_w1n_grpc_3(),
                append(
                    xa_air_rt_w1n_grpc_4(),
                    append(
                        xa_air_rt_w1n_grpc_5(),
                        append(
                            xa_air_rt_w1n_grpc_6(),
                            append(
                                xa_air_rt_w1n_grpc_7(),
                                append(
                                    xa_air_rt_w1n_grpc_8(),
                                    append(
                                        xa_air_rt_w1n_grpc_9(),
                                        append(
                                            xa_air_rt_w1n_grpc_10(),
                                            append(xa_air_rt_w1n_grpc_11(), append(xa_air_rt_w1n_grpc_12(), xa_air_rt_w1n_grpc_13()))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Public export returning Wave 1 Numerics Alien-S v2 routines (eagerly expanded).
pub fn xa_air_rt_w1n_routines() -> Val {
    let nvec = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), HashMap::new());
    let smap = xa_air_rt_w1n_make_smap(xa_air_rt_w1n_stmpl());
    append(
        xa_air_rt_w1n_expand_loop(xa_air_rt_w1n_grpa_all(), nvec, smap, None),
        cons(
            xa_air_rt_w1n_parse_fixnum_fast_routine(),
            cons(
                xa_air_rt_w1n_scan_dec_exp_routine(),
                append(
                    xa_air_rt_w1n_expand_loop(xa_air_rt_w1n_grpb_all(), nvec, smap, None),
                    append(
                        xa_air_rt_w1n_big_routines(),
                        xa_air_rt_w1n_expand_loop(xa_air_rt_w1n_grpc_all(), nvec, smap, None)
                    )
                )
            )
        )
    )
}

/// Lazy Wave 1 Numerics routines: valid AIR headers with (xa-lazy-rt w1n it) bodies expanded only when reachable.
pub fn xa_air_rt_w1n_routines_lazy() -> Val {
    let nvec = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), HashMap::new());
    append(
        xa_air_rt_w1n_lazy_loop(xa_air_rt_w1n_grpa_all(), sym("w1n"), nvec, None),
        cons(
            xa_air_rt_w1n_parse_fixnum_fast_routine(),
            cons(
                xa_air_rt_w1n_scan_dec_exp_routine(),
                append(
                    xa_air_rt_w1n_lazy_loop(xa_air_rt_w1n_grpb_all(), sym("w1n"), nvec, None),
                    append(
                        xa_air_rt_w1n_big_routines(),
                        xa_air_rt_w1n_lazy_loop(xa_air_rt_w1n_grpc_all(), sym("w1n"), nvec, None)
                    )
                )
            )
        )
    )
}

