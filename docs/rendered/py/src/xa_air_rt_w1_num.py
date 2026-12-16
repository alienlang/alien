# [Alien pure view (python) | 83 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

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
        [
            sym("data"),
            "rt_d_msg_bits_f64",
            "string",
            "bits->f64 expects an integer from 0 to 18446744073709551615\n"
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
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_f64_pow10_list(), None)
        ],
        [
            sym("data"),
            "rt_d_w1n_ryu_hot_pos",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, None, None), None)
        ],
        [
            sym("data"),
            "rt_d_w1n_ryu_hot_inv",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, True, None), None)
        ],
        [
            sym("data"),
            "rt_d_ryu_pow10_u64",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_pow10_u64_list(), None)
        ],
        [
            sym("data"),
            "rt_d_w1n_p5div",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_p5div_list(0, 1, 1, None), None)
        ],
        [
            sym("data"),
            "rt_d_ryu_p5",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_p5_list_loop(26, 1, None), None)
        ],
        [sym("data"), "rt_d_ryu_bsp", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_bsp_list(), None)],
        [sym("data"), "rt_d_ryu_binv", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_binv_list(), None)],
        [sym("data"), "rt_d_ryu_csp", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_csp_list(), None)],
        [sym("data"), "rt_d_ryu_cinv", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_cinv_list(), None)]
    ]

# Scan a bounded byte span once (with 8-byte SWAR chunks for long fixnums). A non-fixnum result encodes the first digit's offset and the minus flag.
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
                [
                    sym("c"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]]
                ],
                [sym("mask"), sym("i64"), 0]
            ],
            [
                sym("if"),
                [sym("u<="), sym("c"), 32],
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
                ]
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
                    [sym("u<="), [sym("+"), sym("p"), 8], sym("end")],
                    [
                        sym("let"),
                        [
                            [
                                sym("v0"),
                                sym("i64"),
                                [sym("xor"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0], 3472328296227680304]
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
                            [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 100000000], sym("d8")]],
                            [sym("set!"), sym("p"), [sym("+"), sym("p"), 8]]
                        ]
                    ]
                ],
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

# Alien-S expression for exact decimal digit count (`1..8`) of `x` (`0 <= x < 10^8`) in 3 comparisons.
def xa_air_rt_w1n_dlen8(x):
    return [
        sym("if"),
        [sym("u<"), x, 10000],
        [
            sym("if"),
            [sym("u<"), x, 100],
            [sym("if"), [sym("u<"), x, 10], 1, 2],
            [sym("if"), [sym("u<"), x, 1000], 3, 4]
        ],
        [
            sym("if"),
            [sym("u<"), x, 1000000],
            [sym("if"), [sym("u<"), x, 100000], 5, 6],
            [sym("if"), [sym("u<"), x, 10000000], 7, 8]
        ]
    ]

# Alien-S statement storing exact `d` (`1..8`) decimal digits of `x` (`0 <= x < 10^8`) at `dst[0..d)` via SWAR8.
def xa_air_rt_w1n_put_d8(dst, x, d):
    return [
        sym("if"),
        [sym("=="), d, 1],
        [sym("store"), sym("i8"), dst, 0, [sym("trunc"), sym("i8"), [sym("+"), x, 48]]],
        [
            sym("let*"),
            append(
                xa_air_rt_w1n_swar8_binds(x, sym("sw_o")),
                [[sym("sw_r"), sym("i64"), [sym("shr"), sym("sw_o"), [sym("shl"), [sym("-"), 8, d], 3]]]]
            ),
            [
                sym("if"),
                [sym("=="), d, 8],
                [sym("store"), sym("i64"), dst, 0, sym("sw_r")],
                [
                    sym("if"),
                    [sym("u>="), d, 4],
                    [
                        sym("let"),
                        [[sym("sh4"), sym("i64"), [sym("shl"), [sym("-"), d, 4], 3]]],
                        [sym("store"), sym("i32"), dst, 0, [sym("trunc"), sym("i32"), sym("sw_r")]],
                        [
                            sym("store"),
                            sym("i32"),
                            dst,
                            [sym("-"), d, 4],
                            [sym("trunc"), sym("i32"), [sym("shr"), sym("sw_r"), sym("sh4")]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("sh2"), sym("i64"), [sym("shl"), [sym("-"), d, 2], 3]]],
                        [sym("store"), sym("i16"), dst, 0, [sym("trunc"), sym("i16"), sym("sw_r")]],
                        [
                            sym("store"),
                            sym("i16"),
                            dst,
                            [sym("-"), d, 2],
                            [sym("trunc"), sym("i16"), [sym("shr"), sym("sw_r"), sym("sh2")]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Zip template keys and values into a (key . val) alist for xa-air-rt-pal-ffi-sub (fail-closed on arity mismatch).
# local
def xa_air_rt_w1n_zip(keys, vals, acc):
    if ((keys is None) and (vals is None)):
        return reverse(acc)
    elif ((keys is None) or (vals is None)):
        raise RuntimeError("xa-air-rt-w1n-zip: arity mismatch")
    else:
        return xa_air_rt_w1n_zip(tail(keys), tail(vals), cons(cons(head(keys), head(vals)), acc))

# Populate an O(1) hash map from a numeric template alist.
# local
def xa_air_rt_w1n_fill_nmap(tbl, m):
    if (tbl is None):
        return m
    else:
        e = head(tbl)
        return xa_air_rt_w1n_fill_nmap(tail(tbl), map_put(m, head(e), tail(e)))

# Look up an integer template id in the O(1) numeric template map (fail-closed on unknown id).
# local
def xa_air_rt_w1n_num_lookup(tid, nmap):
    e = nmap.get(tid)
    if (e is None):
        raise RuntimeError("xa-air-rt-w1n: unknown numeric template")
    else:
        return e

# Populate a hash map from the symbol shorthand table plus built-in $x0..$x16 tags (O(1) lookup).
# local
def xa_air_rt_w1n_fill_smap(tbl, m):
    if (tbl is None):
        return m
    else:
        e = head(tbl)
        return xa_air_rt_w1n_fill_smap(tail(tbl), map_put(m, head(e), tail(e)))

# Build the combined O(1) symbol dispatch map (built-in $x* -> fixnum tag, stbl -> (keys body)).
# local
def xa_air_rt_w1n_make_smap(stbl):
    return xa_air_rt_w1n_fill_smap(stbl, map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put({}, sym("$x0"), 0), sym("$x1"), 1), sym("$x2"), 2), sym("$x3"), 3), sym("$x7"), 7), sym("$x8"), 8), sym("$x9"), 9), sym("$x10"), 10), sym("$x11"), 11), sym("$x12"), 12), sym("$x13"), 13), sym("$x16"), 16))

# Prepend reversed acc onto tail in tail position.
# local
def xa_air_rt_w1n_rev_prepend(acc, tail_2):
    if (acc is None):
        return tail_2
    else:
        return xa_air_rt_w1n_rev_prepend(tail(acc), cons(head(acc), tail_2))

# Expand ($x2 k1 v1 ...) -> ((k1 i64 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
# local
def xa_air_rt_w1n_exp_i64_binds(xs, acc, rest):
    if (xs is None):
        return xa_air_rt_w1n_rev_prepend(acc, rest)
    elif (tail(xs) is None):
        raise RuntimeError("xa-air-rt-w1n-exp-i64-binds: odd arg count")
    else:
        return xa_air_rt_w1n_exp_i64_binds(tail(tail(xs)), cons([head(xs), sym("i64"), head(tail(xs))], acc), rest)

# Expand ($x3 pa o1 v1 ...) -> ((store i64 pa o1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
# local
def xa_air_rt_w1n_exp_stores(pa, xs, acc, rest):
    if (xs is None):
        return xa_air_rt_w1n_rev_prepend(acc, rest)
    elif (tail(xs) is None):
        raise RuntimeError("xa-air-rt-w1n-exp-stores: odd arg count")
    else:
        return xa_air_rt_w1n_exp_stores(pa, tail(tail(xs)), cons([sym("store"), sym("i64"), pa, head(xs), head(tail(xs))], acc), rest)

# Expand ($x7 x1 x2 ...) -> ((x1 i64) (x2 i64) ...) prepended onto rest (tail-recursive).
# local
def xa_air_rt_w1n_exp_params(xs, acc, rest):
    if (xs is None):
        return xa_air_rt_w1n_rev_prepend(acc, rest)
    else:
        return xa_air_rt_w1n_exp_params(tail(xs), cons([head(xs), sym("i64")], acc), rest)

# Expand ($x10 k1 v1 ...) -> ((set! k1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
# local
def xa_air_rt_w1n_exp_sets(xs, acc, rest):
    if (xs is None):
        return xa_air_rt_w1n_rev_prepend(acc, rest)
    elif (tail(xs) is None):
        raise RuntimeError("xa-air-rt-w1n-exp-sets: odd arg count")
    else:
        return xa_air_rt_w1n_exp_sets(tail(tail(xs)), cons([sym("set!"), head(xs), head(tail(xs))], acc), rest)

# Splice rows through numeric template (keys body) onto rest (tail-recursive).
# local
def xa_air_rt_w1n_exp_rows(keys, body, rows, acc, rest):
    if (rows is None):
        return xa_air_rt_w1n_rev_prepend(acc, rest)
    else:
        sub = xa_air_rt_pal_ffi_sub(body, xa_air_rt_w1n_zip(keys, head(rows), None))
        return xa_air_rt_w1n_exp_rows(keys, body, tail(rows), xa_air_rt_w1n_rev_prepend(sub, acc), rest)

# Zip keys with the first (len keys) elements of args, returning (alist . remaining-args); fail-closed on short chunk.
# local
def xa_air_rt_w1n_take_zip(keys, args, acc):
    if (keys is None):
        return cons(reverse(acc), args)
    elif (args is None):
        raise RuntimeError("xa-air-rt-w1n-take-zip: short chunk")
    else:
        return xa_air_rt_w1n_take_zip(tail(keys), tail(args), cons(cons(head(keys), head(args)), acc))

# Splice flat chunked args (arity = len keys) through numeric template (keys body) onto rest (tail-recursive).
# Rejects non-empty args against a 0-key template to prevent non-termination.
# local
def xa_air_rt_w1n_exp_chunks(keys, body, args, acc, rest):
    if (args is None):
        return xa_air_rt_w1n_rev_prepend(acc, rest)
    elif (keys is None):
        raise RuntimeError("xa-air-rt-w1n-exp-chunks: zero-arity splice with args")
    else:
        p = xa_air_rt_w1n_take_zip(keys, args, None)
        sub = xa_air_rt_pal_ffi_sub(body, head(p))
        return xa_air_rt_w1n_exp_chunks(keys, body, tail(p), xa_air_rt_w1n_rev_prepend(sub, acc), rest)

# Built-in compact AIR shorthands (reusing already-interned $x* symbols):
#   ($x0 tid a...) -> numeric template tid | ($x1 tid rows) -> splice rows through tid
#   ($x2 k v...) -> ((k i64 v)...) | ($x3 pa o v...) -> ((store i64 pa o v)...) | ($x7 x...) -> ((x i64)...)
#   ($x8 (k v...) body...) -> (let* (($x2 k v...)) body...) | ($x9 (k v...) body...) -> (let (($x2 k v...)) body...)
#   ($x10 k v...) -> ((set! k v)...) | ($x11 c b...) -> (if c (progn b...))
#   ($x12 x b...) -> (if (!= x 0) b...) | ($x13 x b...) -> (if (== x 0) b...) | ($x16 c a...) -> (if c (tailcall a...))
#   (tid a...) [tid > 0] -> numeric template tid | (-tid a...) [tid > 0] -> chunk-splice tid
#   (-101 x) -> w1n-dlen8 | (-102 dst x d) -> w1n-put-d8 | (-103 r out) -> w1n-swar8-binds
# Expand one numeric-headed form (hd . args) onto pend.
# local
def xa_air_rt_w1n_expand_num(hd, args, pend, nvec):
    if al_num_eq(hd, -101):
        return cons(xa_air_rt_w1n_dlen8(head(args)), pend)
    elif al_num_eq(hd, -102):
        return cons(xa_air_rt_w1n_put_d8(head(args), head(tail(args)), head(tail(tail(args)))), pend)
    elif al_num_eq(hd, -103):
        return cons(xa_air_rt_w1n_swar8_binds(head(args), head(tail(args))), pend)
    elif (hd > 0):
        e = xa_air_rt_w1n_num_lookup(hd, nvec)
        return cons(xa_air_rt_pal_ffi_sub(head(tail(e)), xa_air_rt_w1n_zip(head(e), args, None)), pend)
    elif (hd < 0):
        e = xa_air_rt_w1n_num_lookup(al_wrap((0 - hd)), nvec)
        return xa_air_rt_w1n_exp_chunks(head(e), head(tail(e)), args, None, pend)
    else:
        raise RuntimeError("xa-air-rt-w1n-expand-hd: template id 0 not allowed in body")

# Expand one symbol-shorthand hit (fixnum tag for built-in $x* or (keys body) pair from stbl) onto pend.
# local
def xa_air_rt_w1n_expand_sym(hit, args, pend, nvec):
    if pairp(hit):
        return cons(xa_air_rt_pal_ffi_sub(head(tail(hit)), xa_air_rt_w1n_zip(head(hit), args, None)), pend)
    else:
        if al_num_eq(hit, 0):
            e = xa_air_rt_w1n_num_lookup(head(args), nvec)
            return cons(xa_air_rt_pal_ffi_sub(head(tail(e)), xa_air_rt_w1n_zip(head(e), tail(args), None)), pend)
        elif al_num_eq(hit, 1):
            e = xa_air_rt_w1n_num_lookup(head(args), nvec)
            return xa_air_rt_w1n_exp_rows(head(e), head(tail(e)), head(tail(args)), None, pend)
        elif al_num_eq(hit, 2):
            return xa_air_rt_w1n_exp_i64_binds(args, None, pend)
        elif al_num_eq(hit, 3):
            return xa_air_rt_w1n_exp_stores(head(args), tail(args), None, pend)
        elif al_num_eq(hit, 7):
            return xa_air_rt_w1n_exp_params(args, None, pend)
        elif al_num_eq(hit, 8):
            return cons(cons(sym("let*"), cons([cons(sym("$x2"), head(args))], tail(args))), pend)
        elif al_num_eq(hit, 9):
            return cons(cons(sym("let"), cons([cons(sym("$x2"), head(args))], tail(args))), pend)
        elif al_num_eq(hit, 10):
            return xa_air_rt_w1n_exp_sets(args, None, pend)
        elif al_num_eq(hit, 11):
            return cons([sym("if"), head(args), cons(sym("progn"), tail(args))], pend)
        elif al_num_eq(hit, 12):
            return cons(cons(sym("if"), cons([sym("!="), head(args), 0], tail(args))), pend)
        elif al_num_eq(hit, 13):
            return cons(cons(sym("if"), cons([sym("=="), head(args), 0], tail(args))), pend)
        else:
            return cons([sym("if"), head(args), cons(sym("tailcall"), tail(args))], pend)

# Iterative tail-recursive S-expression walker expanding w1n template shorthands (O(1) dispatch).
# local
def xa_air_rt_w1n_walk(pend, done, stk, nvec, smap):
    if (pend is None):
        res = reverse(done)
        if (stk is None):
            return res
        else:
            fr = head(stk)
            return xa_air_rt_w1n_walk(head(fr), cons(res, tail(fr)), tail(stk), nvec, smap)
    else:
        el = head(pend)
        rest = tail(pend)
        if pairp(el):
            hd = head(el)
            if numberp(hd):
                return xa_air_rt_w1n_walk(xa_air_rt_w1n_expand_num(hd, tail(el), rest, nvec), done, stk, nvec, smap)
            elif symbolp(hd):
                hit = smap.get(hd)
                if (hit is None):
                    return xa_air_rt_w1n_walk(el, None, cons(cons(rest, done), stk), nvec, smap)
                else:
                    return xa_air_rt_w1n_walk(xa_air_rt_w1n_expand_sym(hit, tail(el), rest, nvec), done, stk, nvec, smap)
            else:
                return xa_air_rt_w1n_walk(el, None, cons(cons(rest, done), stk), nvec, smap)
        else:
            return xa_air_rt_w1n_walk(rest, cons(el, done), stk, nvec, smap)

# Normalize a compact noguard routine header (routine name params ret body...) -> full AIR header.
# local
def xa_air_rt_w1n_norm_hdr(r):
    r3 = tail(tail(tail(r)))
    if (pairp(r3) and al_eq(head(r3), sym("->"))):
        return r
    else:
        return cons(
            sym("routine"),
            cons(
                head(tail(r)),
                cons(
                    head(tail(tail(r))),
                    cons(sym("->"), cons([head(r3)], cons([sym("attrs"), sym("noguard")], tail(r3))))
                )
            )
        )

# Expand one compact routine entry (full, numeric-template, or compact noguard) into full AIR.
# local
def xa_air_rt_w1n_expand_one(it, nvec, smap):
    a2 = head(tail(tail(it)))
    a3 = tail(tail(tail(it)))
    r = (it if (pairp(a3) and al_eq(head(a3), sym("->"))) else ((
        lambda e:
            xa_air_rt_w1n_norm_hdr(xa_air_rt_pal_ffi_sub(head(tail(e)), xa_air_rt_w1n_zip(head(e), cons(head(tail(it)), a3), None)))
    )(xa_air_rt_w1n_num_lookup(a2, nvec)) if numberp(a2) else xa_air_rt_w1n_norm_hdr(it)))
    return xa_air_rt_w1n_walk(r, None, None, nvec, smap)

# Tail-recursive inner loop over compact routine entries using prebuilt O(1) nvec and smap.
# local
def xa_air_rt_w1n_expand_loop(rs, nvec, smap, acc):
    if (rs is None):
        return reverse(acc)
    else:
        return xa_air_rt_w1n_expand_loop(tail(rs), nvec, smap, cons(xa_air_rt_w1n_expand_one(head(rs), nvec, smap), acc))

# Public helper expanding a list of compact routine entries onto acc (reversed) in tail position.
def xa_air_rt_w1n_expand_list(rs, ntbl, stbl, acc):
    nvec = xa_air_rt_w1n_fill_nmap(ntbl, {})
    smap = xa_air_rt_w1n_make_smap(stbl)
    return xa_air_rt_w1n_expand_loop(rs, nvec, smap, acc)

# Return t if any element of parameter list `ps` is a `($x7 ...)` shorthand (zero allocation).
# local
def xa_air_rt_w1n_params_has_x7_p(ps):
    if (ps is None):
        return None
    else:
        p = head(ps)
        if (pairp(p) and al_eq(head(p), sym("$x7"))):
            return True
        else:
            return xa_air_rt_w1n_params_has_x7_p(tail(ps))

# Expand any ($x7 x...) shorthand inside a routine parameter list without walking the body.
# local
def xa_air_rt_w1n_exp_param_list(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        if (pairp(p) and al_eq(head(p), sym("$x7"))):
            return xa_air_rt_w1n_exp_param_list(tail(ps), xa_air_rt_w1n_rev_prepend(xa_air_rt_w1n_exp_params(tail(p), None, None), acc))
        else:
            return xa_air_rt_w1n_exp_param_list(tail(ps), cons(p, acc))

# Build a valid lazy AIR routine header form (routine name params -> rets [attrs] (xa-lazy-rt kind it)) with zero body walk.
# local
def xa_air_rt_w1n_lazy_one(it, kind, nvec):
    nm = head(tail(it))
    a2 = head(tail(tail(it)))
    a3 = tail(tail(tail(it)))
    if (pairp(a3) and al_eq(head(a3), sym("->"))):
        rets = head(tail(a3))
        r5 = tail(tail(a3))
        at = (head(r5) if (pairp(r5) and pairp(head(r5)) and al_eq(head(head(r5)), sym("attrs"))) else None)
        ps = (xa_air_rt_w1n_exp_param_list(a2, None) if al_truthy(xa_air_rt_w1n_params_has_x7_p(a2)) else a2)
        ltag = [sym("xa-lazy-rt"), kind, it]
        if (at is None):
            return [sym("routine"), nm, ps, sym("->"), rets, ltag]
        else:
            return [sym("routine"), nm, ps, sym("->"), rets, at, ltag]
    else:
        hdr3 = (
            (
                lambda e:
                    (
                        lambda b:
                            (
                                lambda b2:
                                    (
                                        lambda b3:
                                            (
                                                lambda raw3:
                                                    xa_air_rt_pal_ffi_sub(raw3, xa_air_rt_w1n_zip(head(e), cons(nm, a3), None))
                                            )((
                                                    (
                                                        lambda r5:
                                                            (
                                                                lambda at:
                                                                    [b2, head(tail(b3)), at]
                                                            )((head(r5) if (pairp(r5) and pairp(head(r5)) and al_eq(head(head(r5)), sym("attrs"))) else None))
                                                    )(tail(tail(b3)))
                                                    if (pairp(b3) and al_eq(head(b3), sym("->")))
                                                    else [b2, [head(b3)], [sym("attrs"), sym("noguard")]]
                                                ))
                                    )(tail(tail(tail(b))))
                            )(head(tail(tail(b))))
                    )(head(tail(e)))
            )(xa_air_rt_w1n_num_lookup(a2, ({} if (nvec is None) else nvec)))
            if numberp(a2)
            else [a2, [head(a3)], [sym("attrs"), sym("noguard")]]
        )
        p0 = head(hdr3)
        ps = (xa_air_rt_w1n_exp_param_list(p0, None) if al_truthy(xa_air_rt_w1n_params_has_x7_p(p0)) else p0)
        rets = head(tail(hdr3))
        at = head(tail(tail(hdr3)))
        ltag = [sym("xa-lazy-rt"), kind, it]
        if (at is None):
            return [sym("routine"), nm, ps, sym("->"), rets, ltag]
        else:
            return [sym("routine"), nm, ps, sym("->"), rets, at, ltag]

# Wrap a list of compact routine entries as zero-body-walk lazy AIR routine forms (tail-recursive).
# local
def xa_air_rt_w1n_lazy_loop(rs, kind, nvec, acc):
    if (rs is None):
        return reverse(acc)
    else:
        return xa_air_rt_w1n_lazy_loop(tail(rs), kind, nvec, cons(xa_air_rt_w1n_lazy_one(head(rs), kind, nvec), acc))

# Public helper wrapping compact routine entries as lazy AIR forms using O(1) nmap header lookup.
def xa_air_rt_w1n_lazy_list(rs, kind, ntbl, acc):
    nvec = (None if (ntbl is None) else xa_air_rt_w1n_fill_nmap(ntbl, {}))
    return xa_air_rt_w1n_lazy_loop(rs, kind, nvec, acc)

# Index an alist of `(key ...)` template entries into an expected O(1) symbol-keyed map.
def xa_air_rt_w1n_index_tmpls(xs, m):
    if (xs is None):
        return m
    else:
        return xa_air_rt_w1n_index_tmpls(tail(xs), map_put(m, head(head(xs)), head(xs)))

# Build a lazy routine shell preserving exact `params`, `rets`, and optional `(attrs ...)`.
# local
def xa_air_rt_w1n_make_shell(nm, params, rets, attrs, kind, it):
    tag = [sym("xa-lazy-rt"), kind, it]
    if (attrs is None):
        return [sym("routine"), nm, params, sym("->"), rets, tag]
    else:
        return [sym("routine"), nm, params, sym("->"), rets, attrs, tag]

# Public helper wrapping template-based routine parts (hamt-a, hamt-b, pvec) as lazy AIR shells
# with exact `(params -> rets)` and `(attrs ...)` preserved from `hdr-m` (or from `it` when `hdr-m` is nil).
def xa_air_rt_w1n_lazy_tmpl_parts(parts, items, kind, hdr_m, acc):
    if (not (items is None)):
        it = head(items)
        r = (
            (
                (
                    lambda r5:
                        (
                            lambda at:
                                xa_air_rt_w1n_make_shell(nth(1, it), nth(2, it), nth(4, it), at, kind, it)
                        )((head(r5) if (pairp(r5) and pairp(head(r5)) and al_eq(head(head(r5)), sym("attrs"))) else None))
                )(tail(tail(tail(tail(tail(it))))))
                if (hdr_m is None)
                else it
            )
            if al_eq(nth(3, it), sym("->"))
            else (
                lambda h:
                    (
                        lambda _:
                            (
                                lambda p0:
                                    (
                                        lambda ps:
                                            xa_air_rt_w1n_make_shell(nth(1, it), ps, nth(2, h), nth(3, h), kind, it)
                                    )((nth(3, it) if al_eq(p0, sym("arg0")) else (append(tail(p0), [nth(3, it)]) if (pairp(p0) and al_eq(head(p0), sym("app-p3"))) else (append(tail(p0), [[nth(3, it), sym("val")]]) if (pairp(p0) and al_eq(head(p0), sym("app-ev"))) else p0))))
                            )(nth(1, h))
                    )((raise_err("xa-air-rt-w1n-lazy-tmpl-parts: unknown template") if (h is None) else None))
            )(hdr_m.get(nth(2, it)))
        )
        return xa_air_rt_w1n_lazy_tmpl_parts(parts, tail(items), kind, hdr_m, cons(r, acc))
    elif (parts is None):
        return reverse(acc)
    else:
        return xa_air_rt_w1n_lazy_tmpl_parts(tail(parts), head(parts), kind, hdr_m, acc)

# Expand a single `(xa-lazy-rt kind it)` for `$x*` / `ffi` kinds with expected O(1) map cache (zero hit pair allocs).
# local
def xa_air_rt_w1n_expand_x_cached(kind, it, cm):
    s0 = cm.get("smap")
    smap1 = (xa_air_rt_w1n_make_smap(xa_air_rt_w1n_stmpl()) if (s0 is None) else s0)
    cm1 = (map_put(cm, "smap", smap1) if (s0 is None) else cm)
    src = (xa_air_rt_pal_ffi_expand(it) if al_eq(kind, sym("ffi")) else it)
    if al_eq(kind, sym("w1n")):
        v0 = cm1.get("w1n")
        if (v0 is None):
            v1 = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), {})
            return cons(xa_air_rt_w1n_expand_one(src, v1, smap1), map_put(cm1, "w1n", v1))
        else:
            return cons(xa_air_rt_w1n_expand_one(src, v0, smap1), cm1)
    elif al_eq(kind, sym("w1d")):
        v0 = cm1.get("w1d")
        if (v0 is None):
            v1 = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1d_bytes_ntbl(), {})
            return cons(xa_air_rt_w1n_expand_one(src, v1, smap1), map_put(cm1, "w1d", v1))
        else:
            return cons(xa_air_rt_w1n_expand_one(src, v0, smap1), cm1)
    elif (al_eq(kind, sym("w2p")) or al_eq(kind, sym("ffi"))):
        v0 = cm1.get("emp")
        if (v0 is None):
            v1 = {}
            return cons(xa_air_rt_w1n_expand_one(src, v1, smap1), map_put(cm1, "emp", v1))
        else:
            return cons(xa_air_rt_w1n_expand_one(src, v0, smap1), cm1)
    else:
        raise RuntimeError("xa-air-rt-w1n: unknown lazy routine kind")

# Expand a single (xa-lazy-rt kind it) marker with an immutable map cache.
# Returns `(expanded-form . updated-cache)`, indexing each lookup table at most once (zero throwaway pairs on hits).
def xa_air_rt_w1n_expand_lazy_tag_cached(ltag, cache):
    kind = head(tail(ltag))
    it = head(tail(tail(ltag)))
    cm = ({} if (cache is None) else cache)
    if al_eq(kind, sym("w1f")):
        v0 = cm.get("w1f")
        if (v0 is None):
            v1 = xa_air_rt_w1f_tmpls()
            return cons(xa_air_rt_w1f_expand_one(it, v1), map_put(cm, "w1f", v1))
        else:
            return cons(xa_air_rt_w1f_expand_one(it, v0), cm)
    elif (al_eq(kind, sym("hamt-a")) or al_eq(kind, sym("hamt-a3"))):
        v0 = cm.get("hamt-a")
        p3 = al_eq(kind, sym("hamt-a3"))
        if (v0 is None):
            v1 = xa_air_rt_w1d_hamt_a_tmpls_ctx()
            return cons(xa_air_rt_w1d_hamt_a_expand_one(it, v1, p3), map_put(cm, "hamt-a", v1))
        else:
            return cons(xa_air_rt_w1d_hamt_a_expand_one(it, v0, p3), cm)
    elif al_eq(kind, sym("hamt-b")):
        v0 = cm.get("hamt-b")
        if (v0 is None):
            v1 = xa_air_rt_w1d_hamt_b_tmpls()
            return cons(xa_air_rt_w1d_hamt_b_expand_one(it, v1), map_put(cm, "hamt-b", v1))
        else:
            return cons(xa_air_rt_w1d_hamt_b_expand_one(it, v0), cm)
    elif al_eq(kind, sym("pvec")):
        v0 = cm.get("pvec")
        if (v0 is None):
            v1 = xa_air_rt_w1d_pvec_tmpls()
            return cons(xa_air_rt_w1d_pvec_expand_one(it, v1), map_put(cm, "pvec", v1))
        else:
            return cons(xa_air_rt_w1d_pvec_expand_one(it, v0), cm)
    elif al_eq(kind, sym("parse-one")):
        return cons(head(xa_std_parse_lisp(it)), cm)
    elif al_eq(kind, sym("x64-ew")):
        return cons(xa_air_rt_w1d_x64_ew_expand_one(it), cm)
    else:
        return xa_air_rt_w1n_expand_x_cached(kind, it, cm)

# Expand a single (xa-lazy-rt kind it) marker into its full AIR routine form.
def xa_air_rt_w1n_expand_lazy_tag(ltag):
    return head(xa_air_rt_w1n_expand_lazy_tag_cached(ltag, None))

# Public helper extracting the lazy tag (xa-lazy-rt kind it) from a routine form, or nil if already expanded.
def xa_air_rt_w1n_form_lazy_tag(f):
    if (pairp(f) and al_eq(head(f), sym("routine"))):
        r5 = tail(tail(tail(tail(tail(f)))))
        if (r5 is None):
            return None
        else:
            b0 = (
                (head(tail(r5)) if pairp(tail(r5)) else None)
                if (pairp(head(r5)) and al_eq(head(head(r5)), sym("attrs")))
                else head(r5)
            )
            if (pairp(b0) and al_eq(head(b0), sym("xa-lazy-rt"))):
                return b0
            else:
                return None
    else:
        return None

# Cached variant of `xa-air-rt-w1n-expand-if-lazy`: returns `(expanded-form . updated-cache)`.
def xa_air_rt_w1n_expand_if_lazy_cached(f, cache):
    lt = xa_air_rt_w1n_form_lazy_tag(f)
    if (lt is None):
        return cons(f, cache)
    else:
        return xa_air_rt_w1n_expand_lazy_tag_cached(lt, cache)

# If `f` is a lazy compact routine form, expand it into full AIR; otherwise return `f` unchanged.
def xa_air_rt_w1n_expand_if_lazy(f):
    return head(xa_air_rt_w1n_expand_if_lazy_cached(f, None))

# Cached variant of `xa-air-rt-w1n-expand-lazy-body`: returns `(expanded-body . updated-cache)`.
def xa_air_rt_w1n_expand_lazy_body_cached(b, cache):
    if (pairp(b) and pairp(head(b)) and al_eq(head(head(b)), sym("xa-lazy-rt"))):
        res = xa_air_rt_w1n_expand_lazy_tag_cached(head(b), cache)
        full = head(res)
        r5 = tail(tail(tail(tail(tail(full)))))
        return cons(
            (tail(r5) if (pairp(r5) and pairp(head(r5)) and al_eq(head(head(r5)), sym("attrs"))) else r5),
            tail(res)
        )
    else:
        return cons(b, cache)

# If raw routine body `b` is a lazy marker `((xa-lazy-rt kind it))`, expand and return its full AIR body list.
def xa_air_rt_w1n_expand_lazy_body(b):
    return head(xa_air_rt_w1n_expand_lazy_body_cached(b, None))

# Tail loop expanding lazy routine forms in `fs` while building smap and nvecs at most once on demand.
# local
def xa_air_rt_w1n_expand_lazy_forms_loop(fs, acc, cache):
    if (fs is None):
        return reverse(acc)
    else:
        f = head(fs)
        lt = xa_air_rt_w1n_form_lazy_tag(f)
        if (lt is None):
            return xa_air_rt_w1n_expand_lazy_forms_loop(tail(fs), cons(f, acc), cache)
        else:
            res = xa_air_rt_w1n_expand_lazy_tag_cached(lt, cache)
            return xa_air_rt_w1n_expand_lazy_forms_loop(tail(fs), cons(head(res), acc), tail(res))

# Expand any lazy routine forms in `fs` onto `acc` (reversed) in tail position.
def xa_air_rt_w1n_expand_lazy_forms(fs, acc):
    return xa_air_rt_w1n_expand_lazy_forms_loop(fs, acc, None)

# Numeric AIR routine/sub-form templates (part 1).
# local
def xa_air_rt_w1n_ntmpl_1():
    return [
        [
            0,
            [sym("__name__"), sym("__slow__"), sym("__body__")],
            [
                sym("routine"),
                sym("__name__"),
                [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                sym("val"),
                [
                    sym("$x9"),
                    [sym("wa"), [sym("val->i64"), sym("a")], sym("wb"), [sym("val->i64"), sym("b")]],
                    [
                        sym("let"),
                        [[sym("fa"), sym("f64"), [sym("f"), 0.0]], [sym("fb"), sym("f64"), [sym("f"), 0.0]]],
                        [sym("$x1"), 20, [[sym("wa"), sym("fa"), sym("__slow__")], [sym("wb"), sym("fb"), sym("__slow__")]]],
                        sym("__body__")
                    ]
                ]
            ]
        ],
        [
            1,
            [sym("__name__"), sym("__body__")],
            [
                sym("routine"),
                sym("__name__"),
                [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                sym("val"),
                [
                    sym("let"),
                    [
                        [sym("fa"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("a")]],
                        [sym("fb"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("b")]]
                    ],
                    sym("__body__")
                ]
            ]
        ],
        [
            2,
            [sym("__name__"), sym("__op__")],
            [
                sym("routine"),
                sym("__name__"),
                [[sym("a"), sym("val")]],
                sym("val"),
                [
                    sym("let"),
                    [[sym("fa"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("a")]]],
                    [sym("$x27"), [sym("__op__"), sym("fa")]]
                ]
            ]
        ],
        [
            3,
            [sym("__name__"), sym("__mode__")],
            [
                sym("routine"),
                sym("__name__"),
                [[sym("x"), sym("f64")]],
                sym("f64"),
                [sym("tailcall"), "rt_soft_f64_round", sym("x"), sym("__mode__")]
            ]
        ],
        [
            4,
            [sym("__name__"), sym("__ty__"), sym("__n__"), sym("__c0__")],
            [
                sym("routine"),
                sym("__name__"),
                [[sym("a"), sym("__ty__")], [sym("b"), sym("__ty__")], [sym("c"), sym("__ty__")]],
                sym("__ty__"),
                [
                    sym("impl"),
                    [
                        sym("$x1"),
                        sym("__c0__"),
                        [
                            [sym("x86-64"), sym("__n__"), 0],
                            [sym("wasm32"), sym("__n__"), 2],
                            [sym("portable"), sym("__n__"), 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            5,
            [sym("__name__"), sym("__fn__"), sym("__ty__"), sym("__n__"), sym("__w__")],
            [
                sym("routine"),
                sym("__name__"),
                [[sym("$x7"), sym("buf")]],
                sym("i64"),
                [
                    sym("$x9"),
                    [sym("i"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("__n__")],
                        [
                            sym("$x9"),
                            [sym("off"), [sym("*"), sym("i"), sym("__w__")]],
                            [
                                sym("store"),
                                sym("__ty__"),
                                [sym("i64->ptr"), sym("buf")],
                                sym("off"),
                                [
                                    sym("call"),
                                    sym("__fn__"),
                                    [sym("load"), sym("__ty__"), [sym("i64->ptr"), sym("buf")], sym("off")],
                                    [sym("load"), sym("__ty__"), [sym("i64->ptr"), sym("buf")], [sym("+"), sym("off"), 16]],
                                    [sym("load"), sym("__ty__"), [sym("i64->ptr"), sym("buf")], [sym("+"), sym("off"), 32]]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                [sym("ret"), sym("buf")]
            ]
        ],
        [
            6,
            [sym("__name__"), sym("__tg__"), sym("__v__"), sym("__ty__"), sym("__fn__")],
            [
                sym("routine"),
                sym("__name__"),
                [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
                sym("val"),
                [
                    sym("$x9"),
                    [sym("ws"), [sym("val->i64"), sym("s")], sym("wi"), [sym("val->i64"), sym("idx")]],
                    [
                        sym("$x11"),
                        [sym("!="), [sym("and"), sym("wi"), 7], 0],
                        [sym("call-void"), "rt_err_not_num"],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), [sym("and"), sym("ws"), 7], 5],
                        [sym("call-void"), "rt_err_type"],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("$x9"),
                        [sym("hdr"), [sym("$x6"), [sym("-"), sym("ws"), 5], 0]],
                        [
                            sym("$x11"),
                            [sym("!="), [sym("and"), sym("hdr"), 248], sym("__tg__")],
                            [sym("call-void"), "rt_err_type"],
                            [sym("ret"), [None]]
                        ],
                        [
                            sym("$x8"),
                            [
                                sym("i"),
                                [sym("sar"), sym("wi"), 3],
                                sym("n"),
                                [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 8], 3]
                            ],
                            [sym("$x15"), [sym("<"), sym("i"), 0], sym("i"), [sym("+"), sym("i"), sym("n")]],
                            [
                                sym("$x11"),
                                [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                                [sym("call-void"), "rt_prim_oob"],
                                [sym("ret"), [None]]
                            ],
                            [
                                sym("$x13"),
                                sym("i"),
                                [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]], 8]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("__v__"),
                                        sym("__ty__"),
                                        [
                                            sym("load"),
                                            sym("__ty__"),
                                            [sym("i64->ptr"), [sym("-"), sym("ws"), 5]],
                                            [sym("+"), 8, [sym("*"), sym("i"), 8]]
                                        ]
                                    ]
                                ],
                                [sym("tailcall"), sym("__fn__"), sym("__v__")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            7,
            [sym("__name__"), sym("__params__"), sym("__n__"), sym("__fn__"), sym("__a__")],
            [
                sym("routine"),
                sym("__name__"),
                sym("__params__"),
                sym("->"),
                [sym("f64")],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("__n__"), 1]]
                ],
                [
                    sym("$x9"),
                    [sym("has_avx"), [sym("$x6"), [sym("sym-addr"), "rt_has_avx2_fma"], 0]],
                    [
                        sym("$x16"),
                        [sym("<"), sym("__n__"), 16384],
                        sym("__fn__"),
                        [sym("$x1"), 25, sym("__a__")],
                        0,
                        sym("__n__"),
                        sym("has_avx")
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("ch"), sym("i64"), [sym("and"), [sym("shr"), sym("__n__"), 2], -8]],
                            [
                                sym("c0"),
                                sym("f64"),
                                [sym("call"), sym("__fn__"), [sym("$x1"), 25, sym("__a__")], 0, sym("ch"), sym("has_avx")]
                            ],
                            [
                                sym("c1"),
                                sym("f64"),
                                [sym("call"), sym("__fn__"), [sym("$x1"), 25, sym("__a__")], sym("ch"), sym("ch"), sym("has_avx")]
                            ],
                            [
                                sym("c2"),
                                sym("f64"),
                                [
                                    sym("call"),
                                    sym("__fn__"),
                                    [sym("$x1"), 25, sym("__a__")],
                                    [sym("*"), sym("ch"), 2],
                                    sym("ch"),
                                    sym("has_avx")
                                ]
                            ],
                            [sym("s3"), sym("i64"), [sym("*"), sym("ch"), 3]],
                            [
                                sym("c3"),
                                sym("f64"),
                                [
                                    sym("call"),
                                    sym("__fn__"),
                                    [sym("$x1"), 25, sym("__a__")],
                                    sym("s3"),
                                    [sym("-"), sym("__n__"), sym("s3")],
                                    sym("has_avx")
                                ]
                            ]
                        ],
                        [
                            sym("ret"),
                            [sym("fadd"), [sym("fadd"), sym("c0"), sym("c1")], [sym("fadd"), sym("c2"), sym("c3")]]
                        ]
                    ]
                ]
            ]
        ],
        [
            8,
            [sym("__name__"), sym("__a__"), sym("__b__"), sym("__c0__")],
            [
                sym("routine"),
                sym("__name__"),
                [[sym("$x7"), sym("w0"), sym("q")]],
                sym("i64"),
                [sym("$x1"), 25, sym("__a__")],
                [
                    sym("$x8"),
                    [
                        sym("lz"),
                        [sym("clz"), sym("w0")],
                        sym("w"),
                        [sym("shl"), sym("w0"), sym("lz")],
                        sym("exp2_base"),
                        0,
                        sym("elo"),
                        0,
                        sym("ehi"),
                        0
                    ],
                    [sym("if"), [sym(">="), sym("q"), 0], sym("__b__"), sym("__c0__")],
                    [
                        sym("$x8"),
                        [
                            sym("hi_w"),
                            [sym("$x28"), sym("ehi"), 3, [sym("shr"), sym("elo"), 61]],
                            sym("lo_w"),
                            [sym("shl"), sym("elo"), 3],
                            sym("p0_hi"),
                            [sym("umulh"), sym("w"), sym("lo_w")],
                            sym("p1_lo"),
                            [sym("*"), sym("w"), sym("hi_w")],
                            sym("p1_hi"),
                            [sym("umulh"), sym("w"), sym("hi_w")],
                            sym("mid_sum"),
                            [sym("+"), sym("p1_lo"), sym("p0_hi")],
                            sym("carry"),
                            [sym("$x25"), [sym("u<"), sym("mid_sum"), sym("p1_lo")]],
                            sym("upper"),
                            [sym("+"), sym("p1_hi"), sym("carry")],
                            sym("u_low9"),
                            [sym("and"), sym("upper"), 511]
                        ],
                        [sym("$x14"), [sym("and"), [sym("=="), sym("u_low9"), 511], [sym("u>="), sym("mid_sum"), -16]], -1],
                        [sym("$x14"), [sym("and"), [sym("=="), sym("u_low9"), 0], [sym("u<"), sym("mid_sum"), 16]], -1],
                        [
                            sym("$x8"),
                            [
                                sym("msb"),
                                [sym("shr"), sym("upper"), 63],
                                sym("bexp"),
                                [sym("$x40"), sym("exp2_base"), sym("msb"), 1075]
                            ],
                            [sym("$x14"), [sym("<="), sym("bexp"), 0], -1],
                            [
                                sym("$x8"),
                                [
                                    sym("mant"),
                                    [sym("shr"), sym("upper"), [sym("+"), 9, sym("msb")]],
                                    sym("half_bit"),
                                    [sym("and"), sym("mant"), 1]
                                ],
                                [sym("set!"), sym("mant"), [sym("shr"), [sym("+"), sym("mant"), sym("half_bit")], 1]],
                                [
                                    sym("$x11"),
                                    [sym("!="), [sym("shr"), sym("mant"), 53], 0],
                                    [sym("set!"), sym("mant"), [sym("shr"), sym("mant"), 1]],
                                    [sym("$x23"), sym("bexp"), 1]
                                ],
                                [sym("$x14"), [sym(">="), sym("bexp"), 2047], 9218868437227405312],
                                [sym("ret"), [sym("$x28"), sym("bexp"), 52, [sym("and"), sym("mant"), 4503599627370495]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            9,
            [sym("__name__"), sym("__params__"), sym("__ty__"), sym("__a__"), sym("__ret__")],
            [
                sym("routine"),
                sym("__name__"),
                sym("__params__"),
                sym("->"),
                [sym("__ty__")],
                [sym("attrs"), sym("noguard"), sym("noreturn")],
                sym("__a__"),
                [sym("ret"), sym("__ret__")]
            ]
        ],
        [
            10,
            [sym("__name__"), sym("__params__"), sym("__n__"), sym("__a__"), sym("__body__")],
            [
                sym("routine"),
                sym("__name__"),
                sym("__params__"),
                sym("->"),
                [sym("val")],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("__n__"), 1]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("totb"),
                            [sym("+"), 16, [sym("*"), sym("__n__"), 8]],
                            sym("p"),
                            [sym("call"), "rt_alloc", sym("totb")]
                        ],
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                        [sym("$x1"), 25, sym("__a__")]
                    ],
                    [sym("$x3"), sym("pp"), 0, [sym("$x28"), sym("totb"), 8, 56], 8, sym("__n__")],
                    [sym("$x1"), 25, sym("__body__")]
                ]
            ]
        ]
    ]

# Numeric AIR routine/sub-form templates (part 2).
# local
def xa_air_rt_w1n_ntmpl_2():
    return [
        [
            20,
            [sym("__w__"), sym("__f__"), sym("__slow__")],
            [
                [
                    sym("$x13"),
                    [sym("and"), sym("__w__"), 7],
                    [sym("set!"), sym("__f__"), [sym("i64->f64"), [sym("sar"), sym("__w__"), 3]]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), [sym("and"), sym("__w__"), 7], 5],
                            [sym("=="), [sym("$x42"), sym("__w__")], 216]
                        ],
                        [
                            sym("set!"),
                            sym("__f__"),
                            [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("__w__"), 5]], 8]
                        ],
                        [sym("tailcall"), sym("__slow__"), sym("a"), sym("b")]
                    ]
                ]
            ]
        ],
        [21, [sym("__op__")], [sym("$x27"), [sym("__op__"), sym("fa"), sym("fb")]]],
        [
            22,
            [sym("__op__")],
            [sym("ret"), [sym("if"), [sym("__op__"), sym("fa"), sym("fb")], [sym("true")], [None]]]
        ],
        [
            23,
            [sym("__a__"), sym("__n__"), sym("__mode__")],
            [
                [
                    sym("__a__"),
                    [
                        sym("ret"),
                        [
                            sym("bits->f64"),
                            [
                                sym("call"),
                                "rt_fmx_soft_core",
                                [sym("f64->bits"), sym("a")],
                                [sym("f64->bits"), sym("b")],
                                [sym("f64->bits"), sym("c")],
                                52,
                                sym("__n__"),
                                sym("__mode__")
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            24,
            [sym("__a__"), sym("__n__"), sym("__mode__")],
            [
                [
                    sym("__a__"),
                    [
                        sym("ret"),
                        [
                            sym("bits->f32"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call"),
                                    "rt_fmx_soft_core",
                                    [sym("zext"), sym("i64"), [sym("f32->bits"), sym("a")]],
                                    [sym("zext"), sym("i64"), [sym("f32->bits"), sym("b")]],
                                    [sym("zext"), sym("i64"), [sym("f32->bits"), sym("c")]],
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
        [25, [sym("__v__")], [sym("__v__")]],
        [
            26,
            [
                sym("__a__"),
                sym("__r1__"),
                sym("__r2__"),
                sym("__r3__"),
                sym("__p1__"),
                sym("__p2__"),
                sym("__v__")
            ],
            [
                [
                    sym("$x2"),
                    sym("__r1__"),
                    [sym("$x19"), sym("__a__"), 109951163, 40],
                    sym("__r2__"),
                    [sym("$x20"), sym("__r1__"), [sym("$x18"), sym("__a__"), sym("__r1__"), 10000], 32],
                    sym("__r3__"),
                    [sym("and"), [sym("$x19"), sym("__r2__"), 10486, 20], 545460846719],
                    sym("__p1__"),
                    [sym("+"), [sym("shl"), sym("__r2__"), 16], [sym("*"), sym("__r3__"), -6553599]],
                    sym("__p2__"),
                    [sym("and"), [sym("$x19"), sym("__p1__"), 103, 10], 4222189076152335],
                    sym("__v__"),
                    [sym("$x40"), [sym("shl"), sym("__p1__"), 8], [sym("*"), sym("__p2__"), -2559], 3472328296227680304]
                ]
            ]
        ],
        [
            27,
            [sym("__a__"), sym("__v__")],
            [
                [
                    sym("$x1"),
                    26,
                    [[sym("__a__"), sym("sw_h"), sym("sw_v"), sym("sw_t"), sym("sw_w"), sym("sw_d"), sym("__v__")]]
                ]
            ]
        ],
        [
            33,
            [sym("__w__"), sym("__fn__")],
            [
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("__w__"), 7], 5],
                        [sym("!="), [sym("$x42"), sym("__w__")], 56]
                    ],
                    sym("__fn__"),
                    sym("__w__")
                ]
            ]
        ],
        [
            36,
            [sym("__a__"), sym("__r2__"), sym("__r1__"), sym("__r__")],
            [
                [
                    sym("$x2"),
                    sym("__r2__"),
                    [sym("*"), sym("__a__"), sym("ehi")],
                    sym("__r1__"),
                    [sym("umulh"), sym("__a__"), sym("ehi")],
                    sym("__r__"),
                    [sym("+"), sym("__r2__"), [sym("umulh"), sym("__a__"), sym("elo")]]
                ]
            ]
        ],
        [
            52,
            [sym("__a__"), sym("__b__"), sym("__n__")],
            [
                [
                    sym("$x9"),
                    [sym("qvp"), sym("__a__"), sym("qvm"), sym("__b__")],
                    [
                        sym("$x11"),
                        [sym("u>"), sym("qvp"), sym("qvm")],
                        [sym("$x10"), sym("vp"), sym("qvp"), sym("vm"), sym("qvm")],
                        [sym("$x23"), sym("jf"), sym("__n__")]
                    ]
                ]
            ]
        ],
        [
            55,
            [sym("__fn__"), sym("__tg__"), sym("__len__"), sym("__body__")],
            [
                [
                    sym("if"),
                    [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                    sym("__fn__")
                ],
                [sym("hp-set"), sym("end")],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                    [sym("$x3"), sym("p"), 0, sym("__tg__"), 8, sym("__len__")],
                    [sym("$x1"), 25, sym("__body__")],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                ]
            ]
        ],
        [
            63,
            [sym("__a__")],
            [[sym("store"), sym("i8"), sym("buf"), sym("out"), sym("__a__")], [sym("$x23"), sym("out"), 1]]
        ],
        [
            65,
            [sym("__a__"), sym("__b__")],
            [[sym("$x14"), [sym("u>"), sym("__a__"), sym("inf")], [sym("or"), sym("__b__"), sym("quiet")]]]
        ],
        [
            66,
            [sym("__a__"), sym("__b__")],
            [
                [
                    sym("$x14"),
                    [
                        sym("and"),
                        [sym("u>"), sym("__a__"), sym("inf")],
                        [sym("=="), [sym("and"), sym("__b__"), sym("quiet")], 0]
                    ],
                    [sym("or"), sym("__b__"), sym("quiet")]
                ]
            ]
        ],
        [
            67,
            [sym("__a__"), sym("__b__")],
            [[sym("$x14"), [sym("u>"), sym("__a__"), sym("inf")], sym("__b__")]]
        ],
        [
            80,
            [sym("__a__"), sym("__b__"), sym("__c0__"), sym("__c1__"), sym("__op__")],
            [
                [
                    sym("while"),
                    [sym("__a__"), sym("k"), sym("__b__")],
                    [sym("set!"), sym("x"), [sym("__c0__"), sym("x"), sym("__c1__")]],
                    [sym("set!"), sym("k"), [sym("__op__"), sym("k"), sym("__b__")]]
                ]
            ]
        ]
    ]

# Symbol shorthand AIR templates (part 1).
# local
def xa_air_rt_w1n_stmpl_1():
    return [
        [
            sym("$x4"),
            [sym("__dp__"), sym("__n__"), sym("__v__")],
            [sym("store"), sym("i8"), sym("__dp__"), sym("__n__"), [sym("trunc"), sym("i8"), sym("__v__")]]
        ],
        [
            sym("$x5"),
            [sym("__p__"), sym("__a__")],
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("__p__"), sym("__a__")]]
        ],
        [
            sym("$x6"),
            [sym("__p__"), sym("__a__")],
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("__p__")], sym("__a__")]
        ],
        [sym("$x14"), [sym("__a__"), sym("__b__")], [sym("if"), sym("__a__"), [sym("ret"), sym("__b__")]]],
        [
            sym("$x15"),
            [sym("__a__"), sym("__b__"), sym("__c0__")],
            [sym("if"), sym("__a__"), [sym("set!"), sym("__b__"), sym("__c0__")]]
        ],
        [
            sym("$x17"),
            [sym("__a__"), sym("__b__"), sym("__c0__")],
            [sym("shr"), [sym("umulh"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        [
            sym("$x18"),
            [sym("__a__"), sym("__b__"), sym("__c0__")],
            [sym("-"), sym("__a__"), [sym("*"), sym("__b__"), sym("__c0__")]]
        ],
        [
            sym("$x19"),
            [sym("__a__"), sym("__b__"), sym("__c0__")],
            [sym("shr"), [sym("*"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        [
            sym("$x20"),
            [sym("__a__"), sym("__b__"), sym("__c0__")],
            [sym("or"), sym("__a__"), [sym("shl"), sym("__b__"), sym("__c0__")]]
        ],
        [
            sym("$x21"),
            [sym("__a__"), sym("__b__"), sym("__c0__")],
            [sym("and"), [sym("shr"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        [
            sym("$x22"),
            [sym("__a__"), sym("__b__"), sym("__c0__")],
            [sym("+"), [sym("*"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        [
            sym("$x23"),
            [sym("__v__"), sym("__a__")],
            [sym("set!"), sym("__v__"), [sym("+"), sym("__v__"), sym("__a__")]]
        ],
        [
            sym("$x24"),
            [sym("__v__"), sym("__a__")],
            [sym("set!"), sym("__v__"), [sym("-"), sym("__v__"), sym("__a__")]]
        ],
        [sym("$x25"), [sym("__a__")], [sym("select"), sym("__a__"), 1, 0]],
        [sym("$x27"), [sym("__a__")], [sym("tailcall"), "rt_f64_box", sym("__a__")]],
        [
            sym("$x28"),
            [sym("__a__"), sym("__b__"), sym("__c0__")],
            [sym("or"), [sym("shl"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        [
            sym("$x29"),
            [sym("__p__"), sym("__a__")],
            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("__p__"), sym("__a__")]]
        ],
        [
            sym("$x30"),
            [sym("__a__")],
            [
                sym("load"),
                sym("i16"),
                [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("__a__"), 1]]],
                0
            ]
        ],
        [
            sym("$x31"),
            [sym("__a__"), sym("__dp__"), sym("__n__")],
            [
                sym("let*"),
                [[sym("$x1"), 27, [[sym("__a__"), sym("d8_w")]]]],
                [sym("store"), sym("i64"), sym("__dp__"), sym("__n__"), sym("d8_w")]
            ]
        ],
        [
            sym("$x32"),
            [sym("__a__"), sym("__dp__")],
            [
                sym("if"),
                [sym("u<"), sym("__a__"), 100],
                [
                    sym("if"),
                    [sym("u<"), sym("__a__"), 10],
                    [sym("$x4"), sym("__dp__"), 0, [sym("+"), sym("__a__"), 48]],
                    [sym("store"), sym("i16"), sym("__dp__"), 0, [sym("$x30"), sym("__a__")]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("d4_h"),
                        [sym("$x19"), sym("__a__"), 5243, 19],
                        sym("d4_l"),
                        [sym("$x18"), sym("__a__"), sym("d4_h"), 100]
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("d4_h"), 10],
                        [
                            sym("progn"),
                            [sym("$x4"), sym("__dp__"), 0, [sym("+"), sym("d4_h"), 48]],
                            [sym("store"), sym("i16"), sym("__dp__"), 1, [sym("$x30"), sym("d4_l")]]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i16"), sym("__dp__"), 0, [sym("$x30"), sym("d4_h")]],
                            [sym("store"), sym("i16"), sym("__dp__"), 2, [sym("$x30"), sym("d4_l")]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("$x33"),
            [sym("__a__"), sym("__op__")],
            [
                sym("if"),
                [sym("u<"), sym("__a__"), 10000],
                [
                    sym("if"),
                    [sym("u<"), sym("__a__"), 100],
                    [sym("__op__"), [sym("u<"), sym("__a__"), 10], 1, 2],
                    [sym("__op__"), [sym("u<"), sym("__a__"), 1000], 3, 4]
                ],
                [
                    sym("if"),
                    [sym("u<"), sym("__a__"), 1000000],
                    [sym("__op__"), [sym("u<"), sym("__a__"), 100000], 5, 6],
                    [sym("__op__"), [sym("u<"), sym("__a__"), 10000000], 7, 8]
                ]
            ]
        ],
        [
            sym("$x34"),
            [sym("__a__")],
            [
                sym("if"),
                [sym("u<"), sym("__a__"), 100],
                [sym("select"), [sym("u<"), sym("__a__"), 10], 1, 2],
                [sym("select"), [sym("u<"), sym("__a__"), 1000], 3, 4]
            ]
        ],
        [
            sym("$x35"),
            [sym("__r__"), sym("__r1__"), sym("__r2__")],
            [
                sym("or"),
                [sym("shr"), sym("__r__"), sym("jj")],
                [
                    sym("shl"),
                    [sym("+"), sym("__r1__"), [sym("$x25"), [sym("u<"), sym("__r__"), sym("__r2__")]]],
                    sym("sh")
                ]
            ]
        ],
        [
            sym("$x37"),
            [sym("__v__"), sym("__w__")],
            [
                sym("while"),
                [sym("or"), [sym(">"), sym("__v__"), 0], [sym("=="), sym("__w__"), 24]],
                [
                    sym("$x9"),
                    [sym("q"), [sym("$x17"), sym("__v__"), sym("m10"), 3]],
                    [sym("$x24"), sym("__w__"), 1],
                    [sym("$x4"), sym("digs"), sym("__w__"), [sym("+"), [sym("$x18"), sym("__v__"), sym("q"), 10], 48]],
                    [sym("set!"), sym("__v__"), sym("q")]
                ]
            ]
        ],
        [
            sym("$x39"),
            [sym("__fn__"), sym("__n__"), sym("__body__")],
            [
                sym("$x8"),
                [sym("cur"), [sym("hp-get")], sym("nxt"), [sym("+"), sym("cur"), sym("totb")]],
                [
                    sym("if"),
                    [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                    sym("__fn__")
                ],
                [sym("hp-set"), sym("nxt")],
                [sym("$x3"), [sym("i64->ptr"), sym("cur")], 0, [sym("$x28"), sym("totb"), 8, 56], 8, sym("__n__")],
                [sym("$x1"), 25, sym("__body__")]
            ]
        ],
        [
            sym("$x40"),
            [sym("__a__"), sym("__b__"), sym("__c0__")],
            [sym("+"), [sym("+"), sym("__a__"), sym("__b__")], sym("__c0__")]
        ],
        [sym("$x42"), [sym("__w__")], [sym("and"), [sym("$x6"), [sym("-"), sym("__w__"), 5], 0], 248]],
        [
            sym("$x45"),
            [sym("__p__"), sym("__a__"), sym("__v__")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
        ],
        [
            sym("$x48"),
            [sym("__p__"), sym("__a__"), sym("__v__")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
        ],
        [
            sym("$x50"),
            [sym("__p__"), sym("__a__"), sym("__v__")],
            [sym("store"), sym("val"), [sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
        ],
        [
            sym("$x51"),
            [sym("__p__"), sym("__a__"), sym("__v__")],
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
        ]
    ]

# Compact f64 ops and u64 format routines (part 1).
# local
def xa_air_rt_w1n_grpa_1():
    return [
        [sym("routine"), "rt_b_f64_add", 0, "rt_w1n_f64_add_slow", [sym("$x0"), 21, sym("fadd")]],
        [sym("routine"), "rt_w1n_f64_add_slow", 1, [sym("$x0"), 21, sym("fadd")]],
        [sym("routine"), "rt_b_f64_sub", 0, "rt_w1n_f64_sub_slow", [sym("$x0"), 21, sym("fsub")]],
        [sym("routine"), "rt_w1n_f64_sub_slow", 1, [sym("$x0"), 21, sym("fsub")]],
        [sym("routine"), "rt_b_f64_mul", 0, "rt_w1n_f64_mul_slow", [sym("$x0"), 21, sym("fmul")]],
        [sym("routine"), "rt_w1n_f64_mul_slow", 1, [sym("$x0"), 21, sym("fmul")]],
        [sym("routine"), "rt_b_f64_div", 0, "rt_w1n_f64_div_slow", [sym("$x0"), 21, sym("fdiv")]],
        [sym("routine"), "rt_w1n_f64_div_slow", 1, [sym("$x0"), 21, sym("fdiv")]],
        [sym("routine"), "rt_b_f64_lt", 0, "rt_w1n_f64_lt_slow", [sym("$x0"), 22, sym("f<")]],
        [sym("routine"), "rt_w1n_f64_lt_slow", 1, [sym("$x0"), 22, sym("f<")]],
        [sym("routine"), "rt_b_f64_gt", 0, "rt_w1n_f64_gt_slow", [sym("$x0"), 22, sym("f>")]],
        [sym("routine"), "rt_w1n_f64_gt_slow", 1, [sym("$x0"), 22, sym("f>")]],
        [sym("routine"), "rt_b_f64_eq", 0, "rt_w1n_f64_eq_slow", [sym("$x0"), 22, sym("f==")]],
        [sym("routine"), "rt_w1n_f64_eq_slow", 1, [sym("$x0"), 22, sym("f==")]],
        [
            sym("routine"),
            "rt_b_f64_vec_sum_u",
            [[sym("v"), sym("val")]],
            sym("f64"),
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [sym("$x1"), 33, [[sym("w"), "rt_w1n_err_not_f64v_f64"]]],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]],
                    [
                        sym("$x16"),
                        [sym("or"), [sym(">="), sym("n"), 16384], [sym("=="), [sym("tc-load"), sym("sandbox")], 2]],
                        "rt_w1n_f64_sum_u_big",
                        sym("v"),
                        sym("n")
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_f64_sum_chunk",
                        sym("v"),
                        0,
                        sym("n"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_f64_sum_u_big",
            7,
            [[sym("v"), sym("val")], [sym("n"), sym("i64")]],
            sym("n"),
            "rt_w1d_f64_sum_chunk",
            [[sym("v")]]
        ],
        [
            sym("routine"),
            "rt_b_f64_vec_dot_u",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("f64"),
            [
                sym("$x9"),
                [sym("wa"), [sym("val->i64"), sym("a")], sym("wb"), [sym("val->i64"), sym("b")]],
                [sym("$x1"), 33, [[sym("wa"), "rt_w1n_err_not_f64v_f64"], [sym("wb"), "rt_w1n_err_not_f64v_f64"]]],
                [
                    sym("let"),
                    [[sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5]], 8]]],
                    [
                        sym("$x16"),
                        [sym("!="), sym("na"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5]], 8]],
                        "rt_w1n_prim_oob_f64"
                    ],
                    [
                        sym("$x16"),
                        [sym("or"), [sym(">="), sym("na"), 16384], [sym("=="), [sym("tc-load"), sym("sandbox")], 2]],
                        "rt_w1n_f64_dot_u_big",
                        sym("a"),
                        sym("b"),
                        sym("na")
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_f64_dot_chunk",
                        sym("a"),
                        sym("b"),
                        0,
                        sym("na"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_f64_dot_u_big",
            7,
            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("na"), sym("i64")]],
            sym("na"),
            "rt_w1d_f64_dot_chunk",
            [[sym("a")], [sym("b")]]
        ],
        [
            sym("routine"),
            "rt_w1n_err_not_f64v_f64",
            9,
            [[sym("w"), sym("i64")]],
            sym("f64"),
            [sym("call-void"), "rt_err_not_f64v", sym("w")],
            [sym("f"), 0.0]
        ],
        [
            sym("routine"),
            "rt_w1n_prim_oob_f64",
            9,
            None,
            sym("f64"),
            [sym("call-void"), "rt_prim_oob"],
            [sym("f"), 0.0]
        ],
        [
            sym("routine"),
            "rt_w1n_err_not_f64_val",
            9,
            [[sym("w"), sym("i64")]],
            sym("val"),
            [sym("call-void"), "rt_err_not_f64", sym("w")],
            [None]
        ],
        [
            sym("routine"),
            "rt_b_f64_vec_axpy_u",
            [[sym("sc"), sym("f64")], [sym("x"), sym("val")], [sym("y"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("wx"), [sym("val->i64"), sym("x")], sym("wy"), [sym("val->i64"), sym("y")]],
                [sym("$x1"), 33, [[sym("wx"), "rt_w1d_err_not_f64v_val"], [sym("wy"), "rt_w1d_err_not_f64v_val"]]],
                [
                    sym("$x9"),
                    [sym("nx"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5]], 8]],
                    [sym("$x16"), [sym("!="), sym("nx"), [sym("$x6"), [sym("-"), sym("wy"), 5], 8]], "rt_prim_oob_val"],
                    [
                        sym("$x16"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        "rt_w1n_f64_vec_axpy_u_slow",
                        sym("sc"),
                        sym("x"),
                        sym("y"),
                        sym("nx")
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("totb"),
                            [sym("+"), 16, [sym("shl"), sym("nx"), 3]],
                            sym("cur"),
                            [sym("hp-get")],
                            sym("nxt"),
                            [sym("+"), sym("cur"), sym("totb")]
                        ],
                        [
                            sym("$x16"),
                            [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                            "rt_w1n_f64_vec_axpy_u_slow",
                            sym("sc"),
                            sym("x"),
                            sym("y"),
                            sym("nx")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("$x3"),
                            [sym("i64->ptr"), sym("cur")],
                            0,
                            [sym("or"), [sym("shl"), sym("totb"), 8], 56],
                            8,
                            sym("nx")
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("has_avx"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                                ]
                            ],
                            [
                                sym("tailcall"),
                                "rt_w1d_f64_axpy_lanes",
                                [sym("+"), sym("cur"), 16],
                                [sym("+"), sym("wx"), 11],
                                [sym("+"), sym("wy"), 11],
                                [sym("if"), [sym("!="), sym("has_avx"), 0], [sym("shr"), sym("nx"), 2], 0],
                                [sym("if"), [sym("!="), sym("has_avx"), 0], [sym("and"), sym("nx"), 3], sym("nx")],
                                sym("sc"),
                                [sym("i64->val"), [sym("or"), sym("cur"), 5]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_f64_vec_axpy_u_slow",
            10,
            [[sym("sc"), sym("f64")], [sym("x"), sym("val")], [sym("y"), sym("val")], [sym("nx"), sym("i64")]],
            sym("nx"),
            [
                [
                    [
                        sym("has_avx"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                    ]
                ]
            ],
            [
                [
                    [
                        sym("tailcall"),
                        "rt_w1d_f64_axpy_lanes",
                        [sym("+"), sym("p"), 16],
                        [sym("+"), [sym("val->i64"), sym("x")], 11],
                        [sym("+"), [sym("val->i64"), sym("y")], 11],
                        [sym("if"), [sym("!="), sym("has_avx"), 0], [sym("shr"), sym("nx"), 2], 0],
                        [sym("if"), [sym("!="), sym("has_avx"), 0], [sym("and"), sym("nx"), 3], sym("nx")],
                        sym("sc"),
                        [sym("i64->val"), [sym("or"), sym("p"), 5]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_f64_vec_axpy_u",
            [[sym("sc"), sym("f64")], [sym("x"), sym("val")], [sym("y"), sym("val")]],
            sym("val"),
            [
                sym("$x16"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                "rt_b_f64_vec_axpy_u",
                sym("sc"),
                sym("x"),
                sym("y")
            ],
            [
                sym("$x9"),
                [sym("wx"), [sym("val->i64"), sym("x")], sym("wy"), [sym("val->i64"), sym("y")]],
                [sym("$x1"), 33, [[sym("wx"), "rt_w1d_err_not_f64v_val"], [sym("wy"), "rt_w1d_err_not_f64v_val"]]],
                [
                    sym("$x8"),
                    [
                        sym("oy"),
                        [sym("-"), sym("wy"), 5],
                        sym("ns"),
                        [sym("tc-load"), sym("nursery-start")],
                        sym("ab"),
                        [sym("tc-load"), sym("arena-base")],
                        sym("ne"),
                        [sym("tc-load"), sym("nursery-end")],
                        sym("lo"),
                        [sym("select"), [sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]
                    ],
                    [
                        sym("$x16"),
                        [
                            sym("and"),
                            [sym("or"), [sym("u<"), sym("oy"), sym("lo")], [sym("u>="), sym("oy"), sym("ne")]],
                            [
                                sym("or"),
                                [sym("!="), sym("ab"), 0],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [
                                    sym("and"),
                                    [sym("!="), [sym("tc-load"), sym("sandbox")], 0],
                                    [sym("!="), [sym("tc-load"), sym("sandbox")], 3]
                                ],
                                [sym("u<"), sym("oy"), [sym("tc-load"), sym("old-start")]],
                                [sym("u>="), sym("oy"), [sym("tc-load"), sym("old-bump")]]
                            ]
                        ],
                        "rt_b_f64_vec_axpy_u",
                        sym("sc"),
                        sym("x"),
                        sym("y")
                    ],
                    [
                        sym("$x9"),
                        [
                            sym("nx"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5]], 8],
                            sym("has_avx"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                        ],
                        [sym("$x16"), [sym("!="), sym("nx"), [sym("$x6"), sym("oy"), 8]], "rt_prim_oob_val"],
                        [
                            sym("tailcall"),
                            "rt_w1d_f64_axpy_lanes",
                            [sym("+"), sym("wy"), 11],
                            [sym("+"), sym("wx"), 11],
                            [sym("+"), sym("wy"), 11],
                            [sym("if"), [sym("!="), sym("has_avx"), 0], [sym("shr"), sym("nx"), 2], 0],
                            [sym("if"), [sym("!="), sym("has_avx"), 0], [sym("and"), sym("nx"), 3], sym("nx")],
                            sym("sc"),
                            sym("y")
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_f64_vec_scale_u",
            [[sym("v"), sym("val")], [sym("sc"), sym("f64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [sym("$x1"), 33, [[sym("wv"), "rt_w1d_err_not_f64v_val"]]],
                [
                    sym("$x8"),
                    [
                        sym("n"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 8],
                        sym("totb"),
                        [sym("+"), 16, [sym("shl"), sym("n"), 3]]
                    ],
                    [
                        sym("$x16"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        "rt_w1n_f64_vec_scale_u_slow",
                        sym("v"),
                        sym("sc"),
                        sym("n")
                    ],
                    [
                        sym("$x39"),
                        [sym("tailcall"), "rt_w1n_f64_vec_scale_u_slow", sym("v"), sym("sc"), sym("n")],
                        sym("n"),
                        [
                            [
                                [
                                    sym("call-void"),
                                    "rt_w1d_f64_scale_lanes",
                                    [sym("+"), sym("cur"), 16],
                                    [sym("+"), sym("wv"), 11],
                                    sym("n"),
                                    sym("sc")
                                ]
                            ],
                            [[sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5]]]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Compact f64 ops and u64 format routines (part 2).
# local
def xa_air_rt_w1n_grpa_2():
    return [
        [
            sym("routine"),
            "rt_w1n_f64_vec_scale_u_slow",
            10,
            [[sym("v"), sym("val")], [sym("sc"), sym("f64")], [sym("n"), sym("i64")]],
            sym("n"),
            None,
            [
                [
                    [
                        sym("call-void"),
                        "rt_w1d_f64_scale_lanes",
                        [sym("+"), sym("p"), 16],
                        [sym("+"), [sym("val->i64"), sym("v")], 11],
                        sym("n"),
                        sym("sc")
                    ]
                ],
                [[sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_u64_d8",
            [[sym("$x7"), sym("u"), sym("neg")]],
            sym("val"),
            [
                sym("if"),
                [sym("u<"), sym("u"), 1000000],
                [
                    sym("$x8"),
                    [
                        sym("tbl_i"),
                        [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14],
                        sym("q"),
                        [sym("$x19"), sym("u"), 109951163, 40],
                        sym("r"),
                        [sym("$x18"), sym("u"), sym("q"), 10000],
                        sym("rhi"),
                        [sym("$x19"), sym("r"), 5243, 19],
                        sym("rlo"),
                        [sym("$x18"), sym("r"), sym("rhi"), 100],
                        sym("lo4"),
                        [
                            sym("$x20"),
                            [sym("zext"), sym("i64"), [sym("$x30"), sym("rhi")]],
                            [sym("zext"), sym("i64"), [sym("$x30"), sym("rlo")]],
                            16
                        ],
                        sym("out_d"),
                        0,
                        sym("slen"),
                        0
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("q"), 10],
                        [
                            sym("progn"),
                            [sym("$x10"), sym("out_d"), [sym("$x20"), [sym("+"), sym("q"), 48], sym("lo4"), 8], sym("slen"), 5]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("$x10"),
                                sym("out_d"),
                                [
                                    sym("$x20"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("q"), 1]]], 0]
                                    ],
                                    sym("lo4"),
                                    16
                                ],
                                sym("slen"),
                                6
                            ]
                        ]
                    ],
                    [
                        sym("$x12"),
                        sym("neg"),
                        [
                            sym("progn"),
                            [sym("set!"), sym("out_d"), [sym("$x28"), sym("out_d"), 8, 45]],
                            [sym("$x23"), sym("slen"), 1]
                        ]
                    ],
                    [
                        sym("$x8"),
                        [sym("hp"), [sym("hp-get")], sym("end"), [sym("+"), sym("hp"), 24]],
                        [
                            sym("$x1"),
                            55,
                            [
                                [
                                    [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("out_d"), sym("slen")],
                                    6160,
                                    sym("slen"),
                                    [[[sym("store"), sym("i64"), sym("p"), 16, sym("out_d")]]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [[sym("$x1"), 27, [[sym("u"), sym("sw_o")]]]],
                    [
                        sym("if"),
                        [sym("u<"), sym("u"), 10000000],
                        [
                            sym("$x9"),
                            [sym("digits"), [sym("shr"), sym("sw_o"), 8], sym("hp"), [sym("hp-get")]],
                            [
                                sym("$x13"),
                                sym("neg"),
                                [
                                    sym("let"),
                                    [[sym("end"), sym("i64"), [sym("+"), sym("hp"), 24]]],
                                    [
                                        sym("$x1"),
                                        55,
                                        [
                                            [
                                                [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("digits"), 7],
                                                6160,
                                                7,
                                                [[[sym("store"), sym("i64"), sym("p"), 16, sym("digits")]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("$x9"),
                                    [
                                        sym("out_d"),
                                        [sym("or"), [sym("shl"), sym("digits"), 8], 45],
                                        sym("end"),
                                        [sym("+"), sym("hp"), 32]
                                    ],
                                    [
                                        sym("$x1"),
                                        55,
                                        [
                                            [
                                                [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("out_d"), 8],
                                                8208,
                                                8,
                                                [
                                                    [[sym("store"), sym("i64"), sym("p"), 16, sym("out_d")]],
                                                    [[sym("store"), sym("i64"), sym("p"), 24, 0]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("$x8"),
                            [sym("hp"), [sym("hp-get")], sym("end"), [sym("+"), sym("hp"), 32]],
                            [
                                sym("$x13"),
                                sym("neg"),
                                [
                                    sym("progn"),
                                    [
                                        sym("$x1"),
                                        55,
                                        [
                                            [
                                                [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("sw_o"), 8],
                                                8208,
                                                8,
                                                [
                                                    [[sym("store"), sym("i64"), sym("p"), 16, sym("sw_o")]],
                                                    [[sym("store"), sym("i64"), sym("p"), 24, 0]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("$x1"),
                                        55,
                                        [
                                            [
                                                [sym("tailcall"), "rt_w1n_fmt_neg8_slow", sym("sw_o")],
                                                8208,
                                                9,
                                                [
                                                    [[sym("store"), sym("i64"), sym("p"), 24, 0]],
                                                    [[sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]]],
                                                    [[sym("store"), sym("i64"), sym("p"), 17, sym("sw_o")]]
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
            "rt_w1n_fmt_u64_long",
            [[sym("$x7"), sym("u"), sym("neg")]],
            sym("val"),
            [
                sym("$x8"),
                [
                    sym("q1"),
                    [sym("$x17"), sym("u"), -6067343680855748867, 26],
                    sym("r0"),
                    [sym("-"), sym("u"), [sym("*"), sym("q1"), 100000000]]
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
                    sym("$x8"),
                    [
                        sym("hi_len"),
                        [sym("$x34"), sym("q1")],
                        sym("tot_len"),
                        [sym("$x40"), sym("hi_len"), 8, sym("neg")],
                        sym("hp"),
                        [sym("hp-get")],
                        sym("end"),
                        [sym("+"), sym("hp"), 32]
                    ],
                    [
                        sym("$x16"),
                        [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                        "rt_w1n_fmt_d16_slow",
                        sym("q1"),
                        sym("r0"),
                        sym("hi_len"),
                        sym("neg")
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
                        [sym("$x3"), sym("p"), 0, 8208, 8, sym("tot_len"), 24, 0],
                        [
                            sym("if"),
                            [sym("!="), sym("neg"), 0],
                            [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]]
                        ],
                        [sym("$x32"), sym("q1"), sym("p0")],
                        [sym("$x31"), sym("r0"), sym("dst"), 0],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_u64_d16",
            [[sym("$x7"), sym("q1"), sym("r0"), sym("neg")]],
            sym("val"),
            [
                sym("$x8"),
                [
                    sym("qa"),
                    [sym("$x19"), sym("q1"), 109951163, 40],
                    sym("qb"),
                    [sym("$x18"), sym("q1"), sym("qa"), 10000],
                    sym("qal"),
                    [sym("$x34"), sym("qa")],
                    sym("tot_len"),
                    [sym("$x40"), sym("qal"), 12, sym("neg")],
                    sym("totb"),
                    [sym("select"), [sym("u<="), sym("tot_len"), 15], 32, 40],
                    sym("hp"),
                    [sym("hp-get")],
                    sym("end"),
                    [sym("+"), sym("hp"), sym("totb")]
                ],
                [
                    sym("$x16"),
                    [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                    "rt_w1n_fmt_d16_slow",
                    sym("q1"),
                    sym("r0"),
                    [sym("+"), sym("qal"), 4],
                    sym("neg")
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
                    [
                        sym("$x3"),
                        sym("p"),
                        0,
                        [sym("or"), [sym("shl"), sym("totb"), 8], 16],
                        8,
                        sym("tot_len"),
                        [sym("-"), sym("totb"), 8],
                        0
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("neg"), 0],
                        [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]]
                    ],
                    [sym("$x32"), sym("qa"), sym("p0")],
                    [
                        sym("$x8"),
                        [
                            sym("qbh"),
                            [sym("$x19"), sym("qb"), 5243, 19],
                            sym("qbl"),
                            [sym("$x18"), sym("qb"), sym("qbh"), 100]
                        ],
                        [sym("store"), sym("i16"), sym("pb"), 0, [sym("$x30"), sym("qbh")]],
                        [sym("store"), sym("i16"), sym("pb"), 2, [sym("$x30"), sym("qbl")]]
                    ],
                    [sym("$x31"), sym("r0"), sym("pb"), 4],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                ]
            ]
        ]
    ]

# Compact f64 ops and u64 format routines (part 3).
# local
def xa_air_rt_w1n_grpa_3():
    return [
        [
            sym("routine"),
            "rt_w1n_fmt_u64_d20",
            [[sym("$x7"), sym("q1"), sym("r0"), sym("neg")]],
            sym("val"),
            [
                sym("$x8"),
                [
                    sym("q2"),
                    [sym("shr"), [sym("umulh"), sym("q1"), -6067343680855748867], 26],
                    sym("r1"),
                    [sym("$x18"), sym("q1"), sym("q2"), 100000000],
                    sym("tlen"),
                    [sym("$x34"), sym("q2")],
                    sym("tot_len"),
                    [sym("$x40"), sym("tlen"), 16, sym("neg")],
                    sym("hp"),
                    [sym("hp-get")],
                    sym("end"),
                    [sym("+"), sym("hp"), 40]
                ],
                [
                    sym("$x16"),
                    [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                    "rt_w1n_fmt_d20_slow",
                    sym("q2"),
                    sym("r1"),
                    sym("r0"),
                    sym("tlen"),
                    sym("neg")
                ],
                [sym("hp-set"), sym("end")],
                [
                    sym("let*"),
                    [
                        [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]],
                        [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16, sym("neg")]]],
                        [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p0"), sym("tlen")]]
                    ],
                    [sym("$x3"), sym("p"), 0, 10256, 8, sym("tot_len"), 32, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("neg"), 0],
                        [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]]
                    ],
                    [
                        sym("let"),
                        [[sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]]],
                        [sym("$x32"), sym("q2"), sym("p0")],
                        [sym("$x31"), sym("r1"), sym("dst"), 0],
                        [sym("$x31"), sym("r0"), sym("dst"), 8]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_d16_slow",
            [[sym("$x7"), sym("q1"), sym("r0"), sym("hi_len"), sym("neg")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("tot_len"), sym("i64"), [sym("$x40"), sym("hi_len"), 8, sym("neg")]],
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
                    [sym("$x32"), sym("q1"), sym("p0")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x2"),
                                sym("qa"),
                                [sym("$x19"), sym("q1"), 109951163, 40],
                                sym("qb"),
                                [sym("$x18"), sym("q1"), sym("qa"), 10000],
                                sym("qbh"),
                                [sym("$x19"), sym("qb"), 5243, 19],
                                sym("qbl"),
                                [sym("$x18"), sym("qb"), sym("qbh"), 100]
                            ],
                            [sym("pb"), sym("ptr"), [sym("ptr+"), sym("p0"), [sym("-"), sym("hi_len"), 4]]]
                        ],
                        [sym("$x32"), sym("qa"), sym("p0")],
                        [sym("store"), sym("i16"), sym("pb"), 0, [sym("$x30"), sym("qbh")]],
                        [sym("store"), sym("i16"), sym("pb"), 2, [sym("$x30"), sym("qbl")]]
                    ]
                ],
                [sym("$x31"), sym("r0"), [sym("ptr+"), sym("p0"), sym("hi_len")], 0],
                [sym("ret"), sym("s")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_d20_slow",
            [[sym("$x7"), sym("q2"), sym("r1"), sym("r0"), sym("tlen"), sym("neg")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("tot_len"), sym("i64"), [sym("$x40"), sym("tlen"), 16, sym("neg")]],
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
                [sym("$x32"), sym("q2"), sym("p0")],
                [sym("$x31"), sym("r1"), sym("dst"), 0],
                [sym("$x31"), sym("r0"), sym("dst"), 8],
                [sym("ret"), sym("s")]
            ]
        ]
    ]

# Compact Ryu formatting routines (part 1).
# local
def xa_air_rt_w1n_grpb_1():
    return [[
        sym("routine"),
        "rt_ryu_format",
        [[sym("$x7"), sym("abs_bits"), sym("sign")], [sym("buf"), sym("ptr")]],
        sym("i64"),
        [
            sym("$x9"),
            [sym("ieee_exp"), [sym("shr"), sym("abs_bits"), 52]],
            [
                sym("$x16"),
                [sym("u>="), [sym("-"), sym("ieee_exp"), 872], 421],
                "rt_ryu",
                sym("abs_bits"),
                sym("sign"),
                sym("buf")
            ],
            [
                sym("$x8"),
                [
                    sym("ieee_mant"),
                    [sym("and"), sym("abs_bits"), 4503599627370495],
                    sym("m2"),
                    [sym("or"), sym("ieee_mant"), 4503599627370496],
                    sym("e2"),
                    [sym("-"), sym("ieee_exp"), 1077],
                    sym("mm_shift"),
                    [sym("select"), [sym("!="), sym("ieee_mant"), 0], 1, 0],
                    sym("even"),
                    [sym("xor"), [sym("and"), sym("ieee_mant"), 1], 1],
                    sym("mv"),
                    [sym("shl"), sym("m2"), 2],
                    sym("ix"),
                    0,
                    sym("tbl"),
                    0,
                    sym("jf"),
                    [sym("$x28"), sym("sign"), 8, [sym("$x20"), [sym("shl"), sym("even"), 9], sym("mm_shift"), 13]]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("e2"), 0],
                    [
                        sym("$x9"),
                        [
                            sym("q"),
                            [sym("-"), [sym("$x19"), sym("e2"), 78913, 18], [sym("select"), [sym(">"), sym("e2"), 3], 1, 0]]
                        ],
                        [
                            sym("$x10"),
                            sym("ix"),
                            sym("q"),
                            sym("tbl"),
                            [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_inv"]],
                            sym("jf"),
                            [
                                sym("or"),
                                sym("jf"),
                                [
                                    sym("$x20"),
                                    [sym("+"), [sym("-"), [sym("+"), [sym("$x19"), sym("q"), 1217359, 19], sym("q")], sym("e2")], 61],
                                    sym("q"),
                                    16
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
                                    [
                                        sym("$x2"),
                                        sym("inv"),
                                        [sym("load"), sym("i64"), sym("dp"), 0],
                                        sym("lim"),
                                        [sym("load"), sym("i64"), sym("dp"), 8]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("u<="), [sym("*"), sym("mv"), -3689348814741910323], 3689348814741910323],
                                    [
                                        sym("$x15"),
                                        [sym("u<="), [sym("*"), sym("mv"), sym("inv")], sym("lim")],
                                        sym("jf"),
                                        [sym("or"), sym("jf"), 1024]
                                    ],
                                    [
                                        sym("$x12"),
                                        sym("even"),
                                        [
                                            sym("$x15"),
                                            [
                                                sym("u<="),
                                                [sym("*"), [sym("-"), sym("mv"), [sym("+"), 1, sym("mm_shift")]], sym("inv")],
                                                sym("lim")
                                            ],
                                            sym("jf"),
                                            [sym("or"), sym("jf"), 2048]
                                        ],
                                        [
                                            sym("$x15"),
                                            [sym("u<="), [sym("*"), [sym("+"), sym("mv"), 2], sym("inv")], sym("lim")],
                                            sym("jf"),
                                            [sym("or"), sym("jf"), 4096]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("ae2"),
                            [sym("-"), 0, sym("e2")],
                            sym("q"),
                            [sym("-"), [sym("$x19"), sym("ae2"), 732923, 20], [sym("select"), [sym(">"), sym("ae2"), 1], 1, 0]],
                            sym("ii"),
                            [sym("-"), sym("ae2"), sym("q")]
                        ],
                        [
                            sym("$x10"),
                            sym("ix"),
                            sym("ii"),
                            sym("tbl"),
                            [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_pos"]],
                            sym("jf"),
                            [
                                sym("or"),
                                sym("jf"),
                                [
                                    sym("$x20"),
                                    [sym("+"), [sym("-"), sym("q"), [sym("$x19"), sym("ii"), 1217359, 19]], 60],
                                    [sym("+"), sym("q"), sym("e2")],
                                    16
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
                                    sym("$x13"),
                                    [sym("and"), sym("mv"), [sym("-"), [sym("shl"), 1, sym("q")], 1]],
                                    [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 1024]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ep"), sym("ptr"), [sym("ptr+"), [sym("i64->ptr"), sym("tbl")], [sym("shl"), sym("ix"), 4]]],
                        [
                            sym("$x2"),
                            sym("elo"),
                            [sym("load"), sym("i64"), sym("ep"), 0],
                            sym("ehi"),
                            [sym("load"), sym("i64"), sym("ep"), 8],
                            sym("jj"),
                            [sym("and"), sym("jf"), 63],
                            sym("sh"),
                            [sym("-"), 64, sym("jj")]
                        ],
                        [sym("$x1"), 36, [[sym("mv"), sym("rl"), sym("rh"), sym("rm")]]],
                        [
                            sym("$x2"),
                            sym("vr"),
                            [sym("$x35"), sym("rm"), sym("rh"), sym("rl")],
                            sym("mp"),
                            [sym("+"), sym("mv"), 2]
                        ],
                        [sym("$x1"), 36, [[sym("mp"), sym("pl"), sym("ph"), sym("pm")]]],
                        [
                            sym("$x2"),
                            sym("vp"),
                            [sym("-"), [sym("$x35"), sym("pm"), sym("ph"), sym("pl")], [sym("$x21"), sym("jf"), 12, 1]],
                            sym("mn"),
                            [sym("-"), sym("mv"), [sym("+"), 1, [sym("$x21"), sym("jf"), 13, 1]]]
                        ],
                        [sym("$x1"), 36, [[sym("mn"), sym("nl"), sym("nh"), sym("nm")]]]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1n_ryu_shorten",
                        sym("vr"),
                        sym("vp"),
                        [sym("$x35"), sym("nm"), sym("nh"), sym("nl")],
                        sym("jf"),
                        sym("buf")
                    ]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_ryu",
        [[sym("$x7"), sym("abs_bits"), sym("sign")], [sym("buf"), sym("ptr")]],
        sym("i64"),
        [
            sym("$x8"),
            [
                sym("ieee_exp"),
                [sym("shr"), sym("abs_bits"), 52],
                sym("ieee_mant"),
                [sym("and"), sym("abs_bits"), 4503599627370495],
                sym("m2"),
                [
                    sym("select"),
                    [sym("=="), sym("ieee_exp"), 0],
                    sym("ieee_mant"),
                    [sym("or"), sym("ieee_mant"), 4503599627370496]
                ],
                sym("e2"),
                [sym("-"), [sym("select"), [sym("=="), sym("ieee_exp"), 0], 1, sym("ieee_exp")], 1077],
                sym("mm_shift"),
                [
                    sym("select"),
                    [sym("or"), [sym("!="), sym("ieee_mant"), 0], [sym("u<="), sym("ieee_exp"), 1]],
                    1,
                    0
                ],
                sym("even"),
                [sym("xor"), [sym("and"), sym("ieee_mant"), 1], 1],
                sym("mv"),
                [sym("shl"), sym("m2"), 2],
                sym("ix"),
                0,
                sym("jf"),
                [sym("$x28"), sym("sign"), 8, [sym("$x20"), [sym("shl"), sym("even"), 9], sym("mm_shift"), 13]]
            ],
            [
                sym("if"),
                [sym(">="), sym("e2"), 0],
                [
                    sym("$x9"),
                    [
                        sym("q"),
                        [sym("-"), [sym("$x19"), sym("e2"), 78913, 18], [sym("select"), [sym(">"), sym("e2"), 3], 1, 0]]
                    ],
                    [
                        sym("$x10"),
                        sym("ix"),
                        sym("q"),
                        sym("jf"),
                        [
                            sym("or"),
                            sym("jf"),
                            [
                                sym("$x20"),
                                [sym("+"), [sym("-"), [sym("+"), [sym("$x19"), sym("q"), 1217359, 19], sym("q")], sym("e2")], 61],
                                sym("q"),
                                16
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
                                [
                                    sym("$x2"),
                                    sym("inv"),
                                    [sym("load"), sym("i64"), sym("dp"), 0],
                                    sym("lim"),
                                    [sym("load"), sym("i64"), sym("dp"), 8]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("u<="), [sym("*"), sym("mv"), -3689348814741910323], 3689348814741910323],
                                [
                                    sym("$x15"),
                                    [sym("u<="), [sym("*"), sym("mv"), sym("inv")], sym("lim")],
                                    sym("jf"),
                                    [sym("or"), sym("jf"), 1024]
                                ],
                                [
                                    sym("$x12"),
                                    sym("even"),
                                    [
                                        sym("$x15"),
                                        [
                                            sym("u<="),
                                            [sym("*"), [sym("-"), sym("mv"), [sym("+"), 1, sym("mm_shift")]], sym("inv")],
                                            sym("lim")
                                        ],
                                        sym("jf"),
                                        [sym("or"), sym("jf"), 2048]
                                    ],
                                    [
                                        sym("$x15"),
                                        [sym("u<="), [sym("*"), [sym("+"), sym("mv"), 2], sym("inv")], sym("lim")],
                                        sym("jf"),
                                        [sym("or"), sym("jf"), 4096]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("$x8"),
                    [
                        sym("ae2"),
                        [sym("-"), 0, sym("e2")],
                        sym("q"),
                        [sym("-"), [sym("$x19"), sym("ae2"), 732923, 20], [sym("select"), [sym(">"), sym("ae2"), 1], 1, 0]],
                        sym("ii"),
                        [sym("-"), sym("ae2"), sym("q")]
                    ],
                    [
                        sym("$x10"),
                        sym("ix"),
                        sym("ii"),
                        sym("jf"),
                        [
                            sym("or"),
                            sym("jf"),
                            [
                                sym("$x20"),
                                [sym("+"), [sym("-"), sym("q"), [sym("$x19"), sym("ii"), 1217359, 19]], 60],
                                [sym("+"), sym("q"), sym("e2")],
                                16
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
                                sym("$x13"),
                                [sym("and"), sym("mv"), [sym("-"), [sym("shl"), 1, sym("q")], 1]],
                                [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 1024]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let-mv"),
                [[sym("elo"), sym("i64")], [sym("ehi"), sym("i64")]],
                [sym("call"), "rt_ryu_ent_mv", sym("ix"), [sym("select"), [sym(">="), sym("e2"), 0], 1, 0]],
                [
                    sym("let*"),
                    [
                        [sym("$x2"), sym("jj"), [sym("and"), sym("jf"), 63], sym("sh"), [sym("-"), 64, sym("jj")]],
                        [sym("$x1"), 36, [[sym("mv"), sym("rl"), sym("rh"), sym("rm")]]],
                        [
                            sym("$x2"),
                            sym("vr"),
                            [sym("$x35"), sym("rm"), sym("rh"), sym("rl")],
                            sym("mp"),
                            [sym("+"), sym("mv"), 2]
                        ],
                        [sym("$x1"), 36, [[sym("mp"), sym("pl"), sym("ph"), sym("pm")]]],
                        [
                            sym("$x2"),
                            sym("vp"),
                            [sym("-"), [sym("$x35"), sym("pm"), sym("ph"), sym("pl")], [sym("$x21"), sym("jf"), 12, 1]],
                            sym("mn"),
                            [sym("-"), sym("mv"), [sym("+"), 1, [sym("$x21"), sym("jf"), 13, 1]]]
                        ],
                        [sym("$x1"), 36, [[sym("mn"), sym("nl"), sym("nh"), sym("nm")]]]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1n_ryu_shorten",
                        sym("vr"),
                        sym("vp"),
                        [sym("$x35"), sym("nm"), sym("nh"), sym("nl")],
                        sym("jf"),
                        sym("buf")
                    ]
                ]
            ]
        ]
    ]]

# Compact Ryu formatting routines (part 2).
# local
def xa_air_rt_w1n_grpb_2():
    return [
        [
            sym("routine"),
            "rt_ryu_emit_digits",
            [[sym("$x7"), sym("vr"), sym("e10_tot"), sym("sign")], [sym("buf"), sym("ptr")]],
            sym("i64"),
            [
                sym("$x16"),
                [sym("u>="), sym("vr"), 100000000],
                "rt_w1n_ryu_emit_long",
                sym("vr"),
                sym("e10_tot"),
                sym("sign"),
                sym("buf")
            ],
            [
                sym("$x8"),
                [
                    sym("olen"),
                    [sym("$x33"), sym("vr"), sym("select")],
                    sym("exp"),
                    [sym("-"), [sym("+"), sym("e10_tot"), sym("olen")], 1]
                ],
                [
                    sym("$x16"),
                    [sym("u>="), [sym("+"), sym("exp"), 4], 19],
                    "rt_w1n_ryu_emit_sci",
                    sym("vr"),
                    sym("olen"),
                    sym("exp"),
                    sym("sign"),
                    sym("buf")
                ],
                [
                    sym("let*"),
                    [
                        [sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("sign")]],
                        [sym("$x1"), 27, [[sym("vr"), sym("sw_o")]]]
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("exp"), 15],
                        [
                            sym("$x9"),
                            [sym("int_d"), [sym("+"), sym("exp"), 1]],
                            [
                                sym("if"),
                                [sym("u<="), sym("olen"), sym("int_d")],
                                [
                                    sym("progn"),
                                    [
                                        sym("$x3"),
                                        sym("p"),
                                        [sym("-"), sym("olen"), 8],
                                        sym("sw_o"),
                                        sym("olen"),
                                        3472328296227680304,
                                        [sym("+"), sym("olen"), 8],
                                        3472328296227680304
                                    ],
                                    [sym("store"), sym("i16"), sym("p"), sym("int_d"), [sym("trunc"), sym("i16"), 12334]],
                                    [sym("$x12"), sym("sign"), [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]],
                                    [sym("ret"), [sym("$x40"), sym("sign"), sym("int_d"), 2]]
                                ],
                                [
                                    sym("$x9"),
                                    [sym("d0"), [sym("shr"), sym("sw_o"), [sym("shl"), [sym("-"), 8, sym("olen")], 3]]],
                                    [
                                        sym("$x3"),
                                        sym("p"),
                                        0,
                                        sym("d0"),
                                        [sym("+"), sym("int_d"), 1],
                                        [sym("shr"), sym("d0"), [sym("shl"), sym("int_d"), 3]]
                                    ],
                                    [sym("$x4"), sym("p"), sym("int_d"), 46],
                                    [sym("$x12"), sym("sign"), [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]],
                                    [sym("ret"), [sym("$x40"), sym("sign"), sym("olen"), 1]]
                                ]
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("$x3"),
                                sym("p"),
                                0,
                                3472328296227680304,
                                [sym("-"), [sym("-"), [sym("+"), sym("olen"), 1], sym("exp")], 8],
                                sym("sw_o")
                            ],
                            [sym("store"), sym("i16"), sym("p"), 0, [sym("trunc"), sym("i16"), 11824]],
                            [sym("$x12"), sym("sign"), [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]],
                            [sym("ret"), [sym("-"), [sym("$x40"), sym("sign"), sym("olen"), 1], sym("exp")]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_ryu_emit_sci",
            [[sym("$x7"), sym("vr"), sym("olen"), sym("exp"), sym("sign")], [sym("buf"), sym("ptr")]],
            sym("i64"),
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("sign")]],
                    [
                        sym("$x2"),
                        sym("kk"),
                        [sym("select"), [sym("=="), sym("olen"), 1], 2, sym("olen")],
                        sym("xx"),
                        [sym("select"), [sym("=="), sym("olen"), 1], [sym("*"), sym("vr"), 10], sym("vr")],
                        sym("aexp"),
                        [sym("select"), [sym("<"), sym("exp"), 0], [sym("-"), 0, sym("exp")], sym("exp")],
                        sym("ew"),
                        [sym("$x20"), 101, [sym("select"), [sym("<"), sym("exp"), 0], 45, 43], 8],
                        sym("el"),
                        3
                    ]
                ],
                [
                    sym("if"),
                    [sym("u<"), sym("aexp"), 10],
                    [sym("set!"), sym("ew"), [sym("$x20"), sym("ew"), [sym("+"), sym("aexp"), 48], 16]],
                    [
                        sym("if"),
                        [sym("u<"), sym("aexp"), 100],
                        [
                            sym("$x9"),
                            [True, [sym("$x19"), sym("aexp"), 103, 10]],
                            [
                                sym("$x10"),
                                sym("ew"),
                                [
                                    sym("or"),
                                    sym("ew"),
                                    [
                                        sym("$x20"),
                                        [sym("shl"), [sym("+"), True, 48], 16],
                                        [sym("+"), [sym("$x18"), sym("aexp"), True, 10], 48],
                                        24
                                    ]
                                ],
                                sym("el"),
                                4
                            ]
                        ],
                        [
                            sym("$x8"),
                            [
                                sym("h"),
                                [sym("$x19"), sym("aexp"), 5243, 19],
                                sym("r"),
                                [sym("$x18"), sym("aexp"), sym("h"), 100],
                                True,
                                [sym("$x19"), sym("r"), 103, 10]
                            ],
                            [
                                sym("$x10"),
                                sym("ew"),
                                [
                                    sym("or"),
                                    sym("ew"),
                                    [
                                        sym("$x28"),
                                        [sym("+"), sym("h"), 48],
                                        16,
                                        [
                                            sym("$x20"),
                                            [sym("shl"), [sym("+"), True, 48], 24],
                                            [sym("+"), [sym("$x18"), sym("r"), True, 10], 48],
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
                [
                    sym("let"),
                    [
                        [sym("$x2"), sym("rx"), sym("xx"), sym("rk"), sym("kk")],
                        [sym("re"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("kk"), 1]]]
                    ],
                    [
                        sym("while"),
                        [sym(">"), sym("rk"), 0],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("$x2"),
                                    sym("q"),
                                    [sym("$x17"), sym("rx"), -6067343680855748867, 26],
                                    sym("rr"),
                                    [sym("$x18"), sym("rx"), sym("q"), 100000000]
                                ],
                                [sym("$x1"), 27, [[sym("rr"), sym("dw")]]]
                            ],
                            [sym("store"), sym("i64"), sym("re"), -8, sym("dw")],
                            [sym("$x10"), sym("rx"), sym("q"), sym("re"), [sym("ptr+"), sym("re"), -8]],
                            [sym("$x24"), sym("rk"), 8]
                        ]
                    ]
                ],
                [
                    sym("store"),
                    sym("i16"),
                    sym("p"),
                    0,
                    [
                        sym("trunc"),
                        sym("i16"),
                        [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1]], 11776]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("kk"), 1], sym("ew")],
                [sym("$x12"), sym("sign"), [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]],
                [sym("ret"), [sym("$x40"), [sym("+"), sym("sign"), sym("kk")], 1, sym("el")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_ryu_emit_long",
            [[sym("$x7"), sym("vr"), sym("e10_tot"), sym("sign")], [sym("buf"), sym("ptr")]],
            sym("i64"),
            [
                sym("$x8"),
                [
                    sym("hi"),
                    [sym("$x17"), sym("vr"), -6067343680855748867, 26],
                    sym("lo"),
                    [sym("-"), sym("vr"), [sym("*"), sym("hi"), 100000000]]
                ],
                [
                    sym("$x16"),
                    [sym("u>="), sym("hi"), 100000000],
                    "rt_w1n_ryu_emit_d17",
                    sym("vr"),
                    sym("hi"),
                    sym("lo"),
                    sym("e10_tot"),
                    sym("sign"),
                    sym("buf")
                ],
                [
                    sym("$x8"),
                    [
                        sym("hi_len"),
                        [sym("$x33"), sym("hi"), sym("select")],
                        sym("olen"),
                        [sym("+"), sym("hi_len"), 8],
                        sym("exp"),
                        [sym("-"), [sym("+"), sym("e10_tot"), sym("olen")], 1]
                    ],
                    [
                        sym("$x16"),
                        [sym("u>="), [sym("+"), sym("exp"), 4], 19],
                        "rt_w1n_ryu_emit_sci",
                        sym("vr"),
                        sym("olen"),
                        sym("exp"),
                        sym("sign"),
                        sym("buf")
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("sign")]],
                            [sym("$x1"), 26, [[sym("hi"), sym("h1"), sym("hv"), sym("ht"), sym("hw"), sym("hd"), sym("sw_hi")]]],
                            [sym("d_hi"), sym("i64"), [sym("shr"), sym("sw_hi"), [sym("shl"), [sym("-"), 8, sym("hi_len")], 3]]],
                            [sym("$x1"), 26, [[sym("lo"), sym("l1"), sym("lv"), sym("lt"), sym("lw"), sym("ld"), sym("sw_lo")]]]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("exp"), 15],
                            [
                                sym("$x9"),
                                [sym("int_d"), [sym("+"), sym("exp"), 1]],
                                [
                                    sym("if"),
                                    [sym("u<="), sym("olen"), sym("int_d")],
                                    [
                                        sym("progn"),
                                        [
                                            sym("$x3"),
                                            sym("p"),
                                            0,
                                            sym("d_hi"),
                                            sym("hi_len"),
                                            sym("sw_lo"),
                                            sym("olen"),
                                            3472328296227680304
                                        ],
                                        [sym("store"), sym("i16"), sym("p"), sym("int_d"), [sym("trunc"), sym("i16"), 12334]],
                                        [sym("$x12"), sym("sign"), [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]],
                                        [sym("ret"), [sym("$x40"), sym("sign"), sym("int_d"), 2]]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), sym("p"), 0, sym("d_hi")],
                                        [
                                            sym("if"),
                                            [sym("u<="), sym("int_d"), sym("hi_len")],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("u<"), sym("int_d"), sym("hi_len")],
                                                    [
                                                        sym("store"),
                                                        sym("i64"),
                                                        sym("p"),
                                                        [sym("+"), sym("int_d"), 1],
                                                        [sym("shr"), sym("d_hi"), [sym("shl"), sym("int_d"), 3]]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("hi_len"), 1], sym("sw_lo")]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("$x3"),
                                                    sym("p"),
                                                    sym("hi_len"),
                                                    sym("sw_lo"),
                                                    [sym("+"), sym("int_d"), 1],
                                                    [sym("shr"), sym("sw_lo"), [sym("shl"), [sym("-"), sym("int_d"), sym("hi_len")], 3]]
                                                ]
                                            ]
                                        ],
                                        [sym("$x4"), sym("p"), sym("int_d"), 46],
                                        [sym("$x12"), sym("sign"), [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]],
                                        [sym("ret"), [sym("$x40"), sym("sign"), sym("olen"), 1]]
                                    ]
                                ]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("$x3"),
                                    sym("p"),
                                    0,
                                    3472328296227680304,
                                    [sym("-"), 1, sym("exp")],
                                    sym("d_hi"),
                                    [sym("+"), [sym("-"), 1, sym("exp")], sym("hi_len")],
                                    sym("sw_lo")
                                ],
                                [sym("store"), sym("i16"), sym("p"), 0, [sym("trunc"), sym("i16"), 11824]],
                                [sym("$x12"), sym("sign"), [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]],
                                [sym("ret"), [sym("-"), [sym("$x40"), sym("sign"), sym("olen"), 1], sym("exp")]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Compact Ryu formatting routines (part 3).
# local
def xa_air_rt_w1n_grpb_3():
    return [
        [
            sym("routine"),
            "rt_w1n_ryu_emit_d17",
            [
                [sym("$x7"), sym("vr"), sym("q1"), sym("r0"), sym("e10_tot"), sym("sign")],
                [sym("buf"), sym("ptr")]
            ],
            sym("i64"),
            [
                sym("$x9"),
                [sym("exp"), [sym("+"), sym("e10_tot"), 16]],
                [
                    sym("$x16"),
                    [sym("u>="), [sym("+"), sym("exp"), 4], 19],
                    "rt_w1n_ryu_emit_sci",
                    sym("vr"),
                    17,
                    sym("exp"),
                    sym("sign"),
                    sym("buf")
                ],
                [
                    sym("let*"),
                    [
                        [sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("sign")]],
                        [
                            sym("$x2"),
                            sym("d0"),
                            [sym("shr"), [sym("umulh"), sym("q1"), -6067343680855748867], 26],
                            sym("r1"),
                            [sym("$x18"), sym("q1"), sym("d0"), 100000000]
                        ],
                        [
                            sym("$x1"),
                            26,
                            [[sym("r1"), sym("m1"), sym("mv"), sym("mt"), sym("mw"), sym("md"), sym("sw_mid")]]
                        ],
                        [sym("$x1"), 26, [[sym("r0"), sym("l1"), sym("lv"), sym("lt"), sym("lw"), sym("ld"), sym("sw_lo")]]]
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("exp"), 15],
                        [
                            sym("$x9"),
                            [sym("int_d"), [sym("+"), sym("exp"), 1]],
                            [sym("$x4"), sym("p"), 0, [sym("+"), sym("d0"), 48]],
                            [sym("store"), sym("i64"), sym("p"), 1, sym("sw_mid")],
                            [
                                sym("if"),
                                [sym("u<="), sym("int_d"), 9],
                                [
                                    sym("$x9"),
                                    [sym("mid_k"), [sym("-"), sym("int_d"), 1]],
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("mid_k"), 8],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            sym("p"),
                                            [sym("+"), sym("int_d"), 1],
                                            [sym("shr"), sym("sw_mid"), [sym("shl"), sym("mid_k"), 3]]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), sym("p"), 10, sym("sw_lo")]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("$x3"),
                                        sym("p"),
                                        9,
                                        sym("sw_lo"),
                                        [sym("+"), sym("int_d"), 1],
                                        [sym("shr"), sym("sw_lo"), [sym("shl"), [sym("-"), sym("int_d"), 9], 3]]
                                    ]
                                ]
                            ],
                            [sym("$x4"), sym("p"), sym("int_d"), 46],
                            [sym("$x12"), sym("sign"), [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]],
                            [sym("ret"), [sym("+"), sym("sign"), 18]]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("p"), 0, 3472328296227680304],
                            [sym("$x4"), sym("p"), [sym("-"), 1, sym("exp")], [sym("+"), sym("d0"), 48]],
                            [
                                sym("$x3"),
                                sym("p"),
                                [sym("-"), 2, sym("exp")],
                                sym("sw_mid"),
                                [sym("-"), 10, sym("exp")],
                                sym("sw_lo")
                            ],
                            [sym("store"), sym("i16"), sym("p"), 0, [sym("trunc"), sym("i16"), 11824]],
                            [sym("$x12"), sym("sign"), [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]]],
                            [sym("ret"), [sym("-"), [sym("+"), sym("sign"), 18], sym("exp")]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Compact float, vector reduction, BLAS, and diet routines (part 1).
# local
def xa_air_rt_w1n_grpc_1():
    return [
        [
            sym("routine"),
            "rt_f64_unbox",
            [[sym("x"), sym("val")]],
            sym("f64"),
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7]],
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
            sym("f64"),
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), sym("w"), 7], 6],
                    [sym("call-void"), "rt_err_not_num"],
                    [sym("ret"), [sym("bits->f64"), 0]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("obj"),
                            [sym("-"), sym("w"), 6],
                            sym("sign"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8],
                            sym("nl"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]
                        ],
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
                        sym("$x8"),
                        [
                            sym("top_idx"),
                            [sym("-"), sym("nl"), 1],
                            sym("l0"),
                            [sym("$x29"), sym("lp"), [sym("*"), sym("top_idx"), 4]],
                            sym("hi64"),
                            [sym("shl"), sym("l0"), 32],
                            sym("lo32"),
                            0,
                            sym("sticky"),
                            0
                        ],
                        [
                            sym("$x15"),
                            [sym(">="), sym("top_idx"), 1],
                            sym("hi64"),
                            [sym("or"), sym("hi64"), [sym("$x29"), sym("lp"), [sym("*"), [sym("-"), sym("top_idx"), 1], 4]]]
                        ],
                        [
                            sym("$x15"),
                            [sym(">="), sym("top_idx"), 2],
                            sym("lo32"),
                            [sym("$x29"), sym("lp"), [sym("*"), [sym("-"), sym("top_idx"), 2], 4]]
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
                                    [sym("or"), sym("sticky"), [sym("$x29"), sym("lp"), [sym("*"), sym("si"), 4]]]
                                ]
                            ]
                        ],
                        [
                            sym("$x8"),
                            [
                                sym("lz"),
                                [sym("clz"), sym("hi64")],
                                sym("norm64"),
                                [
                                    sym("if"),
                                    [sym(">"), sym("lz"), 0],
                                    [
                                        sym("or"),
                                        [sym("shl"), sym("hi64"), sym("lz")],
                                        [sym("shr"), sym("lo32"), [sym("-"), 32, sym("lz")]]
                                    ],
                                    sym("hi64")
                                ],
                                sym("rem_lo32"),
                                [
                                    sym("if"),
                                    [sym(">"), sym("lz"), 0],
                                    [sym("and"), [sym("shl"), sym("lo32"), sym("lz")], 4294967295],
                                    sym("lo32")
                                ],
                                sym("exp"),
                                [sym("-"), [sym("+"), [sym("shl"), sym("top_idx"), 5], 31], sym("lz")],
                                sym("mant"),
                                [sym("shr"), sym("norm64"), 11],
                                sym("rem11"),
                                [sym("and"), sym("norm64"), 2047],
                                sym("rnd"),
                                [sym("shr"), sym("rem11"), 10],
                                sym("stk"),
                                [sym("or"), [sym("and"), sym("rem11"), 1023], [sym("or"), sym("rem_lo32"), sym("sticky")]]
                            ],
                            [
                                sym("$x12"),
                                sym("rnd"),
                                [
                                    sym("$x11"),
                                    [sym("or"), [sym("!="), sym("stk"), 0], [sym("!="), [sym("and"), sym("mant"), 1], 0]],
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
                            ],
                            [
                                sym("$x8"),
                                [
                                    sym("bexp"),
                                    [sym("+"), sym("exp"), 1023],
                                    sym("fbits"),
                                    [
                                        sym("if"),
                                        [sym(">="), sym("bexp"), 2047],
                                        9218868437227405312,
                                        [sym("$x28"), sym("bexp"), 52, [sym("and"), sym("mant"), 4503599627370495]]
                                    ]
                                ],
                                [
                                    sym("$x15"),
                                    [sym("<"), sym("sign"), 0],
                                    sym("fbits"),
                                    [sym("xor"), sym("fbits"), -9223372036854775808]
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
            sym("val"),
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
        [sym("routine"), "rt_b_f64_sqrt", 2, sym("fsqrt")],
        [sym("routine"), "rt_b_f64_floor", 2, sym("ffloor")],
        [sym("routine"), "rt_b_f64_ceil", 2, sym("fceil")],
        [sym("routine"), "rt_b_f64_trunc", 2, sym("ftrunc")],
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
                    [
                        sym("$x2"),
                        sym("bits"),
                        [sym("f64->bits"), sym("f")],
                        sym("abs_bits"),
                        [sym("and"), sym("bits"), 9223372036854775807]
                    ]
                ],
                [
                    sym("$x11"),
                    [sym("u>="), sym("abs_bits"), 4890909195324358656],
                    [sym("$x16"), [sym("=="), sym("bits"), -4332462841530417152], "rt_i64_to_val", -9223372036854775808],
                    [sym("call-void"), "rt_err_f64_int"],
                    [sym("ret"), [None]]
                ],
                [sym("tailcall"), "rt_i64_to_val", [sym("f64->i64"), sym("f")]]
            ]
        ],
        [
            sym("routine"),
            "rt_f64_pow10",
            [[sym("e"), sym("i64")]],
            sym("f64"),
            [
                sym("$x14"),
                [sym("u<="), sym("e"), 22],
                [
                    sym("loadx"),
                    sym("f64"),
                    [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                    sym("e"),
                    8,
                    0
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
                        sym("$x15"),
                        [sym("!="), [sym("and"), sym("n"), 1], 0],
                        sym("res"),
                        [sym("fmul"), sym("res"), sym("cur")]
                    ],
                    [sym("set!"), sym("n"), [sym("shr"), sym("n"), 1]],
                    [sym("$x15"), [sym(">"), sym("n"), 0], sym("cur"), [sym("fmul"), sym("cur"), sym("cur")]]
                ],
                [sym("ret"), sym("res")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_f64",
            [[sym("x"), sym("val")]],
            sym("val"),
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7]],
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
                        [[sym("f"), sym("f64"), [sym("call"), "rt_w1d_big_to_f64", sym("x")]]],
                        [sym("tailcall"), "rt_f64_box", sym("f")]
                    ]
                ],
                [sym("$x16"), [sym("=="), sym("tg"), 2], "rt_f64_parse_str", sym("x")],
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_f64_from_i64_u",
            [[sym("x"), sym("val")]],
            sym("f64"),
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7]],
                [sym("if"), [sym("=="), sym("tg"), 0], [sym("ret"), [sym("i64->f64"), [sym("sar"), sym("w"), 3]]]],
                [sym("if"), [sym("=="), sym("tg"), 6], [sym("tailcall"), "rt_w1d_big_to_f64", sym("x")]],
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
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), [sym("bits->f64"), 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_f64_i64",
            [[sym("x"), sym("val")]],
            sym("val"),
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 0],
                    [sym("tailcall"), "rt_f64_box", [sym("i64->f64"), [sym("sar"), sym("w"), 3]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 6],
                    [
                        sym("let"),
                        [[sym("f"), sym("f64"), [sym("call"), "rt_w1d_big_to_f64", sym("x")]]],
                        [sym("tailcall"), "rt_f64_box", sym("f")]
                    ]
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
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_ryu_ent_mv",
            [[sym("$x7"), sym("q"), sym("is_inv")]],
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
                                sym("$x13"),
                                sym("is_inv"),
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
        ]
    ]

# Compact float, vector reduction, BLAS, and diet routines (part 2).
# local
def xa_air_rt_w1n_grpc_2():
    return [
        [
            sym("routine"),
            "rt_w1n_ryu_ent_cold",
            [[sym("$x7"), sym("q"), sym("is_inv")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("$x9"),
                [sym("rem"), 0, sym("blo"), 0, sym("bhi"), 0, sym("delta"), 0, sym("corr"), 0],
                [
                    sym("$x13"),
                    sym("is_inv"),
                    [
                        sym("let*"),
                        [
                            [sym("bsp_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_bsp"]]],
                            [sym("bsp_p"), sym("ptr"), [sym("i64->ptr"), sym("bsp_a")]],
                            [sym("$x2"), sym("bi"), [sym("$x19"), sym("q"), 2521, 16], sym("bq"), [sym("*"), sym("bi"), 26]]
                        ],
                        [
                            sym("$x10"),
                            sym("rem"),
                            [sym("-"), sym("q"), sym("bq")],
                            sym("blo"),
                            [sym("load"), sym("i64"), sym("bsp_p"), [sym("*"), sym("bi"), 16]],
                            sym("bhi"),
                            [sym("load"), sym("i64"), sym("bsp_p"), [sym("$x22"), sym("bi"), 16, 8]]
                        ],
                        [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("blo"), sym("bhi")]],
                        [
                            sym("set!"),
                            sym("delta"),
                            [sym("-"), [sym("$x19"), sym("q"), 1217359, 19], [sym("$x19"), sym("bq"), 1217359, 19]]
                        ],
                        [
                            sym("$x8"),
                            [
                                sym("csp_a"),
                                [sym("val->i64"), [sym("data"), "rt_d_ryu_csp"]],
                                sym("cw"),
                                [sym("$x6"), sym("csp_a"), [sym("*"), [sym("shr"), sym("q"), 5], 8]],
                                sym("sh"),
                                [sym("shl"), [sym("and"), sym("q"), 31], 1]
                            ],
                            [sym("set!"), sym("corr"), [sym("$x21"), sym("cw"), sym("sh"), 3]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("binv_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_binv"]]],
                            [sym("binv_p"), sym("ptr"), [sym("i64->ptr"), sym("binv_a")]],
                            [
                                sym("$x2"),
                                sym("bi"),
                                [sym("$x19"), [sym("+"), sym("q"), 25], 2521, 16],
                                sym("bq"),
                                [sym("*"), sym("bi"), 26]
                            ]
                        ],
                        [
                            sym("$x10"),
                            sym("rem"),
                            [sym("-"), sym("bq"), sym("q")],
                            sym("blo"),
                            [sym("load"), sym("i64"), sym("binv_p"), [sym("*"), sym("bi"), 16]],
                            sym("bhi"),
                            [sym("load"), sym("i64"), sym("binv_p"), [sym("$x22"), sym("bi"), 16, 8]]
                        ],
                        [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("blo"), sym("bhi")]],
                        [
                            sym("set!"),
                            sym("delta"),
                            [sym("-"), [sym("$x19"), sym("bq"), 1217359, 19], [sym("$x19"), sym("q"), 1217359, 19]]
                        ],
                        [sym("$x13"), sym("blo"), [sym("$x24"), sym("bhi"), 1]],
                        [sym("$x24"), sym("blo"), 1],
                        [
                            sym("$x8"),
                            [
                                sym("cinv_a"),
                                [sym("val->i64"), [sym("data"), "rt_d_ryu_cinv"]],
                                sym("cw"),
                                [sym("$x6"), sym("cinv_a"), [sym("*"), [sym("shr"), sym("q"), 5], 8]],
                                sym("sh"),
                                [sym("shl"), [sym("and"), sym("q"), 31], 1]
                            ],
                            [sym("set!"), sym("corr"), [sym("+"), [sym("$x21"), sym("cw"), sym("sh"), 3], 1]]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("p5_p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_p5"]]]],
                        [
                            sym("$x2"),
                            sym("p5"),
                            [sym("loadx"), sym("i64"), sym("p5_p"), sym("rem"), 8, 0],
                            sym("p0_lo"),
                            [sym("*"), sym("blo"), sym("p5")],
                            sym("p0_hi"),
                            [sym("umulh"), sym("blo"), sym("p5")],
                            sym("p1_lo"),
                            [sym("*"), sym("bhi"), sym("p5")],
                            sym("p1_hi"),
                            [sym("umulh"), sym("bhi"), sym("p5")],
                            sym("mid"),
                            [sym("+"), sym("p0_hi"), sym("p1_lo")],
                            sym("carry"),
                            [sym("if"), [sym("u<"), sym("mid"), sym("p0_hi")], 1, 0],
                            sym("top"),
                            [sym("+"), sym("p1_hi"), sym("carry")],
                            sym("sh_inv"),
                            [sym("-"), 64, sym("delta")],
                            sym("r_lo"),
                            [sym("$x20"), [sym("shr"), sym("p0_lo"), sym("delta")], sym("mid"), sym("sh_inv")],
                            sym("r_hi"),
                            [sym("$x20"), [sym("shr"), sym("mid"), sym("delta")], sym("top"), sym("sh_inv")],
                            sym("f_lo"),
                            [sym("+"), sym("r_lo"), sym("corr")],
                            sym("f_hi"),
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
            [[sym("$x7"), sym("vr"), sym("vp"), sym("vm"), sym("jf")], [sym("buf"), sym("ptr")]],
            sym("i64"),
            [
                sym("$x12"),
                [sym("and"), sym("jf"), 3072],
                [sym("tailcall"), "rt_ryu_shorten_slow", sym("vr"), sym("vp"), sym("vm"), sym("jf"), sym("buf")]
            ],
            [
                sym("$x9"),
                [
                    sym("qvp0"),
                    [sym("$x17"), sym("vp"), -3689348814741910323, 3],
                    sym("qvm0"),
                    [sym("$x17"), sym("vm"), -3689348814741910323, 3]
                ],
                [
                    sym("$x16"),
                    [sym("u<="), sym("qvp0"), sym("qvm0")],
                    "rt_ryu_emit_digits",
                    [sym("+"), sym("vr"), [sym("select"), [sym("=="), sym("vr"), sym("vm")], 1, 0]],
                    [sym("sar"), sym("jf"), 16],
                    [sym("$x21"), sym("jf"), 8, 1],
                    sym("buf")
                ],
                [
                    sym("$x9"),
                    [
                        sym("qvp1"),
                        [sym("$x17"), sym("qvp0"), -3689348814741910323, 3],
                        sym("qvm1"),
                        [sym("$x17"), sym("qvm0"), -3689348814741910323, 3]
                    ],
                    [
                        sym("if"),
                        [sym("u<="), sym("qvp1"), sym("qvm1")],
                        [
                            sym("$x8"),
                            [
                                sym("qvr0"),
                                [sym("$x17"), sym("vr"), -3689348814741910323, 3],
                                sym("ru0"),
                                [sym("$x25"), [sym("u>="), [sym("$x18"), sym("vr"), sym("qvr0"), 10], 5]]
                            ],
                            [
                                sym("tailcall"),
                                "rt_ryu_emit_digits",
                                [sym("+"), sym("qvr0"), [sym("select"), [sym("=="), sym("qvr0"), sym("qvm0")], 1, sym("ru0")]],
                                [sym("+"), [sym("sar"), sym("jf"), 16], 1],
                                [sym("$x21"), sym("jf"), 8, 1],
                                sym("buf")
                            ]
                        ]
                    ],
                    [
                        sym("$x9"),
                        [
                            sym("qvp2"),
                            [sym("$x17"), sym("qvp1"), -3689348814741910323, 3],
                            sym("qvm2"),
                            [sym("$x17"), sym("qvm1"), -3689348814741910323, 3]
                        ],
                        [
                            sym("if"),
                            [sym("u<="), sym("qvp2"), sym("qvm2")],
                            [
                                sym("$x8"),
                                [
                                    sym("qvr1"),
                                    [sym("$x17"), [sym("shr"), sym("vr"), 2], 2951479051793528259, 2],
                                    sym("ru1"),
                                    [sym("$x25"), [sym("u>="), [sym("$x18"), sym("vr"), sym("qvr1"), 100], 50]]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_ryu_emit_digits",
                                    [sym("+"), sym("qvr1"), [sym("select"), [sym("=="), sym("qvr1"), sym("qvm1")], 1, sym("ru1")]],
                                    [sym("+"), [sym("sar"), sym("jf"), 16], 2],
                                    [sym("$x21"), sym("jf"), 8, 1],
                                    sym("buf")
                                ]
                            ]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1n_ryu_shorten_long",
                            sym("vr"),
                            sym("qvp2"),
                            sym("qvm2"),
                            [sym("+"), [sym("and"), sym("jf"), -16], 196608],
                            sym("buf")
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_ryu_shorten_long",
            [[sym("$x7"), sym("vr_in"), sym("vp_in"), sym("vm_in"), sym("jf_in")], [sym("buf"), sym("ptr")]],
            sym("i64"),
            [
                sym("$x9"),
                [sym("vp"), sym("vp_in"), sym("vm"), sym("vm_in"), sym("jf"), sym("jf_in")],
                [
                    sym("$x1"),
                    52,
                    [
                        [
                            [sym("$x17"), sym("vp"), -6067343680855748867, 26],
                            [sym("$x17"), sym("vm"), -6067343680855748867, 26],
                            524296
                        ],
                        [
                            [sym("$x17"), sym("vp"), 3777893186295716171, 11],
                            [sym("$x17"), sym("vm"), 3777893186295716171, 11],
                            262148
                        ],
                        [
                            [sym("$x17"), [sym("shr"), sym("vp"), 2], 2951479051793528259, 2],
                            [sym("$x17"), [sym("shr"), sym("vm"), 2], 2951479051793528259, 2],
                            131074
                        ],
                        [
                            [sym("$x17"), sym("vp"), -3689348814741910323, 3],
                            [sym("$x17"), sym("vm"), -3689348814741910323, 3],
                            65537
                        ]
                    ]
                ],
                [
                    sym("$x9"),
                    [
                        sym("vr"),
                        [sym("$x17"), [sym("shr"), sym("vr_in"), 3], 2361183241434822607, 4],
                        sym("rem"),
                        [sym("and"), sym("jf"), 15]
                    ],
                    [
                        sym("$x12"),
                        [sym("and"), sym("rem"), 8],
                        [sym("set!"), sym("vr"), [sym("$x17"), sym("vr"), -6067343680855748867, 26]]
                    ],
                    [
                        sym("$x12"),
                        [sym("and"), sym("rem"), 4],
                        [sym("set!"), sym("vr"), [sym("$x17"), sym("vr"), 3777893186295716171, 11]]
                    ],
                    [
                        sym("$x12"),
                        [sym("and"), sym("rem"), 2],
                        [sym("set!"), sym("vr"), [sym("$x17"), [sym("shr"), sym("vr"), 2], 2951479051793528259, 2]]
                    ],
                    [
                        sym("$x12"),
                        [sym("and"), sym("rem"), 1],
                        [sym("set!"), sym("vr"), [sym("$x17"), sym("vr"), -3689348814741910323, 3]]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("p10"),
                            [
                                sym("loadx"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_pow10_u64"]]],
                                [sym("+"), sym("rem"), 3],
                                8,
                                0
                            ],
                            sym("ru"),
                            [
                                sym("$x25"),
                                [sym("u>="), [sym("$x18"), sym("vr_in"), sym("vr"), sym("p10")], [sym("shr"), sym("p10"), 1]]
                            ]
                        ],
                        [
                            sym("tailcall"),
                            "rt_ryu_emit_digits",
                            [sym("+"), sym("vr"), [sym("select"), [sym("=="), sym("vr"), sym("vm")], 1, sym("ru")]],
                            [sym("sar"), sym("jf"), 16],
                            [sym("$x21"), sym("jf"), 8, 1],
                            sym("buf")
                        ]
                    ]
                ]
            ]
        ]
    ]

# Compact float, vector reduction, BLAS, and diet routines (part 3).
# local
def xa_air_rt_w1n_grpc_3():
    return [[
        sym("routine"),
        "rt_ryu_shorten_slow",
        [[sym("$x7"), sym("vr_in"), sym("vp_in"), sym("vm_in"), sym("jf")], [sym("buf"), sym("ptr")]],
        sym("i64"),
        [
            sym("$x9"),
            [
                sym("vr"),
                sym("vr_in"),
                sym("vp"),
                sym("vp_in"),
                sym("vm"),
                sym("vm_in"),
                sym("even"),
                [sym("$x21"), sym("jf"), 9, 1],
                sym("vr_tz"),
                [sym("$x21"), sym("jf"), 10, 1],
                sym("vm_tz"),
                [sym("$x21"), sym("jf"), 11, 1],
                sym("removed"),
                0,
                sym("last_rem"),
                0,
                sym("m10"),
                -3689348814741910323
            ],
            [
                sym("while"),
                [sym("=="), 1, 1],
                [
                    sym("$x9"),
                    [
                        sym("qvp"),
                        [sym("$x17"), sym("vp"), -6067343680855748867, 26],
                        sym("qvm"),
                        [sym("$x17"), sym("vm"), -6067343680855748867, 26]
                    ],
                    [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
                    [
                        sym("$x8"),
                        [
                            sym("qvr"),
                            [sym("$x17"), sym("vr"), -6067343680855748867, 26],
                            sym("rvr"),
                            [sym("$x18"), sym("vr"), sym("qvr"), 100000000],
                            sym("top"),
                            [sym("$x19"), sym("rvr"), 112589991, 50]
                        ],
                        [
                            sym("$x10"),
                            sym("vm_tz"),
                            [sym("select"), [sym("=="), sym("vm"), [sym("*"), sym("qvm"), 100000000]], sym("vm_tz"), 0],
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
                        [sym("$x23"), sym("removed"), 8]
                    ]
                ]
            ],
            [
                sym("$x9"),
                [
                    sym("qvp4"),
                    [sym("$x17"), sym("vp"), 3777893186295716171, 11],
                    sym("qvm4"),
                    [sym("$x17"), sym("vm"), 3777893186295716171, 11]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("qvp4"), sym("qvm4")],
                    [
                        sym("$x8"),
                        [
                            sym("qvr4"),
                            [sym("$x17"), sym("vr"), 3777893186295716171, 11],
                            sym("rvr4"),
                            [sym("$x18"), sym("vr"), sym("qvr4"), 10000],
                            sym("top4"),
                            [sym("$x19"), sym("rvr4"), 67109, 26]
                        ],
                        [
                            sym("$x10"),
                            sym("vm_tz"),
                            [sym("select"), [sym("=="), sym("vm"), [sym("*"), sym("qvm4"), 10000]], sym("vm_tz"), 0],
                            sym("vr_tz"),
                            [
                                sym("select"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("last_rem"), 0],
                                    [sym("=="), sym("rvr4"), [sym("*"), sym("top4"), 1000]]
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
                        [sym("$x23"), sym("removed"), 4]
                    ]
                ]
            ],
            [
                sym("while"),
                [sym("=="), 1, 1],
                [
                    sym("$x9"),
                    [
                        sym("qvp"),
                        [sym("$x17"), sym("vp"), sym("m10"), 3],
                        sym("qvm"),
                        [sym("$x17"), sym("vm"), sym("m10"), 3]
                    ],
                    [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
                    [
                        sym("$x8"),
                        [
                            sym("vm_rem"),
                            [sym("$x18"), sym("vm"), sym("qvm"), 10],
                            sym("qvr"),
                            [sym("$x17"), sym("vr"), sym("m10"), 3],
                            sym("vr_rem"),
                            [sym("$x18"), sym("vr"), sym("qvr"), 10]
                        ],
                        [
                            sym("$x10"),
                            sym("vm_tz"),
                            [sym("select"), [sym("=="), sym("vm_rem"), 0], sym("vm_tz"), 0],
                            sym("vr_tz"),
                            [sym("select"), [sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0],
                            sym("last_rem"),
                            sym("vr_rem"),
                            sym("vr"),
                            sym("qvr"),
                            sym("vp"),
                            sym("qvp"),
                            sym("vm"),
                            sym("qvm")
                        ],
                        [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1]]
                    ]
                ]
            ],
            [
                sym("$x12"),
                sym("vm_tz"),
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("$x8"),
                        [
                            sym("qvm"),
                            [sym("$x17"), sym("vm"), sym("m10"), 3],
                            sym("vm_rem"),
                            [sym("$x18"), sym("vm"), sym("qvm"), 10]
                        ],
                        [sym("$x12"), sym("vm_rem"), [sym("break")]],
                        [sym("set!"), sym("vr_tz"), [sym("select"), [sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0]],
                        [
                            sym("$x8"),
                            [
                                sym("qvr"),
                                [sym("$x17"), sym("vr"), sym("m10"), 3],
                                sym("vr_rem"),
                                [sym("$x18"), sym("vr"), sym("qvr"), 10],
                                sym("qvp"),
                                [sym("$x17"), sym("vp"), sym("m10"), 3]
                            ],
                            [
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
                            [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1]]
                        ]
                    ]
                ]
            ],
            [
                sym("$x15"),
                [
                    sym("and"),
                    [sym("!="), sym("vr_tz"), 0],
                    [sym("=="), sym("last_rem"), 5],
                    [sym("=="), [sym("and"), sym("vr"), 1], 0]
                ],
                sym("last_rem"),
                4
            ],
            [
                sym("$x15"),
                [
                    sym("or"),
                    [
                        sym("and"),
                        [sym("=="), sym("vr"), sym("vm")],
                        [sym("or"), [sym("=="), sym("even"), 0], [sym("=="), sym("vm_tz"), 0]]
                    ],
                    [sym("u>="), sym("last_rem"), 5]
                ],
                sym("vr"),
                [sym("+"), sym("vr"), 1]
            ],
            [
                sym("tailcall"),
                "rt_ryu_emit_digits",
                sym("vr"),
                [sym("+"), [sym("sar"), sym("jf"), 16], sym("removed")],
                [sym("$x21"), sym("jf"), 8, 1],
                sym("buf")
            ]
        ]
    ], [
        sym("routine"),
        "rt_f64_to_str_raw",
        [[sym("f"), sym("f64")]],
        sym("val"),
        [
            sym("$x8"),
            [
                sym("bits"),
                [sym("f64->bits"), sym("f")],
                sym("sign"),
                [sym("shr"), sym("bits"), 63],
                sym("abs_bits"),
                [sym("and"), sym("bits"), 9223372036854775807]
            ],
            [
                sym("$x16"),
                [sym("u>="), [sym("-"), sym("abs_bits"), 1], 9218868437227405311],
                "rt_w1n_f64_str_special",
                sym("abs_bits"),
                sym("sign")
            ],
            [
                sym("$x8"),
                [sym("cur"), [sym("hp-get")], sym("chk"), [sym("+"), sym("cur"), 48]],
                [
                    sym("if"),
                    [sym("and"), [sym("u>="), sym("chk"), sym("cur")], [sym("u<="), sym("chk"), [sym("hl-get")]]],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x2"),
                                sym("len"),
                                [
                                    sym("call"),
                                    "rt_ryu_format",
                                    sym("abs_bits"),
                                    sym("sign"),
                                    [sym("i64->ptr"), [sym("+"), sym("cur"), 16]]
                                ],
                                sym("totb"),
                                [sym("and"), [sym("+"), sym("len"), 24], -8]
                            ],
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]
                        ],
                        [sym("hp-set"), [sym("+"), sym("cur"), sym("totb")]],
                        [
                            sym("$x3"),
                            sym("pp"),
                            0,
                            [sym("or"), [sym("shl"), sym("totb"), 8], 16],
                            8,
                            sym("len"),
                            [sym("+"), 16, sym("len")],
                            0
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_w1n_f64_str_slow", sym("abs_bits"), sym("sign")]
        ]
    ], [
        sym("routine"),
        "rt_w1n_f64_str_special",
        [[sym("$x7"), sym("abs_bits"), sym("sign")]],
        sym("val"),
        [sym("$x14"), [sym("u>"), sym("abs_bits"), 9218868437227405312], [sym("data"), "rt_d_nan"]],
        [
            sym("$x14"),
            [sym("=="), sym("abs_bits"), 9218868437227405312],
            [sym("$x12"), sym("sign"), [sym("data"), "rt_d_neg_inf"], [sym("data"), "rt_d_inf"]]
        ],
        [
            sym("ret"),
            [sym("$x12"), sym("sign"), [sym("data"), "rt_d_neg_zero"], [sym("data"), "rt_d_pos_zero"]]
        ]
    ], [
        sym("routine"),
        "rt_w1n_f64_str_slow",
        [[sym("$x7"), sym("abs_bits"), sym("sign")]],
        sym("->"),
        [sym("val")],
        [
            sym("let*"),
            [
                [sym("buf"), sym("ptr"), [sym("ptr+"), [sym("alloca"), 48], 8]],
                [
                    sym("$x2"),
                    sym("buf_i"),
                    [sym("ptr->i64"), sym("buf")],
                    sym("len"),
                    [sym("call"), "rt_ryu_format", sym("abs_bits"), sym("sign"), sym("buf")]
                ],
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
    ]]

# Compact float, vector reduction, BLAS, and diet routines (part 4).
# local
def xa_air_rt_w1n_grpc_4():
    return [
        [
            sym("routine"),
            "rt_b_f64_to_str",
            [[sym("x"), sym("val")]],
            sym("val"),
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]]]],
                        [
                            sym("$x16"),
                            [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), 0], 248], 216],
                            "rt_f64_to_str_raw",
                            [sym("load"), sym("f64"), sym("p"), 8]
                        ],
                        [sym("tailcall"), "rt_w1n_fmt_bad"]
                    ]
                ],
                [
                    sym("$x16"),
                    [sym("=="), sym("tg"), 0],
                    "rt_f64_to_str_raw",
                    [sym("i64->f64"), [sym("sar"), sym("w"), 3]]
                ],
                [sym("$x16"), [sym("=="), sym("tg"), 6], "rt_w1n_f64_str_big", sym("x")],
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
            8,
            [
                [
                    [
                        sym("$x16"),
                        [sym("u>="), [sym("+"), sym("q"), 63], 127],
                        "rt_w1n_el_core_cold",
                        sym("w0"),
                        sym("q")
                    ]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("k"), sym("i64"), [sym("+"), [sym("$x19"), sym("q"), 1217359, 19], 1]],
                    [
                        sym("ep"),
                        sym("ptr"),
                        [
                            sym("i64->ptr"),
                            [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_pos"]], [sym("shl"), sym("q"), 4]]
                        ]
                    ]
                ],
                [
                    sym("$x10"),
                    sym("exp2_base"),
                    [sym("+"), [sym("-"), [sym("+"), sym("k"), sym("q")], sym("lz")], 10],
                    sym("elo"),
                    [sym("load"), sym("i64"), sym("ep"), 0],
                    sym("ehi"),
                    [sym("load"), sym("i64"), sym("ep"), 8]
                ]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("ae"),
                        [sym("-"), 0, sym("q")],
                        sym("k"),
                        [sym("+"), [sym("$x19"), sym("ae"), 1217359, 19], 1]
                    ],
                    [
                        sym("ep"),
                        sym("ptr"),
                        [
                            sym("i64->ptr"),
                            [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_inv"]], [sym("shl"), sym("ae"), 4]]
                        ]
                    ]
                ],
                [
                    sym("$x10"),
                    sym("exp2_base"),
                    [sym("-"), [sym("-"), [sym("-"), 11, sym("lz")], sym("ae")], sym("k")],
                    sym("elo"),
                    [sym("load"), sym("i64"), sym("ep"), 0],
                    sym("ehi"),
                    [sym("load"), sym("i64"), sym("ep"), 8]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_el_scan",
            [[sym("s"), sym("val")]],
            sym("i64"),
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("os"),
                        [sym("-"), [sym("val->i64"), sym("s")], 2],
                        sym("slen"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8]
                    ],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]]],
                    [sym("$x2"), sym("i"), 0, sym("neg"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("slen")],
                    [
                        sym("$x9"),
                        [sym("c"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
                    sym("$x9"),
                    [sym("c0"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
                    [
                        sym("if"),
                        [sym("=="), sym("c0"), 45],
                        [sym("progn"), [sym("set!"), sym("neg"), 1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                        [sym("if"), [sym("=="), sym("c0"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
                    ]
                ],
                [
                    sym("$x9"),
                    [sym("w"), 0, sym("nd"), 0, sym("exp_adj"), 0, sym("trunc_f"), 0],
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
                                        [sym("set!"), sym("w"), [sym("$x22"), sym("w"), 10, sym("d")]],
                                        [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1]]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("$x23"), sym("exp_adj"), 1],
                                        [sym("$x15"), [sym("!="), sym("d"), 0], sym("trunc_f"), 1]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [
                        sym("$x11"),
                        [
                            sym("and"),
                            [sym("<"), sym("i"), sym("slen")],
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 46]
                        ],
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
                                            [sym("set!"), sym("w"), [sym("$x22"), sym("w"), 10, sym("d")]],
                                            [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1]],
                                            [sym("$x24"), sym("exp_adj"), 1]
                                        ],
                                        [sym("$x15"), [sym("!="), sym("d"), 0], sym("trunc_f"), 1]
                                    ],
                                    [sym("$x24"), sym("exp_adj"), 1]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ],
                    [
                        sym("$x9"),
                        [
                            sym("e_val"),
                            [sym("call"), "rt_w1n_scan_dec_exp", [sym("+"), sym("os"), 16], sym("slen"), sym("i")]
                        ],
                        [
                            sym("$x9"),
                            [sym("q"), [sym("+"), sym("exp_adj"), sym("e_val")]],
                            [sym("if"), [sym("=="), sym("w"), 0], [sym("ret"), -1]],
                            [
                                sym("$x14"),
                                [sym(">"), sym("q"), 308],
                                [
                                    sym("if"),
                                    [sym("!="), sym("neg"), 0],
                                    [sym("xor"), 9218868437227405312, -9223372036854775808],
                                    9218868437227405312
                                ]
                            ],
                            [
                                sym("$x14"),
                                [sym("<"), sym("q"), -342],
                                [sym("if"), [sym("!="), sym("neg"), 0], -9223372036854775808, 0]
                            ],
                            [
                                sym("$x9"),
                                [sym("res"), [sym("call"), "rt_el_core", sym("w"), sym("q")]],
                                [sym("if"), [sym("=="), sym("res"), -1], [sym("ret"), -1]],
                                [
                                    sym("$x12"),
                                    sym("trunc_f"),
                                    [
                                        sym("$x9"),
                                        [sym("res2"), [sym("call"), "rt_el_core", [sym("+"), sym("w"), 1], sym("q")]],
                                        [sym("if"), [sym("!="), sym("res"), sym("res2")], [sym("ret"), -1]]
                                    ]
                                ],
                                [
                                    sym("$x15"),
                                    [sym("!="), sym("neg"), 0],
                                    sym("res"),
                                    [sym("xor"), sym("res"), -9223372036854775808]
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
            sym("i64"),
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7]],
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
                        [
                            sym("$x2"),
                            sym("obj"),
                            [sym("-"), sym("w"), 6],
                            sym("nl"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]
                        ],
                        [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24]]]
                    ],
                    [
                        sym("while"),
                        [sym(">"), sym("nl"), 0],
                        [
                            sym("$x9"),
                            [
                                sym("top"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i32"), sym("lp"), [sym("*"), [sym("-"), sym("nl"), 1], 4]]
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
                    [
                        sym("$x2"),
                        sym("ob0"),
                        [sym("-"), [sym("val->i64"), sym("bx")], 6],
                        sym("nx"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16],
                        sym("sx"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8],
                        sym("ws"),
                        [sym("shr"), sym("shift"), 5],
                        sym("bs"),
                        [sym("and"), sym("shift"), 31],
                        sym("out_n"),
                        [sym("+"), sym("nx"), [sym("+"), sym("ws"), 1]]
                    ],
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
                    [sym("$x2"), sym("i"), 0, sym("carry"), 0]
                ],
                [
                    sym("$x13"),
                    sym("bs"),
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
                                sym("$x8"),
                                [
                                    sym("v"),
                                    [sym("$x29"), sym("lx"), [sym("*"), sym("i"), 4]],
                                    sym("nv"),
                                    [sym("$x28"), sym("v"), sym("bs"), sym("carry")]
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
        ]
    ]

# Compact float, vector reduction, BLAS, and diet routines (part 5).
# local
def xa_air_rt_w1n_grpc_5():
    return [
        [
            sym("routine"),
            "rt_big_pow",
            [[sym("$x7"), sym("base"), sym("exp")]],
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
                        sym("$x15"),
                        [sym("!="), [sym("and"), sym("n"), 1], 0],
                        sym("acc"),
                        [sym("call"), "rt_mul2", sym("acc"), sym("b")]
                    ],
                    [sym("set!"), sym("n"), [sym("shr"), sym("n"), 1]],
                    [sym("$x15"), [sym(">"), sym("n"), 0], sym("b"), [sym("call"), "rt_mul2", sym("b"), sym("b")]]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_el_core_cold",
            8,
            None,
            [
                sym("let"),
                [[sym("k"), sym("i64"), [sym("+"), [sym("$x19"), sym("q"), 1217359, 19], 1]]],
                [
                    sym("set!"),
                    sym("exp2_base"),
                    [sym("+"), [sym("-"), [sym("+"), sym("k"), sym("q")], sym("lz")], 10]
                ],
                [
                    sym("let-mv"),
                    [[sym("rlo"), sym("i64")], [sym("rhi"), sym("i64")]],
                    [sym("call"), "rt_w1n_ryu_ent_cold", sym("q"), 0],
                    [sym("$x10"), sym("elo"), sym("rlo"), sym("ehi"), sym("rhi")]
                ]
            ],
            [
                sym("$x8"),
                [sym("ae"), [sym("-"), 0, sym("q")], sym("k"), [sym("+"), [sym("$x19"), sym("ae"), 1217359, 19], 1]],
                [
                    sym("set!"),
                    sym("exp2_base"),
                    [sym("-"), [sym("-"), [sym("-"), 11, sym("lz")], sym("ae")], sym("k")]
                ],
                [
                    sym("let-mv"),
                    [[sym("rlo"), sym("i64")], [sym("rhi"), sym("i64")]],
                    [sym("call"), "rt_w1n_ryu_ent_cold", sym("ae"), 1],
                    [sym("$x10"), sym("elo"), sym("rlo"), sym("ehi"), sym("rhi")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_f64_ldexp",
            [[sym("x_in"), sym("f64")], [sym("k_in"), sym("i64")]],
            sym("f64"),
            [
                sym("let"),
                [
                    [sym("x"), sym("f64"), sym("x_in")],
                    [sym("k"), sym("i64"), sym("k_in")],
                    [sym("two64"), sym("f64"), [sym("bits->f64"), 4895412794951729152]],
                    [sym("two"), sym("f64"), [sym("bits->f64"), 4611686018427387904]]
                ],
                [
                    sym("$x1"),
                    80,
                    [
                        [sym(">="), 64, sym("fdiv"), sym("two64"), sym("-")],
                        [sym(">="), 1, sym("fdiv"), sym("two"), sym("-")]
                    ]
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
        ]
    ]

# Compact float, vector reduction, BLAS, and diet routines (part 6).
# local
def xa_air_rt_w1n_grpc_6():
    return [[sym("routine"), "rt_f64_parse_exact", [[sym("s"), sym("val")]], sym("->"), [sym("val")], [sym("let*"), [
        [
            sym("$x2"),
            sym("os0"),
            [sym("-"), [sym("val->i64"), sym("s")], 2],
            sym("slen"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8]
        ],
        [sym("sp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16]]],
        [sym("$x2"), sym("i"), 0, sym("neg"), 0]
    ], [
        sym("while"),
        [sym("<"), sym("i"), sym("slen")],
        [
            sym("$x9"),
            [sym("c"), [sym("$x5"), sym("sp0"), sym("i")]],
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
    ], [
        sym("if"),
        [sym("<"), sym("i"), sym("slen")],
        [
            sym("$x9"),
            [sym("c0"), [sym("$x5"), sym("sp0"), sym("i")]],
            [
                sym("if"),
                [sym("=="), sym("c0"), 45],
                [sym("progn"), [sym("set!"), sym("neg"), 1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                [sym("if"), [sym("=="), sym("c0"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
            ]
        ]
    ], [sym("$x9"), [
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
    ], [
        sym("while"),
        [sym("<"), sym("j"), sym("slen")],
        [
            sym("$x9"),
            [sym("d"), [sym("-"), [sym("$x5"), sym("sp0"), sym("j")], 48]],
            [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
            [sym("set!"), sym("saw_digit"), 1],
            [
                sym("$x11"),
                [sym("or"), [sym("!="), sym("saw_nz"), 0], [sym("!="), sym("d"), 0]],
                [sym("set!"), sym("saw_nz"), 1],
                [
                    sym("if"),
                    [sym(">="), sym("sig"), 800],
                    [sym("$x15"), [sym("!="), sym("d"), 0], sym("sticky_800"), 1]
                ],
                [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1]]
            ],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
        ]
    ], [
        sym("$x11"),
        [sym("and"), [sym("<"), sym("j"), sym("slen")], [sym("=="), [sym("$x5"), sym("sp0"), sym("j")], 46]],
        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]],
        [
            sym("while"),
            [sym("<"), sym("j"), sym("slen")],
            [
                sym("$x9"),
                [sym("d"), [sym("-"), [sym("$x5"), sym("sp0"), sym("j")], 48]],
                [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                [sym("set!"), sym("saw_digit"), 1],
                [sym("$x23"), sym("frac_len"), 1],
                [
                    sym("$x11"),
                    [sym("or"), [sym("!="), sym("saw_nz"), 0], [sym("!="), sym("d"), 0]],
                    [sym("set!"), sym("saw_nz"), 1],
                    [
                        sym("if"),
                        [sym(">="), sym("sig"), 800],
                        [sym("$x15"), [sym("!="), sym("d"), 0], sym("sticky_800"), 1]
                    ],
                    [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1]]
                ],
                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
            ]
        ]
    ], [sym("$x9"), [
        sym("e_val"),
        [sym("call"), "rt_w1n_scan_dec_exp", [sym("+"), sym("os0"), 16], sym("slen"), sym("j")]
    ], [
        sym("$x13"),
        sym("saw_nz"),
        [
            sym("$x9"),
            [
                sym("z_neg"),
                [sym("if"), [sym("and"), [sym("!="), sym("neg"), 0], [sym("!="), sym("saw_digit"), 0]], 1, 0]
            ],
            [sym("$x27"), [sym("bits->f64"), [sym("$x12"), sym("z_neg"), -9223372036854775808, 0]]]
        ]
    ], [sym("$x8"), [
        sym("keep_sig"),
        [sym("if"), [sym(">"), sym("sig"), 800], 801, sym("sig")],
        sym("e"),
        [sym("-"), sym("e_val"), sym("frac_len")],
        sym("e_adj"),
        [
            sym("if"),
            [sym(">"), sym("sig"), 800],
            [sym("+"), sym("e"), [sym("-"), sym("sig"), 801]],
            sym("e")
        ]
    ], [
        sym("$x16"),
        [sym(">="), [sym("+"), [sym("-"), sym("keep_sig"), 1], sym("e_adj")], 309],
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
    ], [
        sym("$x16"),
        [sym("<="), [sym("+"), sym("keep_sig"), sym("e_adj")], -326],
        "rt_f64_box",
        [sym("bits->f64"), [sym("if"), [sym("!="), sym("neg"), 0], -9223372036854775808, 0]]
    ], [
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
            [
                sym("$x2"),
                sym("k"),
                sym("i"),
                sym("wp"),
                0,
                sym("nz2"),
                0,
                sym("max_fill"),
                [sym("if"), [sym(">"), sym("sig"), 800], 800, sym("sig")]
            ]
        ],
        [
            sym("while"),
            [sym("and"), [sym("<"), sym("k"), sym("slen")], [sym("<"), sym("wp"), sym("max_fill")]],
            [
                sym("$x9"),
                [sym("d"), [sym("-"), [sym("$x5"), sym("sp"), sym("k")], 48]],
                [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                [
                    sym("$x11"),
                    [sym("or"), [sym("!="), sym("nz2"), 0], [sym("!="), sym("d"), 0]],
                    [sym("set!"), sym("nz2"), 1],
                    [sym("$x4"), sym("dp"), sym("wp"), [sym("+"), sym("d"), 48]],
                    [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1]]
                ],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
            ]
        ],
        [
            sym("$x11"),
            [
                sym("and"),
                [sym("<"), sym("k"), sym("slen")],
                [sym("=="), [sym("$x5"), sym("sp"), sym("k")], 46],
                [sym("<"), sym("wp"), sym("max_fill")]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]],
            [
                sym("while"),
                [sym("and"), [sym("<"), sym("k"), sym("slen")], [sym("<"), sym("wp"), sym("max_fill")]],
                [
                    sym("$x9"),
                    [sym("d"), [sym("-"), [sym("$x5"), sym("sp"), sym("k")], 48]],
                    [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                    [
                        sym("$x11"),
                        [sym("or"), [sym("!="), sym("nz2"), 0], [sym("!="), sym("d"), 0]],
                        [sym("set!"), sym("nz2"), 1],
                        [sym("$x4"), sym("dp"), sym("wp"), [sym("+"), sym("d"), 48]],
                        [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1]]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ]
            ]
        ],
        [
            sym("if"),
            [sym(">"), sym("sig"), 800],
            [sym("$x4"), sym("dp"), 800, [sym("$x12"), sym("sticky_800"), 49, 48]]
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
                    [
                        sym("$x2"),
                        sym("bl_n"),
                        [sym("call"), "rt_big_bitlen", sym("num")],
                        sym("bl_d"),
                        [sym("call"), "rt_big_bitlen", sym("den")],
                        sym("k0"),
                        [sym("-"), 52, [sym("-"), sym("bl_n"), sym("bl_d")]]
                    ],
                    [sym("nn"), sym("val"), sym("num")],
                    [sym("dd"), sym("val"), sym("den")]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("k0"), 0],
                    [
                        sym("$x10"),
                        sym("nn"),
                        [sym("call"), "rt_big_shl", sym("num"), sym("k0")],
                        sym("dd"),
                        [sym("call"), "rt_big_shl", sym("den"), [sym("-"), 0, sym("k0")]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("k1"),
                            [
                                sym("if"),
                                [sym("<"), [sym("call"), "rt_cmp", sym("nn"), [sym("call"), "rt_big_shl", sym("dd"), 52]], 0],
                                [sym("+"), sym("k0"), 1],
                                sym("k0")
                            ],
                            sym("kf"),
                            [sym("if"), [sym(">"), sym("k1"), 1074], 1074, sym("k1")]
                        ],
                        [sym("nn2"), sym("val"), sym("num")],
                        [sym("dd2"), sym("val"), sym("den")]
                    ],
                    [
                        sym("if"),
                        [sym(">="), sym("kf"), 0],
                        [
                            sym("$x10"),
                            sym("nn2"),
                            [sym("call"), "rt_big_shl", sym("num"), sym("kf")],
                            sym("dd2"),
                            [sym("call"), "rt_big_shl", sym("den"), [sym("-"), 0, sym("kf")]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x2"),
                                sym("bl2_n"),
                                [sym("call"), "rt_big_bitlen", sym("nn2")],
                                sym("bl2_d"),
                                [sym("call"), "rt_big_bitlen", sym("dd2")],
                                sym("nb"),
                                [sym("if"), [sym(">"), sym("bl2_n"), sym("bl2_d")], [sym("-"), sym("bl2_n"), sym("bl2_d")], 0]
                            ],
                            [sym("d_sh"), sym("val"), [sym("call"), "rt_big_shl", sym("dd2"), sym("nb")]],
                            [sym("r"), sym("val"), sym("nn2")],
                            [sym("$x2"), sym("qi"), 0, sym("bi"), sym("nb")]
                        ],
                        [
                            sym("while"),
                            [sym(">="), sym("bi"), 0],
                            [sym("set!"), sym("qi"), [sym("shl"), sym("qi"), 1]],
                            [
                                sym("$x11"),
                                [sym(">="), [sym("call"), "rt_cmp", sym("r"), sym("d_sh")], 0],
                                [
                                    sym("$x10"),
                                    sym("r"),
                                    [sym("call"), "rt_sub2", sym("r"), sym("d_sh")],
                                    sym("qi"),
                                    [sym("or"), sym("qi"), 1]
                                ]
                            ],
                            [sym("$x15"), [sym(">"), sym("bi"), 0], sym("r"), [sym("call"), "rt_add2", sym("r"), sym("r")]],
                            [sym("$x24"), sym("bi"), 1]
                        ],
                        [
                            sym("$x9"),
                            [sym("c"), [sym("call"), "rt_cmp", [sym("call"), "rt_add2", sym("r"), sym("r")], sym("d_sh")]],
                            [
                                sym("$x15"),
                                [
                                    sym("or"),
                                    [sym(">"), sym("c"), 0],
                                    [sym("and"), [sym("=="), sym("c"), 0], [sym("!="), [sym("and"), sym("qi"), 1], 0]]
                                ],
                                sym("qi"),
                                [sym("+"), sym("qi"), 1]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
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
                                sym("$x15"),
                                [sym("!="), sym("neg"), 0],
                                sym("rbits"),
                                [sym("xor"), sym("rbits"), -9223372036854775808]
                            ],
                            [sym("$x27"), [sym("bits->f64"), sym("rbits")]]
                        ]
                    ]
                ]
            ]
        ]
    ]]]]]]]

# Compact float, vector reduction, BLAS, and diet routines (part 7).
# local
def xa_air_rt_w1n_grpc_7():
    return [[sym("routine"), "rt_f64_parse_fast_raw", [[sym("s"), sym("val")], [sym("slen"), sym("i64")]], sym("val"), [
        sym("if"),
        [sym("or"), [sym("<="), sym("slen"), 0], [sym(">"), sym("slen"), 32]],
        [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
    ], [sym("let*"), [
        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14]]],
        [
            sym("$x2"),
            sym("first"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0]],
            sym("is_d0"),
            [sym("select"), [sym("u<"), [sym("-"), sym("first"), 48], 10], 1, 0]
        ]
    ], [sym("if"), [
        sym("or"),
        [sym("!="), sym("is_d0"), 0],
        [sym("=="), sym("first"), 45],
        [sym("=="), sym("first"), 43]
    ], [sym("$x9"), [
        sym("i"),
        [sym("select"), [sym("!="), sym("is_d0"), 0], 0, 1],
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
    ], [
        sym("$x11"),
        [sym("<"), sym("i"), sym("slen")],
        [
            sym("$x9"),
            [sym("d0"), [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48]],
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
                    [
                        sym("$x10"),
                        sym("saw_digit"),
                        1,
                        sym("w"),
                        sym("d0"),
                        sym("sig"),
                        [sym("select"), [sym("!="), sym("d0"), 0], 1, 0]
                    ],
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
                            sym("$x9"),
                            [sym("v0"), [sym("xor"), [sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304]],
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
                                sym("$x8"),
                                [
                                    sym("v1"),
                                    [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695],
                                    sym("v2"),
                                    [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895],
                                    sym("d8"),
                                    [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]
                                ],
                                [sym("$x10"), sym("saw_digit"), 1, sym("w"), [sym("$x22"), sym("w"), 100000000, sym("d8")]],
                                [sym("$x23"), sym("sig"), 8],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("$x9"),
                            [sym("d"), [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48]],
                            [sym("if"), [sym("u>="), sym("d"), 10], [sym("break")]],
                            [sym("set!"), sym("saw_digit"), 1],
                            [
                                sym("if"),
                                [sym(">="), sym("sig"), 19],
                                [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
                            ],
                            [sym("set!"), sym("w"), [sym("$x22"), sym("w"), 10, sym("d")]],
                            [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1]],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [
                        sym("$x11"),
                        [
                            sym("and"),
                            [sym("<"), sym("i"), sym("slen")],
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 46]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                        [sym("set!"), sym("in_frac"), 1]
                    ]
                ]
            ]
        ],
        [
            sym("$x12"),
            sym("in_frac"),
            [
                sym("$x9"),
                [sym("frac_start"), sym("i")],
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
                    sym("$x9"),
                    [sym("sig_rem"), [sym("-"), 19, sym("sig")]],
                    [
                        sym("while"),
                        [sym("and"), [sym("<="), [sym("+"), sym("i"), 8], sym("slen")], [sym(">="), sym("sig_rem"), 8]],
                        [
                            sym("$x9"),
                            [sym("v0"), [sym("xor"), [sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304]],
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
                                sym("$x8"),
                                [
                                    sym("v1"),
                                    [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695],
                                    sym("v2"),
                                    [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895],
                                    sym("d8"),
                                    [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]
                                ],
                                [sym("$x10"), sym("saw_digit"), 1, sym("w"), [sym("$x22"), sym("w"), 100000000, sym("d8")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]],
                                [sym("$x24"), sym("sig_rem"), 8]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("<="), [sym("+"), sym("i"), 4], sym("slen")], [sym(">="), sym("sig_rem"), 4]],
                        [
                            sym("$x8"),
                            [sym("ch4"), [sym("$x29"), sym("p"), sym("i")], sym("mask4"), 4042322160, sym("ascii4"), 808464432],
                            [
                                sym("$x13"),
                                [
                                    sym("or"),
                                    [sym("xor"), [sym("and"), sym("ch4"), sym("mask4")], sym("ascii4")],
                                    [sym("xor"), [sym("and"), [sym("+"), sym("ch4"), 101058054], sym("mask4")], sym("ascii4")]
                                ],
                                [
                                    sym("$x8"),
                                    [
                                        sym("v0"),
                                        [sym("and"), sym("ch4"), 252645135],
                                        sym("v1"),
                                        [sym("$x22"), [sym("and"), sym("v0"), 16711935], 10, [sym("$x21"), sym("v0"), 8, 16711935]],
                                        sym("d4"),
                                        [sym("$x22"), [sym("and"), sym("v1"), 65535], 100, [sym("shr"), sym("v1"), 16]]
                                    ],
                                    [sym("$x10"), sym("saw_digit"), 1, sym("w"), [sym("$x22"), sym("w"), 10000, sym("d4")]],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 4]],
                                    [sym("$x24"), sym("sig_rem"), 4]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("$x9"),
                            [sym("d"), [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48]],
                            [sym("if"), [sym("u>="), sym("d"), 10], [sym("break")]],
                            [sym("set!"), sym("saw_digit"), 1],
                            [
                                sym("if"),
                                [sym("<="), sym("sig_rem"), 0],
                                [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
                            ],
                            [sym("set!"), sym("w"), [sym("$x22"), sym("w"), 10, sym("d")]],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                            [sym("$x24"), sym("sig_rem"), 1]
                        ]
                    ],
                    [sym("set!"), sym("exp"), [sym("-"), sym("frac_start"), sym("i")]]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("<"), sym("i"), sym("slen")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 32],
                    101
                ],
                [
                    sym("$x9"),
                    [sym("e_neg"), 0, sym("e_val"), 0, sym("e_dig"), 0],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                    [
                        sym("if"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("$x9"),
                            [sym("ce1"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]]],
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
                            sym("$x9"),
                            [sym("d"), [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48]],
                            [sym("if"), [sym("u>="), sym("d"), 10], [sym("break")]],
                            [
                                sym("if"),
                                [sym(">="), sym("e_dig"), 4],
                                [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
                            ],
                            [sym("set!"), sym("e_val"), [sym("+"), [sym("*"), sym("e_val"), 10], sym("d")]],
                            [sym("$x23"), sym("e_dig"), 1],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [
                        sym("$x13"),
                        sym("e_dig"),
                        [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")],
                        [
                            sym("$x23"),
                            sym("exp"),
                            [sym("select"), [sym("!="), sym("e_neg"), 0], [sym("-"), 0, sym("e_val")], sym("e_val")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("and"), [sym("=="), sym("i"), sym("slen")], [sym("!="), sym("saw_digit"), 0]],
            [
                sym("$x9"),
                [
                    sym("neg"),
                    [
                        sym("select"),
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0]], 45],
                        -9223372036854775808,
                        0
                    ]
                ],
                [sym("$x13"), sym("w"), [sym("$x27"), [sym("bits->f64"), sym("neg")]]],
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
                                sym("$x15"),
                                [sym("<"), sym("exp"), 0],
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
                        ],
                        [sym("$x27"), [sym("bits->f64"), [sym("or"), [sym("f64->bits"), sym("f")], sym("neg")]]]
                    ]
                ],
                [
                    sym("$x16"),
                    [sym("and"), [sym(">="), sym("exp"), -342], [sym("<="), sym("exp"), 308]],
                    "rt_w1n_f64_parse_el",
                    sym("s"),
                    sym("w"),
                    sym("exp"),
                    sym("neg")
                ]
            ]
        ]
    ]]]], [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]]]

# Compact float, vector reduction, BLAS, and diet routines (part 8).
# local
def xa_air_rt_w1n_grpc_8():
    return [[sym("routine"), "rt_w1n_f64_parse_general", [[sym("s"), sym("val")], [sym("slen"), sym("i64")]], sym("val"), [sym("let"), [
        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14]]],
        [sym("$x2"), sym("i"), 0, sym("neg"), 0, sym("saw_digit"), 0]
    ], [
        sym("while"),
        [sym("<"), sym("i"), sym("slen")],
        [
            sym("$x9"),
            [sym("c"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
    ], [sym("$x16"), [sym(">="), sym("i"), sym("slen")], "rt_f64_box", [sym("bits->f64"), 0]], [
        sym("$x9"),
        [sym("c0"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
        [
            sym("if"),
            [sym("=="), sym("c0"), 45],
            [sym("progn"), [sym("set!"), sym("neg"), 1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
            [sym("if"), [sym("=="), sym("c0"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
        ]
    ], [
        sym("if"),
        [sym(">="), [sym("-"), sym("slen"), sym("i")], 3],
        [
            sym("$x9"),
            [sym("c0n"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
            [
                sym("if"),
                [sym("and"), [sym("u>="), [sym("-"), sym("c0n"), 48], 10], [sym("!="), sym("c0n"), 46]],
                [
                    sym("$x9"),
                    [
                        sym("c1"),
                        [sym("or"), sym("c0n"), 32],
                        sym("c2"),
                        [sym("or"), [sym("$x5"), sym("sp"), [sym("+"), sym("i"), 1]], 32],
                        sym("c3"),
                        [sym("or"), [sym("$x5"), sym("sp"), [sym("+"), sym("i"), 2]], 32]
                    ],
                    [
                        sym("$x16"),
                        [sym("and"), [sym("=="), sym("c1"), 110], [sym("=="), sym("c2"), 97], [sym("=="), sym("c3"), 110]],
                        "rt_f64_box",
                        [sym("bits->f64"), 9221120237041090560]
                    ],
                    [
                        sym("$x16"),
                        [sym("and"), [sym("=="), sym("c1"), 105], [sym("=="), sym("c2"), 110], [sym("=="), sym("c3"), 102]],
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
    ], [
        sym("$x9"),
        [sym("mant"), 0, sym("sig_cnt"), 0, sym("dec_exp"), 0, sym("trunc_f"), 0],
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
                        sym("$x13"),
                        [
                            sym("and"),
                            [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038]],
                            -1085102592571150096
                        ],
                        [
                            sym("$x8"),
                            [
                                sym("v1"),
                                [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695],
                                sym("v2"),
                                [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895],
                                sym("d8"),
                                [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]
                            ],
                            [sym("set!"), sym("mant"), [sym("$x22"), sym("mant"), 100000000, sym("d8")]],
                            [sym("$x23"), sym("sig_cnt"), 8],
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
                            [sym("set!"), sym("mant"), [sym("$x22"), sym("mant"), 10, sym("d")]],
                            [sym("$x23"), sym("sig_cnt"), 1]
                        ],
                        [
                            sym("progn"),
                            [sym("$x23"), sym("dec_exp"), 1],
                            [sym("$x15"), [sym("!="), sym("d"), 0], sym("trunc_f"), 1]
                        ]
                    ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ]
        ],
        [
            sym("$x11"),
            [
                sym("and"),
                [sym("<"), sym("i"), sym("slen")],
                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 46]
            ],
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
                            sym("$x13"),
                            [
                                sym("and"),
                                [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038]],
                                -1085102592571150096
                            ],
                            [
                                sym("$x8"),
                                [
                                    sym("v1"),
                                    [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561], 8], 71777214294589695],
                                    sym("v2"),
                                    [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601], 16], 281470681808895],
                                    sym("d8"),
                                    [sym("shr"), [sym("*"), sym("v2"), 42949672960001], 32]
                                ],
                                [sym("$x10"), sym("saw_digit"), 1, sym("mant"), [sym("$x22"), sym("mant"), 100000000, sym("d8")]],
                                [sym("$x23"), sym("sig_cnt"), 8],
                                [sym("$x24"), sym("dec_exp"), 8],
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
                                [sym("set!"), sym("mant"), [sym("$x22"), sym("mant"), 10, sym("d")]],
                                [sym("$x23"), sym("sig_cnt"), 1],
                                [sym("$x24"), sym("dec_exp"), 1]
                            ],
                            [sym("$x15"), [sym("!="), sym("d"), 0], sym("trunc_f"), 1]
                        ],
                        [sym("$x24"), sym("dec_exp"), 1]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("<"), sym("i"), sym("slen")],
            [
                sym("$x9"),
                [sym("ce"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("ce"), 101], [sym("=="), sym("ce"), 69]],
                    [
                        sym("$x9"),
                        [sym("e_neg"), 0, sym("e_val"), 0],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                        [
                            sym("if"),
                            [sym("<"), sym("i"), sym("slen")],
                            [
                                sym("$x9"),
                                [sym("ce1"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
                        [sym("$x15"), [sym("!="), sym("e_neg"), 0], sym("e_val"), [sym("-"), 0, sym("e_val")]],
                        [sym("$x23"), sym("dec_exp"), sym("e_val")]
                    ]
                ]
            ]
        ],
        [
            sym("$x13"),
            sym("mant"),
            [
                sym("$x9"),
                [
                    sym("z_neg"),
                    [sym("if"), [sym("and"), [sym("!="), sym("neg"), 0], [sym("!="), sym("saw_digit"), 0]], 1, 0]
                ],
                [sym("$x27"), [sym("bits->f64"), [sym("$x12"), sym("z_neg"), -9223372036854775808, 0]]]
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
                    sym("$x9"),
                    [sym("fb"), [sym("f64->bits"), sym("f")]],
                    [sym("$x15"), [sym("!="), sym("neg"), 0], sym("fb"), [sym("xor"), sym("fb"), -9223372036854775808]],
                    [sym("$x27"), [sym("bits->f64"), sym("fb")]]
                ]
            ]
        ],
        [
            sym("$x16"),
            [sym(">"), sym("dec_exp"), 308],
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
        ],
        [
            sym("$x16"),
            [sym("<"), sym("dec_exp"), -342],
            "rt_f64_box",
            [sym("bits->f64"), [sym("if"), [sym("!="), sym("neg"), 0], -9223372036854775808, 0]]
        ],
        [
            sym("$x9"),
            [sym("res"), [sym("call"), "rt_el_core", sym("mant"), sym("dec_exp")]],
            [sym("$x16"), [sym("=="), sym("res"), -1], "rt_f64_parse_exact", sym("s")],
            [
                sym("$x12"),
                sym("trunc_f"),
                [
                    sym("$x9"),
                    [sym("res2"), [sym("call"), "rt_el_core", [sym("+"), sym("mant"), 1], sym("dec_exp")]],
                    [sym("$x16"), [sym("!="), sym("res"), sym("res2")], "rt_f64_parse_exact", sym("s")]
                ]
            ],
            [
                sym("$x15"),
                [sym("!="), sym("neg"), 0],
                sym("res"),
                [sym("xor"), sym("res"), -9223372036854775808]
            ],
            [sym("$x27"), [sym("bits->f64"), sym("res")]]
        ]
    ]]]]

# Compact float, vector reduction, BLAS, and diet routines (part 9).
# local
def xa_air_rt_w1n_grpc_9():
    return [
        [
            sym("routine"),
            "rt_w1n_f64_parse_el",
            [[sym("s"), sym("val")], [sym("$x7"), sym("w"), sym("exp"), sym("neg")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("res"), [sym("call"), "rt_el_core", sym("w"), sym("exp")]],
                [sym("$x16"), [sym("=="), sym("res"), -1], "rt_f64_parse_exact", sym("s")],
                [sym("$x27"), [sym("bits->f64"), [sym("or"), sym("res"), sym("neg")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_f64_parse_sb",
            [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
            sym("val"),
            [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), [sym("shr"), sym("slen"), 4], 1]],
            [sym("tailcall"), "rt_f64_parse_fast_raw", sym("s"), sym("slen")]
        ],
        [
            sym("routine"),
            "rt_f64_parse_str",
            [[sym("s"), sym("val")]],
            sym("val"),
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
                    sym("$x16"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    "rt_w1n_f64_parse_sb",
                    sym("s"),
                    sym("slen")
                ],
                [sym("tailcall"), "rt_f64_parse_fast_raw", sym("s"), sym("slen")]
            ]
        ],
        [sym("routine"), "rt_vref_f64s", 6, 120, sym("f"), sym("f64"), "rt_f64_box"],
        [sym("routine"), "rt_vref_i64s", 6, 152, sym("v"), sym("i64"), "rt_i64_to_val"],
        [
            sym("routine"),
            "rt_b_f64_to_bits",
            [[sym("x"), sym("val")]],
            sym("val"),
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("call-void"), "rt_err_not_f64", sym("w")],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x11"),
                    [
                        sym("!="),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                        216
                    ],
                    [sym("call-void"), "rt_err_not_f64", sym("w")],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x9"),
                    [sym("u"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]],
                    [
                        sym("if"),
                        [sym("=="), [sym("shr"), sym("u"), 60], 0],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("u"), 3]]]
                    ],
                    [sym("tailcall"), "rt_w1d_alloc_big2", 1, sym("u")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bits_to_f64",
            [[sym("x"), sym("val")]],
            sym("val"),
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7]],
                [
                    sym("$x13"),
                    sym("tg"),
                    [
                        sym("progn"),
                        [sym("$x16"), [sym("<"), sym("w"), 0], "rt_w1n_err_bits_f64"],
                        [sym("$x27"), [sym("bits->f64"), [sym("sar"), sym("w"), 3]]]
                    ]
                ],
                [sym("$x16"), [sym("=="), sym("tg"), 6], "rt_w1n_bits_f64_big", sym("x")],
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_bits_f64_big",
            [[sym("x"), sym("val")]],
            sym("val"),
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("obj"),
                        [sym("-"), [sym("val->i64"), sym("x")], 6],
                        sym("sign"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8],
                        sym("nl"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]
                    ],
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
                [sym("$x16"), [sym(">"), sym("nl"), 2], "rt_w1n_err_bits_f64"],
                [
                    sym("if"),
                    [sym("<"), sym("sign"), 0],
                    [sym("$x16"), [sym(">"), sym("nl"), 0], "rt_w1n_err_bits_f64"]
                ],
                [
                    sym("$x8"),
                    [
                        sym("lo"),
                        [
                            sym("if"),
                            [sym(">="), sym("nl"), 1],
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 0]],
                            0
                        ],
                        sym("hi"),
                        [
                            sym("if"),
                            [sym(">="), sym("nl"), 2],
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 4]],
                            0
                        ]
                    ],
                    [sym("$x27"), [sym("bits->f64"), [sym("or"), sym("lo"), [sym("shl"), sym("hi"), 32]]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_err_bits_f64",
            9,
            None,
            sym("val"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_msg_bits_f64"]],
            [None]
        ],
        [
            sym("routine"),
            "rt_f16_widen_bits",
            [[sym("bits"), sym("i64")]],
            sym("i64"),
            [
                sym("$x8"),
                [
                    sym("sign"),
                    [sym("shl"), [sym("and"), sym("bits"), 32768], 16],
                    sym("exp"),
                    [sym("$x21"), sym("bits"), 10, 31],
                    sym("frac"),
                    [sym("and"), sym("bits"), 1023]
                ],
                [
                    sym("$x13"),
                    sym("exp"),
                    [
                        sym("progn"),
                        [sym("$x13"), sym("frac"), [sym("ret"), sym("sign")]],
                        [
                            sym("$x9"),
                            [sym("shift"), [sym("-"), [sym("clz"), sym("frac")], 53]],
                            [
                                sym("ret"),
                                [
                                    sym("or"),
                                    sym("sign"),
                                    [
                                        sym("$x20"),
                                        [sym("shl"), [sym("-"), 113, sym("shift")], 23],
                                        [sym("and"), [sym("shl"), sym("frac"), sym("shift")], 1023],
                                        13
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("$x14"),
                    [sym("=="), sym("exp"), 31],
                    [
                        sym("or"),
                        sym("sign"),
                        [sym("or"), 2139095040, [sym("$x13"), sym("frac"), 0, [sym("$x28"), sym("frac"), 13, 4194304]]]
                    ]
                ],
                [
                    sym("ret"),
                    [
                        sym("or"),
                        sym("sign"),
                        [sym("$x20"), [sym("shl"), [sym("+"), sym("exp"), 112], 23], sym("frac"), 13]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_f16_narrow_bits",
            [[sym("bits"), sym("i64")]],
            sym("i64"),
            [
                sym("$x8"),
                [
                    sym("sign"),
                    [sym("and"), [sym("shr"), sym("bits"), 16], 32768],
                    sym("exp"),
                    [sym("$x21"), sym("bits"), 23, 255],
                    sym("frac"),
                    [sym("and"), sym("bits"), 8388607]
                ],
                [sym("$x14"), [sym("and"), [sym("=="), sym("exp"), 255], [sym("!="), sym("frac"), 0]], 32256],
                [sym("$x14"), [sym(">="), sym("exp"), 143], [sym("or"), sym("sign"), 31744]],
                [sym("if"), [sym("<"), sym("exp"), 102], [sym("ret"), sym("sign")]],
                [
                    sym("$x8"),
                    [
                        sym("he"),
                        [sym("-"), sym("exp"), 112],
                        sym("shift"),
                        [sym("if"), [sym(">"), sym("he"), 0], 13, [sym("-"), 14, sym("he")]],
                        sym("sig"),
                        [sym("or"), sym("frac"), 8388608],
                        sym("q"),
                        [sym("shr"), sym("sig"), sym("shift")],
                        sym("half"),
                        [sym("shl"), 1, [sym("-"), sym("shift"), 1]],
                        sym("rem"),
                        [sym("and"), sym("sig"), [sym("-"), [sym("shl"), sym("half"), 1], 1]],
                        sym("inc"),
                        [
                            sym("select"),
                            [
                                sym("or"),
                                [sym(">"), sym("rem"), sym("half")],
                                [sym("and"), [sym("=="), sym("rem"), sym("half")], [sym("!="), [sym("and"), sym("q"), 1], 0]]
                            ],
                            1,
                            0
                        ],
                        sym("base"),
                        [sym("if"), [sym(">"), sym("he"), 0], [sym("shl"), [sym("-"), sym("he"), 1], 10], 0]
                    ],
                    [sym("ret"), [sym("or"), sym("sign"), [sym("+"), sym("base"), [sym("+"), sym("q"), sym("inc")]]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_f16_to_f32",
            [[sym("bits"), sym("i64")]],
            sym("f32"),
            [
                sym("ret"),
                [sym("bits->f32"), [sym("trunc"), sym("i32"), [sym("call"), "rt_f16_widen_bits", sym("bits")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_f32_to_f16",
            [[sym("x"), sym("f32")]],
            sym("i64"),
            [sym("tailcall"), "rt_f16_narrow_bits", [sym("zext"), sym("i64"), [sym("f32->bits"), sym("x")]]]
        ],
        [
            sym("routine"),
            "rt_f16_widen_v",
            [[sym("$x7"), sym("buf"), sym("half")]],
            sym("i64"),
            [
                sym("let"),
                [[sym("n"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("n"), 4],
                    [
                        sym("$x8"),
                        [
                            sym("i"),
                            [sym("$x13"), sym("half"), [sym("-"), 3, sym("n")], sym("n")],
                            sym("src"),
                            [sym("+"), [sym("shl"), sym("half"), 3], [sym("shl"), sym("i"), 1]],
                            sym("h"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("buf")], sym("src")]],
                            sym("f"),
                            [sym("call"), "rt_f16_widen_bits", sym("h")]
                        ],
                        [
                            sym("store"),
                            sym("i32"),
                            [sym("i64->ptr"), sym("buf")],
                            [sym("shl"), sym("i"), 2],
                            [sym("trunc"), sym("i32"), sym("f")]
                        ],
                        [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                    ]
                ]
            ],
            [sym("ret"), sym("buf")]
        ],
        [
            sym("routine"),
            "rt_f16_narrow_v",
            [[sym("buf"), sym("i64")]],
            sym("i64"),
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 8],
                    [
                        sym("$x8"),
                        [
                            sym("f"),
                            [sym("$x29"), [sym("i64->ptr"), sym("buf")], [sym("shl"), sym("i"), 2]],
                            sym("h"),
                            [sym("call"), "rt_f16_narrow_bits", sym("f")]
                        ],
                        [
                            sym("store"),
                            sym("i16"),
                            [sym("i64->ptr"), sym("buf")],
                            [sym("shl"), sym("i"), 1],
                            [sym("trunc"), sym("i16"), sym("h")]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ],
            [sym("ret"), sym("buf")]
        ],
        [
            sym("routine"),
            "rt_fmx_src_word",
            [[sym("$x7"), sym("lo"), sym("hi"), sym("i")]],
            sym("i64"),
            [
                sym("ret"),
                [
                    sym("if"),
                    [sym("=="), sym("i"), 0],
                    sym("lo"),
                    [sym("if"), [sym("=="), sym("i"), 1], sym("hi"), 0]
                ]
            ]
        ]
    ]

# Compact float, vector reduction, BLAS, and diet routines (part 10).
# local
def xa_air_rt_w1n_grpc_10():
    return [
        [
            sym("routine"),
            "rt_fmx_align",
            [[sym("dst"), sym("ptr")], [sym("$x7"), sym("lo"), sym("hi"), sym("shift")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("$x8"),
                [
                    sym("words"),
                    [sym("sar"), sym("shift"), 6],
                    sym("bits"),
                    [sym("and"), sym("shift"), 63],
                    sym("i"),
                    0
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 3],
                    [
                        sym("$x8"),
                        [
                            sym("k"),
                            [sym("-"), sym("i"), sym("words")],
                            sym("here"),
                            [sym("shl"), [sym("call"), "rt_fmx_src_word", sym("lo"), sym("hi"), sym("k")], sym("bits")],
                            sym("prev"),
                            [
                                sym("if"),
                                [sym("=="), sym("bits"), 0],
                                0,
                                [
                                    sym("shr"),
                                    [sym("call"), "rt_fmx_src_word", sym("lo"), sym("hi"), [sym("-"), sym("k"), 1]],
                                    [sym("-"), 64, sym("bits")]
                                ]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("dst"),
                            [sym("shl"), sym("i"), 3],
                            [sym("or"), sym("here"), sym("prev")]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("<"), sym("shift"), 0],
                [
                    sym("$x8"),
                    [
                        sym("d"),
                        [sym("-"), 0, sym("shift")],
                        sym("lost"),
                        [
                            sym("if"),
                            [sym(">="), sym("d"), 128],
                            [sym("or"), sym("lo"), sym("hi")],
                            [
                                sym("if"),
                                [sym(">"), sym("d"), 64],
                                [sym("$x20"), sym("lo"), sym("hi"), [sym("-"), 128, sym("d")]],
                                [sym("if"), [sym("=="), sym("d"), 64], sym("lo"), [sym("shl"), sym("lo"), [sym("-"), 64, sym("d")]]]
                            ]
                        ]
                    ],
                    [
                        sym("$x12"),
                        sym("lost"),
                        [sym("store"), sym("i64"), sym("dst"), 0, [sym("or"), [sym("load"), sym("i64"), sym("dst"), 0], 1]]
                    ]
                ]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_fmx_combine",
            [[sym("x"), sym("ptr")], [sym("y"), sym("ptr")], [sym("sub"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("$x2"), sym("i"), 0, sym("carry"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 24],
                    [
                        sym("$x8"),
                        [
                            sym("a"),
                            [sym("load"), sym("i64"), sym("x"), sym("i")],
                            sym("b"),
                            [sym("load"), sym("i64"), sym("y"), sym("i")],
                            sym("mid"),
                            [sym("$x13"), sym("sub"), [sym("+"), sym("a"), sym("b")], [sym("-"), sym("a"), sym("b")]],
                            sym("out"),
                            [
                                sym("$x13"),
                                sym("sub"),
                                [sym("+"), sym("mid"), sym("carry")],
                                [sym("-"), sym("mid"), sym("carry")]
                            ],
                            sym("wrap"),
                            [
                                sym("$x13"),
                                sym("sub"),
                                [
                                    sym("select"),
                                    [sym("or"), [sym("u<"), sym("mid"), sym("a")], [sym("u<"), sym("out"), sym("mid")]],
                                    1,
                                    0
                                ],
                                [
                                    sym("select"),
                                    [sym("or"), [sym("u<"), sym("a"), sym("b")], [sym("u<"), sym("mid"), sym("carry")]],
                                    1,
                                    0
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), sym("x"), sym("i"), sym("out")],
                        [sym("set!"), sym("carry"), sym("wrap")],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                    ]
                ]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_fmx_round",
            [[sym("x"), sym("ptr")], [sym("$x7"), sym("top_exp"), sym("frac"), sym("bias"), sym("sign")]],
            sym("i64"),
            [
                sym("$x8"),
                [
                    sym("lo"),
                    [sym("load"), sym("i64"), sym("x"), 0],
                    sym("mid"),
                    [sym("load"), sym("i64"), sym("x"), 8],
                    sym("hi"),
                    [sym("load"), sym("i64"), sym("x"), 16],
                    sym("lead"),
                    [
                        sym("$x12"),
                        sym("hi"),
                        [sym("-"), 191, [sym("clz"), sym("hi")]],
                        [
                            sym("if"),
                            [sym("!="), sym("mid"), 0],
                            [sym("-"), 127, [sym("clz"), sym("mid")]],
                            [sym("-"), 63, [sym("clz"), sym("lo")]]
                        ]
                    ],
                    sym("exp"),
                    [sym("+"), sym("top_exp"), [sym("-"), sym("lead"), 190]],
                    sym("emin"),
                    [sym("-"), 1, sym("bias")],
                    sym("e"),
                    [sym("if"), [sym("<"), sym("exp"), sym("emin")], sym("emin"), sym("exp")],
                    sym("shift"),
                    [sym("-"), [sym("+"), 190, [sym("-"), sym("e"), sym("top_exp")]], sym("frac")],
                    sym("hidden"),
                    [sym("shl"), 1, sym("frac")]
                ],
                [
                    sym("$x14"),
                    [sym(">"), sym("exp"), sym("bias")],
                    [sym("$x20"), sym("sign"), [sym("$x22"), sym("bias"), 2, 1], sym("frac")]
                ],
                [sym("if"), [sym(">"), sym("shift"), 192], [sym("ret"), sym("sign")]],
                [
                    sym("$x8"),
                    [
                        sym("gidx"),
                        [sym("-"), sym("shift"), 1],
                        sym("word"),
                        [sym("sar"), sym("gidx"), 6],
                        sym("k"),
                        [sym("and"), sym("gidx"), 63],
                        sym("cur"),
                        [sym("load"), sym("i64"), sym("x"), [sym("shl"), sym("word"), 3]],
                        sym("above"),
                        [
                            sym("if"),
                            [sym("<"), sym("word"), 2],
                            [sym("load"), sym("i64"), sym("x"), [sym("shl"), [sym("+"), sym("word"), 1], 3]],
                            0
                        ],
                        sym("q"),
                        [
                            sym("if"),
                            [sym("=="), sym("k"), 63],
                            sym("above"),
                            [
                                sym("$x20"),
                                [sym("shr"), sym("cur"), [sym("+"), sym("k"), 1]],
                                sym("above"),
                                [sym("-"), 63, sym("k")]
                            ]
                        ],
                        sym("guard"),
                        [sym("$x21"), sym("cur"), sym("k"), 1],
                        sym("sticky"),
                        [
                            sym("or"),
                            [sym("and"), sym("cur"), [sym("-"), [sym("shl"), 1, sym("k")], 1]],
                            [
                                sym("if"),
                                [sym("=="), sym("word"), 2],
                                [sym("or"), sym("lo"), sym("mid")],
                                [sym("if"), [sym("=="), sym("word"), 1], sym("lo"), 0]
                            ]
                        ],
                        sym("r"),
                        [
                            sym("+"),
                            sym("q"),
                            [
                                sym("and"),
                                sym("guard"),
                                [
                                    sym("select"),
                                    [sym("or"), [sym("!="), sym("sticky"), 0], [sym("!="), [sym("and"), sym("q"), 1], 0]],
                                    1,
                                    0
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("$x11"),
                        [sym("u>="), sym("r"), [sym("shl"), sym("hidden"), 1]],
                        [sym("set!"), sym("r"), [sym("shr"), sym("r"), 1]],
                        [sym("set!"), sym("e"), [sym("+"), sym("e"), 1]]
                    ],
                    [
                        sym("$x14"),
                        [sym(">"), sym("e"), sym("bias")],
                        [sym("$x20"), sym("sign"), [sym("$x22"), sym("bias"), 2, 1], sym("frac")]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("or"),
                            sym("sign"),
                            [
                                sym("if"),
                                [sym("u<"), sym("r"), sym("hidden")],
                                sym("r"),
                                [
                                    sym("$x28"),
                                    [sym("+"), sym("e"), sym("bias")],
                                    sym("frac"),
                                    [sym("and"), sym("r"), [sym("-"), sym("hidden"), 1]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_fmx_nan",
            [[sym("$x7"), sym("a"), sym("b"), sym("c"), sym("inf"), sym("quiet"), sym("mode")]],
            sym("i64"),
            [sym("$x14"), [sym("=="), sym("mode"), 2], [sym("or"), sym("inf"), sym("quiet")]],
            [
                sym("$x8"),
                [
                    sym("sign"),
                    [sym("+"), sym("inf"), [sym("shl"), sym("quiet"), 1]],
                    sym("abs"),
                    [sym("-"), sym("sign"), 1],
                    sym("aa"),
                    [sym("and"), sym("a"), sym("abs")],
                    sym("bb"),
                    [sym("and"), sym("b"), sym("abs")],
                    sym("cc"),
                    [sym("and"), sym("c"), sym("abs")]
                ],
                [
                    sym("$x13"),
                    sym("mode"),
                    [
                        sym("progn"),
                        [sym("$x1"), 65, [[sym("aa"), sym("a")], [sym("bb"), sym("b")], [sym("cc"), sym("c")]]],
                        [sym("ret"), [sym("or"), sym("sign"), [sym("or"), sym("inf"), sym("quiet")]]]
                    ]
                ],
                [sym("$x1"), 66, [[sym("cc"), sym("c")], [sym("aa"), sym("a")], [sym("bb"), sym("b")]]],
                [
                    sym("$x14"),
                    [
                        sym("or"),
                        [sym("and"), [sym("=="), sym("aa"), sym("inf")], [sym("=="), sym("bb"), 0]],
                        [sym("and"), [sym("=="), sym("aa"), 0], [sym("=="), sym("bb"), sym("inf")]]
                    ],
                    [sym("or"), sym("inf"), sym("quiet")]
                ],
                [sym("$x1"), 67, [[sym("cc"), sym("c")], [sym("aa"), sym("a")], [sym("bb"), sym("b")]]],
                [sym("ret"), [sym("or"), sym("inf"), sym("quiet")]]
            ]
        ]
    ]

# Compact float, vector reduction, BLAS, and diet routines (part 11).
# local
def xa_air_rt_w1n_grpc_11():
    return [[
        sym("routine"),
        "rt_fmx_soft_core",
        [[sym("$x7"), sym("a"), sym("b"), sym("c"), sym("frac"), sym("neg"), sym("mode")]],
        sym("i64"),
        [
            sym("$x8"),
            [
                sym("bias"),
                [sym("if"), [sym("=="), sym("frac"), 52], 1023, 127],
                sym("expmask"),
                [sym("$x22"), sym("bias"), 2, 1],
                sym("one"),
                [sym("shl"), 1, sym("frac")],
                sym("fm"),
                [sym("-"), sym("one"), 1],
                sym("inf"),
                [sym("shl"), sym("expmask"), sym("frac")],
                sym("signbit"),
                [sym("+"), sym("inf"), sym("one")],
                sym("aa"),
                [sym("and"), sym("a"), [sym("-"), sym("signbit"), 1]],
                sym("bb"),
                [sym("and"), sym("b"), [sym("-"), sym("signbit"), 1]],
                sym("cc"),
                [sym("and"), sym("c"), [sym("-"), sym("signbit"), 1]],
                sym("ps"),
                [
                    sym("xor"),
                    [sym("and"), [sym("xor"), sym("a"), sym("b")], sym("signbit")],
                    [sym("$x13"), sym("neg"), 0, sym("signbit")]
                ],
                sym("cs"),
                [sym("and"), sym("c"), sym("signbit")]
            ],
            [
                sym("$x16"),
                [
                    sym("or"),
                    [sym("u>"), sym("aa"), sym("inf")],
                    [sym("u>"), sym("bb"), sym("inf")],
                    [sym("u>"), sym("cc"), sym("inf")]
                ],
                "rt_fmx_nan",
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("mode"), 1], [sym("!="), sym("neg"), 0]],
                    [sym("xor"), sym("a"), sym("signbit")],
                    sym("a")
                ],
                sym("b"),
                sym("c"),
                sym("inf"),
                [sym("shr"), sym("one"), 1],
                sym("mode")
            ],
            [
                sym("$x11"),
                [sym("or"), [sym("=="), sym("aa"), sym("inf")], [sym("=="), sym("bb"), sym("inf")]],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("=="), sym("aa"), 0],
                        [sym("=="), sym("bb"), 0],
                        [sym("and"), [sym("=="), sym("cc"), sym("inf")], [sym("!="), sym("ps"), sym("cs")]]
                    ],
                    "rt_fmx_nan",
                    sym("a"),
                    sym("b"),
                    sym("c"),
                    sym("inf"),
                    [sym("shr"), sym("one"), 1],
                    sym("mode")
                ],
                [sym("ret"), [sym("or"), sym("ps"), sym("inf")]]
            ],
            [sym("if"), [sym("=="), sym("cc"), sym("inf")], [sym("ret"), sym("c")]],
            [
                sym("$x14"),
                [sym("or"), [sym("=="), sym("aa"), 0], [sym("=="), sym("bb"), 0]],
                [sym("$x13"), sym("cc"), [sym("and"), sym("ps"), sym("cs")], sym("c")]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("ae"),
                        [sym("shr"), sym("aa"), sym("frac")],
                        sym("be"),
                        [sym("shr"), sym("bb"), sym("frac")],
                        sym("ce"),
                        [sym("shr"), sym("cc"), sym("frac")],
                        sym("as"),
                        [sym("$x13"), sym("ae"), sym("aa"), [sym("or"), sym("one"), [sym("and"), sym("aa"), sym("fm")]]],
                        sym("bs"),
                        [sym("$x13"), sym("be"), sym("bb"), [sym("or"), sym("one"), [sym("and"), sym("bb"), sym("fm")]]],
                        sym("cm"),
                        [
                            sym("if"),
                            [sym("=="), sym("ce"), 0],
                            sym("cc"),
                            [sym("or"), sym("one"), [sym("and"), sym("cc"), sym("fm")]]
                        ],
                        sym("plo"),
                        [sym("*"), sym("as"), sym("bs")],
                        sym("phi"),
                        [sym("if"), [sym("=="), sym("frac"), 52], [sym("umulh"), sym("as"), sym("bs")], 0],
                        sym("pbit"),
                        [
                            sym("$x13"),
                            sym("phi"),
                            [sym("-"), 63, [sym("clz"), sym("plo")]],
                            [sym("-"), 127, [sym("clz"), sym("phi")]]
                        ],
                        sym("cbit"),
                        [sym("$x13"), sym("cm"), 0, [sym("-"), 63, [sym("clz"), sym("cm")]]],
                        sym("pe"),
                        [
                            sym("$x18"),
                            [sym("+"), [sym("$x13"), sym("ae"), 1, sym("ae")], [sym("$x13"), sym("be"), 1, sym("be")]],
                            2,
                            [sym("+"), sym("bias"), sym("frac")]
                        ],
                        sym("qe"),
                        [
                            sym("-"),
                            [sym("if"), [sym("=="), sym("ce"), 0], 1, sym("ce")],
                            [sym("+"), sym("bias"), sym("frac")]
                        ],
                        sym("pt"),
                        [sym("+"), sym("pe"), sym("pbit")],
                        sym("ct"),
                        [sym("+"), sym("qe"), sym("cbit")],
                        sym("top_exp"),
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("cm"), 0], [sym(">="), sym("pt"), sym("ct")]],
                            sym("pt"),
                            sym("ct")
                        ]
                    ],
                    [sym("x"), sym("ptr"), [sym("alloca"), 24]],
                    [sym("y"), sym("ptr"), [sym("alloca"), 24]]
                ],
                [
                    sym("call-void"),
                    "rt_fmx_align",
                    sym("x"),
                    sym("plo"),
                    sym("phi"),
                    [sym("+"), 190, [sym("-"), sym("pe"), sym("top_exp")]]
                ],
                [
                    sym("call-void"),
                    "rt_fmx_align",
                    sym("y"),
                    sym("cm"),
                    0,
                    [sym("+"), 190, [sym("-"), sym("qe"), sym("top_exp")]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("xh"),
                        [sym("load"), sym("i64"), sym("x"), 16],
                        sym("yh"),
                        [sym("load"), sym("i64"), sym("y"), 16],
                        sym("xm"),
                        [sym("load"), sym("i64"), sym("x"), 8],
                        sym("ym"),
                        [sym("load"), sym("i64"), sym("y"), 8],
                        sym("xl"),
                        [sym("load"), sym("i64"), sym("x"), 0],
                        sym("yl"),
                        [sym("load"), sym("i64"), sym("y"), 0],
                        sym("other"),
                        [sym("select"), [sym("!="), sym("ps"), sym("cs")], 1, 0]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("other"), 0],
                            [sym("=="), sym("xh"), sym("yh")],
                            [sym("=="), sym("xm"), sym("ym")],
                            [sym("=="), sym("xl"), sym("yl")]
                        ],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("$x11"),
                        [
                            sym("and"),
                            [sym("!="), sym("other"), 0],
                            [
                                sym("or"),
                                [sym("u<"), sym("xh"), sym("yh")],
                                [
                                    sym("and"),
                                    [sym("=="), sym("xh"), sym("yh")],
                                    [
                                        sym("or"),
                                        [sym("u<"), sym("xm"), sym("ym")],
                                        [sym("and"), [sym("=="), sym("xm"), sym("ym")], [sym("u<"), sym("xl"), sym("yl")]]
                                    ]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_fmx_combine", sym("y"), sym("x"), 1],
                        [
                            sym("ret"),
                            [sym("call"), "rt_fmx_round", sym("y"), sym("top_exp"), sym("frac"), sym("bias"), sym("cs")]
                        ]
                    ],
                    [sym("call-void"), "rt_fmx_combine", sym("x"), sym("y"), sym("other")],
                    [
                        sym("ret"),
                        [sym("call"), "rt_fmx_round", sym("x"), sym("top_exp"), sym("frac"), sym("bias"), sym("ps")]
                    ]
                ]
            ]
        ]
    ], [sym("routine"), "rt_fma_soft_f64", 4, sym("f64"), 0, 23], [sym("routine"), "rt_fma_soft_f32", 4, sym("f32"), 0, 24], [sym("routine"), "rt_fmsub_soft_f64", 4, sym("f64"), 1, 23], [sym("routine"), "rt_fmsub_soft_f32", 4, sym("f32"), 1, 24], [sym("routine"), "rt_fma_soft_v2f64", 5, "rt_fma_soft_f64", sym("f64"), 2, 8], [sym("routine"), "rt_fma_soft_v4f32", 5, "rt_fma_soft_f32", sym("f32"), 4, 4], [
        sym("routine"),
        "rt_b_f64_fma",
        [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("c"), sym("val")]],
        sym("val"),
        [
            sym("let*"),
            [
                [sym("x"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("a")]],
                [sym("y"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("b")]],
                [sym("z"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("c")]]
            ],
            [sym("$x27"), [sym("fma"), sym("x"), sym("y"), sym("z")]]
        ]
    ], [
        sym("routine"),
        "rt_b_f32_fma",
        [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("c"), sym("val")]],
        sym("val"),
        [
            sym("let*"),
            [
                [sym("x"), sym("f32"), [sym("f64->f32"), [sym("call"), "rt_f64_unbox", sym("a")]]],
                [sym("y"), sym("f32"), [sym("f64->f32"), [sym("call"), "rt_f64_unbox", sym("b")]]],
                [sym("z"), sym("f32"), [sym("f64->f32"), [sym("call"), "rt_f64_unbox", sym("c")]]]
            ],
            [sym("$x27"), [sym("f32->f64"), [sym("f32-fma"), sym("x"), sym("y"), sym("z")]]]
        ]
    ], [
        sym("routine"),
        "rt_b_f16_bits_to_f32",
        [[sym("h"), sym("val")]],
        sym("val"),
        [
            sym("$x9"),
            [sym("bits"), [sym("call"), "rt_val_to_i64", sym("h")]],
            [sym("$x27"), [sym("f32->f64"), [sym("call"), "rt_f16_to_f32", sym("bits")]]]
        ]
    ], [
        sym("routine"),
        "rt_soft_f64_round",
        [[sym("x"), sym("f64")], [sym("mode"), sym("i64")]],
        sym("f64"),
        [
            sym("$x8"),
            [
                sym("bx"),
                [sym("f64->bits"), sym("x")],
                sym("exp"),
                [sym("$x21"), sym("bx"), 52, 2047],
                sym("frac"),
                [sym("and"), sym("bx"), 4503599627370495]
            ],
            [
                sym("$x14"),
                [sym("=="), sym("exp"), 2047],
                [
                    sym("if"),
                    [sym("!="), sym("frac"), 0],
                    [sym("bits->f64"), [sym("or"), sym("bx"), 2251799813685248]],
                    sym("x")
                ]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym(">="), sym("exp"), 1075],
                    [sym("and"), [sym("=="), sym("exp"), 0], [sym("=="), sym("frac"), 0]]
                ],
                [sym("ret"), sym("x")]
            ],
            [
                sym("let*"),
                [
                    [sym("sgn"), sym("i64"), [sym("and"), sym("bx"), [sym("shl"), 1, 63]]],
                    [sym("m"), sym("f64"), [sym("bits->f64"), [sym("$x20"), sym("sgn"), 1075, 52]]],
                    [sym("r"), sym("f64"), [sym("fsub"), [sym("fadd"), sym("x"), sym("m")], sym("m")]],
                    [
                        sym("down"),
                        sym("b1"),
                        [
                            sym("or"),
                            [sym("=="), sym("mode"), 0],
                            [sym("and"), [sym("=="), sym("mode"), 2], [sym("=="), sym("sgn"), 0]]
                        ]
                    ],
                    [
                        sym("res"),
                        sym("f64"),
                        [
                            sym("if"),
                            sym("down"),
                            [sym("if"), [sym("f>"), sym("r"), sym("x")], [sym("fsub"), sym("r"), [sym("f"), 1.0]], sym("r")],
                            [sym("if"), [sym("f<"), sym("r"), sym("x")], [sym("fadd"), sym("r"), [sym("f"), 1.0]], sym("r")]
                        ]
                    ]
                ],
                [sym("ret"), [sym("bits->f64"), [sym("or"), [sym("f64->bits"), sym("res")], sym("sgn")]]]
            ]
        ]
    ], [sym("routine"), "rt_soft_f64_floor", 3, 0], [sym("routine"), "rt_soft_f64_ceil", 3, 1], [sym("routine"), "rt_soft_f64_trunc", 3, 2], [
        sym("routine"),
        "rt_b_f32_to_f16_bits",
        [[sym("x"), sym("val")]],
        sym("val"),
        [
            sym("let*"),
            [
                [sym("f"), sym("f32"), [sym("f64->f32"), [sym("call"), "rt_f64_unbox", sym("x")]]],
                [sym("h"), sym("i64"), [sym("call"), "rt_f32_to_f16", sym("f")]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("h"), 3]]]
        ]
    ]]

# Compact float, vector reduction, BLAS, and diet routines (part 12).
# local
def xa_air_rt_w1n_grpc_12():
    return [
        [
            sym("routine"),
            "rt_w1n_fmt_u64_long_diet",
            [[sym("$x7"), sym("u"), sym("neg")]],
            sym("val"),
            [
                sym("let"),
                [
                    [sym("tmp"), sym("ptr"), [sym("alloca"), 24]],
                    [sym("$x2"), sym("wp"), 24, sym("v"), sym("u")],
                    [
                        sym("tbl"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]]
                    ],
                    [sym("m25"), sym("i64"), 2951479051793528259]
                ],
                [
                    sym("while"),
                    [sym("u>="), sym("v"), 100],
                    [
                        sym("$x8"),
                        [
                            sym("q"),
                            [sym("$x17"), [sym("shr"), sym("v"), 2], sym("m25"), 2],
                            sym("r"),
                            [sym("-"), sym("v"), [sym("*"), sym("q"), 100]]
                        ],
                        [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2]],
                        [
                            sym("store"),
                            sym("i16"),
                            sym("tmp"),
                            sym("wp"),
                            [sym("loadx"), sym("i16"), sym("tbl"), sym("r"), 2, 0]
                        ],
                        [sym("set!"), sym("v"), sym("q")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("v"), 10],
                    [
                        sym("progn"),
                        [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2]],
                        [
                            sym("store"),
                            sym("i16"),
                            sym("tmp"),
                            sym("wp"),
                            [sym("loadx"), sym("i16"), sym("tbl"), sym("v"), 2, 0]
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1]],
                        [sym("$x4"), sym("tmp"), sym("wp"), [sym("+"), sym("v"), 48]]
                    ]
                ],
                [
                    sym("$x11"),
                    [sym("!="), sym("neg"), 0],
                    [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1]],
                    [sym("store"), sym("i8"), sym("tmp"), sym("wp"), [sym("trunc"), sym("i8"), 45]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("len"),
                        [sym("-"), 24, sym("wp")],
                        sym("totb"),
                        [sym("and"), [sym("+"), sym("len"), 24], -8],
                        sym("hp"),
                        [sym("hp-get")],
                        sym("end"),
                        [sym("+"), sym("hp"), sym("totb")]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("u>="), sym("end"), sym("hp")], [sym("u<="), sym("end"), [sym("hl-get")]]],
                        [
                            sym("let"),
                            [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                            [sym("hp-set"), sym("end")],
                            [
                                sym("$x3"),
                                sym("p"),
                                0,
                                [sym("or"), [sym("shl"), sym("totb"), 8], 16],
                                8,
                                sym("len"),
                                [sym("-"), sym("totb"), 8],
                                0
                            ],
                            [sym("memcpy"), [sym("ptr+"), sym("p"), 16], [sym("ptr+"), sym("tmp"), sym("wp")], sym("len")],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("tmp_i"), sym("i64"), [sym("ptr->i64"), sym("tmp")]],
                            [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("len")]]
                        ],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14]],
                            [sym("i64->ptr"), [sym("+"), sym("tmp_i"), sym("wp")]],
                            sym("len")
                        ],
                        [sym("ret"), sym("s")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_f64_parse_str_diet",
            [[sym("s"), sym("val")]],
            sym("val"),
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("os"),
                        [sym("-"), [sym("val->i64"), sym("s")], 2],
                        sym("slen"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8]
                    ],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]]],
                    [sym("$x2"), sym("i"), 0, sym("neg"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("slen")],
                    [
                        sym("$x9"),
                        [sym("c"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
                        sym("$x9"),
                        [sym("c0"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
                        [
                            sym("if"),
                            [sym("=="), sym("c0"), 45],
                            [sym("progn"), [sym("set!"), sym("neg"), 1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                            [sym("if"), [sym("=="), sym("c0"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">="), [sym("-"), sym("slen"), sym("i")], 3],
                    [
                        sym("$x9"),
                        [
                            sym("c1"),
                            [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 32],
                            sym("c2"),
                            [sym("or"), [sym("$x5"), sym("sp"), [sym("+"), sym("i"), 1]], 32],
                            sym("c3"),
                            [sym("or"), [sym("$x5"), sym("sp"), [sym("+"), sym("i"), 2]], 32]
                        ],
                        [
                            sym("$x16"),
                            [sym("and"), [sym("=="), sym("c1"), 110], [sym("=="), sym("c2"), 97], [sym("=="), sym("c3"), 110]],
                            "rt_f64_box",
                            [sym("bits->f64"), 9221120237041090560]
                        ],
                        [
                            sym("$x16"),
                            [sym("and"), [sym("=="), sym("c1"), 105], [sym("=="), sym("c2"), 110], [sym("=="), sym("c3"), 102]],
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
                ],
                [sym("tailcall"), "rt_f64_parse_exact", sym("s")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_div5_pow_p",
            [[sym("$x7"), sym("x"), sym("q")]],
            sym("i64"),
            [
                sym("$x9"),
                [True, sym("x"), sym("k"), 0, sym("m5"), -3689348814741910323],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("q")],
                    [
                        sym("$x9"),
                        [sym("qt"), [sym("$x17"), True, sym("m5"), 2]],
                        [sym("if"), [sym("!="), True, [sym("*"), sym("qt"), 5]], [sym("ret"), 0]],
                        [sym("set!"), True, sym("qt")],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_ryu_diet_emit",
            [[sym("$x7"), sym("vr"), sym("e10_tot"), sym("sign")], [sym("buf"), sym("ptr")]],
            sym("i64"),
            [
                sym("let"),
                [
                    [sym("digs"), sym("ptr"), [sym("alloca"), 24]],
                    [sym("$x2"), sym("wp"), 24, sym("v"), sym("vr"), sym("m10"), -3689348814741910323, sym("out"), 0]
                ],
                [sym("$x37"), sym("v"), sym("wp")],
                [
                    sym("$x8"),
                    [
                        sym("olen"),
                        [sym("-"), 24, sym("wp")],
                        sym("exp"),
                        [sym("-"), [sym("+"), sym("e10_tot"), sym("olen")], 1],
                        sym("di"),
                        0
                    ],
                    [
                        sym("$x12"),
                        sym("sign"),
                        [
                            sym("progn"),
                            [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 45]],
                            [sym("set!"), sym("out"), 1]
                        ]
                    ],
                    [
                        sym("$x11"),
                        [sym("u>="), [sym("+"), sym("exp"), 4], 19],
                        [sym("store"), sym("i8"), sym("buf"), sym("out"), [sym("load"), sym("i8"), sym("digs"), sym("wp")]],
                        [sym("$x4"), sym("buf"), [sym("+"), sym("out"), 1], 46],
                        [sym("$x23"), sym("out"), 2],
                        [
                            sym("if"),
                            [sym("=="), sym("olen"), 1],
                            [sym("progn"), [sym("$x1"), 63, [[[sym("trunc"), sym("i8"), 48]]]]],
                            [
                                sym("let"),
                                [[sym("k"), sym("i64"), 1]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("olen")],
                                    [sym("$x1"), 63, [[[sym("load"), sym("i8"), sym("digs"), [sym("+"), sym("wp"), sym("k")]]]]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ]
                            ]
                        ],
                        [sym("$x4"), sym("buf"), sym("out"), 101],
                        [sym("$x4"), sym("buf"), [sym("+"), sym("out"), 1], [sym("if"), [sym("<"), sym("exp"), 0], 45, 43]],
                        [sym("$x23"), sym("out"), 2],
                        [
                            sym("$x9"),
                            [
                                sym("ae"),
                                [sym("if"), [sym("<"), sym("exp"), 0], [sym("-"), 0, sym("exp")], sym("exp")],
                                sym("ew"),
                                24
                            ],
                            [sym("$x37"), sym("ae"), sym("ew")],
                            [
                                sym("while"),
                                [sym("<"), sym("ew"), 24],
                                [sym("$x1"), 63, [[[sym("load"), sym("i8"), sym("digs"), sym("ew")]]]],
                                [sym("$x23"), sym("ew"), 1]
                            ],
                            [sym("ret"), sym("out")]
                        ]
                    ],
                    [
                        sym("$x11"),
                        [sym("<"), sym("exp"), 0],
                        [sym("$x4"), sym("buf"), sym("out"), 48],
                        [sym("$x4"), sym("buf"), [sym("+"), sym("out"), 1], 46],
                        [sym("$x23"), sym("out"), 2],
                        [
                            sym("$x9"),
                            [sym("z"), [sym("-"), -1, sym("exp")]],
                            [
                                sym("while"),
                                [sym(">"), sym("z"), 0],
                                [sym("$x1"), 63, [[[sym("trunc"), sym("i8"), 48]]]],
                                [sym("$x24"), sym("z"), 1]
                            ]
                        ]
                    ],
                    [
                        sym("$x9"),
                        [sym("int_d"), [sym("+"), sym("exp"), 1]],
                        [
                            sym("while"),
                            [sym("<"), sym("di"), sym("olen")],
                            [
                                sym("$x11"),
                                [sym("and"), [sym(">="), sym("exp"), 0], [sym("=="), sym("di"), sym("int_d")]],
                                [sym("$x1"), 63, [[[sym("trunc"), sym("i8"), 46]]]]
                            ],
                            [sym("$x1"), 63, [[[sym("load"), sym("i8"), sym("digs"), [sym("+"), sym("wp"), sym("di")]]]]],
                            [sym("set!"), sym("di"), [sym("+"), sym("di"), 1]]
                        ],
                        [
                            sym("$x11"),
                            [sym("and"), [sym(">="), sym("exp"), 0], [sym("<="), sym("olen"), sym("int_d")]],
                            [
                                sym("while"),
                                [sym("<"), sym("di"), sym("int_d")],
                                [sym("$x1"), 63, [[[sym("trunc"), sym("i8"), 48]]]],
                                [sym("set!"), sym("di"), [sym("+"), sym("di"), 1]]
                            ],
                            [sym("$x4"), sym("buf"), sym("out"), 46],
                            [sym("$x4"), sym("buf"), [sym("+"), sym("out"), 1], 48],
                            [sym("$x23"), sym("out"), 2]
                        ]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ]
    ]

# Compact float, vector reduction, BLAS, and diet routines (part 13).
# local
def xa_air_rt_w1n_grpc_13():
    return [[sym("routine"), "rt_w1n_ryu_diet", [[sym("$x7"), sym("abs_bits"), sym("sign")], [sym("buf"), sym("ptr")]], sym("i64"), [
        sym("$x8"),
        [
            sym("ieee_exp"),
            [sym("shr"), sym("abs_bits"), 52],
            sym("ieee_mant"),
            [sym("and"), sym("abs_bits"), 4503599627370495],
            sym("m2"),
            [
                sym("select"),
                [sym("=="), sym("ieee_exp"), 0],
                sym("ieee_mant"),
                [sym("or"), sym("ieee_mant"), 4503599627370496]
            ],
            sym("e2"),
            [sym("-"), [sym("select"), [sym("=="), sym("ieee_exp"), 0], 1, sym("ieee_exp")], 1077],
            sym("mm_shift"),
            [
                sym("select"),
                [sym("or"), [sym("!="), sym("ieee_mant"), 0], [sym("u<="), sym("ieee_exp"), 1]],
                1,
                0
            ],
            sym("even"),
            [sym("xor"), [sym("and"), sym("ieee_mant"), 1], 1],
            sym("mv"),
            [sym("shl"), sym("m2"), 2],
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
        [
            sym("if"),
            [sym(">="), sym("e2"), 0],
            [
                sym("$x9"),
                [
                    sym("q"),
                    [sym("-"), [sym("$x19"), sym("e2"), 78913, 18], [sym("select"), [sym(">"), sym("e2"), 3], 1, 0]]
                ],
                [
                    sym("$x10"),
                    sym("ix"),
                    sym("q"),
                    sym("jj"),
                    [sym("+"), [sym("-"), [sym("+"), [sym("$x19"), sym("q"), 1217359, 19], sym("q")], sym("e2")], 61],
                    sym("e10"),
                    sym("q")
                ],
                [
                    sym("if"),
                    [sym("<="), sym("q"), 21],
                    [
                        sym("$x12"),
                        [sym("call"), "rt_w1n_div5_pow_p", sym("mv"), 1],
                        [sym("set!"), sym("vr_tz"), [sym("call"), "rt_w1n_div5_pow_p", sym("mv"), sym("q")]],
                        [
                            sym("if"),
                            [sym("!="), sym("even"), 0],
                            [
                                sym("$x10"),
                                sym("vm_tz"),
                                [sym("call"), "rt_w1n_div5_pow_p", [sym("-"), sym("mv"), [sym("+"), 1, sym("mm_shift")]], sym("q")],
                                sym("vp_adj"),
                                [sym("call"), "rt_w1n_div5_pow_p", [sym("+"), sym("mv"), 2], sym("q")]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("$x8"),
                [
                    sym("ae2"),
                    [sym("-"), 0, sym("e2")],
                    sym("q"),
                    [sym("-"), [sym("$x19"), sym("ae2"), 732923, 20], [sym("select"), [sym(">"), sym("ae2"), 1], 1, 0]],
                    sym("ii"),
                    [sym("-"), sym("ae2"), sym("q")]
                ],
                [
                    sym("$x10"),
                    sym("ix"),
                    sym("ii"),
                    sym("jj"),
                    [sym("+"), [sym("-"), sym("q"), [sym("$x19"), sym("ii"), 1217359, 19]], 60],
                    sym("e10"),
                    [sym("+"), sym("q"), sym("e2")]
                ],
                [
                    sym("if"),
                    [sym("<="), sym("q"), 1],
                    [
                        sym("progn"),
                        [sym("set!"), sym("vr_tz"), 1],
                        [sym("if"), [sym("!="), sym("even"), 0], [sym("$x10"), sym("vm_tz"), 1, sym("vp_adj"), 1]]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("q"), 63],
                        [
                            sym("$x13"),
                            [sym("and"), sym("mv"), [sym("-"), [sym("shl"), 1, sym("q")], 1]],
                            [sym("set!"), sym("vr_tz"), 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("let-mv"),
            [[sym("elo"), sym("i64")], [sym("ehi"), sym("i64")]],
            [sym("call"), "rt_w1n_ryu_ent_cold", sym("ix"), [sym("select"), [sym(">="), sym("e2"), 0], 1, 0]],
            [
                sym("let*"),
                [
                    [sym("sh"), sym("i64"), [sym("-"), 64, sym("jj")]],
                    [sym("$x1"), 36, [[sym("mv"), sym("rl"), sym("rh"), sym("rm")]]],
                    [
                        sym("$x2"),
                        sym("vr"),
                        [sym("$x35"), sym("rm"), sym("rh"), sym("rl")],
                        sym("mp"),
                        [sym("+"), sym("mv"), 2]
                    ],
                    [sym("$x1"), 36, [[sym("mp"), sym("pl"), sym("ph"), sym("pm")]]],
                    [
                        sym("$x2"),
                        sym("vp"),
                        [sym("-"), [sym("$x35"), sym("pm"), sym("ph"), sym("pl")], sym("vp_adj")],
                        sym("mn"),
                        [sym("-"), sym("mv"), [sym("+"), 1, sym("mm_shift")]]
                    ],
                    [sym("$x1"), 36, [[sym("mn"), sym("nl"), sym("nh"), sym("nm")]]],
                    [
                        sym("$x2"),
                        sym("vm"),
                        [sym("$x35"), sym("nm"), sym("nh"), sym("nl")],
                        sym("removed"),
                        0,
                        sym("last_rem"),
                        0,
                        sym("m10"),
                        -3689348814741910323
                    ]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("$x9"),
                        [
                            sym("qvp"),
                            [sym("$x17"), sym("vp"), sym("m10"), 3],
                            sym("qvm"),
                            [sym("$x17"), sym("vm"), sym("m10"), 3]
                        ],
                        [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
                        [
                            sym("$x8"),
                            [
                                sym("vm_rem"),
                                [sym("$x18"), sym("vm"), sym("qvm"), 10],
                                sym("qvr"),
                                [sym("$x17"), sym("vr"), sym("m10"), 3],
                                sym("vr_rem"),
                                [sym("$x18"), sym("vr"), sym("qvr"), 10]
                            ],
                            [
                                sym("$x10"),
                                sym("vm_tz"),
                                [sym("select"), [sym("=="), sym("vm_rem"), 0], sym("vm_tz"), 0],
                                sym("vr_tz"),
                                [sym("select"), [sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0],
                                sym("last_rem"),
                                sym("vr_rem"),
                                sym("vr"),
                                sym("qvr"),
                                sym("vp"),
                                sym("qvp"),
                                sym("vm"),
                                sym("qvm")
                            ],
                            [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1]]
                        ]
                    ]
                ],
                [
                    sym("$x12"),
                    sym("vm_tz"),
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("$x8"),
                            [
                                sym("qvm"),
                                [sym("$x17"), sym("vm"), sym("m10"), 3],
                                sym("vm_rem"),
                                [sym("$x18"), sym("vm"), sym("qvm"), 10]
                            ],
                            [sym("$x12"), sym("vm_rem"), [sym("break")]],
                            [sym("set!"), sym("vr_tz"), [sym("select"), [sym("=="), sym("last_rem"), 0], sym("vr_tz"), 0]],
                            [
                                sym("$x8"),
                                [
                                    sym("qvr"),
                                    [sym("$x17"), sym("vr"), sym("m10"), 3],
                                    sym("vr_rem"),
                                    [sym("$x18"), sym("vr"), sym("qvr"), 10],
                                    sym("qvp"),
                                    [sym("$x17"), sym("vp"), sym("m10"), 3]
                                ],
                                [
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
                                [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("$x15"),
                    [
                        sym("and"),
                        [sym("!="), sym("vr_tz"), 0],
                        [sym("=="), sym("last_rem"), 5],
                        [sym("=="), [sym("and"), sym("vr"), 1], 0]
                    ],
                    sym("last_rem"),
                    4
                ],
                [
                    sym("$x15"),
                    [
                        sym("or"),
                        [
                            sym("and"),
                            [sym("=="), sym("vr"), sym("vm")],
                            [sym("or"), [sym("=="), sym("even"), 0], [sym("=="), sym("vm_tz"), 0]]
                        ],
                        [sym("u>="), sym("last_rem"), 5]
                    ],
                    sym("vr"),
                    [sym("+"), sym("vr"), 1]
                ],
                [
                    sym("tailcall"),
                    "rt_w1n_ryu_diet_emit",
                    sym("vr"),
                    [sym("+"), sym("e10"), sym("removed")],
                    sym("sign"),
                    sym("buf")
                ]
            ]
        ]
    ]]]

# Combined numeric template table for w1_num routines (shared with lazy on-demand expansion).
def xa_air_rt_w1n_ntbl():
    return append(xa_air_rt_w1n_ntmpl_1(), xa_air_rt_w1n_ntmpl_2())

# Public shared symbol shorthand AIR template table reused across w1_num and w1_data_bytes.
def xa_air_rt_w1n_stmpl():
    return xa_air_rt_w1n_stmpl_1()

# Raw compact f64 ops and u64 format routine group for w1_num.
# local
def xa_air_rt_w1n_grpa_all():
    return append(xa_air_rt_w1n_grpa_1(), append(xa_air_rt_w1n_grpa_2(), xa_air_rt_w1n_grpa_3()))

# Raw compact Ryu formatting routine group for w1_num.
# local
def xa_air_rt_w1n_grpb_all():
    return append(xa_air_rt_w1n_grpb_1(), append(xa_air_rt_w1n_grpb_2(), xa_air_rt_w1n_grpb_3()))

# Raw compact float, vector reduction, BLAS, and diet routine group for w1_num.
# local
def xa_air_rt_w1n_grpc_all():
    return append(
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

# Public export returning Wave 1 Numerics Alien-S v2 routines (eagerly expanded).
def xa_air_rt_w1n_routines():
    nvec = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), {})
    smap = xa_air_rt_w1n_make_smap(xa_air_rt_w1n_stmpl())
    return append(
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

# Lazy Wave 1 Numerics routines: valid AIR headers with (xa-lazy-rt w1n it) bodies expanded only when reachable.
def xa_air_rt_w1n_routines_lazy():
    nvec = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), {})
    return append(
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

