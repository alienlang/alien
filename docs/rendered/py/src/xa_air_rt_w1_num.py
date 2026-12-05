# [Alien pure view (python) | 31 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")

# Stage-0 tail-recursive helper extracting fixed-width little-endian bytes from an integer.
def xa_air_rt_w1n_u64_bytes(v, k, acc):
    if (k <= 0):
        return reverse(acc)
    else:
        q = al_div(v, 256)
        return xa_air_rt_w1n_u64_bytes(q, (k - 1), cons((v - (q * 256)), acc))

# Flattens a list of 64-bit unsigned table entries into contiguous little-endian raw bytes.
def xa_air_rt_w1n_u64s_bytes(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        bs = xa_air_rt_w1n_u64_bytes(head(xs), 8, None)
        return xa_air_rt_w1n_u64s_bytes(tail(xs), xa_rev_prepend(bs, acc))

# Returns the Ryu compressed 128-bit positive power-of-5 base table (26 u64 words) for f64 formatting.
def xa_air_rt_w1n_ryu_bsp_list():
    return [
        0,
        1152921504606846976,
        0,
        1490116119384765625,
        1032610780636961552,
        1925929944387235853,
        7910200175544436838,
        1244603055572228341,
        16941905809032713930,
        1608611746708759036,
        13024893955298202172,
        2079081953128979843,
        6607496772837067824,
        1343575221513417750,
        17332926989895652603,
        1736530273035216783,
        13037379183483547984,
        2244412773384604712,
        1605989338741628675,
        1450417759929778918,
        9630225068416591280,
        1874621017369538693,
        665883850346957067,
        1211445438634777304,
        14931890668723713708,
        1565756531257009982
    ]

# Returns the Ryu compressed 128-bit inverse power-of-5 base table (30 u64 words) for f64 formatting.
def xa_air_rt_w1n_ryu_binv_list():
    return [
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
        17965325103354776697,
        1278668206209430417,
        8928596168509315048,
        1978643211784836272,
        10075671573058298858,
        1530901034580419511,
        597001226353042382,
        1184477304306571148,
        1527430471115325346,
        1832889850782397517,
        12533209867169019542,
        1418129833677084982,
        5577825024675947042,
        2194449627517475473,
        11006974540203867551,
        1697873161311732311,
        10313493231639821582,
        1313665730009899186,
        12701016819766672773,
        2032799256770390445
    ]

# Returns the Ryu carry/correction words used to reconstruct full-precision positive power-of-5 factors.
def xa_air_rt_w1n_ryu_csp_list():
    return [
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

# Returns the Ryu carry/correction words used to reconstruct full-precision inverse power-of-5 factors.
def xa_air_rt_w1n_ryu_cinv_list():
    return [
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

# Generates exact 64-bit powers of 5 (5^0..5^(n-1)) for Ryu scaling and Eisel-Lemire decimal parsing.
def xa_air_rt_w1n_p5_list_loop(n, cur, acc):
    if (n <= 0):
        return reverse(acc)
    else:
        return xa_air_rt_w1n_p5_list_loop((n - 1), (cur * 5), cons(cur, acc))

# Cache the first 64 exact Ryu factors per direction. e is the leading power of two in 5^q.
# Larger exponents still use the compact tables; both paths return the same 125-bit factor.
def xa_air_rt_w1n_ryu_hot(q, p, e, inv, acc):
    if (q >= 64):
        return reverse(acc)
    else:
        v = (
            (al_div((e * 42535295865117307932921825928971026432), p) + 1)
            if al_truthy(inv)
            else al_div((p * 21267647932558653966460912964485513216), e)
        )
        u = 18446744073709551616
        next = (p * 5)
        e4 = (e * 4)
        return xa_air_rt_w1n_ryu_hot((q + 1), next, ((e4 * 2) if (next >= (e4 * 2)) else e4), inv, cons(al_div(v, u), cons((v % u), acc)))

# Multiplicative-inverse divisibility pairs for 5^p, p = 0..23: (inv(5)^p mod 2^64, floor((2^64 - 1) / 5^p)). A u64 v is
# a multiple of 5^p exactly when (v * inv) mod 2^64 <= the bound, the O(1) form of Ryu's 5^q trailing-zero loops.
def xa_air_rt_w1n_p5div_list(p, inv, p5, acc):
    if (p > 23):
        return reverse(acc)
    else:
        return xa_air_rt_w1n_p5div_list((p + 1), ((inv * 14757395258967641293) % 18446744073709551616), (p5 * 5), cons(al_div(18446744073709551615, p5), cons(inv, acc)))

# Returns IEEE-754 bit patterns for exact f64 powers of 10 (10^0..10^22) for fast float conversion.
def xa_air_rt_w1n_f64_pow10_list():
    return [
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

# Returns the 20 unsigned 64-bit powers of ten (10^0..10^19) emitted into `rt_d_ryu_pow10_u64`: Ryu digit counts,
# fraction splits and the floor(log10) of any u64 interval width index it directly.
def xa_air_rt_w1n_pow10_u64_list():
    return [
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
        10000000000000000000
    ]

# Builds the raw byte table of 100 pre-allocated 24-byte Alien string heap objects ("0".."99")
# so rt_b_number_to_string returns static immutable strings with zero nursery allocation for 0..99.
def xa_air_rt_w1n_i100_strs_rev(n, acc):
    if (n < 0):
        return acc
    else:
        two = al_bool((n >= 10))
        q = (al_div(n, 10) if al_truthy(two) else 0)
        b0 = ((q if al_truthy(two) else n) + 48)
        b1 = (((n - (q * 10)) + 48) if al_truthy(two) else 0)
        slen = (2 if al_truthy(two) else 1)
        __th_1 = acc
        __th_2 = cons(0, __th_1)
        __th_3 = cons(0, __th_2)
        __th_4 = cons(0, __th_3)
        __th_5 = cons(0, __th_4)
        __th_6 = cons(0, __th_5)
        __th_7 = cons(0, __th_6)
        __th_8 = cons(b1, __th_7)
        __th_9 = cons(b0, __th_8)
        __th_10 = cons(0, __th_9)
        __th_11 = cons(0, __th_10)
        __th_12 = cons(0, __th_11)
        __th_13 = cons(0, __th_12)
        __th_14 = cons(0, __th_13)
        __th_15 = cons(0, __th_14)
        __th_16 = cons(0, __th_15)
        __th_17 = cons(slen, __th_16)
        __th_18 = cons(0, __th_17)
        __th_19 = cons(0, __th_18)
        __th_20 = cons(0, __th_19)
        __th_21 = cons(0, __th_20)
        __th_22 = cons(0, __th_21)
        __th_23 = cons(0, __th_22)
        __th_24 = cons(24, __th_23)
        __th_25 = cons(16, __th_24)
        return xa_air_rt_w1n_i100_strs_rev((n - 1), __th_25)

# Public export returning Wave 1 Numerics static (data ...) forms: special-float/error strings,
# cached 0..99 string table, 2-digit decimal pair table, exact f64 powers of 10, and compressed Ryu tables.
def xa_air_rt_w1n_data():
    return [
        [
            sym("data"),
            "rt_d_msg_f64_int",
            "string",
            "f64->int: value is NaN, infinite, or outside the 64-bit integer range\n"
        ],
        [sym("data"), "rt_d_nan", "string", "nan"],
        [sym("data"), "rt_d_inf", "string", "inf"],
        [sym("data"), "rt_d_neg_inf", "string", "-inf"],
        [sym("data"), "rt_d_pos_zero", "string", "0.0"],
        [sym("data"), "rt_d_neg_zero", "string", "-0.0"],
        [sym("data"), "rt_d_zero_str", "string", "0"],
        [sym("data"), "rt_d_w1n_sb_mem", "string", "Sandbox memory limit exceeded"],
        [
            sym("data"),
            "rt_d_digits100",
            "string",
            "00010203040506070809101112131415161718192021222324252627282930313233343536373839404142434445464748495051525354555657585960616263646566676869707172737475767778798081828384858687888990919293949596979899"
        ],
        [sym("data"), "rt_d_w1n_i100_strs", "raw", xa_air_rt_w1n_i100_strs_rev(99, None)],
        [
            sym("data"),
            "rt_d_f64_pow10",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_f64_pow10_list(), None)
        ],
        [
            sym("data"),
            "rt_d_w1n_ryu_hot_pos",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, None, None), None)
        ],
        [
            sym("data"),
            "rt_d_w1n_ryu_hot_inv",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, True, None), None)
        ],
        [
            sym("data"),
            "rt_d_ryu_pow10_u64",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_pow10_u64_list(), None)
        ],
        [
            sym("data"),
            "rt_d_w1n_p5div",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_p5div_list(0, 1, 1, None), None)
        ],
        [
            sym("data"),
            "rt_d_ryu_p5",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_p5_list_loop(26, 1, None), None)
        ],
        [sym("data"), "rt_d_ryu_bsp", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_bsp_list(), None)],
        [sym("data"), "rt_d_ryu_binv", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_binv_list(), None)],
        [sym("data"), "rt_d_ryu_csp", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_csp_list(), None)],
        [sym("data"), "rt_d_ryu_cinv", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_cinv_list(), None)]
    ]

# Scan a bounded byte span once. A non-fixnum result encodes the first digit's offset and the minus flag.
def xa_air_rt_w1n_parse_fixnum_fast_routine():
    return [
        sym("routine"),
        "rt_w1n_parse_fixnum_fast",
        [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("if"), [sym("<="), sym("n"), 0], [sym("ret"), 0]],
        [
            sym("let*"),
            [
                [sym("end"), sym("i64"), [sym("+"), sym("buf"), sym("n")]],
                [sym("p"), sym("i64"), sym("buf")],
                [sym("c"), sym("i64"), 0],
                [sym("mask"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("u<"), sym("p"), sym("end")],
                [
                    sym("set!"),
                    sym("c"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]]
                ],
                [sym("if"), [sym("u>"), sym("c"), 32], [sym("break")]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("c"), 32],
                        [sym("!="), sym("c"), 10],
                        [sym("!="), sym("c"), 9],
                        [sym("!="), sym("c"), 13]
                    ],
                    [sym("break")]
                ],
                [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]
            ],
            [sym("if"), [sym("u>="), sym("p"), sym("end")], [sym("ret"), 0]],
            [
                sym("if"),
                [sym("=="), sym("c"), 45],
                [sym("progn"), [sym("set!"), sym("mask"), -1], [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]],
                [sym("if"), [sym("=="), sym("c"), 43], [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]]
            ],
            [
                sym("if"),
                [sym("u>"), [sym("-"), sym("end"), sym("p")], 18],
                [
                    sym("ret"),
                    [
                        sym("or"),
                        [sym("shl"), [sym("-"), sym("p"), sym("buf")], 2],
                        [sym("select"), [sym("=="), sym("mask"), 0], 1, 3]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("acc"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("u<"), sym("p"), sym("end")],
                    [
                        sym("let"),
                        [
                            [
                                sym("d"),
                                sym("i64"),
                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]], 48]
                            ]
                        ],
                        [sym("if"), [sym("u>"), sym("d"), 9], [sym("break")]],
                        [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10], sym("d")]],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]
                    ]
                ],
                [sym("ret"), [sym("shl"), [sym("-"), [sym("xor"), sym("acc"), sym("mask")], sym("mask")], 3]]
            ]
        ]
    ]

# Typed Alien-S decimal exponent scanner leaf (`(slice u8) pos -> i64`, `noguard`, checked `at` proven in bounds).
# Shared by `rt_el_scan` and `rt_f64_parse_exact`; parses `e`/`E`, optional sign, and digits clamped once `e_val > 10^14`.
def xa_air_rt_w1n_scan_dec_exp_routine():
    return xa_air_rt_s_expand(
        [
            sym("def"),
            sym("rt_w1n_scan_dec_exp"),
            [[sym("s"), [sym("slice"), sym("u8")]], [sym("pos"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("let*"),
                [
                    [sym("n"), sym("i64"), [sym("len"), sym("s")]],
                    [sym("i"), sym("i64"), sym("pos")],
                    [sym("e_val"), sym("i64"), 0],
                    [sym("e_neg"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                    [sym("return"), 0]
                ],
                [
                    sym("let*"),
                    [[sym("ce"), sym("i64"), [sym("at"), sym("s"), sym("i")]]],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("ce"), 101], [sym("!="), sym("ce"), 69]],
                        [sym("return"), 0]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                    [
                        sym("if"),
                        [sym("<"), sym("i"), sym("n")],
                        [
                            sym("let*"),
                            [[sym("ce1"), sym("i64"), [sym("at"), sym("s"), sym("i")]]],
                            [
                                sym("if"),
                                [sym("="), sym("ce1"), 45],
                                [sym("progn"), [sym("set!"), sym("e_neg"), 1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                                [sym("if"), [sym("="), sym("ce1"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("n")],
                        [
                            sym("let*"),
                            [[sym("d"), sym("i64"), [sym("-"), [sym("at"), sym("s"), sym("i")], 48]]],
                            [
                                sym("if"),
                                [sym("u>"), sym("d"), 9],
                                [
                                    sym("return"),
                                    [sym("if"), [sym("!="), sym("e_neg"), 0], [sym("-"), 0, sym("e_val")], sym("e_val")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("<="), sym("e_val"), 100000000000000],
                                [sym("set!"), sym("e_val"), [sym("+"), [sym("*"), sym("e_val"), 10], sym("d")]]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [
                        sym("return"),
                        [sym("if"), [sym("!="), sym("e_neg"), 0], [sym("-"), 0, sym("e_val")], sym("e_val")]
                    ]
                ]
            ]
        ]
    )

# Alien-S let* bindings converting r (< 10^8) into its eight ASCII digits as the i64 `out`, first digit in the low byte,
# with no table loads: 4+4 digits into 32-bit lanes, 2+2 into 16-bit lanes, then tens/ones bytes plus '0'. Lane
# products stay below their lane width, so no carry crosses lanes.
def xa_air_rt_w1n_swar8_binds(r, out):
    return [
        [sym("sw_h"), sym("i64"), [sym("shr"), [sym("*"), r, 109951163], 40]],
        [
            sym("sw_v"),
            sym("i64"),
            [sym("or"), sym("sw_h"), [sym("shl"), [sym("-"), r, [sym("*"), sym("sw_h"), 10000]], 32]]
        ],
        [
            sym("sw_t"),
            sym("i64"),
            [sym("and"), [sym("shr"), [sym("*"), sym("sw_v"), 10486], 20], 545460846719]
        ],
        [
            sym("sw_w"),
            sym("i64"),
            [sym("+"), [sym("shl"), sym("sw_v"), 16], [sym("*"), sym("sw_t"), -6553599]]
        ],
        [
            sym("sw_d"),
            sym("i64"),
            [sym("and"), [sym("shr"), [sym("*"), sym("sw_w"), 103], 10], 4222189076152335]
        ],
        [
            out,
            sym("i64"),
            [
                sym("+"),
                [sym("+"), [sym("shl"), sym("sw_w"), 8], [sym("*"), sym("sw_d"), -2559]],
                3472328296227680304
            ]
        ]
    ]

# Alien-S statement writing the k (>= 1) decimal digits of x (x < 10^k, leading zeros kept) so they end just before
# `end`, right to left, eight SWAR digits per 8-byte store; the leftmost store may put up to seven '0' bytes before
# the run, so callers write runs right to left and their fixed characters last.
def xa_air_rt_w1n_run_stmt(x, k, end):
    return [
        sym("let"),
        [[sym("rx"), sym("i64"), x], [sym("rk"), sym("i64"), k], [sym("re"), sym("ptr"), end]],
        [
            sym("if"),
            [sym("=="), sym("rk"), 1],
            [sym("store"), sym("i8"), sym("re"), -1, [sym("trunc"), sym("i8"), [sym("+"), sym("rx"), 48]]],
            [
                sym("while"),
                [sym(">"), sym("rk"), 0],
                cons(
                    sym("let*"),
                    cons(
                        cons(
                            [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), sym("rx"), -6067343680855748867], 26]],
                            cons(
                                [sym("rr"), sym("i64"), [sym("-"), sym("rx"), [sym("*"), sym("q"), 100000000]]],
                                xa_air_rt_w1n_swar8_binds(sym("rr"), sym("dw"))
                            )
                        ),
                        [
                            [sym("store"), sym("i64"), sym("re"), -8, sym("dw")],
                            [sym("set!"), sym("rx"), sym("q")],
                            [sym("set!"), sym("re"), [sym("ptr+"), sym("re"), -8]],
                            [sym("set!"), sym("rk"), [sym("-"), sym("rk"), 8]]
                        ]
                    )
                )
            ]
        ]
    ]

# Ryu core routine `hdr` for positive finite non-zero f64 bits: picks the 125-bit factor and the trailing-zero facts,
# forms the three bounds and tail calls rt_w1n_ryu_shorten. hot = t builds rt_ryu_format, a call-free leaf for exponents >= 2 whose factor is
# in the 64-entry hot tables (anything else tail calls rt_ryu); hot = nil builds the general rt_ryu (subnormals,
# cold exponents via rt_ryu_ent_mv). O(1) inverse-multiply tests (rt_d_w1n_p5div) replace the 5^q loops.
def xa_air_rt_w1n_ryu_format_routine(hdr, hot):
    return append(
        hdr,
        [
            cons(
                sym("let*"),
                cons(
                    append(
                        (
                            [
                                [sym("ieee_exp"), sym("i64"), [sym("shr"), sym("abs_bits"), 52]],
                                [sym("ieee_mant"), sym("i64"), [sym("and"), sym("abs_bits"), 4503599627370495]],
                                [sym("m2"), sym("i64"), [sym("or"), sym("ieee_mant"), 4503599627370496]],
                                [sym("e2"), sym("i64"), [sym("-"), sym("ieee_exp"), 1077]],
                                [sym("mm_shift"), sym("i64"), [sym("select"), [sym("!="), sym("ieee_mant"), 0], 1, 0]]
                            ]
                            if al_truthy(hot)
                            else [
                                [sym("ieee_exp"), sym("i64"), [sym("shr"), sym("abs_bits"), 52]],
                                [sym("ieee_mant"), sym("i64"), [sym("and"), sym("abs_bits"), 4503599627370495]],
                                [
                                    sym("m2"),
                                    sym("i64"),
                                    [
                                        sym("select"),
                                        [sym("=="), sym("ieee_exp"), 0],
                                        sym("ieee_mant"),
                                        [sym("or"), sym("ieee_mant"), 4503599627370496]
                                    ]
                                ],
                                [
                                    sym("e2"),
                                    sym("i64"),
                                    [sym("-"), [sym("select"), [sym("=="), sym("ieee_exp"), 0], 1, sym("ieee_exp")], 1077]
                                ],
                                [
                                    sym("mm_shift"),
                                    sym("i64"),
                                    [
                                        sym("select"),
                                        [sym("or"), [sym("!="), sym("ieee_mant"), 0], [sym("u<="), sym("ieee_exp"), 1]],
                                        1,
                                        0
                                    ]
                                ]
                            ]
                        ),
                        [
                            [sym("even"), sym("i64"), [sym("xor"), [sym("and"), sym("ieee_mant"), 1], 1]],
                            [sym("mv"), sym("i64"), [sym("shl"), sym("m2"), 2]],
                            [sym("ix"), sym("i64"), 0],
                            [sym("tbl"), sym("i64"), 0],
                            [
                                sym("jf"),
                                sym("i64"),
                                [
                                    sym("or"),
                                    [sym("shl"), sym("sign"), 8],
                                    [sym("or"), [sym("shl"), sym("even"), 9], [sym("shl"), sym("mm_shift"), 13]]
                                ]
                            ]
                        ]
                    ),
                    append(
                        (
                            [
                                [
                                    sym("if"),
                                    [sym("u<="), sym("ieee_exp"), 1],
                                    [sym("tailcall"), "rt_ryu", sym("abs_bits"), sym("sign"), sym("buf")]
                                ]
                            ]
                            if al_truthy(hot)
                            else None
                        ),
                        cons(
                            [
                                sym("if"),
                                [sym(">="), sym("e2"), 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("q"),
                                            sym("i64"),
                                            [
                                                sym("-"),
                                                [sym("shr"), [sym("*"), sym("e2"), 78913], 18],
                                                [sym("select"), [sym(">"), sym("e2"), 3], 1, 0]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("ix"), sym("q")],
                                    [sym("set!"), sym("tbl"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_inv"]]],
                                    [
                                        sym("set!"),
                                        sym("jf"),
                                        [
                                            sym("or"),
                                            sym("jf"),
                                            [
                                                sym("or"),
                                                [
                                                    sym("+"),
                                                    [sym("-"), [sym("+"), [sym("shr"), [sym("*"), sym("q"), 1217359], 19], sym("q")], sym("e2")],
                                                    61
                                                ],
                                                [sym("shl"), sym("q"), 16]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<="), sym("q"), 21],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("dp"),
                                                    sym("ptr"),
                                                    [
                                                        sym("ptr+"),
                                                        [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w1n_p5div"]]],
                                                        [sym("shl"), sym("q"), 4]
                                                    ]
                                                ],
                                                [sym("inv"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 0]],
                                                [sym("lim"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 8]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("u<="), [sym("*"), sym("mv"), -3689348814741910323], 3689348814741910323],
                                                [
                                                    sym("if"),
                                                    [sym("u<="), [sym("*"), sym("mv"), sym("inv")], sym("lim")],
                                                    [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 1024]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("even"), 0],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("u<="),
                                                            [sym("*"), [sym("-"), sym("mv"), [sym("+"), 1, sym("mm_shift")]], sym("inv")],
                                                            sym("lim")
                                                        ],
                                                        [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 2048]]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("u<="), [sym("*"), [sym("+"), sym("mv"), 2], sym("inv")], sym("lim")],
                                                        [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 4096]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ae2"), sym("i64"), [sym("-"), 0, sym("e2")]],
                                        [
                                            sym("q"),
                                            sym("i64"),
                                            [
                                                sym("-"),
                                                [sym("shr"), [sym("*"), sym("ae2"), 732923], 20],
                                                [sym("select"), [sym(">"), sym("ae2"), 1], 1, 0]
                                            ]
                                        ],
                                        [sym("ii"), sym("i64"), [sym("-"), sym("ae2"), sym("q")]]
                                    ],
                                    [sym("set!"), sym("ix"), sym("ii")],
                                    [sym("set!"), sym("tbl"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_pos"]]],
                                    [
                                        sym("set!"),
                                        sym("jf"),
                                        [
                                            sym("or"),
                                            sym("jf"),
                                            [
                                                sym("or"),
                                                [sym("+"), [sym("-"), sym("q"), [sym("shr"), [sym("*"), sym("ii"), 1217359], 19]], 60],
                                                [sym("shl"), [sym("+"), sym("q"), sym("e2")], 16]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<="), sym("q"), 1],
                                        [
                                            sym("set!"),
                                            sym("jf"),
                                            [sym("or"), sym("jf"), [sym("select"), [sym("!="), sym("even"), 0], 3072, 5120]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("q"), 63],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("and"), sym("mv"), [sym("-"), [sym("shl"), 1, sym("q")], 1]], 0],
                                                [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 1024]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            (
                                [
                                    [
                                        sym("if"),
                                        [sym("u>="), sym("ix"), 64],
                                        [sym("tailcall"), "rt_ryu", sym("abs_bits"), sym("sign"), sym("buf")]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("ep"), sym("ptr"), [sym("ptr+"), [sym("i64->ptr"), sym("tbl")], [sym("shl"), sym("ix"), 4]]],
                                            [sym("elo"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0]],
                                            [sym("ehi"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8]]
                                        ],
                                        xa_air_rt_w1n_ryu_mul_let()
                                    ]
                                ]
                                if al_truthy(hot)
                                else [
                                    [
                                        sym("let-mv"),
                                        [[sym("elo"), sym("i64")], [sym("ehi"), sym("i64")]],
                                        [sym("call"), "rt_ryu_ent_mv", sym("ix"), [sym("select"), [sym(">="), sym("e2"), 0], 1, 0]],
                                        xa_air_rt_w1n_ryu_mul_let()
                                    ]
                                ]
                            )
                        )
                    )
                )
            )
        ]
    )

# Ryu bounds once the 125-bit factor E = (elo, ehi) is known: one 64x128-bit multiply each gives vr = floor(mv*E /
# 2^(64+jj)), vp (from mv + 2, minus vp_adj) and vm (from mv - 1 - mm_shift). jf packs jj (bits 0..5), sign (8),
# even (9), vr_tz (10), vm_tz (11), vp_adj (12), mm_shift (13) and the decimal exponent (bits 16.., signed).
def xa_air_rt_w1n_ryu_mul_let():
    return [
        sym("let*"),
        [
            [sym("jj"), sym("i64"), [sym("and"), sym("jf"), 63]],
            [sym("sh"), sym("i64"), [sym("-"), 64, sym("jj")]],
            [sym("rl"), sym("i64"), [sym("*"), sym("mv"), sym("ehi")]],
            [sym("rh"), sym("i64"), [sym("umulh"), sym("mv"), sym("ehi")]],
            [sym("rm"), sym("i64"), [sym("+"), sym("rl"), [sym("umulh"), sym("mv"), sym("elo")]]],
            [
                sym("vr"),
                sym("i64"),
                [
                    sym("or"),
                    [sym("shr"), sym("rm"), sym("jj")],
                    [
                        sym("shl"),
                        [sym("+"), sym("rh"), [sym("select"), [sym("u<"), sym("rm"), sym("rl")], 1, 0]],
                        sym("sh")
                    ]
                ]
            ],
            [sym("mp"), sym("i64"), [sym("+"), sym("mv"), 2]],
            [sym("pl"), sym("i64"), [sym("*"), sym("mp"), sym("ehi")]],
            [sym("ph"), sym("i64"), [sym("umulh"), sym("mp"), sym("ehi")]],
            [sym("pm"), sym("i64"), [sym("+"), sym("pl"), [sym("umulh"), sym("mp"), sym("elo")]]],
            [
                sym("vp"),
                sym("i64"),
                [
                    sym("-"),
                    [
                        sym("or"),
                        [sym("shr"), sym("pm"), sym("jj")],
                        [
                            sym("shl"),
                            [sym("+"), sym("ph"), [sym("select"), [sym("u<"), sym("pm"), sym("pl")], 1, 0]],
                            sym("sh")
                        ]
                    ],
                    [sym("and"), [sym("shr"), sym("jf"), 12], 1]
                ]
            ],
            [
                sym("mn"),
                sym("i64"),
                [sym("-"), sym("mv"), [sym("+"), 1, [sym("and"), [sym("shr"), sym("jf"), 13], 1]]]
            ],
            [sym("nl"), sym("i64"), [sym("*"), sym("mn"), sym("ehi")]],
            [sym("nh"), sym("i64"), [sym("umulh"), sym("mn"), sym("ehi")]],
            [sym("nm"), sym("i64"), [sym("+"), sym("nl"), [sym("umulh"), sym("mn"), sym("elo")]]]
        ],
        [
            sym("tailcall"),
            "rt_w1n_ryu_shorten",
            sym("vr"),
            sym("vp"),
            [
                sym("or"),
                [sym("shr"), sym("nm"), sym("jj")],
                [
                    sym("shl"),
                    [sym("+"), sym("nh"), [sym("select"), [sym("u<"), sym("nm"), sym("nl")], 1, 0]],
                    sym("sh")
                ]
            ],
            sym("jf"),
            sym("buf")
        ]
    ]

# rt_ryu_emit_digits (`hdr`): lay out Ryu digits vr (< 10^17) with decimal exponent e10_tot as positional text for
# exponents -4..14 and d.ddde+-X otherwise (a leading '-' when sign = 1), returning the length. Each layout writes
# its digit runs right to left (one division splits off a fraction) and its fixed characters last; it needs 32
# bytes at buf and 7 scratch bytes before it.
def xa_air_rt_w1n_ryu_emit_routine(hdr):
    return append(
        hdr,
        [
            [
                sym("let*"),
                [
                    [sym("p10"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_pow10_u64"]]]],
                    [sym("t0"), sym("i64"), [sym("shr"), [sym("*"), [sym("-"), 64, [sym("clz"), sym("vr")]], 1233], 12]],
                    [
                        sym("olen"),
                        sym("i64"),
                        [
                            sym("+"),
                            sym("t0"),
                            [
                                sym("select"),
                                [sym("u>="), sym("vr"), [sym("loadx"), sym("i64"), sym("p10"), sym("t0"), 8, 0]],
                                1,
                                0
                            ]
                        ]
                    ],
                    [sym("exp"), sym("i64"), [sym("-"), [sym("+"), sym("e10_tot"), sym("olen")], 1]],
                    [sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("sign")]]
                ],
                [
                    sym("if"),
                    [sym("u<"), sym("exp"), 15],
                    [
                        sym("let"),
                        [[sym("int_d"), sym("i64"), [sym("+"), sym("exp"), 1]]],
                        [
                            sym("if"),
                            [sym("u<="), sym("olen"), sym("int_d")],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), sym("p"), sym("olen"), 3472328296227680304],
                                [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("olen"), 8], 3472328296227680304],
                                [sym("store"), sym("i16"), sym("p"), sym("int_d"), [sym("trunc"), sym("i16"), 12334]],
                                xa_air_rt_w1n_run_stmt(sym("vr"), sym("olen"), [sym("ptr+"), sym("p"), sym("olen")]),
                                [
                                    sym("if"),
                                    [sym("!="), sym("sign"), 0],
                                    [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]
                                ],
                                [sym("ret"), [sym("+"), [sym("+"), sym("sign"), sym("int_d")], 2]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("pf"),
                                    sym("i64"),
                                    [sym("loadx"), sym("i64"), sym("p10"), [sym("-"), sym("olen"), sym("int_d")], 8, 0]
                                ],
                                [sym("ip"), sym("i64"), [sym("udiv"), sym("vr"), sym("pf")]]
                            ],
                            xa_air_rt_w1n_run_stmt([sym("-"), sym("vr"), [sym("*"), sym("ip"), sym("pf")]], [sym("-"), sym("olen"), sym("int_d")], [sym("ptr+"), sym("p"), [sym("+"), sym("olen"), 1]]),
                            xa_air_rt_w1n_run_stmt(sym("ip"), sym("int_d"), [sym("ptr+"), sym("p"), sym("int_d")]),
                            [sym("store"), sym("i8"), sym("p"), sym("int_d"), [sym("trunc"), sym("i8"), 46]],
                            [
                                sym("if"),
                                [sym("!="), sym("sign"), 0],
                                [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]
                            ],
                            [sym("ret"), [sym("+"), [sym("+"), sym("sign"), sym("olen")], 1]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u<"), [sym("+"), sym("exp"), 4], 4],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("p"), 0, 3472328296227680304],
                        xa_air_rt_w1n_run_stmt(sym("vr"), sym("olen"), [sym("ptr+"), sym("p"), [sym("-"), [sym("+"), sym("olen"), 1], sym("exp")]]),
                        [sym("store"), sym("i16"), sym("p"), 0, [sym("trunc"), sym("i16"), 11824]],
                        [
                            sym("if"),
                            [sym("!="), sym("sign"), 0],
                            [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]
                        ],
                        [sym("ret"), [sym("-"), [sym("+"), [sym("+"), sym("sign"), sym("olen")], 1], sym("exp")]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("kk"), sym("i64"), [sym("select"), [sym("=="), sym("olen"), 1], 2, sym("olen")]],
                        [
                            sym("xx"),
                            sym("i64"),
                            [sym("select"), [sym("=="), sym("olen"), 1], [sym("*"), sym("vr"), 10], sym("vr")]
                        ],
                        [sym("pf"), sym("i64"), [sym("loadx"), sym("i64"), sym("p10"), [sym("-"), sym("kk"), 1], 8, 0]],
                        [sym("ip"), sym("i64"), [sym("udiv"), sym("xx"), sym("pf")]],
                        [
                            sym("aexp"),
                            sym("i64"),
                            [sym("select"), [sym("<"), sym("exp"), 0], [sym("-"), 0, sym("exp")], sym("exp")]
                        ],
                        [
                            sym("ew"),
                            sym("i64"),
                            [sym("or"), 101, [sym("shl"), [sym("select"), [sym("<"), sym("exp"), 0], 45, 43], 8]]
                        ],
                        [sym("el"), sym("i64"), 3]
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("aexp"), 10],
                        [sym("set!"), sym("ew"), [sym("or"), sym("ew"), [sym("shl"), [sym("+"), sym("aexp"), 48], 16]]],
                        [
                            sym("if"),
                            [sym("u<"), sym("aexp"), 100],
                            [
                                sym("let"),
                                [[True, sym("i64"), [sym("shr"), [sym("*"), sym("aexp"), 103], 10]]],
                                [
                                    sym("set!"),
                                    sym("ew"),
                                    [
                                        sym("or"),
                                        sym("ew"),
                                        [
                                            sym("or"),
                                            [sym("shl"), [sym("+"), True, 48], 16],
                                            [sym("shl"), [sym("+"), [sym("-"), sym("aexp"), [sym("*"), True, 10]], 48], 24]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("el"), 4]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("h"), sym("i64"), [sym("shr"), [sym("*"), sym("aexp"), 5243], 19]],
                                    [sym("r"), sym("i64"), [sym("-"), sym("aexp"), [sym("*"), sym("h"), 100]]],
                                    [True, sym("i64"), [sym("shr"), [sym("*"), sym("r"), 103], 10]]
                                ],
                                [
                                    sym("set!"),
                                    sym("ew"),
                                    [
                                        sym("or"),
                                        sym("ew"),
                                        [
                                            sym("or"),
                                            [sym("shl"), [sym("+"), sym("h"), 48], 16],
                                            [
                                                sym("or"),
                                                [sym("shl"), [sym("+"), True, 48], 24],
                                                [sym("shl"), [sym("+"), [sym("-"), sym("r"), [sym("*"), True, 10]], 48], 32]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("el"), 5]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("kk"), 1], sym("ew")],
                    xa_air_rt_w1n_run_stmt([sym("-"), sym("xx"), [sym("*"), sym("ip"), sym("pf")]], [sym("-"), sym("kk"), 1], [sym("ptr+"), sym("p"), [sym("+"), sym("kk"), 1]]),
                    [
                        sym("store"),
                        sym("i16"),
                        sym("p"),
                        0,
                        [sym("trunc"), sym("i16"), [sym("or"), [sym("+"), sym("ip"), 48], 11776]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("sign"), 0],
                        [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]
                    ],
                    [sym("ret"), [sym("+"), [sym("+"), [sym("+"), sym("sign"), sym("kk")], 1], sym("el")]]
                ]
            ]
        ]
    )

# Emit one binary f64 operation. The common fixnum/boxed-f64 pair needs no calls
# to the coercer; cold cases still perform the original left-to-right coercions.
def xa_air_rt_w1n_f64_binop(name, slow_name, op, pred):
    apply_op = (
        [sym("ret"), [sym("if"), [op, sym("fa"), sym("fb")], [sym("true")], [None]]]
        if al_truthy(pred)
        else [sym("tailcall"), "rt_f64_box", [op, sym("fa"), sym("fb")]]
    )
    return [
        [
            sym("routine"),
            name,
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("let"),
                    [[sym("fa"), sym("f64"), [sym("f"), 0.0]], [sym("fb"), sym("f64"), [sym("f"), 0.0]]],
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("wa"), 7], 0],
                        [sym("set!"), sym("fa"), [sym("i64->f64"), [sym("sar"), sym("wa"), 3]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("and"), sym("wa"), 7], 5],
                                [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5]], 0], 248],
                                    216
                                ]
                            ],
                            [sym("set!"), sym("fa"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5]], 8]],
                            [sym("tailcall"), slow_name, sym("a"), sym("b")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("wb"), 7], 0],
                        [sym("set!"), sym("fb"), [sym("i64->f64"), [sym("sar"), sym("wb"), 3]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("and"), sym("wb"), 7], 5],
                                [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5]], 0], 248],
                                    216
                                ]
                            ],
                            [sym("set!"), sym("fb"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5]], 8]],
                            [sym("tailcall"), slow_name, sym("a"), sym("b")]
                        ]
                    ],
                    apply_op
                ]
            ]
        ],
        [
            sym("routine"),
            slow_name,
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("fa"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("a")]],
                    [sym("fb"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("b")]]
                ],
                apply_op
            ]
        ]
    ]

# Keep the arithmetic and ordered predicates on the same dispatch path.
def xa_air_rt_w1n_f64_binops():
    return append(
        xa_air_rt_w1n_f64_binop("rt_b_f64_add", "rt_w1n_f64_add_slow", sym("fadd"), None),
        append(
            xa_air_rt_w1n_f64_binop("rt_b_f64_sub", "rt_w1n_f64_sub_slow", sym("fsub"), None),
            append(
                xa_air_rt_w1n_f64_binop("rt_b_f64_mul", "rt_w1n_f64_mul_slow", sym("fmul"), None),
                append(
                    xa_air_rt_w1n_f64_binop("rt_b_f64_div", "rt_w1n_f64_div_slow", sym("fdiv"), None),
                    append(
                        xa_air_rt_w1n_f64_binop("rt_b_f64_lt", "rt_w1n_f64_lt_slow", sym("f<"), True),
                        append(
                            xa_air_rt_w1n_f64_binop("rt_b_f64_gt", "rt_w1n_f64_gt_slow", sym("f>"), True),
                            xa_air_rt_w1n_f64_binop("rt_b_f64_eq", "rt_w1n_f64_eq_slow", sym("f=="), True)
                        )
                    )
                )
            )
        )
    )

# Alien-S statement writing the 8 decimal digits of r (< 10^8) directly to `dst` via four 2-byte table copies
# (using 32-bit imul 109951163 >> 40 and 5243 >> 19; zero zext/and/shift packing, zero umulh, zero spills).
def xa_air_rt_w1n_store_d8_stmt(r, tbl_i, dst, off):
    return [
        sym("let*"),
        [
            [sym("d8_a"), sym("i64"), [sym("shr"), [sym("*"), r, 109951163], 40]],
            [sym("d8_b"), sym("i64"), [sym("-"), r, [sym("*"), sym("d8_a"), 10000]]],
            [sym("d8_ah"), sym("i64"), [sym("shr"), [sym("*"), sym("d8_a"), 5243], 19]],
            [sym("d8_al"), sym("i64"), [sym("-"), sym("d8_a"), [sym("*"), sym("d8_ah"), 100]]]
        ],
        [
            sym("store"),
            sym("i16"),
            dst,
            off,
            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d8_ah"), 1]]], 0]
        ],
        [
            sym("store"),
            sym("i16"),
            dst,
            (off + 2),
            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d8_al"), 1]]], 0]
        ],
        [
            sym("let*"),
            [
                [sym("d8_bh"), sym("i64"), [sym("shr"), [sym("*"), sym("d8_b"), 5243], 19]],
                [sym("d8_bl"), sym("i64"), [sym("-"), sym("d8_b"), [sym("*"), sym("d8_bh"), 100]]]
            ],
            [
                sym("store"),
                sym("i16"),
                dst,
                (off + 4),
                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d8_bh"), 1]]], 0]
            ],
            [
                sym("store"),
                sym("i16"),
                dst,
                (off + 6),
                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d8_bl"), 1]]], 0]
            ]
        ]
    ]

# Alien-S statement writing the 1..4 decimal digits of x (1 <= x < 10000) directly to `dst` via i8/i16 table stores.
def xa_air_rt_w1n_store_d4_stmt(x, tbl_i, dst):
    return [
        sym("if"),
        [sym("u<"), x, 100],
        [
            sym("if"),
            [sym("u<"), x, 10],
            [sym("store"), sym("i8"), dst, 0, [sym("trunc"), sym("i8"), [sym("+"), x, 48]]],
            [
                sym("store"),
                sym("i16"),
                dst,
                0,
                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), x, 1]]], 0]
            ]
        ],
        [
            sym("let*"),
            [
                [sym("d4_h"), sym("i64"), [sym("shr"), [sym("*"), x, 5243], 19]],
                [sym("d4_l"), sym("i64"), [sym("-"), x, [sym("*"), sym("d4_h"), 100]]]
            ],
            [
                sym("if"),
                [sym("u<"), sym("d4_h"), 10],
                [
                    sym("progn"),
                    [sym("store"), sym("i8"), dst, 0, [sym("trunc"), sym("i8"), [sym("+"), sym("d4_h"), 48]]],
                    [
                        sym("store"),
                        sym("i16"),
                        dst,
                        1,
                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d4_l"), 1]]], 0]
                    ]
                ],
                [
                    sym("progn"),
                    [
                        sym("store"),
                        sym("i16"),
                        dst,
                        0,
                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d4_h"), 1]]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i16"),
                        dst,
                        2,
                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d4_l"), 1]]], 0]
                    ]
                ]
            ]
        ]
    ]

# Frameless 5..8 digit integer formatter (positive and negative) using 32-bit imul (109951163 >> 40) + direct
# rt_d_digits100 loads straight into the nursery with zero stack scratch, zero umulh, and zero spills.
def xa_air_rt_w1n_fmt_u64_d8_routine():
    return [
        sym("routine"),
        "rt_w1n_fmt_u64_d8",
        [[sym("u"), sym("i64")], [sym("neg"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]],
                [sym("q"), sym("i64"), [sym("shr"), [sym("*"), sym("u"), 109951163], 40]],
                [sym("r"), sym("i64"), [sym("-"), sym("u"), [sym("*"), sym("q"), 10000]]],
                [sym("rhi"), sym("i64"), [sym("shr"), [sym("*"), sym("r"), 5243], 19]],
                [sym("rlo"), sym("i64"), [sym("-"), sym("r"), [sym("*"), sym("rhi"), 100]]],
                [
                    sym("lo4"),
                    sym("i64"),
                    [
                        sym("or"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i16"),
                                [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("rhi"), 1]]],
                                0
                            ]
                        ],
                        [
                            sym("shl"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i16"),
                                    [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("rlo"), 1]]],
                                    0
                                ]
                            ],
                            16
                        ]
                    ]
                ],
                [sym("digits"), sym("i64"), 0],
                [sym("dlen"), sym("i64"), 0]
            ],
            [
                sym("if"),
                [sym("u<"), sym("q"), 100],
                [
                    sym("if"),
                    [sym("u<"), sym("q"), 10],
                    [
                        sym("progn"),
                        [sym("set!"), sym("digits"), [sym("or"), [sym("+"), sym("q"), 48], [sym("shl"), sym("lo4"), 8]]],
                        [sym("set!"), sym("dlen"), 5]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("set!"),
                            sym("digits"),
                            [
                                sym("or"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("q"), 1]]], 0]
                                ],
                                [sym("shl"), sym("lo4"), 16]
                            ]
                        ],
                        [sym("set!"), sym("dlen"), 6]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("qhi"), sym("i64"), [sym("shr"), [sym("*"), sym("q"), 5243], 19]],
                        [sym("qlo"), sym("i64"), [sym("-"), sym("q"), [sym("*"), sym("qhi"), 100]]],
                        [
                            sym("ql2"),
                            sym("i64"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i16"),
                                    [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qlo"), 1]]],
                                    0
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("qhi"), 10],
                        [
                            sym("progn"),
                            [
                                sym("set!"),
                                sym("digits"),
                                [
                                    sym("or"),
                                    [sym("or"), [sym("+"), sym("qhi"), 48], [sym("shl"), sym("ql2"), 8]],
                                    [sym("shl"), sym("lo4"), 24]
                                ]
                            ],
                            [sym("set!"), sym("dlen"), 7]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("set!"),
                                sym("digits"),
                                [
                                    sym("or"),
                                    [
                                        sym("or"),
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [
                                                sym("load"),
                                                sym("i16"),
                                                [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qhi"), 1]]],
                                                0
                                            ]
                                        ],
                                        [sym("shl"), sym("ql2"), 16]
                                    ],
                                    [sym("shl"), sym("lo4"), 32]
                                ]
                            ],
                            [sym("set!"), sym("dlen"), 8]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("and"), [sym("=="), sym("dlen"), 8], [sym("!="), sym("neg"), 0]],
                [
                    sym("let*"),
                    [[sym("hp"), sym("i64"), [sym("hp-get")]], [sym("end"), sym("i64"), [sym("+"), sym("hp"), 32]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                        [sym("tailcall"), "rt_w1n_fmt_neg8_slow", sym("digits")]
                    ],
                    [sym("hp-set"), sym("end")],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                        [sym("store"), sym("i64"), sym("p"), 0, 8208],
                        [sym("store"), sym("i64"), sym("p"), 8, 9],
                        [sym("store"), sym("i64"), sym("p"), 24, 0],
                        [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]],
                        [sym("store"), sym("i64"), sym("p"), 17, sym("digits")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("out_d"), sym("i64"), sym("digits")], [sym("slen"), sym("i64"), sym("dlen")]],
                [
                    sym("if"),
                    [sym("!="), sym("neg"), 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("out_d"), [sym("or"), [sym("shl"), sym("out_d"), 8], 45]],
                        [sym("set!"), sym("slen"), [sym("+"), sym("slen"), 1]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("hp"), sym("i64"), [sym("hp-get")]]],
                    [
                        sym("if"),
                        [sym("=="), sym("slen"), 8],
                        [
                            sym("let"),
                            [[sym("end"), sym("i64"), [sym("+"), sym("hp"), 32]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                                [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("out_d"), 8]
                            ],
                            [sym("hp-set"), sym("end")],
                            [
                                sym("let"),
                                [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                                [sym("store"), sym("i64"), sym("p"), 0, 8208],
                                [sym("store"), sym("i64"), sym("p"), 8, 8],
                                [sym("store"), sym("i64"), sym("p"), 16, sym("out_d")],
                                [sym("store"), sym("i64"), sym("p"), 24, 0],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("end"), sym("i64"), [sym("+"), sym("hp"), 24]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                                [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("out_d"), sym("slen")]
                            ],
                            [sym("hp-set"), sym("end")],
                            [
                                sym("let"),
                                [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                                [sym("store"), sym("i64"), sym("p"), 0, 6160],
                                [sym("store"), sym("i64"), sym("p"), 8, sym("slen")],
                                [sym("store"), sym("i64"), sym("p"), 16, sym("out_d")],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Frameless 9..12 digit integer formatter (u in 10^8..10^12-1): tot_len is always 9..13 so totb is always 32 B
# (header 8208). Writes q1 (1..4 digits) and r0 (8 digits) directly into the nursery with zero frame and zero spills;
# values >= 10^12 tail-call rt_w1n_fmt_u64_d16 (13..16 digits) or rt_w1n_fmt_u64_d20 (17..20 digits).
def xa_air_rt_w1n_fmt_u64_long_routine():
    return [
        sym("routine"),
        "rt_w1n_fmt_u64_long",
        [[sym("u"), sym("i64")], [sym("neg"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("q1"), sym("i64"), [sym("shr"), [sym("umulh"), sym("u"), -6067343680855748867], 26]],
                [sym("r0"), sym("i64"), [sym("-"), sym("u"), [sym("*"), sym("q1"), 100000000]]]
            ],
            [
                sym("if"),
                [sym("u>="), sym("q1"), 10000],
                [
                    sym("if"),
                    [sym("u<"), sym("q1"), 100000000],
                    [sym("tailcall"), "rt_w1n_fmt_u64_d16", sym("q1"), sym("r0"), sym("neg")],
                    [sym("tailcall"), "rt_w1n_fmt_u64_d20", sym("q1"), sym("r0"), sym("neg")]
                ]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("hi_len"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("u<"), sym("q1"), 100],
                            [sym("select"), [sym("u<"), sym("q1"), 10], 1, 2],
                            [sym("select"), [sym("u<"), sym("q1"), 1000], 3, 4]
                        ]
                    ],
                    [sym("tot_len"), sym("i64"), [sym("+"), [sym("+"), sym("hi_len"), 8], sym("neg")]],
                    [sym("hp"), sym("i64"), [sym("hp-get")]],
                    [sym("end"), sym("i64"), [sym("+"), sym("hp"), 32]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                    [sym("tailcall"), "rt_w1n_fmt_d16_slow", sym("q1"), sym("r0"), sym("hi_len"), sym("neg")]
                ],
                [sym("hp-set"), sym("end")],
                [
                    sym("let*"),
                    [
                        [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]],
                        [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16, sym("neg")]]],
                        [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p0"), sym("hi_len")]],
                        [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]]
                    ],
                    [sym("store"), sym("i64"), sym("p"), 0, 8208],
                    [sym("store"), sym("i64"), sym("p"), 8, sym("tot_len")],
                    [sym("store"), sym("i64"), sym("p"), 24, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("neg"), 0],
                        [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]]
                    ],
                    xa_air_rt_w1n_store_d4_stmt(sym("q1"), sym("tbl_i"), sym("p0")),
                    xa_air_rt_w1n_store_d8_stmt(sym("r0"), sym("tbl_i"), sym("dst"), 0),
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                ]
            ]
        ]
    ]

# Frameless 13..16 digit integer formatter (q1 in 10^4..10^8-1, r0 = u mod 10^8): splits q1 via 32-bit imul
# (109951163 >> 40) and writes qa (1..4 digits), qb (4 digits), and r0 (8 digits) straight into the nursery (0 spills).
def xa_air_rt_w1n_fmt_u64_d16_routine():
    return [
        sym("routine"),
        "rt_w1n_fmt_u64_d16",
        [[sym("q1"), sym("i64")], [sym("r0"), sym("i64")], [sym("neg"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("qa"), sym("i64"), [sym("shr"), [sym("*"), sym("q1"), 109951163], 40]],
                [sym("qb"), sym("i64"), [sym("-"), sym("q1"), [sym("*"), sym("qa"), 10000]]],
                [
                    sym("qal"),
                    sym("i64"),
                    [
                        sym("if"),
                        [sym("u<"), sym("qa"), 100],
                        [sym("select"), [sym("u<"), sym("qa"), 10], 1, 2],
                        [sym("select"), [sym("u<"), sym("qa"), 1000], 3, 4]
                    ]
                ],
                [sym("tot_len"), sym("i64"), [sym("+"), [sym("+"), sym("qal"), 12], sym("neg")]],
                [sym("totb"), sym("i64"), [sym("select"), [sym("u<="), sym("tot_len"), 15], 32, 40]],
                [sym("hp"), sym("i64"), [sym("hp-get")]],
                [sym("end"), sym("i64"), [sym("+"), sym("hp"), sym("totb")]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                [
                    sym("tailcall"),
                    "rt_w1n_fmt_d16_slow",
                    sym("q1"),
                    sym("r0"),
                    [sym("+"), sym("qal"), 4],
                    sym("neg")
                ]
            ],
            [sym("hp-set"), sym("end")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]],
                    [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16, sym("neg")]]],
                    [sym("pb"), sym("ptr"), [sym("ptr+"), sym("p0"), sym("qal")]],
                    [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]]
                ],
                [sym("store"), sym("i64"), sym("p"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16]],
                [sym("store"), sym("i64"), sym("p"), 8, sym("tot_len")],
                [sym("store"), sym("i64"), sym("p"), [sym("-"), sym("totb"), 8], 0],
                [
                    sym("if"),
                    [sym("!="), sym("neg"), 0],
                    [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]]
                ],
                xa_air_rt_w1n_store_d4_stmt(sym("qa"), sym("tbl_i"), sym("p0")),
                [
                    sym("let*"),
                    [
                        [sym("qbh"), sym("i64"), [sym("shr"), [sym("*"), sym("qb"), 5243], 19]],
                        [sym("qbl"), sym("i64"), [sym("-"), sym("qb"), [sym("*"), sym("qbh"), 100]]]
                    ],
                    [
                        sym("store"),
                        sym("i16"),
                        sym("pb"),
                        0,
                        [
                            sym("load"),
                            sym("i16"),
                            [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qbh"), 1]]],
                            0
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i16"),
                        sym("pb"),
                        2,
                        [
                            sym("load"),
                            sym("i16"),
                            [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qbl"), 1]]],
                            0
                        ]
                    ]
                ],
                xa_air_rt_w1n_store_d8_stmt(sym("r0"), sym("tbl_i"), sym("pb"), 4),
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
            ]
        ]
    ]

# Frameless 17..20 digit integer formatter (q1 = u / 10^8 >= 10^8, r0 = u mod 10^8): computes tlen from q2 early,
# bumps 40-byte nursery string (header 10256), and writes top, r1, r0 directly via i8/i16 table copies (0 spills).
def xa_air_rt_w1n_fmt_u64_d20_routine():
    return [
        sym("routine"),
        "rt_w1n_fmt_u64_d20",
        [[sym("q1"), sym("i64")], [sym("r0"), sym("i64")], [sym("neg"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("q2"), sym("i64"), [sym("shr"), [sym("umulh"), sym("q1"), -6067343680855748867], 26]],
                [sym("r1"), sym("i64"), [sym("-"), sym("q1"), [sym("*"), sym("q2"), 100000000]]],
                [
                    sym("tlen"),
                    sym("i64"),
                    [
                        sym("if"),
                        [sym("u<"), sym("q2"), 100],
                        [sym("select"), [sym("u<"), sym("q2"), 10], 1, 2],
                        [sym("select"), [sym("u<"), sym("q2"), 1000], 3, 4]
                    ]
                ],
                [sym("tot_len"), sym("i64"), [sym("+"), [sym("+"), sym("tlen"), 16], sym("neg")]],
                [sym("hp"), sym("i64"), [sym("hp-get")]],
                [sym("end"), sym("i64"), [sym("+"), sym("hp"), 40]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                [sym("tailcall"), "rt_w1n_fmt_d20_slow", sym("q2"), sym("r1"), sym("r0"), sym("tlen"), sym("neg")]
            ],
            [sym("hp-set"), sym("end")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]],
                    [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16, sym("neg")]]],
                    [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p0"), sym("tlen")]]
                ],
                [sym("store"), sym("i64"), sym("p"), 0, 10256],
                [sym("store"), sym("i64"), sym("p"), 8, sym("tot_len")],
                [sym("store"), sym("i64"), sym("p"), 32, 0],
                [
                    sym("if"),
                    [sym("!="), sym("neg"), 0],
                    [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]]
                ],
                [
                    sym("let"),
                    [[sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]]],
                    xa_air_rt_w1n_store_d4_stmt(sym("q2"), sym("tbl_i"), sym("p0")),
                    xa_air_rt_w1n_store_d8_stmt(sym("r1"), sym("tbl_i"), sym("dst"), 0),
                    xa_air_rt_w1n_store_d8_stmt(sym("r0"), sym("tbl_i"), sym("dst"), 8)
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
            ]
        ]
    ]

# Nursery-full fallback for 9..16 digit integers: allocates via rt_str_alloc then writes q1 and r0 via table copies.
def xa_air_rt_w1n_fmt_d16_slow_routine():
    return [
        sym("routine"),
        "rt_w1n_fmt_d16_slow",
        [
            [sym("q1"), sym("i64")],
            [sym("r0"), sym("i64")],
            [sym("hi_len"), sym("i64")],
            [sym("neg"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let*"),
            [
                [sym("tot_len"), sym("i64"), [sym("+"), [sym("+"), sym("hi_len"), 8], sym("neg")]],
                [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot_len")]],
                [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2]]],
                [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16, sym("neg")]]],
                [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]]
            ],
            [
                sym("if"),
                [sym("!="), sym("neg"), 0],
                [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]]
            ],
            [
                sym("if"),
                [sym("u<"), sym("q1"), 10000],
                xa_air_rt_w1n_store_d4_stmt(sym("q1"), sym("tbl_i"), sym("p0")),
                [
                    sym("let*"),
                    [
                        [sym("qa"), sym("i64"), [sym("shr"), [sym("*"), sym("q1"), 109951163], 40]],
                        [sym("qb"), sym("i64"), [sym("-"), sym("q1"), [sym("*"), sym("qa"), 10000]]],
                        [sym("qbh"), sym("i64"), [sym("shr"), [sym("*"), sym("qb"), 5243], 19]],
                        [sym("qbl"), sym("i64"), [sym("-"), sym("qb"), [sym("*"), sym("qbh"), 100]]],
                        [sym("pb"), sym("ptr"), [sym("ptr+"), sym("p0"), [sym("-"), sym("hi_len"), 4]]]
                    ],
                    xa_air_rt_w1n_store_d4_stmt(sym("qa"), sym("tbl_i"), sym("p0")),
                    [
                        sym("store"),
                        sym("i16"),
                        sym("pb"),
                        0,
                        [
                            sym("load"),
                            sym("i16"),
                            [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qbh"), 1]]],
                            0
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i16"),
                        sym("pb"),
                        2,
                        [
                            sym("load"),
                            sym("i16"),
                            [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qbl"), 1]]],
                            0
                        ]
                    ]
                ]
            ],
            xa_air_rt_w1n_store_d8_stmt(sym("r0"), sym("tbl_i"), [sym("ptr+"), sym("p0"), sym("hi_len")], 0),
            [sym("ret"), sym("s")]
        ]
    ]

# Nursery-full fallback for 17..20 digit integers: allocates via rt_str_alloc then writes q2, r1, r0 via table copies.
def xa_air_rt_w1n_fmt_d20_slow_routine():
    return [
        sym("routine"),
        "rt_w1n_fmt_d20_slow",
        [
            [sym("q2"), sym("i64")],
            [sym("r1"), sym("i64")],
            [sym("r0"), sym("i64")],
            [sym("tlen"), sym("i64")],
            [sym("neg"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let*"),
            [
                [sym("tot_len"), sym("i64"), [sym("+"), [sym("+"), sym("tlen"), 16], sym("neg")]],
                [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot_len")]],
                [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2]]],
                [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16, sym("neg")]]],
                [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p0"), sym("tlen")]],
                [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]]
            ],
            [
                sym("if"),
                [sym("!="), sym("neg"), 0],
                [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]]
            ],
            xa_air_rt_w1n_store_d4_stmt(sym("q2"), sym("tbl_i"), sym("p0")),
            xa_air_rt_w1n_store_d8_stmt(sym("r1"), sym("tbl_i"), sym("dst"), 0),
            xa_air_rt_w1n_store_d8_stmt(sym("r0"), sym("tbl_i"), sym("dst"), 8),
            [sym("ret"), sym("s")]
        ]
    ]

# Public export returning Wave 1 Numerics Alien-S v2 routines: arbitrary-precision BigInt ops,
# fixnum/f64 arithmetic, Ryu shortest-decimal f64->str, and Eisel-Lemire/exact str->f64 parsing.
def xa_air_rt_w1n_routines():
    return append(
        xa_air_rt_w1n_f64_binops(),
        cons(
            xa_air_rt_w1n_fmt_u64_d8_routine(),
            cons(
                xa_air_rt_w1n_fmt_u64_long_routine(),
                cons(
                    xa_air_rt_w1n_fmt_u64_d16_routine(),
                    cons(
                        xa_air_rt_w1n_fmt_u64_d20_routine(),
                        cons(
                            xa_air_rt_w1n_fmt_d16_slow_routine(),
                            cons(
                                xa_air_rt_w1n_fmt_d20_slow_routine(),
                                cons(
                                    xa_air_rt_w1n_parse_fixnum_fast_routine(),
                                    cons(
                                        xa_air_rt_w1n_scan_dec_exp_routine(),
                                        cons(
                                            xa_air_rt_w1n_ryu_format_routine([
                                                sym("routine"),
                                                "rt_ryu_format",
                                                [[sym("abs_bits"), sym("i64")], [sym("sign"), sym("i64")], [sym("buf"), sym("ptr")]],
                                                sym("->"),
                                                [sym("i64")],
                                                [sym("attrs"), sym("noguard")]
                                            ], True),
                                            cons(
                                                xa_air_rt_w1n_ryu_format_routine([
                                                    sym("routine"),
                                                    "rt_ryu",
                                                    [[sym("abs_bits"), sym("i64")], [sym("sign"), sym("i64")], [sym("buf"), sym("ptr")]],
                                                    sym("->"),
                                                    [sym("i64")],
                                                    [sym("attrs"), sym("noguard")]
                                                ], None),
                                                cons(
                                                    xa_air_rt_w1n_ryu_emit_routine([
                                                        sym("routine"),
                                                        "rt_ryu_emit_digits",
                                                        [
                                                            [sym("vr"), sym("i64")],
                                                            [sym("e10_tot"), sym("i64")],
                                                            [sym("sign"), sym("i64")],
                                                            [sym("buf"), sym("ptr")]
                                                        ],
                                                        sym("->"),
                                                        [sym("i64")],
                                                        [sym("attrs"), sym("noguard")]
                                                    ]),
                                                    [
                                                        [
                                                            sym("routine"),
                                                            "rt_err_f64_int",
                                                            None,
                                                            sym("->"),
                                                            None,
                                                            [sym("attrs"), sym("noguard"), sym("noreturn")],
                                                            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_f64_int"]]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_fatal_sb_mem",
                                                            None,
                                                            sym("->"),
                                                            None,
                                                            [sym("attrs"), sym("noguard"), sym("noreturn")],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 424]], 0, 1],
                                                            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1n_sb_mem"]]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_ws_prefix",
                                                            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("i"), sym("i64"), 0]],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<"), sym("i"), sym("n")],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("c"),
                                                                                sym("i64"),
                                                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("and"),
                                                                                [sym("!="), sym("c"), 32],
                                                                                [sym("!="), sym("c"), 10],
                                                                                [sym("!="), sym("c"), 9],
                                                                                [sym("!="), sym("c"), 13]
                                                                            ],
                                                                            [sym("break")]
                                                                        ],
                                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                    ]
                                                                ],
                                                                [sym("ret"), sym("i")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_s2n_ws_fuel",
                                                            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                                                            sym("->"),
                                                            None,
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("call-void"),
                                                                "rt_w1n_sb_charge",
                                                                [sym("+"), [sym("call"), "rt_w1n_ws_prefix", sym("buf"), sym("n")], 1]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_sb_charge",
                                                            [[sym("cost"), sym("i64")]],
                                                            sym("->"),
                                                            None,
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 2],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("cur"),
                                                                                sym("i64"),
                                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("<"), sym("cur"), sym("cost")],
                                                                            [
                                                                                sym("progn"),
                                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0, -1],
                                                                                [sym("call-void"), "rt_sandbox_fuel_err"],
                                                                                [sym("ret")]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("store"),
                                                                            sym("i64"),
                                                                            [sym("i64->ptr"), [sym("+"), sym("tc"), 328]],
                                                                            0,
                                                                            [sym("-"), sym("cur"), sym("cost")]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_alloc_big",
                                                            [[sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("and"),
                                                                    [sym("u<="), sym("nlimbs"), 4],
                                                                    [sym("u>="), sym("nlimbs"), 1],
                                                                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nlimbs"), 2], 31], -8]],
                                                                        [sym("p"), sym("i64"), [sym("hp-get")]],
                                                                        [sym("end"), sym("i64"), [sym("+"), sym("p"), sym("totb")]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("u>="), sym("end"), sym("p")], [sym("u<="), sym("end"), [sym("hl-get")]]],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                                                                            [sym("hp-set"), sym("end")],
                                                                            [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 48]],
                                                                            [sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                                                                            [sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                                                                            [sym("store"), sym("i64"), sym("pp"), 24, 0],
                                                                            [sym("if"), [sym("u>"), sym("nlimbs"), 2], [sym("store"), sym("i64"), sym("pp"), 32, 0]],
                                                                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6]]]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [sym("tailcall"), "rt_w1n_alloc_big_slow", sym("nlimbs"), sym("sign")]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_alloc_big_slow",
                                                            [[sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("if"),
                                                                [sym("or"), [sym("<"), sym("nlimbs"), 0], [sym(">"), sym("nlimbs"), 134217720]],
                                                                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("and"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], [sym(">"), sym("nlimbs"), 4096]],
                                                                [sym("progn"), [sym("call-void"), "rt_w1n_fatal_sb_mem"], [sym("ret"), [None]]]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nlimbs"), 2], 31], -8]],
                                                                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                                                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                                                                ],
                                                                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 48]],
                                                                [sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                                                                [sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("off"), sym("i64"), 24]],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("u<"), sym("off"), sym("totb")],
                                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("off")]], 0, 0],
                                                                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                                                                    ]
                                                                ],
                                                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_alloc_big_raw",
                                                            [[sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("or"),
                                                                    [sym("u<="), sym("nlimbs"), 4],
                                                                    [sym("u>"), sym("nlimbs"), 134217720],
                                                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                                                                ],
                                                                [sym("tailcall"), "rt_alloc_big", sym("nlimbs"), sym("sign")]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nlimbs"), 2], 31], -8]],
                                                                    [sym("p"), sym("i64"), [sym("hp-get")]],
                                                                    [sym("end"), sym("i64"), [sym("+"), sym("p"), sym("totb")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("and"), [sym("u>="), sym("end"), sym("p")], [sym("u<="), sym("end"), [sym("hl-get")]]],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                                                                        [sym("hp-set"), sym("end")],
                                                                        [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 48]],
                                                                        [sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                                                                        [sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                                                                        [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8], 0],
                                                                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6]]]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_alloc_big_raw_slow", sym("totb"), sym("nlimbs"), sym("sign")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_alloc_big_raw_slow",
                                                            [[sym("totb"), sym("i64")], [sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                                                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                                                                ],
                                                                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 48]],
                                                                [sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                                                                [sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                                                                [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8], 0],
                                                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_big_norm",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                                                                [sym("if"), [sym("=="), [sym("and"), sym("w"), 7], 0], [sym("ret"), sym("x")]],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6]],
                                                                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]],
                                                                        [sym("limbs_p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24]]]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym(">"), sym("n"), 0],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("top"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("zext"),
                                                                                        sym("i64"),
                                                                                        [sym("load"), sym("i32"), sym("limbs_p"), [sym("*"), [sym("-"), sym("n"), 1], 4]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), sym("top"), 0],
                                                                                [sym("break")],
                                                                                [sym("set!"), sym("n"), [sym("-"), sym("n"), 1]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("if"), [sym("<="), sym("n"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16, sym("n")],
                                                                    [sym("if"), [sym(">"), sym("n"), 2], [sym("ret"), sym("x")]],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("u"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("limbs_p"), 0]]]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("n"), 2],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("u"),
                                                                                [
                                                                                    sym("or"),
                                                                                    sym("u"),
                                                                                    [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("limbs_p"), 4]], 32]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]]],
                                                                            [
                                                                                sym("if"),
                                                                                [sym(">="), sym("sign"), 0],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("u<="), sym("u"), 1152921504606846975],
                                                                                    [sym("ret"), [sym("i64->val"), [sym("shl"), sym("u"), 3]]],
                                                                                    [sym("ret"), sym("x")]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("u<="), sym("u"), 1152921504606846976],
                                                                                    [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("-"), 0, sym("u")], 3]]],
                                                                                    [sym("ret"), sym("x")]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_to_big",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                                                                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("tg"), 6], [sym("ret"), sym("x")]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), sym("tg"), 0],
                                                                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("v"), sym("i64"), [sym("sar"), sym("w"), 3]],
                                                                        [sym("sign"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0], -1, 1]],
                                                                        [sym("u"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0], [sym("-"), 0, sym("v")], sym("v")]],
                                                                        [sym("hi"), sym("i64"), [sym("shr"), sym("u"), 32]],
                                                                        [sym("nl"), sym("i64"), [sym("if"), [sym("=="), sym("hi"), 0], 1, 2]],
                                                                        [sym("b"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), sym("sign")]],
                                                                        [sym("bo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 6]],
                                                                        [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bo"), 24]]]
                                                                    ],
                                                                    [sym("store"), sym("i32"), sym("lp"), 0, [sym("trunc"), sym("i32"), sym("u")]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("=="), sym("nl"), 2],
                                                                        [sym("store"), sym("i32"), sym("lp"), 4, [sym("trunc"), sym("i32"), sym("hi")]]
                                                                    ],
                                                                    [sym("ret"), sym("b")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_u64_to_val",
                                                            [[sym("x"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("u<="), sym("x"), 1152921504606846975],
                                                                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("x"), 3]]]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("b"), sym("val"), [sym("call"), "rt_alloc_big", 2, 1]],
                                                                    [sym("bo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 6]],
                                                                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bo"), 24]]]
                                                                ],
                                                                [sym("store"), sym("i32"), sym("lp"), 0, [sym("trunc"), sym("i32"), sym("x")]],
                                                                [sym("store"), sym("i32"), sym("lp"), 4, [sym("trunc"), sym("i32"), [sym("shr"), sym("x"), 32]]],
                                                                [sym("ret"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_i64_to_val",
                                                            [[sym("x"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("and"),
                                                                    [sym(">="), sym("x"), -1152921504606846976],
                                                                    [sym("<="), sym("x"), 1152921504606846975]
                                                                ],
                                                                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("x"), 3]]]
                                                            ],
                                                            [sym("if"), [sym(">"), sym("x"), 1152921504606846975], [sym("tailcall"), "rt_u64_to_val", sym("x")]],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("u"), sym("i64"), [sym("-"), 0, sym("x")]],
                                                                    [sym("b"), sym("val"), [sym("call"), "rt_alloc_big", 2, -1]],
                                                                    [sym("bo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 6]],
                                                                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bo"), 24]]]
                                                                ],
                                                                [sym("store"), sym("i32"), sym("lp"), 0, [sym("trunc"), sym("i32"), sym("u")]],
                                                                [sym("store"), sym("i32"), sym("lp"), 4, [sym("trunc"), sym("i32"), [sym("shr"), sym("u"), 32]]],
                                                                [sym("ret"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_val_to_i64",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [sym("tailcall"), "rt_val_to_i64_checked", sym("x"), 0]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_val_to_raw_i64",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [sym("tailcall"), "rt_val_to_i64_checked", sym("x"), 1]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_val_to_i64_overflow",
                                                            [[sym("raw"), sym("i64")]],
                                                            sym("->"),
                                                            None,
                                                            [sym("attrs"), sym("noguard")],
                                                            [sym("if"), [sym("=="), sym("raw"), 0], [sym("tailcall"), "rt_prim_oob"]],
                                                            [sym("tailcall"), "rt_err_i64raw_ovf"]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_val_to_i64_checked",
                                                            [[sym("x"), sym("val")], [sym("raw"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                                                                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("tg"), 0], [sym("ret"), [sym("sar"), sym("w"), 3]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), sym("tg"), 6],
                                                                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0]]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6]],
                                                                        [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("u>"), sym("nl"), 2],
                                                                        [sym("progn"), [sym("call-void"), "rt_val_to_i64_overflow", sym("raw")], [sym("ret"), 0]]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("u"), sym("i64"), 0]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym(">"), sym("nl"), 0],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24]]]],
                                                                                [sym("set!"), sym("u"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 0]]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("=="), sym("nl"), 2],
                                                                                    [
                                                                                        sym("set!"),
                                                                                        sym("u"),
                                                                                        [
                                                                                            sym("or"),
                                                                                            sym("u"),
                                                                                            [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 4]], 32]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]]],
                                                                            [
                                                                                sym("if"),
                                                                                [sym(">="), sym("sign"), 0],
                                                                                [
                                                                                    sym("progn"),
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("u>="), sym("u"), -9223372036854775808],
                                                                                        [sym("progn"), [sym("call-void"), "rt_val_to_i64_overflow", sym("raw")], [sym("ret"), 0]]
                                                                                    ],
                                                                                    [sym("ret"), sym("u")]
                                                                                ],
                                                                                [
                                                                                    sym("progn"),
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("u>"), sym("u"), -9223372036854775808],
                                                                                        [sym("progn"), [sym("call-void"), "rt_val_to_i64_overflow", sym("raw")], [sym("ret"), 0]]
                                                                                    ],
                                                                                    [sym("ret"), [sym("-"), 0, sym("u")]]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_big_cmp_abs",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]]],
                                                                    [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]]],
                                                                    [sym("na"), sym("i64"), [sym("load"), sym("i64"), sym("pa"), 16]],
                                                                    [sym("nb"), sym("i64"), [sym("load"), sym("i64"), sym("pb"), 16]]
                                                                ],
                                                                [sym("if"), [sym("u<"), sym("na"), sym("nb")], [sym("ret"), -1]],
                                                                [sym("if"), [sym("u>"), sym("na"), sym("nb")], [sym("ret"), 1]],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("i"), sym("i64"), sym("na")]],
                                                                    [
                                                                        sym("while"),
                                                                        [sym(">="), sym("i"), 2],
                                                                        [sym("set!"), sym("i"), [sym("-"), sym("i"), 2]],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [sym("va"), sym("i64"), [sym("loadx"), sym("i64"), sym("pa"), sym("i"), 4, 24]],
                                                                                [sym("vb"), sym("i64"), [sym("loadx"), sym("i64"), sym("pb"), sym("i"), 4, 24]]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), sym("va"), sym("vb")],
                                                                                [sym("ret"), [sym("select"), [sym("u<"), sym("va"), sym("vb")], -1, 1]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("=="), sym("i"), 1],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [sym("va"), sym("i32"), [sym("load"), sym("i32"), sym("pa"), 24]],
                                                                                [sym("vb"), sym("i32"), [sym("load"), sym("i32"), sym("pb"), 24]]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), sym("va"), sym("vb")],
                                                                                [sym("ret"), [sym("select"), [sym("u<"), sym("va"), sym("vb")], -1, 1]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("ret"), 0]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_big_add_abs",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("sign"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [
                                                                        sym("na"),
                                                                        sym("i64"),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 16]
                                                                    ],
                                                                    [
                                                                        sym("nb"),
                                                                        sym("i64"),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]], 16]
                                                                    ],
                                                                    [sym("a_long"), sym("b1"), [sym("u>="), sym("na"), sym("nb")]],
                                                                    [sym("n"), sym("i64"), [sym("select"), sym("a_long"), sym("na"), sym("nb")]],
                                                                    [sym("k"), sym("i64"), [sym("select"), sym("a_long"), sym("nb"), sym("na")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                                                    [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), sym("n"), 2]]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [
                                                                            sym("out"),
                                                                            sym("val"),
                                                                            [sym("call"), "rt_w1n_alloc_big_raw", [sym("+"), sym("n"), 1], sym("sign")]
                                                                        ],
                                                                        [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                                                                        [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18]]],
                                                                        [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                                                                        [sym("i"), sym("i64"), 0],
                                                                        [sym("carry"), sym("i64"), 0]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("kp"), sym("i64"), [sym("shr"), sym("k"), 1]], [sym("j"), sym("i64"), 0]],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("u<"), sym("j"), sym("kp")],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("la"), sym("j"), 8, 0]],
                                                                                    [sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8, 0]],
                                                                                    [True, sym("i64"), [sym("+"), [sym("+"), sym("x"), sym("y")], sym("carry")]]
                                                                                ],
                                                                                [sym("storex"), sym("i64"), sym("lo"), sym("j"), 8, 0, True],
                                                                                [
                                                                                    sym("set!"),
                                                                                    sym("carry"),
                                                                                    [
                                                                                        sym("shr"),
                                                                                        [
                                                                                            sym("or"),
                                                                                            [sym("and"), sym("x"), sym("y")],
                                                                                            [sym("and"), [sym("or"), sym("x"), sym("y")], [sym("xor"), True, -1]]
                                                                                        ],
                                                                                        63
                                                                                    ]
                                                                                ],
                                                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                            ]
                                                                        ],
                                                                        [sym("set!"), sym("i"), [sym("shl"), sym("kp"), 1]]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("u<"), sym("i"), sym("k")],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("s"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("+"),
                                                                                        [
                                                                                            sym("+"),
                                                                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("i"), 4, 0]],
                                                                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lb"), sym("i"), 4, 0]]
                                                                                        ],
                                                                                        sym("carry")
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("s")]],
                                                                            [sym("set!"), sym("carry"), [sym("shr"), sym("s"), 32]],
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("rest"), sym("ptr"), [sym("if"), sym("a_long"), sym("la"), sym("lb")]]],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [sym("rp"), sym("ptr"), [sym("ptr+"), sym("rest"), [sym("shl"), sym("i"), 2]]],
                                                                                [sym("op"), sym("ptr"), [sym("ptr+"), sym("lo"), [sym("shl"), sym("i"), 2]]],
                                                                                [sym("rn"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), sym("i")], 1]],
                                                                                [sym("j"), sym("i64"), 0]
                                                                            ],
                                                                            [
                                                                                sym("while"),
                                                                                [sym("u<"), sym("j"), sym("rn")],
                                                                                [
                                                                                    sym("let*"),
                                                                                    [
                                                                                        [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("rp"), sym("j"), 8, 0]],
                                                                                        [True, sym("i64"), [sym("+"), sym("x"), sym("carry")]]
                                                                                    ],
                                                                                    [sym("storex"), sym("i64"), sym("op"), sym("j"), 8, 0, True],
                                                                                    [sym("set!"), sym("carry"), [sym("shr"), [sym("and"), sym("x"), [sym("xor"), True, -1]], 63]],
                                                                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                                ]
                                                                            ],
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), [sym("shl"), sym("rn"), 1]]]
                                                                        ],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("u<"), sym("i"), sym("n")],
                                                                            [
                                                                                sym("let"),
                                                                                [
                                                                                    [
                                                                                        sym("s"),
                                                                                        sym("i64"),
                                                                                        [
                                                                                            sym("+"),
                                                                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("rest"), sym("i"), 4, 0]],
                                                                                            sym("carry")
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("s")]],
                                                                                [sym("set!"), sym("carry"), [sym("shr"), sym("s"), 32]],
                                                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("storex"), sym("i32"), sym("lo"), sym("n"), 4, 0, [sym("trunc"), sym("i32"), sym("carry")]],
                                                                    [sym("tailcall"), "rt_big_norm", sym("out")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_big_sub_abs",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("sign"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [
                                                                        sym("na"),
                                                                        sym("i64"),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 16]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                                                    [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), sym("na"), 1]]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("out"), sym("val"), [sym("call"), "rt_w1n_alloc_big_raw", sym("na"), sym("sign")]],
                                                                        [
                                                                            sym("nb"),
                                                                            sym("i64"),
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]], 16]
                                                                        ],
                                                                        [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                                                                        [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18]]],
                                                                        [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                                                                        [sym("i"), sym("i64"), 0],
                                                                        [sym("borrow"), sym("i64"), 0]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("kp"), sym("i64"), [sym("shr"), sym("nb"), 1]], [sym("j"), sym("i64"), 0]],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("u<"), sym("j"), sym("kp")],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("la"), sym("j"), 8, 0]],
                                                                                    [sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8, 0]],
                                                                                    [True, sym("i64"), [sym("-"), [sym("-"), sym("x"), sym("y")], sym("borrow")]]
                                                                                ],
                                                                                [sym("storex"), sym("i64"), sym("lo"), sym("j"), 8, 0, True],
                                                                                [
                                                                                    sym("set!"),
                                                                                    sym("borrow"),
                                                                                    [
                                                                                        sym("shr"),
                                                                                        [
                                                                                            sym("or"),
                                                                                            [sym("and"), [sym("xor"), sym("x"), -1], sym("y")],
                                                                                            [sym("and"), [sym("xor"), [sym("xor"), sym("x"), sym("y")], -1], True]
                                                                                        ],
                                                                                        63
                                                                                    ]
                                                                                ],
                                                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                            ]
                                                                        ],
                                                                        [sym("set!"), sym("i"), [sym("shl"), sym("kp"), 1]]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("u<"), sym("i"), sym("nb")],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("d"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("-"),
                                                                                        [
                                                                                            sym("-"),
                                                                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("i"), 4, 0]],
                                                                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lb"), sym("i"), 4, 0]]
                                                                                        ],
                                                                                        sym("borrow")
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("d")]],
                                                                            [sym("set!"), sym("borrow"), [sym("shr"), sym("d"), 63]],
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [sym("rp"), sym("ptr"), [sym("ptr+"), sym("la"), [sym("shl"), sym("i"), 2]]],
                                                                            [sym("op"), sym("ptr"), [sym("ptr+"), sym("lo"), [sym("shl"), sym("i"), 2]]],
                                                                            [sym("rn"), sym("i64"), [sym("shr"), [sym("-"), sym("na"), sym("i")], 1]],
                                                                            [sym("j"), sym("i64"), 0]
                                                                        ],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("u<"), sym("j"), sym("rn")],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("rp"), sym("j"), 8, 0]],
                                                                                    [True, sym("i64"), [sym("-"), sym("x"), sym("borrow")]]
                                                                                ],
                                                                                [sym("storex"), sym("i64"), sym("op"), sym("j"), 8, 0, True],
                                                                                [sym("set!"), sym("borrow"), [sym("shr"), [sym("and"), [sym("xor"), sym("x"), -1], True], 63]],
                                                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                            ]
                                                                        ],
                                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), [sym("shl"), sym("rn"), 1]]]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("u<"), sym("i"), sym("na")],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("d"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("-"),
                                                                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("i"), 4, 0]],
                                                                                        sym("borrow")
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("d")]],
                                                                            [sym("set!"), sym("borrow"), [sym("shr"), sym("d"), 63]],
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                        ]
                                                                    ],
                                                                    [sym("tailcall"), "rt_big_norm", sym("out")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_neg",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), sym("w"), 7], 0],
                                                                    [
                                                                        sym("let-mv"),
                                                                        [[sym("d"), sym("i64")], [sym("ov"), sym("b1")]],
                                                                        [sym("sub-ovf"), 0, sym("w")],
                                                                        [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("d")]]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("bx"), sym("val"), [sym("call"), "rt_to_big", sym("x")]],
                                                                        [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bx")], 6]],
                                                                        [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16]],
                                                                        [sym("sg"), sym("i64"), [sym("-"), 0, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8]]],
                                                                        [sym("out"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), sym("sg")]],
                                                                        [
                                                                            sym("lb"),
                                                                            sym("ptr"),
                                                                            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bx")], 6], 24]]
                                                                        ],
                                                                        [
                                                                            sym("lo"),
                                                                            sym("ptr"),
                                                                            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 6], 24]]
                                                                        ],
                                                                        [sym("i"), sym("i64"), 0]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("u<"), sym("i"), sym("nl")],
                                                                        [
                                                                            sym("store"),
                                                                            sym("i32"),
                                                                            sym("lo"),
                                                                            [sym("*"), sym("i"), 4],
                                                                            [sym("load"), sym("i32"), sym("lb"), [sym("*"), sym("i"), 4]]
                                                                        ],
                                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                    ],
                                                                    [sym("tailcall"), "rt_big_norm", sym("out")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_f64_both",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [sym("if"), [sym("!="), [sym("and"), sym("wa"), 7], 5], [sym("ret"), 0]],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("!="),
                                                                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5]], 0], 248],
                                                                        216
                                                                    ],
                                                                    [sym("ret"), 0]
                                                                ],
                                                                [sym("if"), [sym("!="), [sym("and"), sym("wb"), 7], 5], [sym("ret"), 0]],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("!="),
                                                                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5]], 0], 248],
                                                                        216
                                                                    ],
                                                                    [sym("ret"), 0]
                                                                ],
                                                                [sym("ret"), 1]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_add2",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [
                                                                        sym("let-mv"),
                                                                        [[sym("s"), sym("i64")], [sym("ov"), sym("b1")]],
                                                                        [sym("add-ovf"), sym("wa"), sym("wb")],
                                                                        [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("s")]]]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_add_slow", sym("a"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_add_slow",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("and"),
                                                                    [
                                                                        sym("=="),
                                                                        [sym("and"), [sym("or"), [sym("val->i64"), sym("a")], [sym("val->i64"), sym("b")]], 7],
                                                                        0
                                                                    ],
                                                                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                                                                ],
                                                                [
                                                                    sym("tailcall"),
                                                                    "rt_i64_to_val",
                                                                    [
                                                                        sym("+"),
                                                                        [sym("sar"), [sym("val->i64"), sym("a")], 3],
                                                                        [sym("sar"), [sym("val->i64"), sym("b")], 3]
                                                                    ]
                                                                ]
                                                            ],
                                                            [sym("tailcall"), "rt_w1n_add_gen", sym("a"), sym("b")]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_add_gen",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                                                                [sym("tailcall"), "rt_b_f64_add", sym("a"), sym("b")]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                                                                    [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                                                                    [
                                                                        sym("sa"),
                                                                        sym("i64"),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ba")], 6]], 8]
                                                                    ],
                                                                    [
                                                                        sym("sb"),
                                                                        sym("i64"),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6]], 8]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("sa"), sym("sb")],
                                                                    [sym("tailcall"), "rt_big_add_abs", sym("ba"), sym("bb"), sym("sa")]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("<"), [sym("call"), "rt_big_cmp_abs", sym("ba"), sym("bb")], 0],
                                                                    [sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("ba"), sym("sb")],
                                                                    [sym("tailcall"), "rt_big_sub_abs", sym("ba"), sym("bb"), sym("sa")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_sub2",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [
                                                                        sym("let-mv"),
                                                                        [[sym("d"), sym("i64")], [sym("ov"), sym("b1")]],
                                                                        [sym("sub-ovf"), sym("wa"), sym("wb")],
                                                                        [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("d")]]]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_sub_slow", sym("a"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_sub_slow",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("and"),
                                                                    [
                                                                        sym("=="),
                                                                        [sym("and"), [sym("or"), [sym("val->i64"), sym("a")], [sym("val->i64"), sym("b")]], 7],
                                                                        0
                                                                    ],
                                                                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                                                                ],
                                                                [
                                                                    sym("tailcall"),
                                                                    "rt_i64_to_val",
                                                                    [
                                                                        sym("-"),
                                                                        [sym("sar"), [sym("val->i64"), sym("a")], 3],
                                                                        [sym("sar"), [sym("val->i64"), sym("b")], 3]
                                                                    ]
                                                                ]
                                                            ],
                                                            [sym("tailcall"), "rt_w1n_sub_gen", sym("a"), sym("b")]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_sub_gen",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                                                                [sym("tailcall"), "rt_b_f64_sub", sym("a"), sym("b")]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("rhs"), sym("val"), [sym("call"), "rt_neg", sym("b")]],
                                                                        [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                                                                        [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("rhs")]],
                                                                        [
                                                                            sym("sb"),
                                                                            sym("i64"),
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6]], 8]
                                                                        ]
                                                                    ],
                                                                    [sym("tailcall"), "rt_w1n_add_big_signed", sym("ba"), sym("bb"), sym("sb")]
                                                                ]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                                                                    [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                                                                    [
                                                                        sym("bsign"),
                                                                        sym("i64"),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6]], 8]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("tailcall"),
                                                                    "rt_w1n_add_big_signed",
                                                                    sym("ba"),
                                                                    sym("bb"),
                                                                    [
                                                                        sym("select"),
                                                                        [sym("=="), [sym("val->i64"), sym("b")], 0],
                                                                        sym("bsign"),
                                                                        [sym("-"), 0, sym("bsign")]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_add_big_signed",
                                                            [[sym("ba"), sym("val")], [sym("bb"), sym("val")], [sym("sb"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("sa"),
                                                                        sym("i64"),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ba")], 6]], 8]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("sa"), sym("sb")],
                                                                    [sym("tailcall"), "rt_big_add_abs", sym("ba"), sym("bb"), sym("sa")]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("<"), [sym("call"), "rt_big_cmp_abs", sym("ba"), sym("bb")], 0],
                                                                    [sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("ba"), sym("sb")]
                                                                ],
                                                                [sym("tailcall"), "rt_big_sub_abs", sym("ba"), sym("bb"), sym("sa")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_mul2",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [
                                                                        sym("let-mv"),
                                                                        [[sym("p"), sym("i64")], [sym("ov"), sym("b1")]],
                                                                        [sym("mul-ovf"), [sym("sar"), sym("wa"), 3], sym("wb")],
                                                                        [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("p")]]]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_mul_slow", sym("a"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_mul_slow",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                        [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]],
                                                                        [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7]],
                                                                        [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("=="), [sym("or"), sym("ta"), sym("tb")], 0],
                                                                        [sym("tailcall"), "rt_w1n_mul_fix", [sym("sar"), sym("wa"), 3], [sym("sar"), sym("wb"), 3]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("=="), sym("ta"), 6], [sym("=="), sym("tb"), 0]],
                                                                        [sym("tailcall"), "rt_w1n_mul_big_fix", sym("a"), [sym("sar"), sym("wb"), 3]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("=="), sym("ta"), 0], [sym("=="), sym("tb"), 6]],
                                                                        [sym("tailcall"), "rt_w1n_mul_big_fix", sym("b"), [sym("sar"), sym("wa"), 3]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("=="), sym("ta"), 6], [sym("=="), sym("tb"), 6]],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6]], 16]],
                                                                                [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6]], 16]]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [
                                                                                    sym("and"),
                                                                                    [sym("u<="), sym("na"), 4],
                                                                                    [sym("u<="), sym("nb"), 4],
                                                                                    [sym("or"), [sym("u>"), sym("na"), 2], [sym("u>"), sym("nb"), 2]]
                                                                                ],
                                                                                [sym("tailcall"), "rt_w1n_mul_big_small", sym("a"), sym("b"), sym("na"), sym("nb")]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [
                                                                                    sym("and"),
                                                                                    [sym("or"), [sym("u>"), sym("na"), 2], [sym("u>"), sym("nb"), 2]],
                                                                                    [sym("u<="), [sym("+"), sym("na"), sym("nb")], 134217700]
                                                                                ],
                                                                                [sym("tailcall"), "rt_w1n_mul_big64", sym("a"), sym("b")]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [sym("tailcall"), "rt_w1n_mul_gen", sym("a"), sym("b")]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_mul_gen",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                                                                [sym("tailcall"), "rt_b_f64_mul", sym("a"), sym("b")]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                                                                    [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                                                                    [sym("oa0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ba")], 6]],
                                                                    [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bb")], 6]],
                                                                    [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 16]],
                                                                    [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16]],
                                                                    [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 8]],
                                                                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                                                    [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), [sym("*"), sym("na"), sym("nb")], 1]]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [
                                                                            sym("out"),
                                                                            sym("val"),
                                                                            [sym("call"), "rt_alloc_big", [sym("+"), sym("na"), sym("nb")], [sym("*"), sym("sa"), sym("sb")]]
                                                                        ],
                                                                        [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ba")], 6]]],
                                                                        [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6]]],
                                                                        [sym("po"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6]]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("and"),
                                                                            [sym("<="), sym("na"), 2],
                                                                            [sym("<="), sym("nb"), 2],
                                                                            [sym(">="), [sym("+"), sym("na"), sym("nb")], 2]
                                                                        ],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("x"), sym("i64"), [sym("call"), "rt_w1n_big_u64", sym("pa"), sym("na")]],
                                                                                [sym("y"), sym("i64"), [sym("call"), "rt_w1n_big_u64", sym("pb"), sym("nb")]],
                                                                                [sym("lo"), sym("i64"), [sym("*"), sym("x"), sym("y")]]
                                                                            ],
                                                                            [sym("store"), sym("i64"), sym("po"), 24, sym("lo")],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("=="), [sym("+"), sym("na"), sym("nb")], 4],
                                                                                [sym("store"), sym("i64"), sym("po"), 32, [sym("umulh"), sym("x"), sym("y")]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("=="), [sym("+"), sym("na"), sym("nb")], 3],
                                                                                    [
                                                                                        sym("store"),
                                                                                        sym("i32"),
                                                                                        sym("po"),
                                                                                        32,
                                                                                        [sym("trunc"), sym("i32"), [sym("umulh"), sym("x"), sym("y")]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [sym("tailcall"), "rt_big_norm", sym("out")]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("i"), sym("i64"), 0]],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("u<"), sym("i"), sym("na")],
                                                                            [
                                                                                sym("let"),
                                                                                [
                                                                                    [
                                                                                        sym("ai"),
                                                                                        sym("i64"),
                                                                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("pa"), sym("i"), 4, 24]]
                                                                                    ],
                                                                                    [sym("loi"), sym("ptr"), [sym("ptr+"), sym("po"), [sym("+"), [sym("shl"), sym("i"), 2], 24]]],
                                                                                    [sym("j"), sym("i64"), 0],
                                                                                    [sym("carry"), sym("i64"), 0]
                                                                                ],
                                                                                [
                                                                                    sym("while"),
                                                                                    [sym("u<"), sym("j"), sym("nb")],
                                                                                    [
                                                                                        sym("let*"),
                                                                                        [
                                                                                            [
                                                                                                sym("bj"),
                                                                                                sym("i64"),
                                                                                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("pb"), sym("j"), 4, 24]]
                                                                                            ],
                                                                                            [
                                                                                                sym("cur"),
                                                                                                sym("i64"),
                                                                                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("loi"), sym("j"), 4, 0]]
                                                                                            ],
                                                                                            [
                                                                                                sym("prod"),
                                                                                                sym("i64"),
                                                                                                [sym("+"), [sym("+"), [sym("*"), sym("ai"), sym("bj")], sym("cur")], sym("carry")]
                                                                                            ]
                                                                                        ],
                                                                                        [sym("storex"), sym("i32"), sym("loi"), sym("j"), 4, 0, [sym("trunc"), sym("i32"), sym("prod")]],
                                                                                        [sym("set!"), sym("carry"), [sym("shr"), sym("prod"), 32]],
                                                                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                                    ]
                                                                                ],
                                                                                [sym("storex"), sym("i32"), sym("loi"), sym("j"), 4, 0, [sym("trunc"), sym("i32"), sym("carry")]]
                                                                            ],
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                        ]
                                                                    ],
                                                                    [sym("tailcall"), "rt_big_norm", sym("out")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_mul_fix",
                                                            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("sign"), sym("i64"), [sym("select"), [sym("<"), [sym("xor"), sym("x"), sym("y")], 0], -1, 1]],
                                                                    [sym("ux"), sym("i64"), [sym("select"), [sym("<"), sym("x"), 0], [sym("-"), 0, sym("x")], sym("x")]],
                                                                    [sym("uy"), sym("i64"), [sym("select"), [sym("<"), sym("y"), 0], [sym("-"), 0, sym("y")], sym("y")]],
                                                                    [sym("lo"), sym("i64"), [sym("*"), sym("ux"), sym("uy")]],
                                                                    [sym("hi"), sym("i64"), [sym("umulh"), sym("ux"), sym("uy")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("hi"), 0],
                                                                    [sym("tailcall"), "rt_w1n_signed_u64", sym("lo"), sym("sign")]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("nl"), sym("i64"), [sym("select"), [sym("u<"), sym("hi"), 4294967296], 3, 4]],
                                                                        [sym("out"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), sym("sign")]],
                                                                        [sym("po"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6]]]
                                                                    ],
                                                                    [sym("store"), sym("i64"), sym("po"), 24, sym("lo")],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("=="), sym("nl"), 3],
                                                                        [sym("store"), sym("i32"), sym("po"), 32, [sym("trunc"), sym("i32"), sym("hi")]],
                                                                        [sym("store"), sym("i64"), sym("po"), 32, sym("hi")]
                                                                    ],
                                                                    [sym("ret"), sym("out")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_mul_big_fix",
                                                            [[sym("a"), sym("val")], [sym("y"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("if"), [sym("=="), sym("y"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]]],
                                                                    [sym("na"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 16]],
                                                                    [sym("sa"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8]],
                                                                    [sym("u"), sym("i64"), [sym("select"), [sym("<"), sym("y"), 0], [sym("-"), 0, sym("y")], sym("y")]],
                                                                    [sym("np"), sym("i64"), [sym("shr"), sym("na"), 1]],
                                                                    [
                                                                        sym("out"),
                                                                        sym("val"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_w1n_alloc_big_raw",
                                                                            [sym("+"), sym("na"), 3],
                                                                            [sym("select"), [sym("<"), sym("y"), 0], [sym("-"), 0, sym("sa")], sym("sa")]
                                                                        ]
                                                                    ],
                                                                    [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                                                                    [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                                                                    [sym("j"), sym("i64"), 0],
                                                                    [sym("carry"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("u<"), sym("j"), sym("np")],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("la"), sym("j"), 8, 0]],
                                                                            [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("u")]],
                                                                            [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("u")]],
                                                                            [True, sym("i64"), [sym("+"), sym("pl"), sym("carry")]]
                                                                        ],
                                                                        [sym("storex"), sym("i64"), sym("lo"), sym("j"), 8, 0, True],
                                                                        [
                                                                            sym("set!"),
                                                                            sym("carry"),
                                                                            [sym("+"), sym("ph"), [sym("select"), [sym("u<"), True, sym("pl")], 1, 0]]
                                                                        ],
                                                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), sym("na"), 1], 0],
                                                                    [
                                                                        sym("progn"),
                                                                        [sym("storex"), sym("i64"), sym("lo"), sym("np"), 8, 0, sym("carry")],
                                                                        [
                                                                            sym("storex"),
                                                                            sym("i32"),
                                                                            sym("lo"),
                                                                            [sym("+"), sym("na"), 2],
                                                                            4,
                                                                            0,
                                                                            [sym("trunc"), sym("i32"), 0]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [
                                                                                sym("x"),
                                                                                sym("i64"),
                                                                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), [sym("-"), sym("na"), 1], 4, 0]]
                                                                            ],
                                                                            [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("u")]],
                                                                            [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("u")]],
                                                                            [True, sym("i64"), [sym("+"), sym("pl"), sym("carry")]]
                                                                        ],
                                                                        [sym("storex"), sym("i64"), sym("lo"), sym("np"), 8, 0, True],
                                                                        [
                                                                            sym("storex"),
                                                                            sym("i64"),
                                                                            sym("lo"),
                                                                            [sym("+"), sym("na"), 1],
                                                                            4,
                                                                            0,
                                                                            [sym("+"), sym("ph"), [sym("select"), [sym("u<"), True, sym("pl")], 1, 0]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_big_norm", sym("out")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_mul_big_small",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("na"), sym("i64")], [sym("nb"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("nw"), sym("i64"), [sym("shr"), [sym("+"), [sym("+"), sym("na"), sym("nb")], 1], 1]],
                                                                    [
                                                                        sym("out"),
                                                                        sym("val"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_w1n_alloc_big_raw",
                                                                            [sym("shl"), sym("nw"), 1],
                                                                            [
                                                                                sym("*"),
                                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 8],
                                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]], 8]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                                                                    [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18]]],
                                                                    [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                                                                    [sym("x0"), sym("i64"), 0],
                                                                    [sym("x1"), sym("i64"), 0],
                                                                    [sym("y0"), sym("i64"), 0],
                                                                    [sym("y1"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("na"), 1],
                                                                    [sym("set!"), sym("x0"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la"), 0]]],
                                                                    [sym("set!"), sym("x0"), [sym("load"), sym("i64"), sym("la"), 0]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("na"), 3],
                                                                    [sym("set!"), sym("x1"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la"), 8]]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("na"), 4],
                                                                    [sym("set!"), sym("x1"), [sym("load"), sym("i64"), sym("la"), 8]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("nb"), 1],
                                                                    [sym("set!"), sym("y0"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb"), 0]]],
                                                                    [sym("set!"), sym("y0"), [sym("load"), sym("i64"), sym("lb"), 0]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("nb"), 3],
                                                                    [sym("set!"), sym("y1"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb"), 8]]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("nb"), 4],
                                                                    [sym("set!"), sym("y1"), [sym("load"), sym("i64"), sym("lb"), 8]]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("p00l"), sym("i64"), [sym("*"), sym("x0"), sym("y0")]],
                                                                        [sym("p00h"), sym("i64"), [sym("umulh"), sym("x0"), sym("y0")]],
                                                                        [sym("p01l"), sym("i64"), [sym("*"), sym("x0"), sym("y1")]],
                                                                        [sym("p01h"), sym("i64"), [sym("umulh"), sym("x0"), sym("y1")]],
                                                                        [sym("p10l"), sym("i64"), [sym("*"), sym("x1"), sym("y0")]],
                                                                        [sym("p10h"), sym("i64"), [sym("umulh"), sym("x1"), sym("y0")]],
                                                                        [sym("p11l"), sym("i64"), [sym("*"), sym("x1"), sym("y1")]],
                                                                        [sym("p11h"), sym("i64"), [sym("umulh"), sym("x1"), sym("y1")]],
                                                                        [sym("t1"), sym("i64"), [sym("+"), sym("p00h"), sym("p01l")]],
                                                                        [sym("r1"), sym("i64"), [sym("+"), sym("t1"), sym("p10l")]],
                                                                        [
                                                                            sym("c1"),
                                                                            sym("i64"),
                                                                            [
                                                                                sym("+"),
                                                                                [sym("select"), [sym("u<"), sym("t1"), sym("p00h")], 1, 0],
                                                                                [sym("select"), [sym("u<"), sym("r1"), sym("t1")], 1, 0]
                                                                            ]
                                                                        ],
                                                                        [sym("t2"), sym("i64"), [sym("+"), sym("p01h"), sym("p10h")]],
                                                                        [sym("t3"), sym("i64"), [sym("+"), sym("t2"), sym("c1")]],
                                                                        [sym("r2"), sym("i64"), [sym("+"), sym("t3"), sym("p11l")]],
                                                                        [
                                                                            sym("r3"),
                                                                            sym("i64"),
                                                                            [
                                                                                sym("+"),
                                                                                sym("p11h"),
                                                                                [
                                                                                    sym("+"),
                                                                                    [sym("select"), [sym("u<"), sym("t2"), sym("p01h")], 1, 0],
                                                                                    [
                                                                                        sym("+"),
                                                                                        [sym("select"), [sym("u<"), sym("t3"), sym("t2")], 1, 0],
                                                                                        [sym("select"), [sym("u<"), sym("r2"), sym("t3")], 1, 0]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("store"), sym("i64"), sym("lo"), 0, sym("p00l")],
                                                                    [sym("store"), sym("i64"), sym("lo"), 8, sym("r1")],
                                                                    [sym("if"), [sym("u>"), sym("nw"), 2], [sym("store"), sym("i64"), sym("lo"), 16, sym("r2")]],
                                                                    [sym("if"), [sym("u>"), sym("nw"), 3], [sym("store"), sym("i64"), sym("lo"), 24, sym("r3")]],
                                                                    [sym("tailcall"), "rt_big_norm", sym("out")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_mul_big64",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]]],
                                                                    [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]]],
                                                                    [sym("na"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 16]],
                                                                    [sym("nb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 16]],
                                                                    [sym("pa_n"), sym("i64"), [sym("shr"), [sym("+"), sym("na"), 1], 1]],
                                                                    [sym("pb_n"), sym("i64"), [sym("shr"), [sym("+"), sym("nb"), 1], 1]],
                                                                    [sym("bf"), sym("i64"), [sym("shr"), sym("nb"), 1]],
                                                                    [
                                                                        sym("out"),
                                                                        sym("val"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_alloc_big",
                                                                            [sym("shl"), [sym("+"), sym("pa_n"), sym("pb_n")], 1],
                                                                            [sym("*"), [sym("load"), sym("i64"), sym("oa"), 8], [sym("load"), sym("i64"), sym("ob"), 8]]
                                                                        ]
                                                                    ],
                                                                    [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                                                                    [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18]]],
                                                                    [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                                                                    [sym("i"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("u<"), sym("i"), sym("pa_n")],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [
                                                                                sym("x"),
                                                                                sym("i64"),
                                                                                [
                                                                                    sym("select"),
                                                                                    [
                                                                                        sym("and"),
                                                                                        [sym("=="), [sym("+"), sym("i"), 1], sym("pa_n")],
                                                                                        [sym("!="), [sym("and"), sym("na"), 1], 0]
                                                                                    ],
                                                                                    [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), [sym("-"), sym("na"), 1], 4, 0]],
                                                                                    [sym("loadx"), sym("i64"), sym("la"), sym("i"), 8, 0]
                                                                                ]
                                                                            ],
                                                                            [sym("row"), sym("ptr"), [sym("ptr+"), sym("lo"), [sym("shl"), sym("i"), 3]]],
                                                                            [sym("j"), sym("i64"), 0],
                                                                            [sym("carry"), sym("i64"), 0]
                                                                        ],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("u<"), sym("j"), sym("bf")],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8, 0]],
                                                                                    [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("y")]],
                                                                                    [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("y")]],
                                                                                    [
                                                                                        sym("s1"),
                                                                                        sym("i64"),
                                                                                        [sym("+"), sym("pl"), [sym("loadx"), sym("i64"), sym("row"), sym("j"), 8, 0]]
                                                                                    ],
                                                                                    [sym("s2"), sym("i64"), [sym("+"), sym("s1"), sym("carry")]]
                                                                                ],
                                                                                [sym("storex"), sym("i64"), sym("row"), sym("j"), 8, 0, sym("s2")],
                                                                                [
                                                                                    sym("set!"),
                                                                                    sym("carry"),
                                                                                    [
                                                                                        sym("+"),
                                                                                        sym("ph"),
                                                                                        [
                                                                                            sym("+"),
                                                                                            [sym("select"), [sym("u<"), sym("s1"), sym("pl")], 1, 0],
                                                                                            [sym("select"), [sym("u<"), sym("s2"), sym("s1")], 1, 0]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("!="), [sym("and"), sym("nb"), 1], 0],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [
                                                                                        sym("y"),
                                                                                        sym("i64"),
                                                                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lb"), [sym("-"), sym("nb"), 1], 4, 0]]
                                                                                    ],
                                                                                    [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("y")]],
                                                                                    [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("y")]],
                                                                                    [
                                                                                        sym("s1"),
                                                                                        sym("i64"),
                                                                                        [sym("+"), sym("pl"), [sym("loadx"), sym("i64"), sym("row"), sym("j"), 8, 0]]
                                                                                    ],
                                                                                    [sym("s2"), sym("i64"), [sym("+"), sym("s1"), sym("carry")]]
                                                                                ],
                                                                                [sym("storex"), sym("i64"), sym("row"), sym("j"), 8, 0, sym("s2")],
                                                                                [
                                                                                    sym("set!"),
                                                                                    sym("carry"),
                                                                                    [
                                                                                        sym("+"),
                                                                                        sym("ph"),
                                                                                        [
                                                                                            sym("+"),
                                                                                            [sym("select"), [sym("u<"), sym("s1"), sym("pl")], 1, 0],
                                                                                            [sym("select"), [sym("u<"), sym("s2"), sym("s1")], 1, 0]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                            ]
                                                                        ],
                                                                        [sym("storex"), sym("i64"), sym("row"), sym("j"), 8, 0, sym("carry")],
                                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_big_norm", sym("out")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_big_u64",
                                                            [[sym("p"), sym("ptr")], [sym("n"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [sym("if"), [sym("=="), sym("n"), 2], [sym("ret"), [sym("load"), sym("i64"), sym("p"), 24]]],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("n"), 1],
                                                                [sym("ret"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 24]]]
                                                            ],
                                                            [sym("ret"), 0]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_signed_u64",
                                                            [[sym("u"), sym("i64")], [sym("sign"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [sym("if"), [sym(">="), sym("sign"), 0], [sym("tailcall"), "rt_u64_to_val", sym("u")]],
                                                            [
                                                                sym("if"),
                                                                [sym("u<="), sym("u"), 1152921504606846976],
                                                                [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("-"), 0, sym("u")], 3]]]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [[sym("out"), sym("val"), [sym("call"), "rt_alloc_big", 2, -1]]],
                                                                [
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6]],
                                                                    24,
                                                                    sym("u")
                                                                ],
                                                                [sym("ret"), sym("out")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_divmod_big",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("is_mod"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("and"),
                                                                    [sym("=="), sym("is_mod"), 0],
                                                                    [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1]
                                                                ],
                                                                [sym("tailcall"), "rt_b_f64_div", sym("a"), sym("b")]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("val->i64"), sym("b")], 0],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("ta"), sym("i64"), [sym("and"), [sym("val->i64"), sym("a")], 7]]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("!="), sym("ta"), 0], [sym("!="), sym("ta"), 6]],
                                                                        [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                                                                    ],
                                                                    [sym("call-void"), "rt_div_zero"],
                                                                    [sym("ret"), [None]]
                                                                ]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                                                                    [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                                                                    [sym("oa0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ba")], 6]],
                                                                    [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bb")], 6]],
                                                                    [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 8]],
                                                                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8]],
                                                                    [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 16]],
                                                                    [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16]]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym(">"), sym("na"), 1],
                                                                        [
                                                                            sym("=="),
                                                                            [
                                                                                sym("zext"),
                                                                                sym("i64"),
                                                                                [
                                                                                    sym("load"),
                                                                                    sym("i32"),
                                                                                    [sym("i64->ptr"), [sym("+"), sym("oa0"), 24]],
                                                                                    [sym("*"), [sym("-"), sym("na"), 1], 4]
                                                                                ]
                                                                            ],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    [sym("set!"), sym("na"), [sym("-"), sym("na"), 1]]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym(">"), sym("nb"), 1],
                                                                        [
                                                                            sym("=="),
                                                                            [
                                                                                sym("zext"),
                                                                                sym("i64"),
                                                                                [
                                                                                    sym("load"),
                                                                                    sym("i32"),
                                                                                    [sym("i64->ptr"), [sym("+"), sym("ob0"), 24]],
                                                                                    [sym("*"), [sym("-"), sym("nb"), 1], 4]
                                                                                ]
                                                                            ],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    [sym("set!"), sym("nb"), [sym("-"), sym("nb"), 1]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("or"),
                                                                        [sym("<="), sym("nb"), 0],
                                                                        [
                                                                            sym("and"),
                                                                            [sym("=="), sym("nb"), 1],
                                                                            [
                                                                                sym("=="),
                                                                                [
                                                                                    sym("zext"),
                                                                                    sym("i64"),
                                                                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ob0"), 24]], 0]
                                                                                ],
                                                                                0
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("progn"), [sym("call-void"), "rt_div_zero"], [sym("ret"), [None]]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("<="), sym("na"), 2],
                                                                        [sym("<="), sym("nb"), 2],
                                                                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("ua"), sym("i64"), [sym("call"), "rt_w1n_big_u64", [sym("i64->ptr"), sym("oa0")], sym("na")]],
                                                                            [sym("ub"), sym("i64"), [sym("call"), "rt_w1n_big_u64", [sym("i64->ptr"), sym("ob0")], sym("nb")]],
                                                                            [sym("q"), sym("i64"), [sym("udiv"), sym("ua"), sym("ub")]],
                                                                            [sym("r"), sym("i64"), [sym("-"), sym("ua"), [sym("*"), sym("q"), sym("ub")]]]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("is_mod"), 0],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("=="), sym("sa"), sym("sb")],
                                                                                [sym("tailcall"), "rt_u64_to_val", sym("q")],
                                                                                [
                                                                                    sym("tailcall"),
                                                                                    "rt_w1n_signed_u64",
                                                                                    [sym("+"), sym("q"), [sym("select"), [sym("!="), sym("r"), 0], 1, 0]],
                                                                                    -1
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("and"), [sym("!="), sym("r"), 0], [sym("!="), sym("sa"), sym("sb")]],
                                                                            [sym("set!"), sym("r"), [sym("-"), sym("ub"), sym("r")]]
                                                                        ],
                                                                        [sym("tailcall"), "rt_w1n_signed_u64", sym("r"), sym("sb")]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                                                    [
                                                                        sym("call-void"),
                                                                        "rt_w1n_sb_charge",
                                                                        [
                                                                            sym("if"),
                                                                            [sym("or"), [sym("=="), sym("nb"), 1], [sym("u<"), sym("na"), sym("nb")]],
                                                                            [sym("+"), sym("na"), 1],
                                                                            [
                                                                                sym("+"),
                                                                                [sym("*"), [sym("-"), [sym("+"), sym("na"), 1], sym("nb")], sym("nb")],
                                                                                [sym("+"), sym("na"), 1]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [
                                                                            sym("q_big"),
                                                                            sym("val"),
                                                                            [
                                                                                sym("if"),
                                                                                [sym("=="), sym("is_mod"), 0],
                                                                                [sym("call"), "rt_alloc_big", sym("na"), 1],
                                                                                [sym("i64->val"), 0]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("r_big"),
                                                                            sym("val"),
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), sym("is_mod"), 0],
                                                                                [sym("call"), "rt_alloc_big", [sym("+"), sym("nb"), 1], 1],
                                                                                [sym("i64->val"), 0]
                                                                            ]
                                                                        ],
                                                                        [sym("rem_nz"), sym("i64"), 0]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [
                                                                                sym("la"),
                                                                                sym("ptr"),
                                                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ba")], 6], 24]]
                                                                            ],
                                                                            [
                                                                                sym("lb"),
                                                                                sym("ptr"),
                                                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bb")], 6], 24]]
                                                                            ],
                                                                            [
                                                                                sym("lq"),
                                                                                sym("ptr"),
                                                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("q_big")], 6], 24]]
                                                                            ],
                                                                            [
                                                                                sym("lr"),
                                                                                sym("ptr"),
                                                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("r_big")], 6], 24]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("nb"), 1],
                                                                            [
                                                                                sym("let"),
                                                                                [
                                                                                    [sym("d0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb"), 0]]],
                                                                                    [sym("rem"), sym("i64"), 0],
                                                                                    [sym("k"), sym("i64"), sym("na")]
                                                                                ],
                                                                                [
                                                                                    sym("while"),
                                                                                    [sym(">"), sym("k"), 0],
                                                                                    [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]],
                                                                                    [
                                                                                        sym("let*"),
                                                                                        [
                                                                                            [
                                                                                                sym("cur"),
                                                                                                sym("i64"),
                                                                                                [
                                                                                                    sym("or"),
                                                                                                    [sym("shl"), sym("rem"), 32],
                                                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la"), [sym("*"), sym("k"), 4]]]
                                                                                                ]
                                                                                            ],
                                                                                            [sym("qdigit"), sym("i64"), [sym("udiv"), sym("cur"), sym("d0")]]
                                                                                        ],
                                                                                        [sym("set!"), sym("rem"), [sym("-"), sym("cur"), [sym("*"), sym("qdigit"), sym("d0")]]],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym("=="), sym("is_mod"), 0],
                                                                                            [
                                                                                                sym("store"),
                                                                                                sym("i32"),
                                                                                                sym("lq"),
                                                                                                [sym("*"), sym("k"), 4],
                                                                                                [sym("trunc"), sym("i32"), sym("qdigit")]
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [sym("if"), [sym("!="), sym("rem"), 0], [sym("set!"), sym("rem_nz"), 1]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("!="), sym("is_mod"), 0],
                                                                                    [sym("store"), sym("i32"), sym("lr"), 0, [sym("trunc"), sym("i32"), sym("rem")]]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("u<"), sym("na"), sym("nb")],
                                                                                [
                                                                                    sym("let"),
                                                                                    [[sym("ci"), sym("i64"), 0]],
                                                                                    [
                                                                                        sym("while"),
                                                                                        [sym("u<"), sym("ci"), sym("na")],
                                                                                        [
                                                                                            sym("let"),
                                                                                            [[sym("w"), sym("i32"), [sym("load"), sym("i32"), sym("la"), [sym("*"), sym("ci"), 4]]]],
                                                                                            [sym("if"), [sym("!="), [sym("zext"), sym("i64"), sym("w")], 0], [sym("set!"), sym("rem_nz"), 1]],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym("!="), sym("is_mod"), 0],
                                                                                                [sym("store"), sym("i32"), sym("lr"), [sym("*"), sym("ci"), 4], sym("w")]
                                                                                            ]
                                                                                        ],
                                                                                        [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("let"),
                                                                                    [
                                                                                        [sym("u_buf"), sym("val"), [None]],
                                                                                        [sym("v_buf"), sym("val"), [None]],
                                                                                        [sym("lu_i"), sym("i64"), 0],
                                                                                        [sym("lv_i"), sym("i64"), 0]
                                                                                    ],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("<="), sym("na"), 31],
                                                                                        [
                                                                                            sym("progn"),
                                                                                            [sym("set!"), sym("lu_i"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                                                                                            [sym("set!"), sym("lv_i"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                                                                                        ],
                                                                                        [
                                                                                            sym("progn"),
                                                                                            [
                                                                                                sym("set!"),
                                                                                                sym("u_buf"),
                                                                                                [sym("call"), "rt_str_alloc", [sym("shl"), [sym("+"), sym("na"), 1], 2]]
                                                                                            ],
                                                                                            [sym("set!"), sym("v_buf"), [sym("call"), "rt_str_alloc", [sym("shl"), sym("nb"), 2]]],
                                                                                            [sym("set!"), sym("lu_i"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u_buf")], 2], 16]],
                                                                                            [sym("set!"), sym("lv_i"), [sym("+"), [sym("-"), [sym("val->i64"), sym("v_buf")], 2], 16]]
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("let*"),
                                                                                        [
                                                                                            [
                                                                                                sym("la2"),
                                                                                                sym("ptr"),
                                                                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ba")], 6], 24]]
                                                                                            ],
                                                                                            [
                                                                                                sym("lb2"),
                                                                                                sym("ptr"),
                                                                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bb")], 6], 24]]
                                                                                            ],
                                                                                            [
                                                                                                sym("lq2"),
                                                                                                sym("ptr"),
                                                                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("q_big")], 6], 24]]
                                                                                            ],
                                                                                            [
                                                                                                sym("lr2"),
                                                                                                sym("ptr"),
                                                                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("r_big")], 6], 24]]
                                                                                            ],
                                                                                            [sym("lu"), sym("ptr"), [sym("i64->ptr"), sym("lu_i")]],
                                                                                            [sym("lv"), sym("ptr"), [sym("i64->ptr"), sym("lv_i")]],
                                                                                            [
                                                                                                sym("top_b"),
                                                                                                sym("i64"),
                                                                                                [
                                                                                                    sym("zext"),
                                                                                                    sym("i64"),
                                                                                                    [sym("load"), sym("i32"), sym("lb2"), [sym("*"), [sym("-"), sym("nb"), 1], 4]]
                                                                                                ]
                                                                                            ],
                                                                                            [sym("s"), sym("i64"), [sym("-"), [sym("clz"), sym("top_b")], 32]]
                                                                                        ],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym("=="), sym("s"), 0],
                                                                                            [
                                                                                                sym("let"),
                                                                                                [[sym("ki"), sym("i64"), 0]],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [sym("u<"), sym("ki"), sym("nb")],
                                                                                                    [
                                                                                                        sym("store"),
                                                                                                        sym("i32"),
                                                                                                        sym("lv"),
                                                                                                        [sym("*"), sym("ki"), 4],
                                                                                                        [sym("load"), sym("i32"), sym("lb2"), [sym("*"), sym("ki"), 4]]
                                                                                                    ],
                                                                                                    [sym("set!"), sym("ki"), [sym("+"), sym("ki"), 1]]
                                                                                                ],
                                                                                                [sym("set!"), sym("ki"), 0],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [sym("u<"), sym("ki"), sym("na")],
                                                                                                    [
                                                                                                        sym("store"),
                                                                                                        sym("i32"),
                                                                                                        sym("lu"),
                                                                                                        [sym("*"), sym("ki"), 4],
                                                                                                        [sym("load"), sym("i32"), sym("la2"), [sym("*"), sym("ki"), 4]]
                                                                                                    ],
                                                                                                    [sym("set!"), sym("ki"), [sym("+"), sym("ki"), 1]]
                                                                                                ],
                                                                                                [sym("store"), sym("i32"), sym("lu"), [sym("*"), sym("na"), 4], [sym("trunc"), sym("i32"), 0]]
                                                                                            ],
                                                                                            [
                                                                                                sym("let"),
                                                                                                [
                                                                                                    [sym("rs"), sym("i64"), [sym("-"), 32, sym("s")]],
                                                                                                    [sym("carry"), sym("i64"), 0],
                                                                                                    [sym("ki"), sym("i64"), 0]
                                                                                                ],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [sym("u<"), sym("ki"), sym("nb")],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [
                                                                                                            [
                                                                                                                sym("w"),
                                                                                                                sym("i64"),
                                                                                                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb2"), [sym("*"), sym("ki"), 4]]]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("store"),
                                                                                                            sym("i32"),
                                                                                                            sym("lv"),
                                                                                                            [sym("*"), sym("ki"), 4],
                                                                                                            [sym("trunc"), sym("i32"), [sym("or"), [sym("shl"), sym("w"), sym("s")], sym("carry")]]
                                                                                                        ],
                                                                                                        [sym("set!"), sym("carry"), [sym("shr"), sym("w"), sym("rs")]],
                                                                                                        [sym("set!"), sym("ki"), [sym("+"), sym("ki"), 1]]
                                                                                                    ]
                                                                                                ],
                                                                                                [sym("set!"), sym("carry"), 0],
                                                                                                [sym("set!"), sym("ki"), 0],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [sym("u<"), sym("ki"), sym("na")],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [
                                                                                                            [
                                                                                                                sym("w"),
                                                                                                                sym("i64"),
                                                                                                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la2"), [sym("*"), sym("ki"), 4]]]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("store"),
                                                                                                            sym("i32"),
                                                                                                            sym("lu"),
                                                                                                            [sym("*"), sym("ki"), 4],
                                                                                                            [sym("trunc"), sym("i32"), [sym("or"), [sym("shl"), sym("w"), sym("s")], sym("carry")]]
                                                                                                        ],
                                                                                                        [sym("set!"), sym("carry"), [sym("shr"), sym("w"), sym("rs")]],
                                                                                                        [sym("set!"), sym("ki"), [sym("+"), sym("ki"), 1]]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("store"),
                                                                                                    sym("i32"),
                                                                                                    sym("lu"),
                                                                                                    [sym("*"), sym("na"), 4],
                                                                                                    [sym("trunc"), sym("i32"), sym("carry")]
                                                                                                ]
                                                                                            ]
                                                                                        ],
                                                                                        [
                                                                                            sym("let"),
                                                                                            [
                                                                                                [
                                                                                                    sym("vn1"),
                                                                                                    sym("i64"),
                                                                                                    [
                                                                                                        sym("zext"),
                                                                                                        sym("i64"),
                                                                                                        [sym("load"), sym("i32"), sym("lv"), [sym("*"), [sym("-"), sym("nb"), 1], 4]]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("vn2"),
                                                                                                    sym("i64"),
                                                                                                    [
                                                                                                        sym("zext"),
                                                                                                        sym("i64"),
                                                                                                        [sym("load"), sym("i32"), sym("lv"), [sym("*"), [sym("-"), sym("nb"), 2], 4]]
                                                                                                    ]
                                                                                                ],
                                                                                                [sym("j"), sym("i64"), [sym("-"), sym("na"), sym("nb")]]
                                                                                            ],
                                                                                            [
                                                                                                sym("while"),
                                                                                                [sym(">="), sym("j"), 0],
                                                                                                [
                                                                                                    sym("let*"),
                                                                                                    [
                                                                                                        [sym("luj"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("lu_i"), [sym("shl"), sym("j"), 2]]]],
                                                                                                        [
                                                                                                            sym("u2"),
                                                                                                            sym("i64"),
                                                                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("nb"), 4]]]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("u1"),
                                                                                                            sym("i64"),
                                                                                                            [
                                                                                                                sym("zext"),
                                                                                                                sym("i64"),
                                                                                                                [sym("load"), sym("i32"), sym("luj"), [sym("*"), [sym("-"), sym("nb"), 1], 4]]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("u0"),
                                                                                                            sym("i64"),
                                                                                                            [
                                                                                                                sym("zext"),
                                                                                                                sym("i64"),
                                                                                                                [sym("load"), sym("i32"), sym("luj"), [sym("*"), [sym("-"), sym("nb"), 2], 4]]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [sym("num"), sym("i64"), [sym("or"), [sym("shl"), sym("u2"), 32], sym("u1")]],
                                                                                                        [sym("qhat"), sym("i64"), [sym("udiv"), sym("num"), sym("vn1")]],
                                                                                                        [sym("rhat"), sym("i64"), [sym("-"), sym("num"), [sym("*"), sym("qhat"), sym("vn1")]]]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("if"),
                                                                                                        [sym("u>="), sym("qhat"), 4294967296],
                                                                                                        [
                                                                                                            sym("progn"),
                                                                                                            [sym("set!"), sym("qhat"), 4294967295],
                                                                                                            [sym("set!"), sym("rhat"), [sym("-"), sym("num"), [sym("*"), sym("qhat"), sym("vn1")]]]
                                                                                                        ]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("while"),
                                                                                                        [
                                                                                                            sym("and"),
                                                                                                            [sym("u<"), sym("rhat"), 4294967296],
                                                                                                            [
                                                                                                                sym("u>"),
                                                                                                                [sym("*"), sym("qhat"), sym("vn2")],
                                                                                                                [sym("or"), [sym("shl"), sym("rhat"), 32], sym("u0")]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [sym("set!"), sym("qhat"), [sym("-"), sym("qhat"), 1]],
                                                                                                        [sym("set!"), sym("rhat"), [sym("+"), sym("rhat"), sym("vn1")]]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [[sym("mcarry"), sym("i64"), 0], [sym("sborrow"), sym("i64"), 0], [sym("mi"), sym("i64"), 0]],
                                                                                                        [
                                                                                                            sym("let"),
                                                                                                            [[sym("pn"), sym("i64"), [sym("shr"), sym("nb"), 1]], [sym("pj"), sym("i64"), 0]],
                                                                                                            [
                                                                                                                sym("while"),
                                                                                                                [sym("u<"), sym("pj"), sym("pn")],
                                                                                                                [
                                                                                                                    sym("let*"),
                                                                                                                    [
                                                                                                                        [sym("vw"), sym("i64"), [sym("loadx"), sym("i64"), sym("lv"), sym("pj"), 8, 0]],
                                                                                                                        [sym("pl"), sym("i64"), [sym("*"), sym("qhat"), sym("vw")]],
                                                                                                                        [sym("ph"), sym("i64"), [sym("umulh"), sym("qhat"), sym("vw")]],
                                                                                                                        [sym("plo"), sym("i64"), [sym("+"), sym("pl"), sym("mcarry")]],
                                                                                                                        [sym("uw"), sym("i64"), [sym("loadx"), sym("i64"), sym("luj"), sym("pj"), 8, 0]],
                                                                                                                        [sym("dw"), sym("i64"), [sym("-"), [sym("-"), sym("uw"), sym("plo")], sym("sborrow")]]
                                                                                                                    ],
                                                                                                                    [
                                                                                                                        sym("set!"),
                                                                                                                        sym("mcarry"),
                                                                                                                        [sym("+"), sym("ph"), [sym("select"), [sym("u<"), sym("plo"), sym("pl")], 1, 0]]
                                                                                                                    ],
                                                                                                                    [
                                                                                                                        sym("set!"),
                                                                                                                        sym("sborrow"),
                                                                                                                        [
                                                                                                                            sym("shr"),
                                                                                                                            [
                                                                                                                                sym("or"),
                                                                                                                                [sym("and"), [sym("xor"), sym("uw"), -1], sym("plo")],
                                                                                                                                [sym("and"), [sym("xor"), [sym("xor"), sym("uw"), sym("plo")], -1], sym("dw")]
                                                                                                                            ],
                                                                                                                            63
                                                                                                                        ]
                                                                                                                    ],
                                                                                                                    [sym("storex"), sym("i64"), sym("luj"), sym("pj"), 8, 0, sym("dw")],
                                                                                                                    [sym("set!"), sym("pj"), [sym("+"), sym("pj"), 1]]
                                                                                                                ]
                                                                                                            ],
                                                                                                            [sym("set!"), sym("mi"), [sym("shl"), sym("pn"), 1]]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("while"),
                                                                                                            [sym("u<"), sym("mi"), sym("nb")],
                                                                                                            [
                                                                                                                sym("let*"),
                                                                                                                [
                                                                                                                    [
                                                                                                                        sym("vi"),
                                                                                                                        sym("i64"),
                                                                                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lv"), [sym("*"), sym("mi"), 4]]]
                                                                                                                    ],
                                                                                                                    [sym("p"), sym("i64"), [sym("+"), [sym("*"), sym("qhat"), sym("vi")], sym("mcarry")]],
                                                                                                                    [sym("plo"), sym("i64"), [sym("and"), sym("p"), 4294967295]],
                                                                                                                    [
                                                                                                                        sym("uji"),
                                                                                                                        sym("i64"),
                                                                                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("mi"), 4]]]
                                                                                                                    ],
                                                                                                                    [sym("sub"), sym("i64"), [sym("-"), [sym("-"), sym("uji"), sym("plo")], sym("sborrow")]]
                                                                                                                ],
                                                                                                                [sym("set!"), sym("mcarry"), [sym("shr"), sym("p"), 32]],
                                                                                                                [sym("set!"), sym("sborrow"), [sym("select"), [sym("<"), sym("sub"), 0], 1, 0]],
                                                                                                                [
                                                                                                                    sym("store"),
                                                                                                                    sym("i32"),
                                                                                                                    sym("luj"),
                                                                                                                    [sym("*"), sym("mi"), 4],
                                                                                                                    [sym("trunc"), sym("i32"), sym("sub")]
                                                                                                                ],
                                                                                                                [sym("set!"), sym("mi"), [sym("+"), sym("mi"), 1]]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("let"),
                                                                                                            [
                                                                                                                [
                                                                                                                    sym("tsub"),
                                                                                                                    sym("i64"),
                                                                                                                    [
                                                                                                                        sym("-"),
                                                                                                                        [
                                                                                                                            sym("-"),
                                                                                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("nb"), 4]]],
                                                                                                                            sym("mcarry")
                                                                                                                        ],
                                                                                                                        sym("sborrow")
                                                                                                                    ]
                                                                                                                ]
                                                                                                            ],
                                                                                                            [
                                                                                                                sym("store"),
                                                                                                                sym("i32"),
                                                                                                                sym("luj"),
                                                                                                                [sym("*"), sym("nb"), 4],
                                                                                                                [sym("trunc"), sym("i32"), sym("tsub")]
                                                                                                            ],
                                                                                                            [
                                                                                                                sym("if"),
                                                                                                                [sym("<"), sym("tsub"), 0],
                                                                                                                [
                                                                                                                    sym("let"),
                                                                                                                    [[sym("ac"), sym("i64"), 0], [sym("ai"), sym("i64"), 0]],
                                                                                                                    [sym("set!"), sym("qhat"), [sym("-"), sym("qhat"), 1]],
                                                                                                                    [
                                                                                                                        sym("while"),
                                                                                                                        [sym("u<"), sym("ai"), sym("nb")],
                                                                                                                        [
                                                                                                                            sym("let"),
                                                                                                                            [
                                                                                                                                [
                                                                                                                                    sym("sm"),
                                                                                                                                    sym("i64"),
                                                                                                                                    [
                                                                                                                                        sym("+"),
                                                                                                                                        [
                                                                                                                                            sym("+"),
                                                                                                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("ai"), 4]]],
                                                                                                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lv"), [sym("*"), sym("ai"), 4]]]
                                                                                                                                        ],
                                                                                                                                        sym("ac")
                                                                                                                                    ]
                                                                                                                                ]
                                                                                                                            ],
                                                                                                                            [
                                                                                                                                sym("store"),
                                                                                                                                sym("i32"),
                                                                                                                                sym("luj"),
                                                                                                                                [sym("*"), sym("ai"), 4],
                                                                                                                                [sym("trunc"), sym("i32"), sym("sm")]
                                                                                                                            ],
                                                                                                                            [sym("set!"), sym("ac"), [sym("shr"), sym("sm"), 32]],
                                                                                                                            [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1]]
                                                                                                                        ]
                                                                                                                    ],
                                                                                                                    [
                                                                                                                        sym("store"),
                                                                                                                        sym("i32"),
                                                                                                                        sym("luj"),
                                                                                                                        [sym("*"), sym("nb"), 4],
                                                                                                                        [
                                                                                                                            sym("trunc"),
                                                                                                                            sym("i32"),
                                                                                                                            [
                                                                                                                                sym("+"),
                                                                                                                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("nb"), 4]]],
                                                                                                                                sym("ac")
                                                                                                                            ]
                                                                                                                        ]
                                                                                                                    ]
                                                                                                                ]
                                                                                                            ]
                                                                                                        ]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("if"),
                                                                                                        [sym("=="), sym("is_mod"), 0],
                                                                                                        [
                                                                                                            sym("store"),
                                                                                                            sym("i32"),
                                                                                                            sym("lq2"),
                                                                                                            [sym("*"), sym("j"), 4],
                                                                                                            [sym("trunc"), sym("i32"), sym("qhat")]
                                                                                                        ]
                                                                                                    ]
                                                                                                ],
                                                                                                [sym("set!"), sym("j"), [sym("-"), sym("j"), 1]]
                                                                                            ],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym("!="), sym("is_mod"), 0],
                                                                                                [
                                                                                                    sym("if"),
                                                                                                    [sym("=="), sym("s"), 0],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [[sym("ri"), sym("i64"), 0]],
                                                                                                        [
                                                                                                            sym("while"),
                                                                                                            [sym("u<"), sym("ri"), sym("nb")],
                                                                                                            [
                                                                                                                sym("store"),
                                                                                                                sym("i32"),
                                                                                                                sym("lr2"),
                                                                                                                [sym("*"), sym("ri"), 4],
                                                                                                                [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("ri"), 4]]
                                                                                                            ],
                                                                                                            [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                                                                                                        ]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [
                                                                                                            [sym("ls"), sym("i64"), [sym("-"), 32, sym("s")]],
                                                                                                            [sym("ri"), sym("i64"), 0],
                                                                                                            [sym("nbm1"), sym("i64"), [sym("-"), sym("nb"), 1]]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("while"),
                                                                                                            [sym("u<"), sym("ri"), sym("nbm1")],
                                                                                                            [
                                                                                                                sym("let"),
                                                                                                                [
                                                                                                                    [
                                                                                                                        sym("w0"),
                                                                                                                        sym("i64"),
                                                                                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("ri"), 4]]]
                                                                                                                    ],
                                                                                                                    [
                                                                                                                        sym("w1"),
                                                                                                                        sym("i64"),
                                                                                                                        [
                                                                                                                            sym("zext"),
                                                                                                                            sym("i64"),
                                                                                                                            [sym("load"), sym("i32"), sym("lu"), [sym("*"), [sym("+"), sym("ri"), 1], 4]]
                                                                                                                        ]
                                                                                                                    ]
                                                                                                                ],
                                                                                                                [
                                                                                                                    sym("store"),
                                                                                                                    sym("i32"),
                                                                                                                    sym("lr2"),
                                                                                                                    [sym("*"), sym("ri"), 4],
                                                                                                                    [
                                                                                                                        sym("trunc"),
                                                                                                                        sym("i32"),
                                                                                                                        [sym("or"), [sym("shr"), sym("w0"), sym("s")], [sym("shl"), sym("w1"), sym("ls")]]
                                                                                                                    ]
                                                                                                                ],
                                                                                                                [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("let"),
                                                                                                            [
                                                                                                                [
                                                                                                                    sym("wlast"),
                                                                                                                    sym("i64"),
                                                                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("nbm1"), 4]]]
                                                                                                                ]
                                                                                                            ],
                                                                                                            [
                                                                                                                sym("store"),
                                                                                                                sym("i32"),
                                                                                                                sym("lr2"),
                                                                                                                [sym("*"), sym("nbm1"), 4],
                                                                                                                [sym("trunc"), sym("i32"), [sym("shr"), sym("wlast"), sym("s")]]
                                                                                                            ]
                                                                                                        ]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("if"),
                                                                                                    [sym("!="), sym("sa"), sym("sb")],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [[sym("ri"), sym("i64"), 0]],
                                                                                                        [
                                                                                                            sym("while"),
                                                                                                            [sym("u<"), sym("ri"), sym("nb")],
                                                                                                            [
                                                                                                                sym("if"),
                                                                                                                [
                                                                                                                    sym("!="),
                                                                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("ri"), 4]]],
                                                                                                                    0
                                                                                                                ],
                                                                                                                [sym("progn"), [sym("set!"), sym("rem_nz"), 1], [sym("break")]]
                                                                                                            ],
                                                                                                            [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                                                                                                        ]
                                                                                                    ]
                                                                                                ]
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("is_mod"), 0],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("qv"), sym("val"), [sym("call"), "rt_big_norm", sym("q_big")]]],
                                                                                [sym("if"), [sym("=="), sym("sa"), sym("sb")], [sym("ret"), sym("qv")]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("!="), sym("rem_nz"), 0],
                                                                                    [sym("set!"), sym("qv"), [sym("call"), "rt_add2", sym("qv"), [sym("i64->val"), 8]]]
                                                                                ],
                                                                                [sym("tailcall"), "rt_neg", sym("qv")]
                                                                            ],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("rv"), sym("val"), [sym("call"), "rt_big_norm", sym("r_big")]]],
                                                                                [sym("if"), [sym("=="), [sym("val->i64"), sym("rv")], 0], [sym("ret"), [sym("i64->val"), 0]]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("=="), sym("sa"), sym("sb")],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym(">="), sym("sb"), 0],
                                                                                        [sym("ret"), sym("rv")],
                                                                                        [sym("tailcall"), "rt_neg", sym("rv")]
                                                                                    ],
                                                                                    [
                                                                                        sym("let"),
                                                                                        [[sym("br"), sym("val"), [sym("call"), "rt_to_big", sym("rv")]]],
                                                                                        [sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("br"), sym("sb")]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_div2",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                        [sym("!="), sym("wb"), 0]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("not"), [sym("and"), [sym("=="), sym("wa"), -9223372036854775808], [sym("=="), sym("wb"), -8]]],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("q"), sym("i64"), [sym("sdiv"), sym("wa"), sym("wb")]]],
                                                                            [
                                                                                sym("if"),
                                                                                [
                                                                                    sym("and"),
                                                                                    [sym("<"), [sym("xor"), sym("wa"), sym("wb")], 0],
                                                                                    [sym("!="), sym("wa"), [sym("*"), sym("q"), sym("wb")]]
                                                                                ],
                                                                                [sym("set!"), sym("q"), [sym("-"), sym("q"), 1]]
                                                                            ],
                                                                            [sym("ret"), [sym("i64->val"), [sym("shl"), sym("q"), 3]]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), [sym("and"), sym("wa"), 7], 6],
                                                                        [sym("=="), [sym("and"), sym("wb"), 7], 0],
                                                                        [sym("!="), sym("wb"), 0],
                                                                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                                                                    ],
                                                                    [sym("tailcall"), "rt_w1n_div_big_fixnum", sym("a"), sym("b")]
                                                                ]
                                                            ],
                                                            [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 0]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_div_big_fixnum",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("divisor"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("b")], 3]],
                                                                    [
                                                                        sym("d"),
                                                                        sym("i64"),
                                                                        [sym("select"), [sym("<"), sym("divisor"), 0], [sym("-"), 0, sym("divisor")], sym("divisor")]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("u>"), sym("d"), 4294967295],
                                                                    [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 0]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [
                                                                            sym("na"),
                                                                            sym("i64"),
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 16]
                                                                        ],
                                                                        [
                                                                            sym("neg"),
                                                                            sym("i64"),
                                                                            [
                                                                                sym("select"),
                                                                                [
                                                                                    sym("<"),
                                                                                    [
                                                                                        sym("xor"),
                                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 8],
                                                                                        sym("divisor")
                                                                                    ],
                                                                                    0
                                                                                ],
                                                                                1,
                                                                                0
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("out"),
                                                                            sym("val"),
                                                                            [sym("call"), "rt_w1n_alloc_big_raw", sym("na"), [sym("select"), [sym("!="), sym("neg"), 0], -1, 1]]
                                                                        ],
                                                                        [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                                                                        [sym("lq"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                                                                        [sym("rem"), sym("i64"), 0],
                                                                        [sym("k"), sym("i64"), sym("na")]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym(">"), sym("k"), 0],
                                                                        [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [
                                                                                    sym("cur"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("or"),
                                                                                        [sym("shl"), sym("rem"), 32],
                                                                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("k"), 4, 0]]
                                                                                    ]
                                                                                ],
                                                                                [sym("q"), sym("i64"), [sym("udiv"), sym("cur"), sym("d")]]
                                                                            ],
                                                                            [sym("set!"), sym("rem"), [sym("-"), sym("cur"), [sym("*"), sym("q"), sym("d")]]],
                                                                            [sym("storex"), sym("i32"), sym("lq"), sym("k"), 4, 0, [sym("trunc"), sym("i32"), sym("q")]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("!="), sym("neg"), 0], [sym("!="), sym("rem"), 0]],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("i"), sym("i64"), 0]],
                                                                            [
                                                                                sym("while"),
                                                                                [sym("u<"), sym("i"), sym("na")],
                                                                                [
                                                                                    sym("let"),
                                                                                    [
                                                                                        [
                                                                                            sym("v"),
                                                                                            sym("i64"),
                                                                                            [sym("+"), [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lq"), sym("i"), 4, 0]], 1]
                                                                                        ]
                                                                                    ],
                                                                                    [sym("storex"), sym("i32"), sym("lq"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("v")]],
                                                                                    [sym("if"), [sym("u<"), sym("v"), 4294967296], [sym("break")]],
                                                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("tailcall"), "rt_big_norm", sym("out")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_mod2",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                        [sym("!="), sym("wb"), 0]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("not"), [sym("and"), [sym("=="), sym("wa"), -9223372036854775808], [sym("=="), sym("wb"), -8]]],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("r"), sym("i64"), [sym("srem"), sym("wa"), sym("wb")]]],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("and"), [sym("!="), sym("r"), 0], [sym("<"), [sym("xor"), sym("r"), sym("wb")], 0]],
                                                                                [sym("set!"), sym("r"), [sym("+"), sym("r"), sym("wb")]]
                                                                            ],
                                                                            [sym("ret"), [sym("i64->val"), sym("r")]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), [sym("and"), sym("wa"), 7], 6],
                                                                        [sym("=="), [sym("and"), sym("wb"), 7], 0],
                                                                        [sym("!="), sym("wb"), 0],
                                                                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                                                                    ],
                                                                    [sym("tailcall"), "rt_w1n_mod_big_fixnum", sym("a"), sym("b")]
                                                                ]
                                                            ],
                                                            [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 1]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_mod_big_fixnum",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]]],
                                                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 16]],
                                                                    [sym("divisor"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("b")], 3]],
                                                                    [
                                                                        sym("d"),
                                                                        sym("i64"),
                                                                        [sym("select"), [sym("<"), sym("divisor"), 0], [sym("-"), 0, sym("divisor")], sym("divisor")]
                                                                    ],
                                                                    [sym("r"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("u<="), sym("d"), 4294967295],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("k"), sym("i64"), sym("n")]],
                                                                        [
                                                                            sym("while"),
                                                                            [sym(">"), sym("k"), 0],
                                                                            [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("r"),
                                                                                [
                                                                                    sym("urem"),
                                                                                    [
                                                                                        sym("or"),
                                                                                        [sym("shl"), sym("r"), 32],
                                                                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("p"), sym("k"), 4, 24]]
                                                                                    ],
                                                                                    sym("d")
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("=="), sym("n"), 2],
                                                                        [sym("set!"), sym("r"), [sym("urem"), [sym("load"), sym("i64"), sym("p"), 24], sym("d")]],
                                                                        [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 1]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), sym("r"), 0],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("sa"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 8]]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("<"), [sym("xor"), sym("sa"), sym("divisor")], 0],
                                                                            [sym("set!"), sym("r"), [sym("-"), sym("d"), sym("r")]]
                                                                        ],
                                                                        [sym("if"), [sym("<"), sym("divisor"), 0], [sym("set!"), sym("r"), [sym("-"), 0, sym("r")]]]
                                                                    ]
                                                                ],
                                                                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("r"), 3]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_cmp",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [
                                                                        sym("progn"),
                                                                        [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("ret"), -1]],
                                                                        [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("ret"), 1]],
                                                                        [sym("ret"), 0]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_cmp_slow", sym("a"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_cmp_slow",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]],
                                                                    [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7]],
                                                                    [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), sym("ta"), 5],
                                                                        [sym("=="), sym("tb"), 5],
                                                                        [
                                                                            sym("=="),
                                                                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5]], 0], 248],
                                                                            216
                                                                        ],
                                                                        [
                                                                            sym("=="),
                                                                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5]], 0], 248],
                                                                            216
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [sym("fa"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5]], 8]],
                                                                            [sym("fb"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5]], 8]]
                                                                        ],
                                                                        [sym("if"), [sym("not"), [sym("f-ord"), sym("fa"), sym("fb")]], [sym("ret"), 2]],
                                                                        [sym("if"), [sym("f<"), sym("fa"), sym("fb")], [sym("ret"), -1]],
                                                                        [sym("if"), [sym("f>"), sym("fa"), sym("fb")], [sym("ret"), 1]],
                                                                        [sym("ret"), 0]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("and"), [sym("=="), sym("ta"), 6], [sym("=="), sym("tb"), 6]],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6]], 8]],
                                                                            [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6]], 8]]
                                                                        ],
                                                                        [sym("if"), [sym("!="), sym("sa"), sym("sb")], [sym("ret"), sym("sa")]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                                                            [
                                                                                sym("call-void"),
                                                                                "rt_w1n_sb_charge",
                                                                                [
                                                                                    sym("+"),
                                                                                    [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6]], 16], 6],
                                                                                    1
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [sym("if"), [sym(">="), sym("sa"), 0], [sym("tailcall"), "rt_big_cmp_abs", sym("a"), sym("b")]],
                                                                        [sym("ret"), [sym("-"), 0, [sym("call"), "rt_big_cmp_abs", sym("a"), sym("b")]]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("and"), [sym("=="), sym("ta"), 0], [sym("=="), sym("tb"), 6]],
                                                                    [
                                                                        sym("ret"),
                                                                        [sym("-"), 0, [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6]], 8]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("and"), [sym("=="), sym("ta"), 6], [sym("=="), sym("tb"), 0]],
                                                                    [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6]], 8]]
                                                                ],
                                                                [sym("call-void"), "rt_err_not_num"],
                                                                [sym("ret"), 0]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_cmp_i",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                                                                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0]]
                                                            ],
                                                            [sym("tailcall"), "rt_cmp", sym("a"), sym("b")]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_lt_slow",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                                                                [sym("ret"), [sym("if"), [sym("=="), sym("c"), -1], [sym("true")], [None]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_lt",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("ret"), [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("true")], [None]]]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_lt_slow", sym("a"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_gt_slow",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                                                                [sym("ret"), [sym("if"), [sym("=="), sym("c"), 1], [sym("true")], [None]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_gt",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("ret"), [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("true")], [None]]]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_gt_slow", sym("a"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_le_slow",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp_i", sym("a"), sym("b")]]],
                                                                [
                                                                    sym("ret"),
                                                                    [sym("if"), [sym("or"), [sym("=="), sym("c"), -1], [sym("=="), sym("c"), 0]], [sym("true")], [None]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_le",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("ret"), [sym("if"), [sym("<="), sym("wa"), sym("wb")], [sym("true")], [None]]]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_le_slow", sym("a"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_ge_slow",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp_i", sym("a"), sym("b")]]],
                                                                [
                                                                    sym("ret"),
                                                                    [sym("if"), [sym("or"), [sym("=="), sym("c"), 1], [sym("=="), sym("c"), 0]], [sym("true")], [None]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_ge",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("ret"), [sym("if"), [sym(">="), sym("wa"), sym("wb")], [sym("true")], [None]]]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_ge_slow", sym("a"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_num_eq_slow",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                                                                [sym("ret"), [sym("if"), [sym("=="), sym("c"), 0], [sym("true")], [None]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_num_eq",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("ret"), [sym("if"), [sym("=="), sym("wa"), sym("wb")], [sym("true")], [None]]]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_num_eq_slow", sym("a"), sym("b")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_div_zero_val",
                                                            None,
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard"), sym("noreturn")],
                                                            [sym("call-void"), "rt_div_zero"],
                                                            [sym("ret"), [None]]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_add",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                ],
                                                                [sym("ret"), [sym("i64->val"), [sym("+"), sym("wa"), sym("wb")]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_sub",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                ],
                                                                [sym("ret"), [sym("i64->val"), [sym("-"), sym("wa"), sym("wb")]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_mul",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                ],
                                                                [sym("ret"), [sym("i64->val"), [sym("*"), [sym("sar"), sym("wa"), 3], sym("wb")]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_div",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("wb"), 0], [sym("tailcall"), "rt_w1n_div_zero_val"]],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("ax"), sym("i64"), [sym("sar"), sym("wa"), 3]],
                                                                        [sym("bx"), sym("i64"), [sym("sar"), sym("wb"), 3]],
                                                                        [sym("q"), sym("i64"), [sym("sdiv"), sym("ax"), sym("bx")]],
                                                                        [sym("r"), sym("i64"), [sym("srem"), sym("ax"), sym("bx")]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("!="), sym("r"), 0], [sym("<"), [sym("xor"), sym("r"), sym("bx")], 0]],
                                                                        [sym("set!"), sym("q"), [sym("-"), sym("q"), 1]]
                                                                    ],
                                                                    [sym("ret"), [sym("i64->val"), [sym("shl"), sym("q"), 3]]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_mod",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("wb"), 0], [sym("tailcall"), "rt_w1n_div_zero_val"]],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("ax"), sym("i64"), [sym("sar"), sym("wa"), 3]],
                                                                        [sym("bx"), sym("i64"), [sym("sar"), sym("wb"), 3]],
                                                                        [sym("r"), sym("i64"), [sym("srem"), sym("ax"), sym("bx")]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("!="), sym("r"), 0], [sym("<"), [sym("xor"), sym("r"), sym("bx")], 0]],
                                                                        [sym("set!"), sym("r"), [sym("+"), sym("r"), sym("bx")]]
                                                                    ],
                                                                    [sym("ret"), [sym("i64->val"), [sym("shl"), sym("r"), 3]]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_lt",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                ],
                                                                [sym("ret"), [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("true")], [None]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_gt",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                ],
                                                                [sym("ret"), [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("true")], [None]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_le",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                ],
                                                                [sym("ret"), [sym("if"), [sym("<="), sym("wa"), sym("wb")], [sym("true")], [None]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_ge",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                ],
                                                                [sym("ret"), [sym("if"), [sym(">="), sym("wa"), sym("wb")], [sym("true")], [None]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_eq",
                                                            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                                                                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                                                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                ],
                                                                [sym("ret"), [sym("if"), [sym("=="), sym("wa"), sym("wb")], [sym("true")], [None]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_fx_sub_v",
                                                            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("argc"), 1],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("w0"),
                                                                                sym("i64"),
                                                                                [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0, 8, 0]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("!="), [sym("and"), sym("w0"), 7], 0],
                                                                            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                                                                        ],
                                                                        [sym("ret"), [sym("i64->val"), [sym("-"), 0, sym("w0")]]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("argc"), 2],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("w0"),
                                                                                sym("i64"),
                                                                                [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0, 8, 0]]
                                                                            ],
                                                                            [
                                                                                sym("w1"),
                                                                                sym("i64"),
                                                                                [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 1, 8, 0]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("!="), [sym("and"), [sym("or"), sym("w0"), sym("w1")], 7], 0],
                                                                            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                                                                        ],
                                                                        [sym("ret"), [sym("i64->val"), [sym("-"), sym("w0"), sym("w1")]]]
                                                                    ]
                                                                ],
                                                                [sym("call-void"), "rt_err_arity"],
                                                                [sym("ret"), [None]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_number_to_string",
                                                            [[sym("n"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("w"), sym("i64"), [sym("val->i64"), sym("n")]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), sym("w"), 7], 0],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("if"),
                                                                            [sym("u<="), sym("w"), 792],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("tbl"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1n_i100_strs"]]]],
                                                                                [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("w"), 3]], 2]]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [sym("mask"), sym("i64"), [sym("sar"), sym("w"), 63]],
                                                                                [sym("x"), sym("i64"), [sym("sar"), sym("w"), 3]]
                                                                            ],
                                                                            [
                                                                                sym("tailcall"),
                                                                                "rt_w1n_fmt_u64",
                                                                                [sym("-"), [sym("xor"), sym("x"), sym("mask")], sym("mask")],
                                                                                [sym("and"), sym("mask"), 1]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), sym("w"), 7], 6],
                                                                    [sym("tailcall"), "rt_w1n_fmt_big", sym("n")]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_fmt_bad",
                                                            None,
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard"), sym("noreturn")],
                                                            [sym("call-void"), "rt_err_not_num"],
                                                            [sym("ret"), [None]]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_fmt_u64",
                                                            [[sym("u"), sym("i64")], [sym("neg"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("u>="), sym("u"), 10000],
                                                                [
                                                                    sym("if"),
                                                                    [sym("u<"), sym("u"), 100000000],
                                                                    [sym("tailcall"), "rt_w1n_fmt_u64_d8", sym("u"), sym("neg")],
                                                                    [sym("tailcall"), "rt_w1n_fmt_u64_long", sym("u"), sym("neg")]
                                                                ]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("u<"), sym("u"), 10],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("d1"), sym("i64"), [sym("+"), sym("u"), 48]],
                                                                        [
                                                                            sym("d_out"),
                                                                            sym("i64"),
                                                                            [sym("select"), [sym("!="), sym("neg"), 0], [sym("or"), [sym("shl"), sym("d1"), 8], 45], sym("d1")]
                                                                        ],
                                                                        [sym("l_out"), sym("i64"), [sym("+"), 1, sym("neg")]],
                                                                        [sym("hp"), sym("i64"), [sym("hp-get")]],
                                                                        [sym("end"), sym("i64"), [sym("+"), sym("hp"), 24]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                                                                        [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("d_out"), sym("l_out")]
                                                                    ],
                                                                    [sym("hp-set"), sym("end")],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                                                                        [sym("store"), sym("i64"), sym("p"), 0, 6160],
                                                                        [sym("store"), sym("i64"), sym("p"), 8, sym("l_out")],
                                                                        [sym("store"), sym("i64"), sym("p"), 16, sym("d_out")],
                                                                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]],
                                                                    [sym("digits"), sym("i64"), 0],
                                                                    [sym("len"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("u<"), sym("u"), 100],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("set!"),
                                                                            sym("digits"),
                                                                            [
                                                                                sym("zext"),
                                                                                sym("i64"),
                                                                                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("u"), 1]]], 0]
                                                                            ]
                                                                        ],
                                                                        [sym("set!"), sym("len"), 2]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("q"), sym("i64"), [sym("shr"), [sym("*"), sym("u"), 5243], 19]],
                                                                            [sym("r"), sym("i64"), [sym("-"), sym("u"), [sym("*"), sym("q"), 100]]],
                                                                            [
                                                                                sym("lo"),
                                                                                sym("i64"),
                                                                                [
                                                                                    sym("zext"),
                                                                                    sym("i64"),
                                                                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("r"), 1]]], 0]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("u<"), sym("q"), 10],
                                                                            [
                                                                                sym("progn"),
                                                                                [sym("set!"), sym("digits"), [sym("or"), [sym("+"), sym("q"), 48], [sym("shl"), sym("lo"), 8]]],
                                                                                [sym("set!"), sym("len"), 3]
                                                                            ],
                                                                            [
                                                                                sym("progn"),
                                                                                [
                                                                                    sym("set!"),
                                                                                    sym("digits"),
                                                                                    [
                                                                                        sym("or"),
                                                                                        [
                                                                                            sym("zext"),
                                                                                            sym("i64"),
                                                                                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("q"), 1]]], 0]
                                                                                        ],
                                                                                        [sym("shl"), sym("lo"), 16]
                                                                                    ]
                                                                                ],
                                                                                [sym("set!"), sym("len"), 4]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [
                                                                            sym("d_out"),
                                                                            sym("i64"),
                                                                            [
                                                                                sym("select"),
                                                                                [sym("!="), sym("neg"), 0],
                                                                                [sym("or"), [sym("shl"), sym("digits"), 8], 45],
                                                                                sym("digits")
                                                                            ]
                                                                        ],
                                                                        [sym("l_out"), sym("i64"), [sym("+"), sym("len"), sym("neg")]],
                                                                        [sym("hp"), sym("i64"), [sym("hp-get")]],
                                                                        [sym("end"), sym("i64"), [sym("+"), sym("hp"), 24]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                                                                        [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("d_out"), sym("l_out")]
                                                                    ],
                                                                    [sym("hp-set"), sym("end")],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                                                                        [sym("store"), sym("i64"), sym("p"), 0, 6160],
                                                                        [sym("store"), sym("i64"), sym("p"), 8, sym("l_out")],
                                                                        [sym("store"), sym("i64"), sym("p"), 16, sym("d_out")],
                                                                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_fmt_short_slow",
                                                            [[sym("digits"), sym("i64")], [sym("len"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let"),
                                                                [[sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("len")]]],
                                                                [
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                                                                    16,
                                                                    sym("digits")
                                                                ],
                                                                [sym("ret"), sym("s")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_fmt_neg8_slow",
                                                            [[sym("digits"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", 9]],
                                                                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2]]]
                                                                ],
                                                                [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]],
                                                                [sym("store"), sym("i64"), sym("p"), 17, sym("digits")],
                                                                [sym("ret"), sym("s")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_fmt_big",
                                                            [[sym("n"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("obj"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("n")], 6]]],
                                                                    [sym("sign"), sym("i64"), [sym("load"), sym("i64"), sym("obj"), 8]],
                                                                    [sym("nl"), sym("i64"), [sym("load"), sym("i64"), sym("obj"), 16]]
                                                                ],
                                                                [sym("if"), [sym("<="), sym("nl"), 0], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                                                    [
                                                                        sym("call-void"),
                                                                        "rt_w1n_sb_charge",
                                                                        [sym("+"), [sym("*"), sym("nl"), sym("nl")], [sym("+"), sym("nl"), 1]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("<="), sym("nl"), 2],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("n")], 6]]],
                                                                            [sym("lo"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 24]]],
                                                                            [
                                                                                sym("hi"),
                                                                                sym("i64"),
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("=="), sym("nl"), 2],
                                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 28]],
                                                                                    0
                                                                                ]
                                                                            ],
                                                                            [sym("u"), sym("i64"), [sym("or"), sym("lo"), [sym("shl"), sym("hi"), 32]]]
                                                                        ],
                                                                        [sym("if"), [sym("=="), sym("u"), 0], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                                                                        [sym("tailcall"), "rt_w1n_fmt_u64", sym("u"), [sym("select"), [sym("<"), sym("sign"), 0], 1, 0]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym(">"), sym("nl"), 32],
                                                                        [sym("<="), sym("nl"), 256],
                                                                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [sym("floor"), sym("i64"), [sym("tc-load"), sym("stack-limit")]],
                                                                            [sym("fp"), sym("i64"), [sym("fp-get")]]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("and"),
                                                                                [sym("!="), sym("floor"), 0],
                                                                                [sym("u>"), sym("fp"), sym("floor")],
                                                                                [sym("u>"), [sym("-"), sym("fp"), sym("floor")], 8192]
                                                                            ],
                                                                            [sym("tailcall"), "rt_w1n_fmt_big_stack", sym("n"), sym("nl"), sym("sign")]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("maxd"), sym("i64"), [sym("+"), [sym("*"), sym("nl"), 10], 16]],
                                                                        [sym("digits"), sym("val"), [None]],
                                                                        [sym("use_stk"), sym("i64"), [sym("select"), [sym("<="), sym("nl"), 32], 1, 0]],
                                                                        [sym("work"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                                                                        [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 352]]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("=="), sym("use_stk"), 0],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("limbs"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), 1]]],
                                                                            [sym("set!"), sym("digits"), [sym("call"), "rt_str_alloc", sym("maxd")]],
                                                                            [sym("set!"), sym("work"), [sym("+"), [sym("val->i64"), sym("limbs")], 18]],
                                                                            [sym("set!"), sym("buf"), [sym("+"), [sym("val->i64"), sym("digits")], 14]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("wp"),
                                                                                sym("i64"),
                                                                                [
                                                                                    sym("call"),
                                                                                    "rt_w1n_fmt_big_digits",
                                                                                    sym("n"),
                                                                                    sym("nl"),
                                                                                    sym("sign"),
                                                                                    [sym("i64->ptr"), sym("work")],
                                                                                    [sym("i64->ptr"), sym("buf")],
                                                                                    sym("maxd")
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [sym("if"), [sym("<"), sym("wp"), 0], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("out_len"), sym("i64"), [sym("-"), sym("maxd"), sym("wp")]],
                                                                                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("out_len")]],
                                                                                [
                                                                                    sym("src"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("!="), sym("use_stk"), 0],
                                                                                        sym("buf"),
                                                                                        [sym("+"), [sym("val->i64"), sym("digits")], 14]
                                                                                    ]
                                                                                ],
                                                                                [sym("dst"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14]]]
                                                                            ],
                                                                            [sym("memcpy"), sym("dst"), [sym("i64->ptr"), [sym("+"), sym("src"), sym("wp")]], sym("out_len")],
                                                                            [sym("ret"), sym("out")]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_fmt_big_stack",
                                                            [[sym("n"), sym("val")], [sym("nl"), sym("i64")], [sym("sign"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("work"), sym("ptr"), [sym("alloca"), 1024]],
                                                                    [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2576]]],
                                                                    [sym("cap"), sym("i64"), [sym("+"), [sym("*"), sym("nl"), 10], 16]],
                                                                    [
                                                                        sym("wp"),
                                                                        sym("i64"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_w1n_fmt_big_digits",
                                                                            sym("n"),
                                                                            sym("nl"),
                                                                            sym("sign"),
                                                                            sym("work"),
                                                                            [sym("i64->ptr"), sym("buf")],
                                                                            sym("cap")
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("if"), [sym("<"), sym("wp"), 0], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("len"), sym("i64"), [sym("-"), sym("cap"), sym("wp")]],
                                                                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("len")]]
                                                                    ],
                                                                    [
                                                                        sym("memcpy"),
                                                                        [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14]],
                                                                        [sym("i64->ptr"), [sym("+"), sym("buf"), sym("wp")]],
                                                                        sym("len")
                                                                    ],
                                                                    [sym("ret"), sym("out")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_fmt_big_digits",
                                                            [
                                                                [sym("n"), sym("val")],
                                                                [sym("nl"), sym("i64")],
                                                                [sym("sign"), sym("i64")],
                                                                [sym("work"), sym("ptr")],
                                                                [sym("digits"), sym("ptr")],
                                                                [sym("maxd"), sym("i64")]
                                                            ],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [
                                                                sym("memcpy"),
                                                                sym("work"),
                                                                [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("n")], 18]],
                                                                [sym("shl"), sym("nl"), 2]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("cur_n"), sym("i64"), sym("nl")],
                                                                    [sym("wp"), sym("i64"), sym("maxd")],
                                                                    [
                                                                        sym("tbl"),
                                                                        sym("ptr"),
                                                                        [sym("i64->ptr"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]]
                                                                    ],
                                                                    [sym("m1e9"), sym("i64"), 4835703278458517],
                                                                    [sym("m25"), sym("i64"), 2951479051793528259]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym(">"), sym("cur_n"), 0],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("!="), [sym("loadx"), sym("i32"), sym("work"), [sym("-"), sym("cur_n"), 1], 4, 0], 0],
                                                                        [sym("break")],
                                                                        [sym("set!"), sym("cur_n"), [sym("-"), sym("cur_n"), 1]]
                                                                    ]
                                                                ],
                                                                [sym("if"), [sym("<="), sym("cur_n"), 0], [sym("ret"), -1]],
                                                                [
                                                                    sym("while"),
                                                                    [sym(">"), sym("cur_n"), 0],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("rem"), sym("i64"), 0], [sym("di"), sym("i64"), sym("cur_n")]],
                                                                        [
                                                                            sym("while"),
                                                                            [sym(">"), sym("di"), 0],
                                                                            [sym("set!"), sym("di"), [sym("-"), sym("di"), 1]],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [
                                                                                        sym("cur"),
                                                                                        sym("i64"),
                                                                                        [
                                                                                            sym("or"),
                                                                                            [sym("shl"), sym("rem"), 32],
                                                                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("work"), sym("di"), 4, 0]]
                                                                                        ]
                                                                                    ],
                                                                                    [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), [sym("shr"), sym("cur"), 9], sym("m1e9")], 9]]
                                                                                ],
                                                                                [sym("set!"), sym("rem"), [sym("-"), sym("cur"), [sym("*"), sym("q"), 1000000000]]],
                                                                                [sym("storex"), sym("i32"), sym("work"), sym("di"), 4, 0, [sym("trunc"), sym("i32"), sym("q")]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("while"),
                                                                            [sym(">"), sym("cur_n"), 0],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), [sym("loadx"), sym("i32"), sym("work"), [sym("-"), sym("cur_n"), 1], 4, 0], 0],
                                                                                [sym("break")],
                                                                                [sym("set!"), sym("cur_n"), [sym("-"), sym("cur_n"), 1]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym(">"), sym("cur_n"), 0],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("k"), sym("i64"), 0]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("<"), sym("wp"), 9],
                                                                                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1]]
                                                                                ],
                                                                                [
                                                                                    sym("while"),
                                                                                    [sym("<"), sym("k"), 4],
                                                                                    [
                                                                                        sym("let*"),
                                                                                        [
                                                                                            [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), [sym("shr"), sym("rem"), 2], sym("m25")], 2]],
                                                                                            [sym("r"), sym("i64"), [sym("-"), sym("rem"), [sym("*"), sym("q"), 100]]]
                                                                                        ],
                                                                                        [sym("set!"), sym("rem"), sym("q")],
                                                                                        [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2]],
                                                                                        [
                                                                                            sym("store"),
                                                                                            sym("i16"),
                                                                                            sym("digits"),
                                                                                            sym("wp"),
                                                                                            [sym("loadx"), sym("i16"), sym("tbl"), sym("r"), 2, 0]
                                                                                        ],
                                                                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                                                    ]
                                                                                ],
                                                                                [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1]],
                                                                                [
                                                                                    sym("store"),
                                                                                    sym("i8"),
                                                                                    sym("digits"),
                                                                                    sym("wp"),
                                                                                    [sym("trunc"), sym("i8"), [sym("+"), sym("rem"), 48]]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("progn"),
                                                                                [
                                                                                    sym("while"),
                                                                                    [sym("u>="), sym("rem"), 100],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("<"), sym("wp"), 2],
                                                                                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1]]
                                                                                    ],
                                                                                    [
                                                                                        sym("let*"),
                                                                                        [
                                                                                            [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), [sym("shr"), sym("rem"), 2], sym("m25")], 2]],
                                                                                            [sym("r"), sym("i64"), [sym("-"), sym("rem"), [sym("*"), sym("q"), 100]]]
                                                                                        ],
                                                                                        [sym("set!"), sym("rem"), sym("q")],
                                                                                        [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2]],
                                                                                        [
                                                                                            sym("store"),
                                                                                            sym("i16"),
                                                                                            sym("digits"),
                                                                                            sym("wp"),
                                                                                            [sym("loadx"), sym("i16"), sym("tbl"), sym("r"), 2, 0]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("u>="), sym("rem"), 10],
                                                                                    [
                                                                                        sym("progn"),
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym("<"), sym("wp"), 2],
                                                                                            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1]]
                                                                                        ],
                                                                                        [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2]],
                                                                                        [
                                                                                            sym("store"),
                                                                                            sym("i16"),
                                                                                            sym("digits"),
                                                                                            sym("wp"),
                                                                                            [sym("loadx"), sym("i16"), sym("tbl"), sym("rem"), 2, 0]
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym(">"), sym("rem"), 0],
                                                                                        [
                                                                                            sym("progn"),
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym("<="), sym("wp"), 0],
                                                                                                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1]]
                                                                                            ],
                                                                                            [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1]],
                                                                                            [
                                                                                                sym("store"),
                                                                                                sym("i8"),
                                                                                                sym("digits"),
                                                                                                sym("wp"),
                                                                                                [sym("trunc"), sym("i8"), [sym("+"), sym("rem"), 48]]
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("<"), sym("sign"), 0],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("if"),
                                                                            [sym("<="), sym("wp"), 0],
                                                                            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1]]
                                                                        ],
                                                                        [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1]],
                                                                        [sym("store"), sym("i8"), sym("digits"), sym("wp"), [sym("trunc"), sym("i8"), 45]]
                                                                    ]
                                                                ],
                                                                [sym("ret"), sym("wp")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_cstr_to_num",
                                                            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                                                [sym("call-void"), "rt_w1n_s2n_ws_fuel", sym("buf"), sym("n")]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [[sym("fast"), sym("i64"), [sym("call"), "rt_w1n_parse_fixnum_fast", sym("buf"), sym("n")]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("and"), sym("fast"), 7], 0],
                                                                    [sym("ret"), [sym("i64->val"), sym("fast")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym(">"), sym("n"), 67108864],
                                                                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("i"), sym("i64"), [sym("shr"), sym("fast"), 2]],
                                                                        [sym("neg"), sym("i64"), [sym("and"), [sym("shr"), sym("fast"), 1], 1]],
                                                                        [
                                                                            sym("saw_sign"),
                                                                            sym("i64"),
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), sym("neg"), 0],
                                                                                1,
                                                                                [
                                                                                    sym("if"),
                                                                                    [
                                                                                        sym("and"),
                                                                                        [sym(">"), sym("i"), 0],
                                                                                        [
                                                                                            sym("=="),
                                                                                            [
                                                                                                sym("zext"),
                                                                                                sym("i64"),
                                                                                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], [sym("-"), sym("i"), 1]]
                                                                                            ],
                                                                                            43
                                                                                        ]
                                                                                    ],
                                                                                    1,
                                                                                    0
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [sym("start"), sym("i64"), [sym("-"), sym("i"), sym("saw_sign")]],
                                                                        [sym("sublen"), sym("i64"), [sym("-"), sym("n"), sym("start")]],
                                                                        [sym("tmp"), sym("val"), [sym("call"), "rt_str_alloc", sym("sublen")]]
                                                                    ],
                                                                    [
                                                                        sym("memcpy"),
                                                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("tmp")], 2], 16]],
                                                                        [sym("i64->ptr"), [sym("+"), sym("buf"), sym("start")]],
                                                                        sym("sublen")
                                                                    ],
                                                                    [sym("tailcall"), "rt_b_string_to_number", sym("tmp")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_string_to_number",
                                                            [[sym("s"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                                                                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("os0"), sym("i64"), [sym("-"), sym("ws"), 2]],
                                                                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("if"), [sym("<="), sym("slen"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [sym("sp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16]]],
                                                                                    [sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), 0]]],
                                                                                    [sym("neg"), sym("i64"), 0],
                                                                                    [sym("i0"), sym("i64"), 0]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("=="), sym("c0"), 45],
                                                                                    [
                                                                                        sym("progn"),
                                                                                        [sym("if"), [sym("=="), sym("slen"), 1], [sym("ret"), [sym("i64->val"), 0]]],
                                                                                        [sym("set!"), sym("neg"), 1],
                                                                                        [sym("set!"), sym("i0"), 1]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("or"), [sym("!="), sym("neg"), 0], [sym("u<="), [sym("-"), sym("c0"), 48], 9]],
                                                                                    [
                                                                                        sym("let"),
                                                                                        [[sym("rem0"), sym("i64"), [sym("-"), sym("slen"), sym("i0")]]],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym(">"), sym("rem0"), 67108864],
                                                                                            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                                                                                        ],
                                                                                        [
                                                                                            sym("let*"),
                                                                                            [
                                                                                                [sym("n18"), sym("i64"), [sym("select"), [sym("u<"), sym("rem0"), 18], sym("rem0"), 18]],
                                                                                                [sym("lim"), sym("i64"), [sym("+"), sym("i0"), sym("n18")]],
                                                                                                [sym("p"), sym("i64"), sym("i0")],
                                                                                                [sym("acc"), sym("i64"), 0]
                                                                                            ],
                                                                                            [
                                                                                                sym("while"),
                                                                                                [sym("u<="), [sym("+"), sym("p"), 8], sym("lim")],
                                                                                                [
                                                                                                    sym("let"),
                                                                                                    [
                                                                                                        [
                                                                                                            sym("v0"),
                                                                                                            sym("i64"),
                                                                                                            [sym("xor"), [sym("load"), sym("i64"), sym("sp0"), sym("p")], 3472328296227680304]
                                                                                                        ]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("if"),
                                                                                                        [
                                                                                                            sym("!="),
                                                                                                            [
                                                                                                                sym("and"),
                                                                                                                [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038]],
                                                                                                                -1085102592571150096
                                                                                                            ],
                                                                                                            0
                                                                                                        ],
                                                                                                        [sym("break")]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("set!"),
                                                                                                        sym("v0"),
                                                                                                        [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("set!"),
                                                                                                        sym("v0"),
                                                                                                        [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 6553601], 16], 281470681808895]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("set!"),
                                                                                                        sym("acc"),
                                                                                                        [
                                                                                                            sym("+"),
                                                                                                            [sym("*"), sym("acc"), 100000000],
                                                                                                            [sym("shr"), [sym("*"), sym("v0"), 42949672960001], 32]
                                                                                                        ]
                                                                                                    ],
                                                                                                    [sym("set!"), sym("p"), [sym("+"), sym("p"), 8]]
                                                                                                ]
                                                                                            ],
                                                                                            [
                                                                                                sym("while"),
                                                                                                [sym("u<"), sym("p"), sym("lim")],
                                                                                                [
                                                                                                    sym("let"),
                                                                                                    [
                                                                                                        [
                                                                                                            sym("d"),
                                                                                                            sym("i64"),
                                                                                                            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48]
                                                                                                        ]
                                                                                                    ],
                                                                                                    [sym("if"), [sym("u>"), sym("d"), 9], [sym("break")]],
                                                                                                    [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10], sym("d")]],
                                                                                                    [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]
                                                                                                ]
                                                                                            ],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [
                                                                                                    sym("or"),
                                                                                                    [sym("u<="), sym("rem0"), 18],
                                                                                                    [sym("u<"), sym("p"), sym("lim")],
                                                                                                    [
                                                                                                        sym("u>"),
                                                                                                        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48],
                                                                                                        9
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("ret"),
                                                                                                    [
                                                                                                        sym("i64->val"),
                                                                                                        [sym("shl"), [sym("select"), [sym("!="), sym("neg"), 0], [sym("-"), 0, sym("acc")], sym("acc")], 3]
                                                                                                    ]
                                                                                                ]
                                                                                            ],
                                                                                            [
                                                                                                sym("let"),
                                                                                                [[sym("e"), sym("i64"), sym("p")]],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [sym("<="), [sym("+"), sym("e"), 8], sym("slen")],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [
                                                                                                            [
                                                                                                                sym("v0"),
                                                                                                                sym("i64"),
                                                                                                                [sym("xor"), [sym("load"), sym("i64"), sym("sp0"), sym("e")], 3472328296227680304]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("if"),
                                                                                                            [
                                                                                                                sym("!="),
                                                                                                                [
                                                                                                                    sym("and"),
                                                                                                                    [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038]],
                                                                                                                    -1085102592571150096
                                                                                                                ],
                                                                                                                0
                                                                                                            ],
                                                                                                            [sym("break")]
                                                                                                        ],
                                                                                                        [sym("set!"), sym("e"), [sym("+"), sym("e"), 8]]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [
                                                                                                        sym("and"),
                                                                                                        [sym("<"), sym("e"), sym("slen")],
                                                                                                        [
                                                                                                            sym("u<="),
                                                                                                            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("e")]], 48],
                                                                                                            9
                                                                                                        ]
                                                                                                    ],
                                                                                                    [sym("set!"), sym("e"), [sym("+"), sym("e"), 1]]
                                                                                                ],
                                                                                                [sym("tailcall"), "rt_w1n_s2n_big", sym("s"), sym("i0"), sym("e"), sym("neg")]
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [sym("call-void"), "rt_w1n_s2n_ws_fuel", [sym("+"), sym("os0"), 16], sym("slen")]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("fast"),
                                                                                sym("i64"),
                                                                                [sym("call"), "rt_w1n_parse_fixnum_fast", [sym("+"), sym("os0"), 16], sym("slen")]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), [sym("and"), sym("fast"), 7], 0],
                                                                            [sym("ret"), [sym("i64->val"), sym("fast")]]
                                                                        ],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("i"), sym("i64"), [sym("shr"), sym("fast"), 2]],
                                                                                [sym("neg"), sym("i64"), [sym("and"), [sym("shr"), sym("fast"), 1], 1]],
                                                                                [sym("rem"), sym("i64"), [sym("-"), sym("slen"), sym("i")]]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym(">"), sym("rem"), 67108864],
                                                                                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("and"), [sym(">"), sym("rem"), 18], [sym("!="), [sym("tc-load"), sym("sandbox")], 2]],
                                                                                [
                                                                                    sym("let"),
                                                                                    [
                                                                                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16]]],
                                                                                        [sym("e"), sym("i64"), sym("i")]
                                                                                    ],
                                                                                    [
                                                                                        sym("while"),
                                                                                        [sym("<="), [sym("+"), sym("e"), 8], sym("slen")],
                                                                                        [
                                                                                            sym("let"),
                                                                                            [
                                                                                                [
                                                                                                    sym("v0"),
                                                                                                    sym("i64"),
                                                                                                    [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("e")], 3472328296227680304]
                                                                                                ]
                                                                                            ],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [
                                                                                                    sym("!="),
                                                                                                    [
                                                                                                        sym("and"),
                                                                                                        [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038]],
                                                                                                        -1085102592571150096
                                                                                                    ],
                                                                                                    0
                                                                                                ],
                                                                                                [sym("break")]
                                                                                            ],
                                                                                            [sym("set!"), sym("e"), [sym("+"), sym("e"), 8]]
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("while"),
                                                                                        [
                                                                                            sym("and"),
                                                                                            [sym("<"), sym("e"), sym("slen")],
                                                                                            [
                                                                                                sym("u<="),
                                                                                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("e")]], 48],
                                                                                                9
                                                                                            ]
                                                                                        ],
                                                                                        [sym("set!"), sym("e"), [sym("+"), sym("e"), 1]]
                                                                                    ],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym(">"), [sym("-"), sym("e"), sym("i")], 18],
                                                                                        [sym("tailcall"), "rt_w1n_s2n_big", sym("s"), sym("i"), sym("e"), sym("neg")]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("acc"), sym("val"), [sym("i64->val"), 0]]],
                                                                                [
                                                                                    sym("while"),
                                                                                    [sym("<"), sym("i"), sym("slen")],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                                                                        [sym("call-void"), "rt_w1n_sb_charge", 2]
                                                                                    ],
                                                                                    [
                                                                                        sym("let*"),
                                                                                        [
                                                                                            [
                                                                                                sym("sp"),
                                                                                                sym("ptr"),
                                                                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                                                                                            ],
                                                                                            [sym("start"), sym("i64"), sym("i")],
                                                                                            [
                                                                                                sym("end"),
                                                                                                sym("i64"),
                                                                                                [
                                                                                                    sym("select"),
                                                                                                    [sym("<"), [sym("-"), sym("slen"), sym("i")], 18],
                                                                                                    sym("slen"),
                                                                                                    [sym("+"), sym("i"), 18]
                                                                                                ]
                                                                                            ],
                                                                                            [sym("chunk"), sym("i64"), 0]
                                                                                        ],
                                                                                        [
                                                                                            sym("while"),
                                                                                            [sym("<="), [sym("+"), sym("i"), 8], sym("end")],
                                                                                            [
                                                                                                sym("let"),
                                                                                                [
                                                                                                    [
                                                                                                        sym("v0"),
                                                                                                        sym("i64"),
                                                                                                        [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("if"),
                                                                                                    [
                                                                                                        sym("!="),
                                                                                                        [
                                                                                                            sym("and"),
                                                                                                            [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038]],
                                                                                                            -1085102592571150096
                                                                                                        ],
                                                                                                        0
                                                                                                    ],
                                                                                                    [sym("break")]
                                                                                                ],
                                                                                                [
                                                                                                    sym("let*"),
                                                                                                    [
                                                                                                        [
                                                                                                            sym("v1"),
                                                                                                            sym("i64"),
                                                                                                            [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("v2"),
                                                                                                            sym("i64"),
                                                                                                            [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                                                        ],
                                                                                                        [sym("d8"), sym("i64"), [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]]
                                                                                                    ],
                                                                                                    [sym("set!"), sym("chunk"), [sym("+"), [sym("*"), sym("chunk"), 100000000], sym("d8")]],
                                                                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                                                                                                ]
                                                                                            ]
                                                                                        ],
                                                                                        [
                                                                                            sym("while"),
                                                                                            [sym("<"), sym("i"), sym("end")],
                                                                                            [
                                                                                                sym("let"),
                                                                                                [
                                                                                                    [
                                                                                                        sym("d"),
                                                                                                        sym("i64"),
                                                                                                        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                                                    ]
                                                                                                ],
                                                                                                [sym("if"), [sym("u>"), sym("d"), 9], [sym("break")]],
                                                                                                [sym("set!"), sym("chunk"), [sym("+"), [sym("*"), sym("chunk"), 10], sym("d")]],
                                                                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                                            ]
                                                                                        ],
                                                                                        [sym("if"), [sym("=="), sym("i"), sym("start")], [sym("break")]],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym("=="), [sym("val->i64"), sym("acc")], 0],
                                                                                            [sym("set!"), sym("acc"), [sym("i64->val"), [sym("shl"), sym("chunk"), 3]]],
                                                                                            [
                                                                                                sym("let*"),
                                                                                                [
                                                                                                    [sym("k"), sym("i64"), [sym("-"), sym("i"), sym("start")]],
                                                                                                    [
                                                                                                        sym("pow10"),
                                                                                                        sym("ptr"),
                                                                                                        [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_pow10_u64"]]]
                                                                                                    ],
                                                                                                    [sym("power"), sym("i64"), [sym("loadx"), sym("i64"), sym("pow10"), sym("k"), 8, 0]],
                                                                                                    [
                                                                                                        sym("scaled"),
                                                                                                        sym("val"),
                                                                                                        [sym("call"), "rt_mul2", sym("acc"), [sym("i64->val"), [sym("shl"), sym("power"), 3]]]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("if"),
                                                                                                    [sym("!="), sym("chunk"), 0],
                                                                                                    [
                                                                                                        sym("set!"),
                                                                                                        sym("acc"),
                                                                                                        [sym("call"), "rt_add2", sym("scaled"), [sym("i64->val"), [sym("shl"), sym("chunk"), 3]]]
                                                                                                    ],
                                                                                                    [sym("set!"), sym("acc"), sym("scaled")]
                                                                                                ]
                                                                                            ]
                                                                                        ],
                                                                                        [sym("if"), [sym("<"), sym("i"), sym("end")], [sym("break")]]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("and"), [sym("!="), sym("neg"), 0], [sym("!="), [sym("val->i64"), sym("acc")], 0]],
                                                                                    [sym("tailcall"), "rt_neg", sym("acc")],
                                                                                    [sym("ret"), sym("acc")]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_s2n_big",
                                                            [
                                                                [sym("s"), sym("val")],
                                                                [sym("i0_in"), sym("i64")],
                                                                [sym("e"), sym("i64")],
                                                                [sym("neg"), sym("i64")]
                                                            ],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("sp0"),
                                                                        sym("ptr"),
                                                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                                                                    ],
                                                                    [sym("i0"), sym("i64"), sym("i0_in")]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("<"), sym("i0"), sym("e")],
                                                                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("i0")]], 48]
                                                                    ],
                                                                    [sym("set!"), sym("i0"), [sym("+"), sym("i0"), 1]]
                                                                ],
                                                                [sym("if"), [sym(">="), sym("i0"), sym("e")], [sym("ret"), [sym("i64->val"), 0]]],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("d"), sym("i64"), [sym("-"), sym("e"), sym("i0")]]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("u<="), sym("d"), 20],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("n18"), sym("i64"), [sym("select"), [sym("u<"), sym("d"), 18], sym("d"), 18]],
                                                                                [sym("lim"), sym("i64"), [sym("+"), sym("i0"), sym("n18")]],
                                                                                [sym("p"), sym("i64"), sym("i0")],
                                                                                [sym("u"), sym("i64"), 0]
                                                                            ],
                                                                            [
                                                                                sym("while"),
                                                                                [sym("<="), [sym("+"), sym("p"), 8], sym("lim")],
                                                                                [
                                                                                    sym("let*"),
                                                                                    [
                                                                                        [
                                                                                            sym("v0"),
                                                                                            sym("i64"),
                                                                                            [sym("xor"), [sym("load"), sym("i64"), sym("sp0"), sym("p")], 3472328296227680304]
                                                                                        ],
                                                                                        [
                                                                                            sym("v1"),
                                                                                            sym("i64"),
                                                                                            [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                                        ],
                                                                                        [
                                                                                            sym("v2"),
                                                                                            sym("i64"),
                                                                                            [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("set!"),
                                                                                        sym("u"),
                                                                                        [sym("+"), [sym("*"), sym("u"), 100000000], [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]]
                                                                                    ],
                                                                                    [sym("set!"), sym("p"), [sym("+"), sym("p"), 8]]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("while"),
                                                                                [sym("<"), sym("p"), sym("lim")],
                                                                                [
                                                                                    sym("set!"),
                                                                                    sym("u"),
                                                                                    [
                                                                                        sym("+"),
                                                                                        [sym("*"), sym("u"), 10],
                                                                                        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48]
                                                                                    ]
                                                                                ],
                                                                                [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("u<="), sym("d"), 18],
                                                                                [
                                                                                    sym("ret"),
                                                                                    [
                                                                                        sym("i64->val"),
                                                                                        [sym("shl"), [sym("select"), [sym("!="), sym("neg"), 0], [sym("-"), 0, sym("u")], sym("u")], 3]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("u"),
                                                                                [
                                                                                    sym("+"),
                                                                                    [sym("*"), sym("u"), 10],
                                                                                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("sign"), sym("i64"), [sym("select"), [sym("!="), sym("neg"), 0], -1, 1]]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("=="), sym("d"), 19],
                                                                                    [sym("tailcall"), "rt_w1n_signed_u64", sym("u"), sym("sign")]
                                                                                ],
                                                                                [
                                                                                    sym("let"),
                                                                                    [
                                                                                        [
                                                                                            sym("d19"),
                                                                                            sym("i64"),
                                                                                            [
                                                                                                sym("-"),
                                                                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), [sym("+"), sym("p"), 1]]],
                                                                                                48
                                                                                            ]
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [
                                                                                            sym("or"),
                                                                                            [sym("u<"), sym("u"), 1844674407370955161],
                                                                                            [sym("and"), [sym("=="), sym("u"), 1844674407370955161], [sym("u<="), sym("d19"), 5]]
                                                                                        ],
                                                                                        [
                                                                                            sym("tailcall"),
                                                                                            "rt_w1n_signed_u64",
                                                                                            [sym("+"), [sym("*"), sym("u"), 10], sym("d19")],
                                                                                            sym("sign")
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("np"), sym("i64"), [sym("+"), [sym("shr"), [sym("*"), sym("d"), 1701], 15], 3]],
                                                                            [
                                                                                sym("out"),
                                                                                sym("val"),
                                                                                [
                                                                                    sym("call"),
                                                                                    "rt_alloc_big",
                                                                                    [sym("shl"), sym("np"), 1],
                                                                                    [sym("select"), [sym("!="), sym("neg"), 0], -1, 1]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("pow10"),
                                                                                sym("ptr"),
                                                                                [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_pow10_u64"]]]
                                                                            ],
                                                                            [sym("cur_p"), sym("i64"), 0],
                                                                            [sym("i"), sym("i64"), sym("i0")],
                                                                            [
                                                                                sym("k"),
                                                                                sym("i64"),
                                                                                [sym("-"), sym("d"), [sym("*"), 18, [sym("udiv"), [sym("-"), sym("d"), 1], 18]]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("<"), sym("i"), sym("e")],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [
                                                                                        sym("sp"),
                                                                                        sym("ptr"),
                                                                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                                                                                    ],
                                                                                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                                                                                    [sym("cend"), sym("i64"), [sym("+"), sym("i"), sym("k")]],
                                                                                    [sym("chunk"), sym("i64"), 0]
                                                                                ],
                                                                                [
                                                                                    sym("while"),
                                                                                    [sym("<="), [sym("+"), sym("i"), 8], sym("cend")],
                                                                                    [
                                                                                        sym("let*"),
                                                                                        [
                                                                                            [
                                                                                                sym("v0"),
                                                                                                sym("i64"),
                                                                                                [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304]
                                                                                            ],
                                                                                            [
                                                                                                sym("v1"),
                                                                                                sym("i64"),
                                                                                                [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                                            ],
                                                                                            [
                                                                                                sym("v2"),
                                                                                                sym("i64"),
                                                                                                [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                                            ]
                                                                                        ],
                                                                                        [
                                                                                            sym("set!"),
                                                                                            sym("chunk"),
                                                                                            [
                                                                                                sym("+"),
                                                                                                [sym("*"), sym("chunk"), 100000000],
                                                                                                [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]
                                                                                            ]
                                                                                        ],
                                                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("while"),
                                                                                    [sym("<"), sym("i"), sym("cend")],
                                                                                    [
                                                                                        sym("set!"),
                                                                                        sym("chunk"),
                                                                                        [
                                                                                            sym("+"),
                                                                                            [sym("*"), sym("chunk"), 10],
                                                                                            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                                        ]
                                                                                    ],
                                                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                                ],
                                                                                [
                                                                                    sym("let"),
                                                                                    [
                                                                                        [sym("m"), sym("i64"), [sym("loadx"), sym("i64"), sym("pow10"), sym("k"), 8, 0]],
                                                                                        [sym("j"), sym("i64"), 0],
                                                                                        [sym("carry"), sym("i64"), sym("chunk")]
                                                                                    ],
                                                                                    [
                                                                                        sym("while"),
                                                                                        [sym("u<"), sym("j"), sym("cur_p")],
                                                                                        [
                                                                                            sym("let*"),
                                                                                            [
                                                                                                [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("lp"), sym("j"), 8, 0]],
                                                                                                [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("m")]],
                                                                                                [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("m")]],
                                                                                                [True, sym("i64"), [sym("+"), sym("pl"), sym("carry")]]
                                                                                            ],
                                                                                            [sym("storex"), sym("i64"), sym("lp"), sym("j"), 8, 0, True],
                                                                                            [
                                                                                                sym("set!"),
                                                                                                sym("carry"),
                                                                                                [sym("+"), sym("ph"), [sym("select"), [sym("u<"), True, sym("pl")], 1, 0]]
                                                                                            ],
                                                                                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("!="), sym("carry"), 0],
                                                                                        [
                                                                                            sym("progn"),
                                                                                            [sym("storex"), sym("i64"), sym("lp"), sym("cur_p"), 8, 0, sym("carry")],
                                                                                            [sym("set!"), sym("cur_p"), [sym("+"), sym("cur_p"), 1]]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [sym("set!"), sym("k"), 18]
                                                                            ]
                                                                        ],
                                                                        [sym("tailcall"), "rt_big_norm", sym("out")]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_int",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                                                                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("tg"), 6]],
                                                                    [sym("ret"), sym("x")]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_b_string_to_number", sym("x")]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("tg"), 5],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0]]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), [sym("and"), sym("hdr"), 248], 216],
                                                                            [sym("tailcall"), "rt_b_f64_to_int", sym("x")]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_int"], sym("w")],
                                                                [sym("ret"), [None]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_f64_unbox",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("f64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                                                                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("tg"), 0], [sym("ret"), [sym("i64->f64"), [sym("sar"), sym("w"), 3]]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("tg"), 5],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("=="),
                                                                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                                                                            216
                                                                        ],
                                                                        [sym("ret"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_f64_unbox_slow", sym("x")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_f64_unbox_slow",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("f64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), sym("w"), 7], 6],
                                                                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [sym("bits->f64"), 0]]]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6]],
                                                                        [sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                                                                        [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]],
                                                                        [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24]]]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym(">"), sym("nl"), 0],
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("!="),
                                                                                [
                                                                                    sym("zext"),
                                                                                    sym("i64"),
                                                                                    [sym("load"), sym("i32"), sym("lp"), [sym("*"), [sym("-"), sym("nl"), 1], 4]]
                                                                                ],
                                                                                0
                                                                            ],
                                                                            [sym("break")],
                                                                            [sym("set!"), sym("nl"), [sym("-"), sym("nl"), 1]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("<="), sym("nl"), 0],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("zbits"), sym("i64"), [sym("if"), [sym("<"), sym("sign"), 0], -9223372036854775808, 0]]],
                                                                            [sym("ret"), [sym("bits->f64"), sym("zbits")]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("top_idx"), sym("i64"), [sym("-"), sym("nl"), 1]],
                                                                            [
                                                                                sym("l0"),
                                                                                sym("i64"),
                                                                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), [sym("*"), sym("top_idx"), 4]]]
                                                                            ],
                                                                            [sym("hi64"), sym("i64"), [sym("shl"), sym("l0"), 32]],
                                                                            [sym("lo32"), sym("i64"), 0],
                                                                            [sym("sticky"), sym("i64"), 0]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym(">="), sym("top_idx"), 1],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("hi64"),
                                                                                [
                                                                                    sym("or"),
                                                                                    sym("hi64"),
                                                                                    [
                                                                                        sym("zext"),
                                                                                        sym("i64"),
                                                                                        [sym("load"), sym("i32"), sym("lp"), [sym("*"), [sym("-"), sym("top_idx"), 1], 4]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym(">="), sym("top_idx"), 2],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("lo32"),
                                                                                [
                                                                                    sym("zext"),
                                                                                    sym("i64"),
                                                                                    [sym("load"), sym("i32"), sym("lp"), [sym("*"), [sym("-"), sym("top_idx"), 2], 4]]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("si"), sym("i64"), [sym("-"), sym("top_idx"), 2]]],
                                                                            [
                                                                                sym("while"),
                                                                                [sym(">"), sym("si"), 0],
                                                                                [sym("set!"), sym("si"), [sym("-"), sym("si"), 1]],
                                                                                [
                                                                                    sym("set!"),
                                                                                    sym("sticky"),
                                                                                    [
                                                                                        sym("or"),
                                                                                        sym("sticky"),
                                                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), [sym("*"), sym("si"), 4]]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("lz"), sym("i64"), [sym("clz"), sym("hi64")]],
                                                                                [
                                                                                    sym("norm64"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym(">"), sym("lz"), 0],
                                                                                        [
                                                                                            sym("or"),
                                                                                            [sym("shl"), sym("hi64"), sym("lz")],
                                                                                            [sym("shr"), sym("lo32"), [sym("-"), 32, sym("lz")]]
                                                                                        ],
                                                                                        sym("hi64")
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("rem_lo32"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym(">"), sym("lz"), 0],
                                                                                        [sym("and"), [sym("shl"), sym("lo32"), sym("lz")], 4294967295],
                                                                                        sym("lo32")
                                                                                    ]
                                                                                ],
                                                                                [sym("exp"), sym("i64"), [sym("-"), [sym("+"), [sym("shl"), sym("top_idx"), 5], 31], sym("lz")]],
                                                                                [sym("mant"), sym("i64"), [sym("shr"), sym("norm64"), 11]],
                                                                                [sym("rem11"), sym("i64"), [sym("and"), sym("norm64"), 2047]],
                                                                                [sym("rnd"), sym("i64"), [sym("shr"), sym("rem11"), 10]],
                                                                                [
                                                                                    sym("stk"),
                                                                                    sym("i64"),
                                                                                    [sym("or"), [sym("and"), sym("rem11"), 1023], [sym("or"), sym("rem_lo32"), sym("sticky")]]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), sym("rnd"), 0],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("or"), [sym("!="), sym("stk"), 0], [sym("!="), [sym("and"), sym("mant"), 1], 0]],
                                                                                    [
                                                                                        sym("progn"),
                                                                                        [sym("set!"), sym("mant"), [sym("+"), sym("mant"), 1]],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym("!="), [sym("shr"), sym("mant"), 53], 0],
                                                                                            [
                                                                                                sym("progn"),
                                                                                                [sym("set!"), sym("mant"), [sym("shr"), sym("mant"), 1]],
                                                                                                [sym("set!"), sym("exp"), [sym("+"), sym("exp"), 1]]
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [sym("bexp"), sym("i64"), [sym("+"), sym("exp"), 1023]],
                                                                                    [
                                                                                        sym("fbits"),
                                                                                        sym("i64"),
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym(">="), sym("bexp"), 2047],
                                                                                            9218868437227405312,
                                                                                            [sym("or"), [sym("shl"), sym("bexp"), 52], [sym("and"), sym("mant"), 4503599627370495]]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("<"), sym("sign"), 0],
                                                                                    [sym("set!"), sym("fbits"), [sym("xor"), sym("fbits"), -9223372036854775808]]
                                                                                ],
                                                                                [sym("ret"), [sym("bits->f64"), sym("fbits")]]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_f64p",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                                                                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 5], [sym("ret"), [None]]],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("=="),
                                                                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                                                                        216
                                                                    ],
                                                                    [sym("ret"), [sym("true")]],
                                                                    [sym("ret"), [None]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_f64_sqrt",
                                                            [[sym("a"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [[sym("fa"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("a")]]],
                                                                [sym("tailcall"), "rt_f64_box", [sym("fsqrt"), sym("fa")]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_f64_to_int",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("f"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("x")]],
                                                                    [sym("bits"), sym("i64"), [sym("f64->bits"), sym("f")]],
                                                                    [sym("abs_bits"), sym("i64"), [sym("and"), sym("bits"), 9223372036854775807]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("u>="), sym("abs_bits"), 4890909195324358656],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("bits"), -4332462841530417152],
                                                                            [sym("tailcall"), "rt_i64_to_val", -9223372036854775808]
                                                                        ],
                                                                        [sym("call-void"), "rt_err_f64_int"],
                                                                        [sym("ret"), [None]]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_i64_to_val", [sym("f64->i64"), sym("f")]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_f64_pow10",
                                                            [[sym("e"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("f64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("u<="), sym("e"), 22],
                                                                [
                                                                    sym("ret"),
                                                                    [
                                                                        sym("loadx"),
                                                                        sym("f64"),
                                                                        [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                                                                        sym("e"),
                                                                        8,
                                                                        0
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("res"), sym("f64"), [sym("bits->f64"), 4607182418800017408]],
                                                                    [sym("cur"), sym("f64"), [sym("bits->f64"), 4621819117588971520]],
                                                                    [sym("n"), sym("i64"), sym("e")]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym(">"), sym("n"), 0],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("!="), [sym("and"), sym("n"), 1], 0],
                                                                        [sym("set!"), sym("res"), [sym("fmul"), sym("res"), sym("cur")]]
                                                                    ],
                                                                    [sym("set!"), sym("n"), [sym("shr"), sym("n"), 1]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym(">"), sym("n"), 0],
                                                                        [sym("set!"), sym("cur"), [sym("fmul"), sym("cur"), sym("cur")]]
                                                                    ]
                                                                ],
                                                                [sym("ret"), sym("res")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_f64",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                                                                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("tg"), 0],
                                                                    [sym("tailcall"), "rt_f64_box", [sym("i64->f64"), [sym("sar"), sym("w"), 3]]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("tg"), 5],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("!="),
                                                                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                                                                                216
                                                                            ],
                                                                            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                                                                        ],
                                                                        [sym("ret"), sym("x")]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("tg"), 6],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("f"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("x")]]],
                                                                        [sym("tailcall"), "rt_f64_box", sym("f")]
                                                                    ]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_f64_parse_str", sym("x")]],
                                                                [sym("call-void"), "rt_err_not_num"],
                                                                [sym("ret"), [None]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_ryu_ent_mv",
                                                            [[sym("q"), sym("i64")], [sym("is_inv"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("i64"), sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("u<"), sym("q"), 64],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [
                                                                            sym("base"),
                                                                            sym("i64"),
                                                                            [
                                                                                sym("if"),
                                                                                [sym("=="), sym("is_inv"), 0],
                                                                                [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_pos"]],
                                                                                [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_inv"]]
                                                                            ]
                                                                        ],
                                                                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("base"), [sym("shl"), sym("q"), 4]]]]
                                                                    ],
                                                                    [sym("ret"), [sym("load"), sym("i64"), sym("p"), 0], [sym("load"), sym("i64"), sym("p"), 8]]
                                                                ]
                                                            ],
                                                            [sym("tailcall"), "rt_w1n_ryu_ent_cold", sym("q"), sym("is_inv")]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_ryu_ent_cold",
                                                            [[sym("q"), sym("i64")], [sym("is_inv"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("i64"), sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("rem"), sym("i64"), 0],
                                                                    [sym("blo"), sym("i64"), 0],
                                                                    [sym("bhi"), sym("i64"), 0],
                                                                    [sym("delta"), sym("i64"), 0],
                                                                    [sym("corr"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("is_inv"), 0],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("bsp_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_bsp"]]],
                                                                            [sym("bsp_p"), sym("ptr"), [sym("i64->ptr"), sym("bsp_a")]],
                                                                            [sym("bi"), sym("i64"), [sym("shr"), [sym("*"), sym("q"), 2521], 16]],
                                                                            [sym("bq"), sym("i64"), [sym("*"), sym("bi"), 26]]
                                                                        ],
                                                                        [sym("set!"), sym("rem"), [sym("-"), sym("q"), sym("bq")]],
                                                                        [sym("set!"), sym("blo"), [sym("load"), sym("i64"), sym("bsp_p"), [sym("*"), sym("bi"), 16]]],
                                                                        [
                                                                            sym("set!"),
                                                                            sym("bhi"),
                                                                            [sym("load"), sym("i64"), sym("bsp_p"), [sym("+"), [sym("*"), sym("bi"), 16], 8]]
                                                                        ],
                                                                        [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("blo"), sym("bhi")]],
                                                                        [
                                                                            sym("set!"),
                                                                            sym("delta"),
                                                                            [
                                                                                sym("-"),
                                                                                [sym("shr"), [sym("*"), sym("q"), 1217359], 19],
                                                                                [sym("shr"), [sym("*"), sym("bq"), 1217359], 19]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("csp_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_csp"]]],
                                                                                [
                                                                                    sym("cw"),
                                                                                    sym("i64"),
                                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("csp_a")], [sym("*"), [sym("shr"), sym("q"), 5], 8]]
                                                                                ],
                                                                                [sym("sh"), sym("i64"), [sym("shl"), [sym("and"), sym("q"), 31], 1]]
                                                                            ],
                                                                            [sym("set!"), sym("corr"), [sym("and"), [sym("shr"), sym("cw"), sym("sh")], 3]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("binv_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_binv"]]],
                                                                            [sym("binv_p"), sym("ptr"), [sym("i64->ptr"), sym("binv_a")]],
                                                                            [sym("bi"), sym("i64"), [sym("shr"), [sym("*"), [sym("+"), sym("q"), 25], 2521], 16]],
                                                                            [sym("bq"), sym("i64"), [sym("*"), sym("bi"), 26]]
                                                                        ],
                                                                        [sym("set!"), sym("rem"), [sym("-"), sym("bq"), sym("q")]],
                                                                        [sym("set!"), sym("blo"), [sym("load"), sym("i64"), sym("binv_p"), [sym("*"), sym("bi"), 16]]],
                                                                        [
                                                                            sym("set!"),
                                                                            sym("bhi"),
                                                                            [sym("load"), sym("i64"), sym("binv_p"), [sym("+"), [sym("*"), sym("bi"), 16], 8]]
                                                                        ],
                                                                        [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("blo"), sym("bhi")]],
                                                                        [
                                                                            sym("set!"),
                                                                            sym("delta"),
                                                                            [
                                                                                sym("-"),
                                                                                [sym("shr"), [sym("*"), sym("bq"), 1217359], 19],
                                                                                [sym("shr"), [sym("*"), sym("q"), 1217359], 19]
                                                                            ]
                                                                        ],
                                                                        [sym("if"), [sym("=="), sym("blo"), 0], [sym("set!"), sym("bhi"), [sym("-"), sym("bhi"), 1]]],
                                                                        [sym("set!"), sym("blo"), [sym("-"), sym("blo"), 1]],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("cinv_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_cinv"]]],
                                                                                [
                                                                                    sym("cw"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("load"),
                                                                                        sym("i64"),
                                                                                        [sym("i64->ptr"), sym("cinv_a")],
                                                                                        [sym("*"), [sym("shr"), sym("q"), 5], 8]
                                                                                    ]
                                                                                ],
                                                                                [sym("sh"), sym("i64"), [sym("shl"), [sym("and"), sym("q"), 31], 1]]
                                                                            ],
                                                                            [sym("set!"), sym("corr"), [sym("+"), [sym("and"), [sym("shr"), sym("cw"), sym("sh")], 3], 1]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("p5_p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_p5"]]]],
                                                                        [sym("p5"), sym("i64"), [sym("loadx"), sym("i64"), sym("p5_p"), sym("rem"), 8, 0]],
                                                                        [sym("p0_lo"), sym("i64"), [sym("*"), sym("blo"), sym("p5")]],
                                                                        [sym("p0_hi"), sym("i64"), [sym("umulh"), sym("blo"), sym("p5")]],
                                                                        [sym("p1_lo"), sym("i64"), [sym("*"), sym("bhi"), sym("p5")]],
                                                                        [sym("p1_hi"), sym("i64"), [sym("umulh"), sym("bhi"), sym("p5")]],
                                                                        [sym("mid"), sym("i64"), [sym("+"), sym("p0_hi"), sym("p1_lo")]],
                                                                        [sym("carry"), sym("i64"), [sym("if"), [sym("u<"), sym("mid"), sym("p0_hi")], 1, 0]],
                                                                        [sym("top"), sym("i64"), [sym("+"), sym("p1_hi"), sym("carry")]],
                                                                        [sym("sh_inv"), sym("i64"), [sym("-"), 64, sym("delta")]],
                                                                        [
                                                                            sym("r_lo"),
                                                                            sym("i64"),
                                                                            [sym("or"), [sym("shr"), sym("p0_lo"), sym("delta")], [sym("shl"), sym("mid"), sym("sh_inv")]]
                                                                        ],
                                                                        [
                                                                            sym("r_hi"),
                                                                            sym("i64"),
                                                                            [sym("or"), [sym("shr"), sym("mid"), sym("delta")], [sym("shl"), sym("top"), sym("sh_inv")]]
                                                                        ],
                                                                        [sym("f_lo"), sym("i64"), [sym("+"), sym("r_lo"), sym("corr")]],
                                                                        [
                                                                            sym("f_hi"),
                                                                            sym("i64"),
                                                                            [sym("+"), sym("r_hi"), [sym("if"), [sym("u<"), sym("f_lo"), sym("r_lo")], 1, 0]]
                                                                        ]
                                                                    ],
                                                                    [sym("ret"), sym("f_lo"), sym("f_hi")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_ryu_shorten",
                                                            [
                                                                [sym("vr"), sym("i64")],
                                                                [sym("vp"), sym("i64")],
                                                                [sym("vm"), sym("i64")],
                                                                [sym("jf"), sym("i64")],
                                                                [sym("buf"), sym("ptr")]
                                                            ],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("!="), [sym("and"), sym("jf"), 3072], 0],
                                                                [sym("tailcall"), "rt_ryu_shorten_slow", sym("vr"), sym("vp"), sym("vm"), sym("jf"), sym("buf")]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("qvp0"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), -3689348814741910323], 3]],
                                                                    [sym("qvm0"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), -3689348814741910323], 3]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("u<="), sym("qvp0"), sym("qvm0")],
                                                                    [
                                                                        sym("tailcall"),
                                                                        "rt_ryu_emit_digits",
                                                                        [sym("+"), sym("vr"), [sym("select"), [sym("=="), sym("vr"), sym("vm")], 1, 0]],
                                                                        [sym("sar"), sym("jf"), 16],
                                                                        [sym("and"), [sym("shr"), sym("jf"), 8], 1],
                                                                        sym("buf")
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [sym("qvp1"), sym("i64"), [sym("shr"), [sym("umulh"), sym("qvp0"), -3689348814741910323], 3]],
                                                                        [sym("qvm1"), sym("i64"), [sym("shr"), [sym("umulh"), sym("qvm0"), -3689348814741910323], 3]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("u<="), sym("qvp1"), sym("qvm1")],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("qvr0"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), -3689348814741910323], 3]],
                                                                                [
                                                                                    sym("ru0"),
                                                                                    sym("i64"),
                                                                                    [sym("select"), [sym("u>="), [sym("-"), sym("vr"), [sym("*"), sym("qvr0"), 10]], 5], 1, 0]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("tailcall"),
                                                                                "rt_ryu_emit_digits",
                                                                                [sym("+"), sym("qvr0"), [sym("select"), [sym("=="), sym("qvr0"), sym("qvm0")], 1, sym("ru0")]],
                                                                                [sym("+"), [sym("sar"), sym("jf"), 16], 1],
                                                                                [sym("and"), [sym("shr"), sym("jf"), 8], 1],
                                                                                sym("buf")
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("qvr0"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), -3689348814741910323], 3]],
                                                                            [sym("qvp2"), sym("i64"), [sym("shr"), [sym("umulh"), sym("qvp1"), -3689348814741910323], 3]],
                                                                            [sym("qvm2"), sym("i64"), [sym("shr"), [sym("umulh"), sym("qvm1"), -3689348814741910323], 3]]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("u<="), sym("qvp2"), sym("qvm2")],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [sym("qvr1"), sym("i64"), [sym("shr"), [sym("umulh"), sym("qvr0"), -3689348814741910323], 3]],
                                                                                    [
                                                                                        sym("ru1"),
                                                                                        sym("i64"),
                                                                                        [sym("select"), [sym("u>="), [sym("-"), sym("qvr0"), [sym("*"), sym("qvr1"), 10]], 5], 1, 0]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("tailcall"),
                                                                                    "rt_ryu_emit_digits",
                                                                                    [sym("+"), sym("qvr1"), [sym("select"), [sym("=="), sym("qvr1"), sym("qvm1")], 1, sym("ru1")]],
                                                                                    [sym("+"), [sym("sar"), sym("jf"), 16], 2],
                                                                                    [sym("and"), [sym("shr"), sym("jf"), 8], 1],
                                                                                    sym("buf")
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("tailcall"),
                                                                            "rt_w1n_ryu_shorten_long",
                                                                            [sym("shr"), [sym("umulh"), sym("qvr0"), -3689348814741910323], 3],
                                                                            sym("qvp1"),
                                                                            sym("qvm1"),
                                                                            [sym("+"), sym("jf"), 131072],
                                                                            sym("buf")
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_ryu_shorten_long",
                                                            [
                                                                [sym("vr_in"), sym("i64")],
                                                                [sym("vp_in"), sym("i64")],
                                                                [sym("vm_in"), sym("i64")],
                                                                [sym("jf_in"), sym("i64")],
                                                                [sym("buf"), sym("ptr")]
                                                            ],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("vr"), sym("i64"), sym("vr_in")],
                                                                    [sym("vp"), sym("i64"), sym("vp_in")],
                                                                    [sym("vm"), sym("i64"), sym("vm_in")],
                                                                    [sym("jf"), sym("i64"), sym("jf_in")],
                                                                    [sym("round_up"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("=="), 1, 1],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), -6067343680855748867], 26]],
                                                                            [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), -6067343680855748867], 26]]
                                                                        ],
                                                                        [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), -6067343680855748867], 26]]],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("round_up"),
                                                                                [
                                                                                    sym("select"),
                                                                                    [sym("u>="), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 100000000]], 50000000],
                                                                                    1,
                                                                                    0
                                                                                ]
                                                                            ],
                                                                            [sym("set!"), sym("vr"), sym("qvr")],
                                                                            [sym("set!"), sym("vp"), sym("qvp")],
                                                                            [sym("set!"), sym("vm"), sym("qvm")],
                                                                            [sym("set!"), sym("jf"), [sym("+"), sym("jf"), 524288]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), 3777893186295716171], 11]],
                                                                        [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), 3777893186295716171], 11]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("u>"), sym("qvp"), sym("qvm")],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), 3777893186295716171], 11]]],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("round_up"),
                                                                                [sym("select"), [sym("u>="), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 10000]], 5000], 1, 0]
                                                                            ],
                                                                            [sym("set!"), sym("vr"), sym("qvr")],
                                                                            [sym("set!"), sym("vp"), sym("qvp")],
                                                                            [sym("set!"), sym("vm"), sym("qvm")],
                                                                            [sym("set!"), sym("jf"), [sym("+"), sym("jf"), 262144]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [
                                                                            sym("qvp"),
                                                                            sym("i64"),
                                                                            [sym("shr"), [sym("umulh"), [sym("shr"), sym("vp"), 2], 2951479051793528259], 2]
                                                                        ],
                                                                        [
                                                                            sym("qvm"),
                                                                            sym("i64"),
                                                                            [sym("shr"), [sym("umulh"), [sym("shr"), sym("vm"), 2], 2951479051793528259], 2]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("u>"), sym("qvp"), sym("qvm")],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("qvr"),
                                                                                    sym("i64"),
                                                                                    [sym("shr"), [sym("umulh"), [sym("shr"), sym("vr"), 2], 2951479051793528259], 2]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("round_up"),
                                                                                [sym("select"), [sym("u>="), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 100]], 50], 1, 0]
                                                                            ],
                                                                            [sym("set!"), sym("vr"), sym("qvr")],
                                                                            [sym("set!"), sym("vp"), sym("qvp")],
                                                                            [sym("set!"), sym("vm"), sym("qvm")],
                                                                            [sym("set!"), sym("jf"), [sym("+"), sym("jf"), 131072]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), -3689348814741910323], 3]],
                                                                        [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), -3689348814741910323], 3]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("u>"), sym("qvp"), sym("qvm")],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), -3689348814741910323], 3]]],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("round_up"),
                                                                                [sym("select"), [sym("u>="), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 10]], 5], 1, 0]
                                                                            ],
                                                                            [sym("set!"), sym("vr"), sym("qvr")],
                                                                            [sym("set!"), sym("vp"), sym("qvp")],
                                                                            [sym("set!"), sym("vm"), sym("qvm")],
                                                                            [sym("set!"), sym("jf"), [sym("+"), sym("jf"), 65536]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("tailcall"),
                                                                    "rt_ryu_emit_digits",
                                                                    [sym("+"), sym("vr"), [sym("select"), [sym("=="), sym("vr"), sym("vm")], 1, sym("round_up")]],
                                                                    [sym("sar"), sym("jf"), 16],
                                                                    [sym("and"), [sym("shr"), sym("jf"), 8], 1],
                                                                    sym("buf")
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_ryu_shorten_slow",
                                                            [
                                                                [sym("vr_in"), sym("i64")],
                                                                [sym("vp_in"), sym("i64")],
                                                                [sym("vm_in"), sym("i64")],
                                                                [sym("jf"), sym("i64")],
                                                                [sym("buf"), sym("ptr")]
                                                            ],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("vr"), sym("i64"), sym("vr_in")],
                                                                    [sym("vp"), sym("i64"), sym("vp_in")],
                                                                    [sym("vm"), sym("i64"), sym("vm_in")],
                                                                    [sym("even"), sym("i64"), [sym("and"), [sym("shr"), sym("jf"), 9], 1]],
                                                                    [sym("vr_tz"), sym("i64"), [sym("and"), [sym("shr"), sym("jf"), 10], 1]],
                                                                    [sym("vm_tz"), sym("i64"), [sym("and"), [sym("shr"), sym("jf"), 11], 1]],
                                                                    [sym("removed"), sym("i64"), 0],
                                                                    [sym("last_rem"), sym("i64"), 0],
                                                                    [sym("m10"), sym("i64"), -3689348814741910323]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("=="), 1, 1],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), -6067343680855748867], 26]],
                                                                            [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), -6067343680855748867], 26]]
                                                                        ],
                                                                        [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), -6067343680855748867], 26]],
                                                                                [sym("rvr"), sym("i64"), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 100000000]]],
                                                                                [sym("top"), sym("i64"), [sym("udiv"), sym("rvr"), 10000000]]
                                                                            ],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("vm_tz"),
                                                                                [sym("select"), [sym("=="), sym("vm"), [sym("*"), sym("qvm"), 100000000]], sym("vm_tz"), 0]
                                                                            ],
                                                                            [
                                                                                sym("set!"),
                                                                                sym("vr_tz"),
                                                                                [
                                                                                    sym("select"),
                                                                                    [
                                                                                        sym("and"),
                                                                                        [sym("=="), sym("last_rem"), 0],
                                                                                        [sym("=="), sym("rvr"), [sym("*"), sym("top"), 10000000]]
                                                                                    ],
                                                                                    sym("vr_tz"),
                                                                                    0
                                                                                ]
                                                                            ],
                                                                            [sym("set!"), sym("last_rem"), sym("top")],
                                                                            [sym("set!"), sym("vr"), sym("qvr")],
                                                                            [sym("set!"), sym("vp"), sym("qvp")],
                                                                            [sym("set!"), sym("vm"), sym("qvm")],
                                                                            [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 8]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("=="), 1, 1],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), sym("m10")], 3]],
                                                                            [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), sym("m10")], 3]]
                                                                        ],
                                                                        [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("vm_rem"), sym("i64"), [sym("-"), sym("vm"), [sym("*"), sym("qvm"), 10]]],
                                                                                [sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), sym("m10")], 3]],
                                                                                [sym("vr_rem"), sym("i64"), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 10]]]
                                                                            ],
                                                                            [sym("set!"), sym("vm_tz"), [sym("select"), [sym("=="), sym("vm_rem"), 0], sym("vm_tz"), 0]],
                                                                            [sym("set!"), sym("vr_tz"), [sym("select"), [sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0]],
                                                                            [sym("set!"), sym("last_rem"), sym("vr_rem")],
                                                                            [sym("set!"), sym("vr"), sym("qvr")],
                                                                            [sym("set!"), sym("vp"), sym("qvp")],
                                                                            [sym("set!"), sym("vm"), sym("qvm")],
                                                                            [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), sym("vm_tz"), 0],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("=="), 1, 1],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), sym("m10")], 3]],
                                                                                [sym("vm_rem"), sym("i64"), [sym("-"), sym("vm"), [sym("*"), sym("qvm"), 10]]]
                                                                            ],
                                                                            [sym("if"), [sym("!="), sym("vm_rem"), 0], [sym("break")]],
                                                                            [sym("set!"), sym("vr_tz"), [sym("select"), [sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0]],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), sym("m10")], 3]],
                                                                                    [sym("vr_rem"), sym("i64"), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 10]]],
                                                                                    [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), sym("m10")], 3]]
                                                                                ],
                                                                                [sym("set!"), sym("last_rem"), sym("vr_rem")],
                                                                                [sym("set!"), sym("vr"), sym("qvr")],
                                                                                [sym("set!"), sym("vp"), sym("qvp")],
                                                                                [sym("set!"), sym("vm"), sym("qvm")],
                                                                                [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1]]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("!="), sym("vr_tz"), 0],
                                                                        [sym("=="), sym("last_rem"), 5],
                                                                        [sym("=="), [sym("and"), sym("vr"), 1], 0]
                                                                    ],
                                                                    [sym("set!"), sym("last_rem"), 4]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("or"),
                                                                        [
                                                                            sym("and"),
                                                                            [sym("=="), sym("vr"), sym("vm")],
                                                                            [sym("or"), [sym("=="), sym("even"), 0], [sym("=="), sym("vm_tz"), 0]]
                                                                        ],
                                                                        [sym("u>="), sym("last_rem"), 5]
                                                                    ],
                                                                    [sym("set!"), sym("vr"), [sym("+"), sym("vr"), 1]]
                                                                ],
                                                                [
                                                                    sym("tailcall"),
                                                                    "rt_ryu_emit_digits",
                                                                    sym("vr"),
                                                                    [sym("+"), [sym("sar"), sym("jf"), 16], sym("removed")],
                                                                    [sym("and"), [sym("shr"), sym("jf"), 8], 1],
                                                                    sym("buf")
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_f64_to_str_raw",
                                                            [[sym("f"), sym("f64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("bits"), sym("i64"), [sym("f64->bits"), sym("f")]],
                                                                    [sym("sign"), sym("i64"), [sym("shr"), sym("bits"), 63]],
                                                                    [sym("abs_bits"), sym("i64"), [sym("and"), sym("bits"), 9223372036854775807]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("u>="), [sym("-"), sym("abs_bits"), 1], 9218868437227405311],
                                                                    [sym("tailcall"), "rt_w1n_f64_str_special", sym("abs_bits"), sym("sign")]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [[sym("cur"), sym("i64"), [sym("hp-get")]], [sym("chk"), sym("i64"), [sym("+"), sym("cur"), 48]]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("u>="), sym("chk"), sym("cur")], [sym("u<="), sym("chk"), [sym("hl-get")]]],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [
                                                                                    sym("len"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("call"),
                                                                                        "rt_ryu_format",
                                                                                        sym("abs_bits"),
                                                                                        sym("sign"),
                                                                                        [sym("i64->ptr"), [sym("+"), sym("cur"), 16]]
                                                                                    ]
                                                                                ],
                                                                                [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("len"), 24], -8]],
                                                                                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]
                                                                            ],
                                                                            [sym("hp-set"), [sym("+"), sym("cur"), sym("totb")]],
                                                                            [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16]],
                                                                            [sym("store"), sym("i64"), sym("pp"), 8, sym("len")],
                                                                            [sym("store"), sym("i64"), sym("pp"), [sym("+"), 16, sym("len")], 0],
                                                                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_w1n_f64_str_slow", sym("abs_bits"), sym("sign")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_f64_str_special",
                                                            [[sym("abs_bits"), sym("i64")], [sym("sign"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("u>"), sym("abs_bits"), 9218868437227405312],
                                                                [sym("ret"), [sym("data"), "rt_d_nan"]]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("abs_bits"), 9218868437227405312],
                                                                [
                                                                    sym("ret"),
                                                                    [sym("if"), [sym("!="), sym("sign"), 0], [sym("data"), "rt_d_neg_inf"], [sym("data"), "rt_d_inf"]]
                                                                ]
                                                            ],
                                                            [
                                                                sym("ret"),
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), sym("sign"), 0],
                                                                    [sym("data"), "rt_d_neg_zero"],
                                                                    [sym("data"), "rt_d_pos_zero"]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_f64_str_slow",
                                                            [[sym("abs_bits"), sym("i64")], [sym("sign"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("buf"), sym("ptr"), [sym("ptr+"), [sym("alloca"), 48], 8]],
                                                                    [sym("buf_i"), sym("i64"), [sym("ptr->i64"), sym("buf")]],
                                                                    [sym("len"), sym("i64"), [sym("call"), "rt_ryu_format", sym("abs_bits"), sym("sign"), sym("buf")]],
                                                                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("len")]],
                                                                    [sym("src"), sym("ptr"), [sym("i64->ptr"), sym("buf_i")]]
                                                                ],
                                                                [
                                                                    sym("memcpy"),
                                                                    [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14]],
                                                                    sym("src"),
                                                                    sym("len")
                                                                ],
                                                                [sym("ret"), sym("out")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_b_f64_to_str",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                                                                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("tg"), 5],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]]]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), 0], 248], 216],
                                                                            [sym("tailcall"), "rt_f64_to_str_raw", [sym("load"), sym("f64"), sym("p"), 8]]
                                                                        ],
                                                                        [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("tg"), 0],
                                                                    [sym("tailcall"), "rt_f64_to_str_raw", [sym("i64->f64"), [sym("sar"), sym("w"), 3]]]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("tg"), 6], [sym("tailcall"), "rt_w1n_f64_str_big", sym("x")]],
                                                                [sym("tailcall"), "rt_w1n_fmt_bad"]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_f64_str_big",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("tailcall"), "rt_f64_to_str_raw", [sym("call"), "rt_f64_unbox", sym("x")]]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_el_core",
                                                            [[sym("w0"), sym("i64")], [sym("q"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("lz"), sym("i64"), [sym("clz"), sym("w0")]],
                                                                    [sym("w"), sym("i64"), [sym("shl"), sym("w0"), sym("lz")]],
                                                                    [sym("exp2_base"), sym("i64"), 0],
                                                                    [sym("elo"), sym("i64"), 0],
                                                                    [sym("ehi"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym(">="), sym("q"), 0],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("k"), sym("i64"), [sym("+"), [sym("shr"), [sym("*"), sym("q"), 1217359], 19], 1]]],
                                                                        [
                                                                            sym("set!"),
                                                                            sym("exp2_base"),
                                                                            [sym("+"), [sym("-"), [sym("+"), sym("k"), sym("q")], sym("lz")], 10]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("u<"), sym("q"), 64],
                                                                            [
                                                                                sym("let"),
                                                                                [
                                                                                    [
                                                                                        sym("ep"),
                                                                                        sym("ptr"),
                                                                                        [
                                                                                            sym("i64->ptr"),
                                                                                            [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_pos"]], [sym("shl"), sym("q"), 4]]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [sym("set!"), sym("elo"), [sym("load"), sym("i64"), sym("ep"), 0]],
                                                                                [sym("set!"), sym("ehi"), [sym("load"), sym("i64"), sym("ep"), 8]]
                                                                            ],
                                                                            [
                                                                                sym("let-mv"),
                                                                                [[sym("rlo"), sym("i64")], [sym("rhi"), sym("i64")]],
                                                                                [sym("call"), "rt_w1n_ryu_ent_cold", sym("q"), 0],
                                                                                [sym("set!"), sym("elo"), sym("rlo")],
                                                                                [sym("set!"), sym("ehi"), sym("rhi")]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("ae"), sym("i64"), [sym("-"), 0, sym("q")]],
                                                                            [sym("k"), sym("i64"), [sym("+"), [sym("shr"), [sym("*"), sym("ae"), 1217359], 19], 1]]
                                                                        ],
                                                                        [
                                                                            sym("set!"),
                                                                            sym("exp2_base"),
                                                                            [sym("-"), [sym("-"), [sym("-"), 11, sym("lz")], sym("ae")], sym("k")]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("u<"), sym("ae"), 64],
                                                                            [
                                                                                sym("let"),
                                                                                [
                                                                                    [
                                                                                        sym("ep"),
                                                                                        sym("ptr"),
                                                                                        [
                                                                                            sym("i64->ptr"),
                                                                                            [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_inv"]], [sym("shl"), sym("ae"), 4]]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [sym("set!"), sym("elo"), [sym("load"), sym("i64"), sym("ep"), 0]],
                                                                                [sym("set!"), sym("ehi"), [sym("load"), sym("i64"), sym("ep"), 8]]
                                                                            ],
                                                                            [
                                                                                sym("let-mv"),
                                                                                [[sym("rlo"), sym("i64")], [sym("rhi"), sym("i64")]],
                                                                                [sym("call"), "rt_w1n_ryu_ent_cold", sym("ae"), 1],
                                                                                [sym("set!"), sym("elo"), sym("rlo")],
                                                                                [sym("set!"), sym("ehi"), sym("rhi")]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("hi_w"), sym("i64"), [sym("or"), [sym("shl"), sym("ehi"), 3], [sym("shr"), sym("elo"), 61]]],
                                                                        [sym("lo_w"), sym("i64"), [sym("shl"), sym("elo"), 3]],
                                                                        [sym("p0_hi"), sym("i64"), [sym("umulh"), sym("w"), sym("lo_w")]],
                                                                        [sym("p1_lo"), sym("i64"), [sym("*"), sym("w"), sym("hi_w")]],
                                                                        [sym("p1_hi"), sym("i64"), [sym("umulh"), sym("w"), sym("hi_w")]],
                                                                        [sym("mid_sum"), sym("i64"), [sym("+"), sym("p1_lo"), sym("p0_hi")]],
                                                                        [sym("carry"), sym("i64"), [sym("select"), [sym("u<"), sym("mid_sum"), sym("p1_lo")], 1, 0]],
                                                                        [sym("upper"), sym("i64"), [sym("+"), sym("p1_hi"), sym("carry")]],
                                                                        [sym("u_low9"), sym("i64"), [sym("and"), sym("upper"), 511]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("=="), sym("u_low9"), 511], [sym("u>="), sym("mid_sum"), -16]],
                                                                        [sym("ret"), -1]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("and"), [sym("=="), sym("u_low9"), 0], [sym("u<"), sym("mid_sum"), 16]],
                                                                        [sym("ret"), -1]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("msb"), sym("i64"), [sym("shr"), sym("upper"), 63]],
                                                                            [sym("bexp"), sym("i64"), [sym("+"), [sym("+"), sym("exp2_base"), sym("msb")], 1075]]
                                                                        ],
                                                                        [sym("if"), [sym("<="), sym("bexp"), 0], [sym("ret"), -1]],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("mant"), sym("i64"), [sym("shr"), sym("upper"), [sym("+"), 9, sym("msb")]]],
                                                                                [sym("half_bit"), sym("i64"), [sym("and"), sym("mant"), 1]]
                                                                            ],
                                                                            [sym("set!"), sym("mant"), [sym("shr"), [sym("+"), sym("mant"), sym("half_bit")], 1]],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), [sym("shr"), sym("mant"), 53], 0],
                                                                                [
                                                                                    sym("progn"),
                                                                                    [sym("set!"), sym("mant"), [sym("shr"), sym("mant"), 1]],
                                                                                    [sym("set!"), sym("bexp"), [sym("+"), sym("bexp"), 1]]
                                                                                ]
                                                                            ],
                                                                            [sym("if"), [sym(">="), sym("bexp"), 2047], [sym("ret"), 9218868437227405312]],
                                                                            [
                                                                                sym("ret"),
                                                                                [sym("or"), [sym("shl"), sym("bexp"), 52], [sym("and"), sym("mant"), 4503599627370495]]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_el_scan",
                                                            [[sym("s"), sym("val")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                                                                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8]],
                                                                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]]],
                                                                    [sym("i"), sym("i64"), 0],
                                                                    [sym("neg"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<"), sym("i"), sym("slen")],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("or"),
                                                                                [sym("=="), sym("c"), 32],
                                                                                [sym("=="), sym("c"), 10],
                                                                                [sym("=="), sym("c"), 9],
                                                                                [sym("=="), sym("c"), 13]
                                                                            ],
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                                                            [sym("break")]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("if"), [sym(">="), sym("i"), sym("slen")], [sym("ret"), -1]],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("=="), sym("c0"), 45],
                                                                        [sym("progn"), [sym("set!"), sym("neg"), 1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                                                                        [sym("if"), [sym("=="), sym("c0"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [sym("w"), sym("i64"), 0],
                                                                        [sym("nd"), sym("i64"), 0],
                                                                        [sym("exp_adj"), sym("i64"), 0],
                                                                        [sym("trunc_f"), sym("i64"), 0]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("<"), sym("i"), sym("slen")],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("d"),
                                                                                    sym("i64"),
                                                                                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                                ]
                                                                            ],
                                                                            [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("or"), [sym("!="), sym("nd"), 0], [sym("!="), sym("d"), 0]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("<"), sym("nd"), 19],
                                                                                    [
                                                                                        sym("progn"),
                                                                                        [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 10], sym("d")]],
                                                                                        [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1]]
                                                                                    ],
                                                                                    [
                                                                                        sym("progn"),
                                                                                        [sym("set!"), sym("exp_adj"), [sym("+"), sym("exp_adj"), 1]],
                                                                                        [sym("if"), [sym("!="), sym("d"), 0], [sym("set!"), sym("trunc_f"), 1]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("and"),
                                                                            [sym("<"), sym("i"), sym("slen")],
                                                                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 46]
                                                                        ],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                                                            [
                                                                                sym("while"),
                                                                                [sym("<"), sym("i"), sym("slen")],
                                                                                [
                                                                                    sym("let"),
                                                                                    [
                                                                                        [
                                                                                            sym("d"),
                                                                                            sym("i64"),
                                                                                            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                                        ]
                                                                                    ],
                                                                                    [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("or"), [sym("!="), sym("nd"), 0], [sym("!="), sym("d"), 0]],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym("<"), sym("nd"), 19],
                                                                                            [
                                                                                                sym("progn"),
                                                                                                [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 10], sym("d")]],
                                                                                                [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1]],
                                                                                                [sym("set!"), sym("exp_adj"), [sym("-"), sym("exp_adj"), 1]]
                                                                                            ],
                                                                                            [sym("if"), [sym("!="), sym("d"), 0], [sym("set!"), sym("trunc_f"), 1]]
                                                                                        ],
                                                                                        [sym("set!"), sym("exp_adj"), [sym("-"), sym("exp_adj"), 1]]
                                                                                    ],
                                                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("e_val"),
                                                                                sym("i64"),
                                                                                [sym("call"), "rt_w1n_scan_dec_exp", [sym("+"), sym("os"), 16], sym("slen"), sym("i")]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("q"), sym("i64"), [sym("+"), sym("exp_adj"), sym("e_val")]]],
                                                                            [sym("if"), [sym("=="), sym("w"), 0], [sym("ret"), -1]],
                                                                            [
                                                                                sym("if"),
                                                                                [sym(">"), sym("q"), 308],
                                                                                [
                                                                                    sym("ret"),
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("!="), sym("neg"), 0],
                                                                                        [sym("xor"), 9218868437227405312, -9223372036854775808],
                                                                                        9218868437227405312
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("<"), sym("q"), -342],
                                                                                [sym("ret"), [sym("if"), [sym("!="), sym("neg"), 0], -9223372036854775808, 0]]
                                                                            ],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("res"), sym("i64"), [sym("call"), "rt_el_core", sym("w"), sym("q")]]],
                                                                                [sym("if"), [sym("=="), sym("res"), -1], [sym("ret"), -1]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("!="), sym("trunc_f"), 0],
                                                                                    [
                                                                                        sym("let"),
                                                                                        [[sym("res2"), sym("i64"), [sym("call"), "rt_el_core", [sym("+"), sym("w"), 1], sym("q")]]],
                                                                                        [sym("if"), [sym("!="), sym("res"), sym("res2")], [sym("ret"), -1]]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("!="), sym("neg"), 0],
                                                                                    [sym("set!"), sym("res"), [sym("xor"), sym("res"), -9223372036854775808]]
                                                                                ],
                                                                                [sym("ret"), sym("res")]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_big_bitlen",
                                                            [[sym("x"), sym("val")]],
                                                            sym("->"),
                                                            [sym("i64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                                                                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("tg"), 0],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("v"), sym("i64"), [sym("sar"), sym("w"), 3]]],
                                                                        [sym("if"), [sym("<="), sym("v"), 0], [sym("ret"), 0]],
                                                                        [sym("ret"), [sym("-"), 64, [sym("clz"), sym("v")]]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6]],
                                                                        [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]],
                                                                        [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24]]]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym(">"), sym("nl"), 0],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("top"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("zext"),
                                                                                        sym("i64"),
                                                                                        [sym("load"), sym("i32"), sym("lp"), [sym("*"), [sym("-"), sym("nl"), 1], 4]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), sym("top"), 0],
                                                                                [
                                                                                    sym("ret"),
                                                                                    [sym("+"), [sym("shl"), [sym("-"), sym("nl"), 1], 5], [sym("-"), 64, [sym("clz"), sym("top")]]]
                                                                                ],
                                                                                [sym("set!"), sym("nl"), [sym("-"), sym("nl"), 1]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("ret"), 0]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_big_shl",
                                                            [[sym("x"), sym("val")], [sym("shift"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("if"),
                                                                [sym("or"), [sym("<="), sym("shift"), 0], [sym("=="), [sym("val->i64"), sym("x")], 0]],
                                                                [sym("ret"), sym("x")]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("bx"), sym("val"), [sym("call"), "rt_to_big", sym("x")]],
                                                                    [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bx")], 6]],
                                                                    [sym("nx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16]],
                                                                    [sym("sx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8]],
                                                                    [sym("ws"), sym("i64"), [sym("shr"), sym("shift"), 5]],
                                                                    [sym("bs"), sym("i64"), [sym("and"), sym("shift"), 31]],
                                                                    [sym("out_n"), sym("i64"), [sym("+"), sym("nx"), [sym("+"), sym("ws"), 1]]],
                                                                    [sym("out"), sym("val"), [sym("call"), "rt_alloc_big", sym("out_n"), sym("sx")]],
                                                                    [
                                                                        sym("lx"),
                                                                        sym("ptr"),
                                                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bx")], 6], 24]]
                                                                    ],
                                                                    [
                                                                        sym("lo"),
                                                                        sym("ptr"),
                                                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 6], 24]]
                                                                    ],
                                                                    [sym("i"), sym("i64"), 0],
                                                                    [sym("carry"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("bs"), 0],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("u<"), sym("i"), sym("nx")],
                                                                        [
                                                                            sym("store"),
                                                                            sym("i32"),
                                                                            sym("lo"),
                                                                            [sym("*"), [sym("+"), sym("i"), sym("ws")], 4],
                                                                            [sym("load"), sym("i32"), sym("lx"), [sym("*"), sym("i"), 4]]
                                                                        ],
                                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                    ],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("while"),
                                                                            [sym("u<"), sym("i"), sym("nx")],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [
                                                                                        sym("v"),
                                                                                        sym("i64"),
                                                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lx"), [sym("*"), sym("i"), 4]]]
                                                                                    ],
                                                                                    [sym("nv"), sym("i64"), [sym("or"), [sym("shl"), sym("v"), sym("bs")], sym("carry")]]
                                                                                ],
                                                                                [
                                                                                    sym("store"),
                                                                                    sym("i32"),
                                                                                    sym("lo"),
                                                                                    [sym("*"), [sym("+"), sym("i"), sym("ws")], 4],
                                                                                    [sym("trunc"), sym("i32"), sym("nv")]
                                                                                ],
                                                                                [sym("set!"), sym("carry"), [sym("shr"), sym("v"), [sym("-"), 32, sym("bs")]]],
                                                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("store"),
                                                                            sym("i32"),
                                                                            sym("lo"),
                                                                            [sym("*"), [sym("+"), sym("nx"), sym("ws")], 4],
                                                                            [sym("trunc"), sym("i32"), sym("carry")]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_big_norm", sym("out")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_big_pow",
                                                            [[sym("base"), sym("i64")], [sym("exp"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("acc"), sym("val"), [sym("i64->val"), 8]],
                                                                    [sym("b"), sym("val"), [sym("i64->val"), [sym("shl"), sym("base"), 3]]],
                                                                    [sym("n"), sym("i64"), sym("exp")]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym(">"), sym("n"), 0],
                                                                    [sym("call-void"), "rt_w1n_sb_charge", 1],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("!="), [sym("and"), sym("n"), 1], 0],
                                                                        [sym("set!"), sym("acc"), [sym("call"), "rt_mul2", sym("acc"), sym("b")]]
                                                                    ],
                                                                    [sym("set!"), sym("n"), [sym("shr"), sym("n"), 1]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym(">"), sym("n"), 0],
                                                                        [sym("set!"), sym("b"), [sym("call"), "rt_mul2", sym("b"), sym("b")]]
                                                                    ]
                                                                ],
                                                                [sym("ret"), sym("acc")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_f64_ldexp",
                                                            [[sym("x_in"), sym("f64")], [sym("k_in"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("f64")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("x"), sym("f64"), sym("x_in")],
                                                                    [sym("k"), sym("i64"), sym("k_in")],
                                                                    [sym("two64"), sym("f64"), [sym("bits->f64"), 4895412794951729152]],
                                                                    [sym("two"), sym("f64"), [sym("bits->f64"), 4611686018427387904]]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym(">="), sym("k"), 64],
                                                                    [sym("set!"), sym("x"), [sym("fdiv"), sym("x"), sym("two64")]],
                                                                    [sym("set!"), sym("k"), [sym("-"), sym("k"), 64]]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym(">="), sym("k"), 1],
                                                                    [sym("set!"), sym("x"), [sym("fdiv"), sym("x"), sym("two")]],
                                                                    [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<="), sym("k"), -64],
                                                                    [sym("set!"), sym("x"), [sym("fmul"), sym("x"), sym("two64")]],
                                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 64]]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<="), sym("k"), -1],
                                                                    [sym("set!"), sym("x"), [sym("fmul"), sym("x"), sym("two")]],
                                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                                ],
                                                                [sym("ret"), sym("x")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_f64_parse_exact",
                                                            [[sym("s"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("os0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                                                                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8]],
                                                                    [sym("sp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16]]],
                                                                    [sym("i"), sym("i64"), 0],
                                                                    [sym("neg"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<"), sym("i"), sym("slen")],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("i")]]]],
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("or"),
                                                                                [sym("=="), sym("c"), 32],
                                                                                [sym("=="), sym("c"), 10],
                                                                                [sym("=="), sym("c"), 9],
                                                                                [sym("=="), sym("c"), 13]
                                                                            ],
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                                                            [sym("break")]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("<"), sym("i"), sym("slen")],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("i")]]]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("c0"), 45],
                                                                            [sym("progn"), [sym("set!"), sym("neg"), 1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                                                                            [sym("if"), [sym("=="), sym("c0"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [sym("sig"), sym("i64"), 0],
                                                                        [sym("frac_len"), sym("i64"), 0],
                                                                        [sym("saw_nz"), sym("i64"), 0],
                                                                        [sym("saw_digit"), sym("i64"), 0],
                                                                        [sym("sticky_800"), sym("i64"), 0],
                                                                        [sym("j"), sym("i64"), sym("i")]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("<"), sym("j"), sym("slen")],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("d"),
                                                                                    sym("i64"),
                                                                                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("j")]], 48]
                                                                                ]
                                                                            ],
                                                                            [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                                                            [sym("set!"), sym("saw_digit"), 1],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("or"), [sym("!="), sym("saw_nz"), 0], [sym("!="), sym("d"), 0]],
                                                                                [
                                                                                    sym("progn"),
                                                                                    [sym("set!"), sym("saw_nz"), 1],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym(">="), sym("sig"), 800],
                                                                                        [sym("if"), [sym("!="), sym("d"), 0], [sym("set!"), sym("sticky_800"), 1]]
                                                                                    ],
                                                                                    [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1]]
                                                                                ]
                                                                            ],
                                                                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("and"),
                                                                            [sym("<"), sym("j"), sym("slen")],
                                                                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("j")]], 46]
                                                                        ],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]],
                                                                            [
                                                                                sym("while"),
                                                                                [sym("<"), sym("j"), sym("slen")],
                                                                                [
                                                                                    sym("let"),
                                                                                    [
                                                                                        [
                                                                                            sym("d"),
                                                                                            sym("i64"),
                                                                                            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("j")]], 48]
                                                                                        ]
                                                                                    ],
                                                                                    [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                                                                    [sym("set!"), sym("saw_digit"), 1],
                                                                                    [sym("set!"), sym("frac_len"), [sym("+"), sym("frac_len"), 1]],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("or"), [sym("!="), sym("saw_nz"), 0], [sym("!="), sym("d"), 0]],
                                                                                        [
                                                                                            sym("progn"),
                                                                                            [sym("set!"), sym("saw_nz"), 1],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym(">="), sym("sig"), 800],
                                                                                                [sym("if"), [sym("!="), sym("d"), 0], [sym("set!"), sym("sticky_800"), 1]]
                                                                                            ],
                                                                                            [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1]]
                                                                                        ]
                                                                                    ],
                                                                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("e_val"),
                                                                                sym("i64"),
                                                                                [sym("call"), "rt_w1n_scan_dec_exp", [sym("+"), sym("os0"), 16], sym("slen"), sym("j")]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("saw_nz"), 0],
                                                                            [
                                                                                sym("let"),
                                                                                [
                                                                                    [
                                                                                        sym("z_neg"),
                                                                                        sym("i64"),
                                                                                        [sym("if"), [sym("and"), [sym("!="), sym("neg"), 0], [sym("!="), sym("saw_digit"), 0]], 1, 0]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("tailcall"),
                                                                                    "rt_f64_box",
                                                                                    [sym("bits->f64"), [sym("if"), [sym("!="), sym("z_neg"), 0], -9223372036854775808, 0]]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("keep_sig"), sym("i64"), [sym("if"), [sym(">"), sym("sig"), 800], 801, sym("sig")]],
                                                                                [sym("e"), sym("i64"), [sym("-"), sym("e_val"), sym("frac_len")]],
                                                                                [
                                                                                    sym("e_adj"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym(">"), sym("sig"), 800],
                                                                                        [sym("+"), sym("e"), [sym("-"), sym("sig"), 801]],
                                                                                        sym("e")
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym(">="), [sym("+"), [sym("-"), sym("keep_sig"), 1], sym("e_adj")], 309],
                                                                                [
                                                                                    sym("tailcall"),
                                                                                    "rt_f64_box",
                                                                                    [
                                                                                        sym("bits->f64"),
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym("!="), sym("neg"), 0],
                                                                                            [sym("xor"), 9218868437227405312, -9223372036854775808],
                                                                                            9218868437227405312
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("<="), [sym("+"), sym("keep_sig"), sym("e_adj")], -326],
                                                                                [
                                                                                    sym("tailcall"),
                                                                                    "rt_f64_box",
                                                                                    [sym("bits->f64"), [sym("if"), [sym("!="), sym("neg"), 0], -9223372036854775808, 0]]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("let*"),
                                                                                [
                                                                                    [sym("digbuf"), sym("val"), [sym("call"), "rt_str_alloc", sym("keep_sig")]],
                                                                                    [
                                                                                        sym("sp"),
                                                                                        sym("ptr"),
                                                                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                                                                                    ],
                                                                                    [
                                                                                        sym("dp"),
                                                                                        sym("ptr"),
                                                                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("digbuf")], 2], 16]]
                                                                                    ],
                                                                                    [sym("k"), sym("i64"), sym("i")],
                                                                                    [sym("wp"), sym("i64"), 0],
                                                                                    [sym("nz2"), sym("i64"), 0],
                                                                                    [sym("max_fill"), sym("i64"), [sym("if"), [sym(">"), sym("sig"), 800], 800, sym("sig")]]
                                                                                ],
                                                                                [
                                                                                    sym("while"),
                                                                                    [sym("and"), [sym("<"), sym("k"), sym("slen")], [sym("<"), sym("wp"), sym("max_fill")]],
                                                                                    [
                                                                                        sym("let"),
                                                                                        [
                                                                                            [
                                                                                                sym("d"),
                                                                                                sym("i64"),
                                                                                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("k")]], 48]
                                                                                            ]
                                                                                        ],
                                                                                        [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym("or"), [sym("!="), sym("nz2"), 0], [sym("!="), sym("d"), 0]],
                                                                                            [
                                                                                                sym("progn"),
                                                                                                [sym("set!"), sym("nz2"), 1],
                                                                                                [sym("store"), sym("i8"), sym("dp"), sym("wp"), [sym("trunc"), sym("i8"), [sym("+"), sym("d"), 48]]],
                                                                                                [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1]]
                                                                                            ]
                                                                                        ],
                                                                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [
                                                                                        sym("and"),
                                                                                        [sym("<"), sym("k"), sym("slen")],
                                                                                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("k")]], 46],
                                                                                        [sym("<"), sym("wp"), sym("max_fill")]
                                                                                    ],
                                                                                    [
                                                                                        sym("progn"),
                                                                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]],
                                                                                        [
                                                                                            sym("while"),
                                                                                            [sym("and"), [sym("<"), sym("k"), sym("slen")], [sym("<"), sym("wp"), sym("max_fill")]],
                                                                                            [
                                                                                                sym("let"),
                                                                                                [
                                                                                                    [
                                                                                                        sym("d"),
                                                                                                        sym("i64"),
                                                                                                        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("k")]], 48]
                                                                                                    ]
                                                                                                ],
                                                                                                [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                                                                                [
                                                                                                    sym("if"),
                                                                                                    [sym("or"), [sym("!="), sym("nz2"), 0], [sym("!="), sym("d"), 0]],
                                                                                                    [
                                                                                                        sym("progn"),
                                                                                                        [sym("set!"), sym("nz2"), 1],
                                                                                                        [sym("store"), sym("i8"), sym("dp"), sym("wp"), [sym("trunc"), sym("i8"), [sym("+"), sym("d"), 48]]],
                                                                                                        [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1]]
                                                                                                    ]
                                                                                                ],
                                                                                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym(">"), sym("sig"), 800],
                                                                                    [
                                                                                        sym("store"),
                                                                                        sym("i8"),
                                                                                        sym("dp"),
                                                                                        800,
                                                                                        [sym("trunc"), sym("i8"), [sym("if"), [sym("!="), sym("sticky_800"), 0], 49, 48]]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("let*"),
                                                                                    [
                                                                                        [sym("dval"), sym("val"), [sym("call"), "rt_b_string_to_number", sym("digbuf")]],
                                                                                        [sym("num"), sym("val"), sym("dval")],
                                                                                        [sym("den"), sym("val"), [sym("i64->val"), 8]]
                                                                                    ],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym(">="), sym("e_adj"), 0],
                                                                                        [
                                                                                            sym("let"),
                                                                                            [[sym("p10"), sym("val"), [sym("call"), "rt_big_pow", 10, sym("e_adj")]]],
                                                                                            [sym("set!"), sym("num"), [sym("call"), "rt_mul2", sym("dval"), sym("p10")]]
                                                                                        ],
                                                                                        [sym("set!"), sym("den"), [sym("call"), "rt_big_pow", 10, [sym("-"), 0, sym("e_adj")]]]
                                                                                    ],
                                                                                    [
                                                                                        sym("let*"),
                                                                                        [
                                                                                            [sym("bl_n"), sym("i64"), [sym("call"), "rt_big_bitlen", sym("num")]],
                                                                                            [sym("bl_d"), sym("i64"), [sym("call"), "rt_big_bitlen", sym("den")]],
                                                                                            [sym("k0"), sym("i64"), [sym("-"), 52, [sym("-"), sym("bl_n"), sym("bl_d")]]],
                                                                                            [sym("nn"), sym("val"), sym("num")],
                                                                                            [sym("dd"), sym("val"), sym("den")]
                                                                                        ],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym(">="), sym("k0"), 0],
                                                                                            [sym("set!"), sym("nn"), [sym("call"), "rt_big_shl", sym("num"), sym("k0")]],
                                                                                            [sym("set!"), sym("dd"), [sym("call"), "rt_big_shl", sym("den"), [sym("-"), 0, sym("k0")]]]
                                                                                        ],
                                                                                        [
                                                                                            sym("let*"),
                                                                                            [
                                                                                                [sym("q0"), sym("val"), [sym("call"), "rt_div2", sym("nn"), sym("dd")]],
                                                                                                [
                                                                                                    sym("k1"),
                                                                                                    sym("i64"),
                                                                                                    [
                                                                                                        sym("if"),
                                                                                                        [
                                                                                                            sym("<"),
                                                                                                            [sym("call"), "rt_cmp", sym("q0"), [sym("i64->val"), [sym("shl"), 4503599627370496, 3]]],
                                                                                                            0
                                                                                                        ],
                                                                                                        [sym("+"), sym("k0"), 1],
                                                                                                        sym("k0")
                                                                                                    ]
                                                                                                ],
                                                                                                [sym("kf"), sym("i64"), [sym("if"), [sym(">"), sym("k1"), 1074], 1074, sym("k1")]],
                                                                                                [sym("nn2"), sym("val"), sym("num")],
                                                                                                [sym("dd2"), sym("val"), sym("den")]
                                                                                            ],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym(">="), sym("kf"), 0],
                                                                                                [sym("set!"), sym("nn2"), [sym("call"), "rt_big_shl", sym("num"), sym("kf")]],
                                                                                                [sym("set!"), sym("dd2"), [sym("call"), "rt_big_shl", sym("den"), [sym("-"), 0, sym("kf")]]]
                                                                                            ],
                                                                                            [
                                                                                                sym("let*"),
                                                                                                [
                                                                                                    [sym("q"), sym("val"), [sym("call"), "rt_div2", sym("nn2"), sym("dd2")]],
                                                                                                    [sym("rem"), sym("val"), [sym("call"), "rt_mod2", sym("nn2"), sym("dd2")]],
                                                                                                    [sym("r2"), sym("val"), [sym("call"), "rt_mul2", sym("rem"), [sym("i64->val"), 16]]],
                                                                                                    [sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("r2"), sym("dd2")]]
                                                                                                ],
                                                                                                [
                                                                                                    sym("if"),
                                                                                                    [
                                                                                                        sym("or"),
                                                                                                        [sym(">"), sym("c"), 0],
                                                                                                        [
                                                                                                            sym("and"),
                                                                                                            [sym("=="), sym("c"), 0],
                                                                                                            [sym("!="), [sym("and"), [sym("call"), "rt_val_to_i64", sym("q")], 1], 0]
                                                                                                        ]
                                                                                                    ],
                                                                                                    [sym("set!"), sym("q"), [sym("call"), "rt_add2", sym("q"), [sym("i64->val"), 8]]]
                                                                                                ],
                                                                                                [
                                                                                                    sym("let*"),
                                                                                                    [
                                                                                                        [sym("qi"), sym("i64"), [sym("call"), "rt_val_to_i64", sym("q")]],
                                                                                                        [sym("bl_q"), sym("i64"), [sym("-"), 64, [sym("clz"), sym("qi")]]],
                                                                                                        [
                                                                                                            sym("res"),
                                                                                                            sym("f64"),
                                                                                                            [
                                                                                                                sym("if"),
                                                                                                                [sym(">"), [sym("-"), sym("bl_q"), sym("kf")], 1024],
                                                                                                                [sym("bits->f64"), 9218868437227405312],
                                                                                                                [sym("call"), "rt_f64_ldexp", [sym("i64->f64"), sym("qi")], sym("kf")]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [sym("rbits"), sym("i64"), [sym("f64->bits"), sym("res")]]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("if"),
                                                                                                        [sym("!="), sym("neg"), 0],
                                                                                                        [sym("set!"), sym("rbits"), [sym("xor"), sym("rbits"), -9223372036854775808]]
                                                                                                    ],
                                                                                                    [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), sym("rbits")]]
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
                                                        [
                                                            sym("routine"),
                                                            "rt_f64_parse_fast_raw",
                                                            [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("if"),
                                                                [sym("and"), [sym(">"), sym("slen"), 0], [sym("<="), sym("slen"), 32]],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14]]],
                                                                        [sym("first"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0]]],
                                                                        [sym("neg"), sym("i64"), [sym("select"), [sym("=="), sym("first"), 45], -9223372036854775808, 0]],
                                                                        [sym("is_d0"), sym("i64"), [sym("select"), [sym("u<"), [sym("-"), sym("first"), 48], 10], 1, 0]]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("or"),
                                                                            [sym("!="), sym("is_d0"), 0],
                                                                            [sym("=="), sym("first"), 45],
                                                                            [sym("=="), sym("first"), 43]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [sym("i"), sym("i64"), [sym("select"), [sym("!="), sym("is_d0"), 0], 0, 1]],
                                                                                [sym("w"), sym("i64"), 0],
                                                                                [sym("sig"), sym("i64"), 0],
                                                                                [sym("saw_digit"), sym("i64"), 0],
                                                                                [sym("exp"), sym("i64"), 0],
                                                                                [sym("in_frac"), sym("i64"), 0],
                                                                                [sym("bad"), sym("i64"), 0]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("<"), sym("i"), sym("slen")],
                                                                                [
                                                                                    sym("progn"),
                                                                                    [
                                                                                        sym("let"),
                                                                                        [
                                                                                            [
                                                                                                sym("d0"),
                                                                                                sym("i64"),
                                                                                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                                            ]
                                                                                        ],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [
                                                                                                sym("and"),
                                                                                                [sym("u<"), sym("d0"), 10],
                                                                                                [sym("<"), [sym("+"), sym("i"), 1], sym("slen")],
                                                                                                [
                                                                                                    sym("=="),
                                                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1]]],
                                                                                                    46
                                                                                                ]
                                                                                            ],
                                                                                            [
                                                                                                sym("progn"),
                                                                                                [sym("set!"), sym("saw_digit"), 1],
                                                                                                [sym("set!"), sym("w"), sym("d0")],
                                                                                                [sym("set!"), sym("sig"), [sym("select"), [sym("!="), sym("d0"), 0], 1, 0]],
                                                                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 2]],
                                                                                                [sym("set!"), sym("in_frac"), 1]
                                                                                            ],
                                                                                            [
                                                                                                sym("progn"),
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [
                                                                                                        sym("and"),
                                                                                                        [sym("<"), sym("i"), sym("slen")],
                                                                                                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                                                    ],
                                                                                                    [sym("set!"), sym("saw_digit"), 1],
                                                                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                                                ],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [sym("and"), [sym("<="), [sym("+"), sym("i"), 8], sym("slen")], [sym("<="), sym("sig"), 11]],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [
                                                                                                            [
                                                                                                                sym("v0"),
                                                                                                                sym("i64"),
                                                                                                                [sym("xor"), [sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("if"),
                                                                                                            [
                                                                                                                sym("!="),
                                                                                                                [
                                                                                                                    sym("and"),
                                                                                                                    [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038]],
                                                                                                                    -1085102592571150096
                                                                                                                ],
                                                                                                                0
                                                                                                            ],
                                                                                                            [sym("break")]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("let*"),
                                                                                                            [
                                                                                                                [
                                                                                                                    sym("v1"),
                                                                                                                    sym("i64"),
                                                                                                                    [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                                                                ],
                                                                                                                [
                                                                                                                    sym("v2"),
                                                                                                                    sym("i64"),
                                                                                                                    [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                                                                ],
                                                                                                                [sym("d8"), sym("i64"), [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]]
                                                                                                            ],
                                                                                                            [sym("set!"), sym("saw_digit"), 1],
                                                                                                            [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 100000000], sym("d8")]],
                                                                                                            [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 8]],
                                                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                                                                                                        ]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [sym("<"), sym("i"), sym("slen")],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [
                                                                                                            [
                                                                                                                sym("d"),
                                                                                                                sym("i64"),
                                                                                                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [sym("if"), [sym("u>="), sym("d"), 10], [sym("break")]],
                                                                                                        [sym("set!"), sym("saw_digit"), 1],
                                                                                                        [
                                                                                                            sym("if"),
                                                                                                            [sym(">="), sym("sig"), 19],
                                                                                                            [sym("progn"), [sym("set!"), sym("bad"), 1], [sym("break")]]
                                                                                                        ],
                                                                                                        [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 10], sym("d")]],
                                                                                                        [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1]],
                                                                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("if"),
                                                                                                    [
                                                                                                        sym("and"),
                                                                                                        [sym("=="), sym("bad"), 0],
                                                                                                        [sym("<"), sym("i"), sym("slen")],
                                                                                                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 46]
                                                                                                    ],
                                                                                                    [sym("progn"), [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]], [sym("set!"), sym("in_frac"), 1]]
                                                                                                ]
                                                                                            ]
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("!="), sym("in_frac"), 0],
                                                                                        [
                                                                                            sym("let"),
                                                                                            [[sym("frac_start"), sym("i64"), sym("i")]],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym("=="), sym("sig"), 0],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [
                                                                                                        sym("and"),
                                                                                                        [sym("<"), sym("i"), sym("slen")],
                                                                                                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                                                    ],
                                                                                                    [sym("set!"), sym("saw_digit"), 1],
                                                                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                                                ]
                                                                                            ],
                                                                                            [
                                                                                                sym("let"),
                                                                                                [[sym("sig_rem"), sym("i64"), [sym("-"), 19, sym("sig")]]],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [sym("and"), [sym("<="), [sym("+"), sym("i"), 8], sym("slen")], [sym(">="), sym("sig_rem"), 8]],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [
                                                                                                            [
                                                                                                                sym("v0"),
                                                                                                                sym("i64"),
                                                                                                                [sym("xor"), [sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("if"),
                                                                                                            [
                                                                                                                sym("!="),
                                                                                                                [
                                                                                                                    sym("and"),
                                                                                                                    [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038]],
                                                                                                                    -1085102592571150096
                                                                                                                ],
                                                                                                                0
                                                                                                            ],
                                                                                                            [sym("break")]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("let*"),
                                                                                                            [
                                                                                                                [
                                                                                                                    sym("v1"),
                                                                                                                    sym("i64"),
                                                                                                                    [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                                                                ],
                                                                                                                [
                                                                                                                    sym("v2"),
                                                                                                                    sym("i64"),
                                                                                                                    [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                                                                ],
                                                                                                                [sym("d8"), sym("i64"), [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]]
                                                                                                            ],
                                                                                                            [sym("set!"), sym("saw_digit"), 1],
                                                                                                            [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 100000000], sym("d8")]],
                                                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]],
                                                                                                            [sym("set!"), sym("sig_rem"), [sym("-"), sym("sig_rem"), 8]]
                                                                                                        ]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("if"),
                                                                                                    [sym("and"), [sym("<="), [sym("+"), sym("i"), 4], sym("slen")], [sym(">="), sym("sig_rem"), 4]],
                                                                                                    [
                                                                                                        sym("let*"),
                                                                                                        [
                                                                                                            [sym("ch4"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), sym("i")]]],
                                                                                                            [sym("mask4"), sym("i64"), 4042322160],
                                                                                                            [sym("ascii4"), sym("i64"), 808464432]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("if"),
                                                                                                            [
                                                                                                                sym("=="),
                                                                                                                [
                                                                                                                    sym("or"),
                                                                                                                    [sym("xor"), [sym("and"), sym("ch4"), sym("mask4")], sym("ascii4")],
                                                                                                                    [sym("xor"), [sym("and"), [sym("+"), sym("ch4"), 101058054], sym("mask4")], sym("ascii4")]
                                                                                                                ],
                                                                                                                0
                                                                                                            ],
                                                                                                            [
                                                                                                                sym("let*"),
                                                                                                                [
                                                                                                                    [sym("v0"), sym("i64"), [sym("and"), sym("ch4"), 252645135]],
                                                                                                                    [
                                                                                                                        sym("v1"),
                                                                                                                        sym("i64"),
                                                                                                                        [
                                                                                                                            sym("+"),
                                                                                                                            [sym("*"), [sym("and"), sym("v0"), 16711935], 10],
                                                                                                                            [sym("and"), [sym("shr"), sym("v0"), 8], 16711935]
                                                                                                                        ]
                                                                                                                    ],
                                                                                                                    [
                                                                                                                        sym("d4"),
                                                                                                                        sym("i64"),
                                                                                                                        [sym("+"), [sym("*"), [sym("and"), sym("v1"), 65535], 100], [sym("shr"), sym("v1"), 16]]
                                                                                                                    ]
                                                                                                                ],
                                                                                                                [sym("set!"), sym("saw_digit"), 1],
                                                                                                                [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 10000], sym("d4")]],
                                                                                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 4]],
                                                                                                                [sym("set!"), sym("sig_rem"), [sym("-"), sym("sig_rem"), 4]]
                                                                                                            ]
                                                                                                        ]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [sym("<"), sym("i"), sym("slen")],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [
                                                                                                            [
                                                                                                                sym("d"),
                                                                                                                sym("i64"),
                                                                                                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [sym("if"), [sym("u>="), sym("d"), 10], [sym("break")]],
                                                                                                        [sym("set!"), sym("saw_digit"), 1],
                                                                                                        [
                                                                                                            sym("if"),
                                                                                                            [sym("<="), sym("sig_rem"), 0],
                                                                                                            [sym("progn"), [sym("set!"), sym("bad"), 1], [sym("break")]]
                                                                                                        ],
                                                                                                        [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 10], sym("d")]],
                                                                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                                                                                        [sym("set!"), sym("sig_rem"), [sym("-"), sym("sig_rem"), 1]]
                                                                                                    ]
                                                                                                ],
                                                                                                [sym("set!"), sym("exp"), [sym("-"), sym("frac_start"), sym("i")]]
                                                                                            ]
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("and"), [sym("=="), sym("bad"), 0], [sym("<"), sym("i"), sym("slen")]],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [
                                                                                                sym("=="),
                                                                                                [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 32],
                                                                                                101
                                                                                            ],
                                                                                            [
                                                                                                sym("let"),
                                                                                                [[sym("e_neg"), sym("i64"), 0], [sym("e_val"), sym("i64"), 0], [sym("e_dig"), sym("i64"), 0]],
                                                                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                                                                                [
                                                                                                    sym("if"),
                                                                                                    [sym("<"), sym("i"), sym("slen")],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [[sym("ce1"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]]]],
                                                                                                        [
                                                                                                            sym("if"),
                                                                                                            [sym("=="), sym("ce1"), 45],
                                                                                                            [sym("progn"), [sym("set!"), sym("e_neg"), 1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                                                                                                            [sym("if"), [sym("=="), sym("ce1"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
                                                                                                        ]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("while"),
                                                                                                    [sym("<"), sym("i"), sym("slen")],
                                                                                                    [
                                                                                                        sym("let"),
                                                                                                        [
                                                                                                            [
                                                                                                                sym("d"),
                                                                                                                sym("i64"),
                                                                                                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [sym("if"), [sym("u>="), sym("d"), 10], [sym("break")]],
                                                                                                        [
                                                                                                            sym("if"),
                                                                                                            [sym(">="), sym("e_dig"), 4],
                                                                                                            [sym("progn"), [sym("set!"), sym("bad"), 1], [sym("break")]]
                                                                                                        ],
                                                                                                        [sym("set!"), sym("e_val"), [sym("+"), [sym("*"), sym("e_val"), 10], sym("d")]],
                                                                                                        [sym("set!"), sym("e_dig"), [sym("+"), sym("e_dig"), 1]],
                                                                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                                                    ]
                                                                                                ],
                                                                                                [
                                                                                                    sym("if"),
                                                                                                    [sym("=="), sym("e_dig"), 0],
                                                                                                    [sym("set!"), sym("bad"), 1],
                                                                                                    [
                                                                                                        sym("set!"),
                                                                                                        sym("exp"),
                                                                                                        [
                                                                                                            sym("+"),
                                                                                                            sym("exp"),
                                                                                                            [sym("select"), [sym("!="), sym("e_neg"), 0], [sym("-"), 0, sym("e_val")], sym("e_val")]
                                                                                                        ]
                                                                                                    ]
                                                                                                ]
                                                                                            ]
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [
                                                                                            sym("and"),
                                                                                            [sym("=="), sym("bad"), 0],
                                                                                            [sym("=="), sym("i"), sym("slen")],
                                                                                            [sym("!="), sym("saw_digit"), 0]
                                                                                        ],
                                                                                        [
                                                                                            sym("progn"),
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym("=="), sym("w"), 0],
                                                                                                [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), sym("neg")]]
                                                                                            ],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym("and"), [sym("u<="), sym("w"), 9007199254740992], [sym("u<="), [sym("+"), sym("exp"), 22], 44]],
                                                                                                [
                                                                                                    sym("let"),
                                                                                                    [[sym("f"), sym("f64"), [sym("i64->f64"), sym("w")]]],
                                                                                                    [
                                                                                                        sym("if"),
                                                                                                        [sym(">"), sym("exp"), 0],
                                                                                                        [
                                                                                                            sym("set!"),
                                                                                                            sym("f"),
                                                                                                            [
                                                                                                                sym("fmul"),
                                                                                                                sym("f"),
                                                                                                                [
                                                                                                                    sym("loadx"),
                                                                                                                    sym("f64"),
                                                                                                                    [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                                                                                                                    sym("exp"),
                                                                                                                    8,
                                                                                                                    0
                                                                                                                ]
                                                                                                            ]
                                                                                                        ],
                                                                                                        [
                                                                                                            sym("if"),
                                                                                                            [sym("<"), sym("exp"), 0],
                                                                                                            [
                                                                                                                sym("set!"),
                                                                                                                sym("f"),
                                                                                                                [
                                                                                                                    sym("fdiv"),
                                                                                                                    sym("f"),
                                                                                                                    [
                                                                                                                        sym("loadx"),
                                                                                                                        sym("f64"),
                                                                                                                        [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                                                                                                                        [sym("-"), 0, sym("exp")],
                                                                                                                        8,
                                                                                                                        0
                                                                                                                    ]
                                                                                                                ]
                                                                                                            ]
                                                                                                        ]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("tailcall"),
                                                                                                        "rt_f64_box",
                                                                                                        [sym("bits->f64"), [sym("or"), [sym("f64->bits"), sym("f")], sym("neg")]]
                                                                                                    ]
                                                                                                ]
                                                                                            ],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym("and"), [sym(">="), sym("exp"), -342], [sym("<="), sym("exp"), 308]],
                                                                                                [
                                                                                                    sym("let"),
                                                                                                    [[sym("res"), sym("i64"), [sym("call"), "rt_el_core", sym("w"), sym("exp")]]],
                                                                                                    [sym("if"), [sym("=="), sym("res"), -1], [sym("tailcall"), "rt_f64_parse_exact", sym("s")]],
                                                                                                    [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), [sym("or"), sym("res"), sym("neg")]]]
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
                                                            [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_f64_parse_general",
                                                            [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14]]],
                                                                    [sym("i"), sym("i64"), 0],
                                                                    [sym("neg"), sym("i64"), 0],
                                                                    [sym("saw_digit"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<"), sym("i"), sym("slen")],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                                                        [sym("if"), [sym(">"), sym("c"), 32], [sym("break")]],
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("or"),
                                                                                [sym("=="), sym("c"), 32],
                                                                                [sym("=="), sym("c"), 10],
                                                                                [sym("=="), sym("c"), 9],
                                                                                [sym("=="), sym("c"), 13]
                                                                            ],
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                                                            [sym("break")]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym(">="), sym("i"), sym("slen")],
                                                                    [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), 0]]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("=="), sym("c0"), 45],
                                                                        [sym("progn"), [sym("set!"), sym("neg"), 1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                                                                        [sym("if"), [sym("=="), sym("c0"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym(">="), [sym("-"), sym("slen"), sym("i")], 3],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("c0n"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("and"), [sym("u>="), [sym("-"), sym("c0n"), 48], 10], [sym("!="), sym("c0n"), 46]],
                                                                            [
                                                                                sym("let"),
                                                                                [
                                                                                    [sym("c1"), sym("i64"), [sym("or"), sym("c0n"), 32]],
                                                                                    [
                                                                                        sym("c2"),
                                                                                        sym("i64"),
                                                                                        [
                                                                                            sym("or"),
                                                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("i"), 1]]],
                                                                                            32
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("c3"),
                                                                                        sym("i64"),
                                                                                        [
                                                                                            sym("or"),
                                                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("i"), 2]]],
                                                                                            32
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("and"), [sym("=="), sym("c1"), 110], [sym("=="), sym("c2"), 97], [sym("=="), sym("c3"), 110]],
                                                                                    [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), 9221120237041090560]]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("and"), [sym("=="), sym("c1"), 105], [sym("=="), sym("c2"), 110], [sym("=="), sym("c3"), 102]],
                                                                                    [
                                                                                        sym("tailcall"),
                                                                                        "rt_f64_box",
                                                                                        [
                                                                                            sym("bits->f64"),
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym("!="), sym("neg"), 0],
                                                                                                [sym("xor"), 9218868437227405312, -9223372036854775808],
                                                                                                9218868437227405312
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [sym("mant"), sym("i64"), 0],
                                                                        [sym("sig_cnt"), sym("i64"), 0],
                                                                        [sym("dec_exp"), sym("i64"), 0],
                                                                        [sym("trunc_f"), sym("i64"), 0]
                                                                    ],
                                                                    [
                                                                        sym("while"),
                                                                        [sym("<"), sym("i"), sym("slen")],
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("and"),
                                                                                [sym(">"), sym("sig_cnt"), 0],
                                                                                [sym("<="), sym("sig_cnt"), 11],
                                                                                [sym("<="), [sym("+"), sym("i"), 8], sym("slen")]
                                                                            ],
                                                                            [
                                                                                sym("let"),
                                                                                [
                                                                                    [
                                                                                        sym("v0"),
                                                                                        sym("i64"),
                                                                                        [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [
                                                                                        sym("=="),
                                                                                        [
                                                                                            sym("and"),
                                                                                            [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038]],
                                                                                            -1085102592571150096
                                                                                        ],
                                                                                        0
                                                                                    ],
                                                                                    [
                                                                                        sym("let*"),
                                                                                        [
                                                                                            [
                                                                                                sym("v1"),
                                                                                                sym("i64"),
                                                                                                [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                                            ],
                                                                                            [
                                                                                                sym("v2"),
                                                                                                sym("i64"),
                                                                                                [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                                            ],
                                                                                            [sym("d8"), sym("i64"), [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]]
                                                                                        ],
                                                                                        [sym("set!"), sym("mant"), [sym("+"), [sym("*"), sym("mant"), 100000000], sym("d8")]],
                                                                                        [sym("set!"), sym("sig_cnt"), [sym("+"), sym("sig_cnt"), 8]],
                                                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]],
                                                                                        [sym("continue")]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("d"),
                                                                                    sym("i64"),
                                                                                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                                ]
                                                                            ],
                                                                            [sym("if"), [sym("u>="), sym("d"), 10], [sym("break")]],
                                                                            [sym("set!"), sym("saw_digit"), 1],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("or"), [sym("!="), sym("sig_cnt"), 0], [sym("!="), sym("d"), 0]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("<"), sym("sig_cnt"), 19],
                                                                                    [
                                                                                        sym("progn"),
                                                                                        [sym("set!"), sym("mant"), [sym("+"), [sym("*"), sym("mant"), 10], sym("d")]],
                                                                                        [sym("set!"), sym("sig_cnt"), [sym("+"), sym("sig_cnt"), 1]]
                                                                                    ],
                                                                                    [
                                                                                        sym("progn"),
                                                                                        [sym("set!"), sym("dec_exp"), [sym("+"), sym("dec_exp"), 1]],
                                                                                        [sym("if"), [sym("!="), sym("d"), 0], [sym("set!"), sym("trunc_f"), 1]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("and"),
                                                                            [sym("<"), sym("i"), sym("slen")],
                                                                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 46]
                                                                        ],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                                                            [
                                                                                sym("while"),
                                                                                [sym("<"), sym("i"), sym("slen")],
                                                                                [
                                                                                    sym("if"),
                                                                                    [
                                                                                        sym("and"),
                                                                                        [sym(">"), sym("sig_cnt"), 0],
                                                                                        [sym("<="), sym("sig_cnt"), 11],
                                                                                        [sym("<="), [sym("+"), sym("i"), 8], sym("slen")]
                                                                                    ],
                                                                                    [
                                                                                        sym("let"),
                                                                                        [
                                                                                            [
                                                                                                sym("v0"),
                                                                                                sym("i64"),
                                                                                                [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304]
                                                                                            ]
                                                                                        ],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [
                                                                                                sym("=="),
                                                                                                [
                                                                                                    sym("and"),
                                                                                                    [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038]],
                                                                                                    -1085102592571150096
                                                                                                ],
                                                                                                0
                                                                                            ],
                                                                                            [
                                                                                                sym("let*"),
                                                                                                [
                                                                                                    [
                                                                                                        sym("v1"),
                                                                                                        sym("i64"),
                                                                                                        [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695]
                                                                                                    ],
                                                                                                    [
                                                                                                        sym("v2"),
                                                                                                        sym("i64"),
                                                                                                        [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895]
                                                                                                    ],
                                                                                                    [sym("d8"), sym("i64"), [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]]
                                                                                                ],
                                                                                                [sym("set!"), sym("saw_digit"), 1],
                                                                                                [sym("set!"), sym("mant"), [sym("+"), [sym("*"), sym("mant"), 100000000], sym("d8")]],
                                                                                                [sym("set!"), sym("sig_cnt"), [sym("+"), sym("sig_cnt"), 8]],
                                                                                                [sym("set!"), sym("dec_exp"), [sym("-"), sym("dec_exp"), 8]],
                                                                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]],
                                                                                                [sym("continue")]
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ],
                                                                                [
                                                                                    sym("let"),
                                                                                    [
                                                                                        [
                                                                                            sym("d"),
                                                                                            sym("i64"),
                                                                                            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                                        ]
                                                                                    ],
                                                                                    [sym("if"), [sym("u>="), sym("d"), 10], [sym("break")]],
                                                                                    [sym("set!"), sym("saw_digit"), 1],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("or"), [sym("!="), sym("sig_cnt"), 0], [sym("!="), sym("d"), 0]],
                                                                                        [
                                                                                            sym("if"),
                                                                                            [sym("<"), sym("sig_cnt"), 19],
                                                                                            [
                                                                                                sym("progn"),
                                                                                                [sym("set!"), sym("mant"), [sym("+"), [sym("*"), sym("mant"), 10], sym("d")]],
                                                                                                [sym("set!"), sym("sig_cnt"), [sym("+"), sym("sig_cnt"), 1]],
                                                                                                [sym("set!"), sym("dec_exp"), [sym("-"), sym("dec_exp"), 1]]
                                                                                            ],
                                                                                            [sym("if"), [sym("!="), sym("d"), 0], [sym("set!"), sym("trunc_f"), 1]]
                                                                                        ],
                                                                                        [sym("set!"), sym("dec_exp"), [sym("-"), sym("dec_exp"), 1]]
                                                                                    ],
                                                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("<"), sym("i"), sym("slen")],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("ce"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("or"), [sym("=="), sym("ce"), 101], [sym("=="), sym("ce"), 69]],
                                                                                [
                                                                                    sym("let"),
                                                                                    [[sym("e_neg"), sym("i64"), 0], [sym("e_val"), sym("i64"), 0]],
                                                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("<"), sym("i"), sym("slen")],
                                                                                        [
                                                                                            sym("let"),
                                                                                            [[sym("ce1"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym("=="), sym("ce1"), 45],
                                                                                                [sym("progn"), [sym("set!"), sym("e_neg"), 1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                                                                                                [sym("if"), [sym("=="), sym("ce1"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
                                                                                            ]
                                                                                        ]
                                                                                    ],
                                                                                    [
                                                                                        sym("while"),
                                                                                        [sym("<"), sym("i"), sym("slen")],
                                                                                        [
                                                                                            sym("let"),
                                                                                            [
                                                                                                [
                                                                                                    sym("d"),
                                                                                                    sym("i64"),
                                                                                                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                                                                                ]
                                                                                            ],
                                                                                            [sym("if"), [sym("u>="), sym("d"), 10], [sym("break")]],
                                                                                            [
                                                                                                sym("if"),
                                                                                                [sym("<="), sym("e_val"), 100000000000000],
                                                                                                [sym("set!"), sym("e_val"), [sym("+"), [sym("*"), sym("e_val"), 10], sym("d")]]
                                                                                            ],
                                                                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                                                        ]
                                                                                    ],
                                                                                    [sym("if"), [sym("!="), sym("e_neg"), 0], [sym("set!"), sym("e_val"), [sym("-"), 0, sym("e_val")]]],
                                                                                    [sym("set!"), sym("dec_exp"), [sym("+"), sym("dec_exp"), sym("e_val")]]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("=="), sym("mant"), 0],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("z_neg"),
                                                                                    sym("i64"),
                                                                                    [sym("if"), [sym("and"), [sym("!="), sym("neg"), 0], [sym("!="), sym("saw_digit"), 0]], 1, 0]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("tailcall"),
                                                                                "rt_f64_box",
                                                                                [sym("bits->f64"), [sym("if"), [sym("!="), sym("z_neg"), 0], -9223372036854775808, 0]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("and"),
                                                                            [sym("<="), sym("sig_cnt"), 15],
                                                                            [sym("<="), sym("dec_exp"), 22],
                                                                            [sym(">="), sym("dec_exp"), -22]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("f"), sym("f64"), [sym("i64->f64"), sym("mant")]]],
                                                                            [
                                                                                sym("if"),
                                                                                [sym(">"), sym("dec_exp"), 0],
                                                                                [
                                                                                    sym("let"),
                                                                                    [
                                                                                        [
                                                                                            sym("p"),
                                                                                            sym("f64"),
                                                                                            [
                                                                                                sym("loadx"),
                                                                                                sym("f64"),
                                                                                                [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                                                                                                sym("dec_exp"),
                                                                                                8,
                                                                                                0
                                                                                            ]
                                                                                        ]
                                                                                    ],
                                                                                    [sym("set!"), sym("f"), [sym("fmul"), sym("f"), sym("p")]]
                                                                                ],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("<"), sym("dec_exp"), 0],
                                                                                    [
                                                                                        sym("let"),
                                                                                        [
                                                                                            [
                                                                                                sym("p"),
                                                                                                sym("f64"),
                                                                                                [
                                                                                                    sym("loadx"),
                                                                                                    sym("f64"),
                                                                                                    [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                                                                                                    [sym("-"), 0, sym("dec_exp")],
                                                                                                    8,
                                                                                                    0
                                                                                                ]
                                                                                            ]
                                                                                        ],
                                                                                        [sym("set!"), sym("f"), [sym("fdiv"), sym("f"), sym("p")]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("fb"), sym("i64"), [sym("f64->bits"), sym("f")]]],
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("!="), sym("neg"), 0],
                                                                                    [sym("set!"), sym("fb"), [sym("xor"), sym("fb"), -9223372036854775808]]
                                                                                ],
                                                                                [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), sym("fb")]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym(">"), sym("dec_exp"), 308],
                                                                        [
                                                                            sym("tailcall"),
                                                                            "rt_f64_box",
                                                                            [
                                                                                sym("bits->f64"),
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("!="), sym("neg"), 0],
                                                                                    [sym("xor"), 9218868437227405312, -9223372036854775808],
                                                                                    9218868437227405312
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("<"), sym("dec_exp"), -342],
                                                                        [
                                                                            sym("tailcall"),
                                                                            "rt_f64_box",
                                                                            [sym("bits->f64"), [sym("if"), [sym("!="), sym("neg"), 0], -9223372036854775808, 0]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("res"), sym("i64"), [sym("call"), "rt_el_core", sym("mant"), sym("dec_exp")]]],
                                                                        [sym("if"), [sym("=="), sym("res"), -1], [sym("tailcall"), "rt_f64_parse_exact", sym("s")]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("!="), sym("trunc_f"), 0],
                                                                            [
                                                                                sym("let"),
                                                                                [[sym("res2"), sym("i64"), [sym("call"), "rt_el_core", [sym("+"), sym("mant"), 1], sym("dec_exp")]]],
                                                                                [sym("if"), [sym("!="), sym("res"), sym("res2")], [sym("tailcall"), "rt_f64_parse_exact", sym("s")]]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("!="), sym("neg"), 0],
                                                                            [sym("set!"), sym("res"), [sym("xor"), sym("res"), -9223372036854775808]]
                                                                        ],
                                                                        [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), sym("res")]]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_w1n_f64_parse_sb",
                                                            [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), [sym("shr"), sym("slen"), 4], 1]],
                                                            [sym("tailcall"), "rt_f64_parse_fast_raw", sym("s"), sym("slen")]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_f64_parse_str",
                                                            [[sym("s"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("slen"),
                                                                        sym("i64"),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("s")]], 6]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                                                    [sym("tailcall"), "rt_w1n_f64_parse_sb", sym("s"), sym("slen")]
                                                                ],
                                                                [sym("tailcall"), "rt_f64_parse_fast_raw", sym("s"), sym("slen")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_vref_f64s",
                                                            [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                                                                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                                                                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), sym("ws"), 7], 5],
                                                                    [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]], 0]]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("!="), [sym("and"), sym("hdr"), 248], 120],
                                                                        [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                                                                            [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 8], 3]]
                                                                        ],
                                                                        [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                                                                            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("i"), 0],
                                                                            [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]], 8]]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("f"),
                                                                                    sym("f64"),
                                                                                    [
                                                                                        sym("load"),
                                                                                        sym("f64"),
                                                                                        [sym("i64->ptr"), [sym("-"), sym("ws"), 5]],
                                                                                        [sym("+"), 8, [sym("*"), sym("i"), 8]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [sym("tailcall"), "rt_f64_box", sym("f")]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("routine"),
                                                            "rt_vref_i64s",
                                                            [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
                                                            sym("->"),
                                                            [sym("val")],
                                                            [sym("attrs"), sym("noguard")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                                                                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                                                                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), sym("ws"), 7], 5],
                                                                    [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]], 0]]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("!="), [sym("and"), sym("hdr"), 248], 152],
                                                                        [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                                                                            [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 8], 3]]
                                                                        ],
                                                                        [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                                                                            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("i"), 0],
                                                                            [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]], 8]]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("v"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("load"),
                                                                                        sym("i64"),
                                                                                        [sym("i64->ptr"), [sym("-"), sym("ws"), 5]],
                                                                                        [sym("+"), 8, [sym("*"), sym("i"), 8]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [sym("tailcall"), "rt_i64_to_val", sym("v")]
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
                        )
                    )
                )
            )
        )
    )

