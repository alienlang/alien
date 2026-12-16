# [Alien pure view (python) | 38 fns, 0 structs | 0 effectful]
from __future__ import annotations
from typing import Annotated
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Returns static data forms: fd/adler error messages, 4 KiB CRC32C table, 1 KiB wasm32 IEEE CRC-32 table,
# and 8 KiB native slicing-by-8 IEEE CRC-32 table.
def xa_air_rt_w1f_data():
    return [
        [sym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"],
        [
            sym("data"),
            "rt_d_w1f_bad_adler_state",
            "string",
            "adler32-*: non-canonical state (expected a, b in 0..65520)"
        ],
        [sym("data"), "rt_d_w1f_bad_adler_len", "string", "adler32-combine: len2 must be non-negative"],
        [sym("data"), "rt_d_w1f_no_hw_media", "string", "ALIEN_NO_HW_MEDIA"],
        [sym("data"), "rt_d_w1f_a64_crc32", "string", "ALIEN_A64_CRC32"],
        [sym("data"), "rt_d_w1f_crc32c_tab", "raw", xa_air_rt_w1f_crc_table_bytes()],
        [sym("data"), "rt_d_w1f_crc32_ieee_t0", "raw", xa_air_rt_w1f_crc_ieee_t0_bytes()],
        [sym("data"), "rt_d_w1f_crc32_ieee_s8", "raw", xa_air_rt_w1f_crc_ieee_s8_bytes()],
        [sym("data"), "rt_d_w1r5_qrecip", "raw", xa_air_rt_w1r5_qrecip_bytes()]
    ]

# Fold 8 reflected CRC32C (polynomial 0x82F63B78) shift steps into c, for the build-time slicing table.
def xa_air_rt_w1f_crc_steps(c, k):
    if (k >= 8):
        return c
    else:
        return xa_air_rt_w1f_crc_steps((((c >> 1) ^ 2197175160) if al_num_eq((c & 1), 1) else (c >> 1)), al_wrap((k + 1)))

# Build the 256-entry base CRC32C table T0 (byte -> CRC) as a list, accumulating in reverse.
def xa_air_rt_w1f_crc_t0(i, acc):
    if (i >= 256):
        return reverse(acc)
    else:
        return xa_air_rt_w1f_crc_t0(al_wrap((i + 1)), cons(xa_air_rt_w1f_crc_steps(i, 0), acc))

# Derive the next slicing table Tk[i] = (Tk-1[i] >> 8) ^ T0[Tk-1[i] & 255] from the previous table list.
def xa_air_rt_w1f_crc_next(prev, t0v, acc):
    if (prev is None):
        return reverse(acc)
    else:
        x = head(prev)
        return xa_air_rt_w1f_crc_next(tail(prev), t0v, cons(((x >> 8) ^ al_at(t0v, (x & 255))), acc))

# Append the little-endian bytes of each u32 in ws onto acc (reversed), for the raw slicing-table data.
def xa_air_rt_w1f_crc_le_bytes(ws, acc):
    if (ws is None):
        return acc
    else:
        w = head(ws)
        return xa_air_rt_w1f_crc_le_bytes(tail(ws), cons(((w >> 24) & 255), cons(((w >> 16) & 255), cons(((w >> 8) & 255), cons((w & 255), acc)))))

# Return the 4 KiB slicing-by-4 CRC32C table (T0..T3, 256 LE u32 each) as a raw byte list for the portable loop.
def xa_air_rt_w1f_crc_table_bytes():
    t0 = xa_air_rt_w1f_crc_t0(0, None)
    t0v = vec(*t0)
    t1 = xa_air_rt_w1f_crc_next(t0, t0v, None)
    t2 = xa_air_rt_w1f_crc_next(t1, t0v, None)
    t3 = xa_air_rt_w1f_crc_next(t2, t0v, None)
    return reverse(xa_air_rt_w1f_crc_le_bytes(t3, xa_air_rt_w1f_crc_le_bytes(t2, xa_air_rt_w1f_crc_le_bytes(t1, xa_air_rt_w1f_crc_le_bytes(t0, None)))))

# Fold 8 reflected IEEE 802.3 CRC-32 (polynomial 0xEDB88320) shift steps into c, for build-time tables.
def xa_air_rt_w1f_crc_ieee_steps(c, k):
    if (k >= 8):
        return c
    else:
        return xa_air_rt_w1f_crc_ieee_steps((((c >> 1) ^ 3988292384) if al_num_eq((c & 1), 1) else (c >> 1)), al_wrap((k + 1)))

# Build the 256-entry base IEEE CRC-32 table T0 (byte -> CRC) as a list, accumulating in reverse.
def xa_air_rt_w1f_crc_ieee_t0(i, acc):
    if (i >= 256):
        return reverse(acc)
    else:
        return xa_air_rt_w1f_crc_ieee_t0(al_wrap((i + 1)), cons(xa_air_rt_w1f_crc_ieee_steps(i, 0), acc))

# Return the compact 1 KiB IEEE CRC-32 table T0 (256 LE u32s) for wasm32 so web/WASI bundles stay lean.
def xa_air_rt_w1f_crc_ieee_t0_bytes():
    return reverse(xa_air_rt_w1f_crc_le_bytes(xa_air_rt_w1f_crc_ieee_t0(0, None), None))

# Return the 8 KiB slicing-by-8 IEEE CRC-32 table (T0..T7, 256 LE u32 each) for the native portable fallback.
def xa_air_rt_w1f_crc_ieee_s8_bytes():
    t0 = xa_air_rt_w1f_crc_ieee_t0(0, None)
    t0v = vec(*t0)
    t1 = xa_air_rt_w1f_crc_next(t0, t0v, None)
    t2 = xa_air_rt_w1f_crc_next(t1, t0v, None)
    t3 = xa_air_rt_w1f_crc_next(t2, t0v, None)
    t4 = xa_air_rt_w1f_crc_next(t3, t0v, None)
    t5 = xa_air_rt_w1f_crc_next(t4, t0v, None)
    t6 = xa_air_rt_w1f_crc_next(t5, t0v, None)
    t7 = xa_air_rt_w1f_crc_next(t6, t0v, None)
    __th_1 = None
    __th_2 = xa_air_rt_w1f_crc_le_bytes(t0, __th_1)
    __th_3 = xa_air_rt_w1f_crc_le_bytes(t1, __th_2)
    __th_4 = xa_air_rt_w1f_crc_le_bytes(t2, __th_3)
    __th_5 = xa_air_rt_w1f_crc_le_bytes(t3, __th_4)
    __th_6 = xa_air_rt_w1f_crc_le_bytes(t4, __th_5)
    __th_7 = xa_air_rt_w1f_crc_le_bytes(t5, __th_6)
    __th_8 = xa_air_rt_w1f_crc_le_bytes(t6, __th_7)
    __th_9 = xa_air_rt_w1f_crc_le_bytes(t7, __th_8)
    return reverse(__th_9)

# Static quoted AIR routine/sub-form template table part 1.
# local
def xa_air_rt_w1f_tmpls_1():
    return [[
        0,
        [sym("__name__"), sym("__w__"), sym("__body__")],
        [
            sym("routine"),
            sym("__name__"),
            [[sym("v"), sym("val")], [sym("off"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 248],
                    [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                ],
                [
                    sym("let"),
                    [[sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]],
                    [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                    [
                        sym("let"),
                        [
                            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u>"), sym("o"), sym("n")],
                                [sym("u>"), sym("__w__"), [sym("-"), sym("n"), sym("o")]]
                            ],
                            [sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        sym("__body__")
                    ]
                ]
            ]
        ]
    ], [
        1,
        [sym("__name__"), sym("__w__"), sym("__aff__")],
        [
            sym("routine"),
            sym("__name__"),
            [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("tailcall"),
                "rt_w1f_u8_set_word",
                sym("v"),
                sym("off"),
                sym("x"),
                sym("__w__"),
                sym("__aff__")
            ]
        ]
    ], [
        2,
        [
            sym("__name__"),
            sym("__params__"),
            sym("__p1__"),
            sym("__p2__"),
            sym("__b1__"),
            sym("__b2__"),
            sym("__str__"),
            sym("__pack_rem__"),
            sym("__planar_rem__"),
            sym("__dspan__"),
            sym("__sspan__"),
            sym("__hw__"),
            sym("__sw__")
        ],
        [
            sym("routine"),
            sym("__name__"),
            sym("__params__"),
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("dw"), sym("i64"), [sym("val->i64"), sym("dst")]],
                    [sym("sw"), sym("i64"), [sym("val->i64"), sym("src")]]
                ],
                [sym("$x1"), 22, [[sym("dw")], [sym("sw")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("ch_v")], 7], 0],
                    [sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [
                            sym("and"),
                            [
                                sym("or"),
                                [sym("val->i64"), sym("doff_v")],
                                [
                                    sym("or"),
                                    [sym("val->i64"), sym("__p1__")],
                                    [sym("or"), [sym("val->i64"), sym("__p2__")], [sym("val->i64"), sym("cnt_v")]]
                                ]
                            ],
                            7
                        ],
                        0
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("let*"),
                    [
                        [sym("doff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("doff_v")], 3]],
                        sym("__b1__"),
                        sym("__b2__"),
                        [sym("ch"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("ch_v")], 3]],
                        [sym("cnt"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3]],
                        [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], 3]],
                        [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("ch"), 2],
                            [sym(">"), sym("ch"), 4],
                            [sym("<"), sym("cnt"), 0],
                            [sym("<"), sym("__str__"), sym("cnt")],
                            [sym("u>"), sym("doff"), sym("dlen")],
                            [sym("u>"), sym("soff"), sym("slen")],
                            [sym("u>"), sym("cnt"), [sym("udiv"), sym("__pack_rem__"), sym("ch")]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("cnt"), 0],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u>"), sym("cnt"), sym("__planar_rem__")],
                                [
                                    sym("u>"),
                                    [sym("-"), sym("ch"), 1],
                                    [sym("udiv"), [sym("-"), sym("__planar_rem__"), sym("cnt")], sym("__str__")]
                                ]
                            ],
                            [sym("tailcall"), "rt_prim_oob_val"]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
                    [
                        sym("if"),
                        [sym("=="), sym("sb"), 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("*"), sym("ch"), sym("cnt")], 6]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("dspan"), sym("i64"), sym("__dspan__")],
                            [sym("sspan"), sym("i64"), sym("__sspan__")],
                            [
                                sym("ov"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), sym("dw"), sym("sw")],
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("doff"), sym("soff")],
                                            [sym("u<"), [sym("-"), sym("soff"), sym("doff")], sym("dspan")],
                                            [sym("u<"), [sym("-"), sym("doff"), sym("soff")], sym("sspan")]
                                        ]
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            [
                                sym("in_p"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("affine"), 0],
                                        [sym("!="), sym("sb"), 2],
                                        [sym("=="), sym("ov"), 0],
                                        [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), sym("dw"), 5]], 1]
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            [
                                sym("out"),
                                sym("val"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("in_p"), 0],
                                    sym("dst"),
                                    [sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                                ]
                            ],
                            [sym("dp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("out")], 11], sym("doff")]],
                            [sym("sp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("src")], 11], sym("soff")]],
                            [sym("done"), sym("i64"), 0]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("wasm32"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym(">="), sym("cnt"), 16],
                                        [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                                    ],
                                    [sym("progn"), [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -16]], sym("__hw__")]
                                ]
                            ],
                            [sym("windows"), [sym("progn")]],
                            [
                                sym("aarch64"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym(">="), sym("cnt"), 16],
                                        [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                                    ],
                                    [sym("progn"), [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -16]], sym("__hw__")]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym(">="), sym("cnt"), 16],
                                        [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 12], 0]
                                    ],
                                    [sym("progn"), [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -16]], sym("__hw__")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("done"), sym("cnt")], sym("__sw__")],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ]
    ], [
        3,
        [
            sym("__name__"),
            sym("__params__"),
            sym("__n__"),
            sym("__v__"),
            sym("__c0__"),
            sym("__c1__"),
            sym("__c2__"),
            sym("__body__")
        ],
        [
            sym("routine"),
            sym("__name__"),
            sym("__params__"),
            sym("->"),
            [sym("i64")],
            [
                sym("if"),
                [sym("=="), sym("sb"), 2],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), [sym("+"), sym("__n__"), 1], 6]]]
            ],
            [
                sym("let"),
                [
                    [sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("toff")], sym("__c0__")]],
                    [sym("tot"), sym("i64"), 0],
                    [sym("__v__"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("prev"), 0], [sym("u>"), sym("prev"), sym("min_t")]],
                    [sym("ret"), -1]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("__v__"), sym("__n__")],
                    [
                        sym("let"),
                        [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("toff")], sym("__c1__")]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("<"), sym("nxt"), sym("prev")],
                                [sym("u>"), sym("nxt"), sym("min_t")],
                                [sym("u>"), [sym("-"), sym("nxt"), sym("prev")], 65536]
                            ],
                            [sym("ret"), -1]
                        ],
                        [
                            sym("let"),
                            [[sym("nt"), sym("i64"), [sym("-"), sym("nxt"), sym("prev")]]],
                            [
                                sym("if"),
                                [sym("u>"), [sym("-"), 4611686018427387903, sym("tot")], sym("nt")],
                                [sym("set!"), sym("tot"), [sym("+"), sym("tot"), sym("nt")]],
                                [sym("set!"), sym("tot"), 4611686018427387903]
                            ]
                        ],
                        [sym("set!"), sym("prev"), sym("nxt")]
                    ],
                    [sym("set!"), sym("__v__"), [sym("+"), sym("__v__"), 1]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sb"), 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("tot"), 6]]]
                ],
                [sym("set!"), sym("__v__"), 0],
                [
                    sym("while"),
                    [sym("<"), sym("__v__"), sym("__n__")],
                    [
                        sym("let"),
                        [
                            [True, sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("toff")], sym("__c2__")]],
                            [sym("t1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("toff")], sym("__c1__")]],
                            [sym("saw"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), True, sym("t1")],
                            sym("__body__"),
                            [sym("set!"), True, [sym("+"), True, 1]]
                        ]
                    ],
                    [sym("set!"), sym("__v__"), [sym("+"), sym("__v__"), 1]]
                ],
                [sym("ret"), sym("tot")]
            ]
        ]
    ], [
        4,
        [sym("__name__"), sym("__aff__")],
        [
            sym("routine"),
            sym("__name__"),
            [
                [sym("op"), sym("val")],
                [sym("dst"), sym("val")],
                [sym("doff"), sym("val")],
                [sym("a"), sym("val")],
                [sym("aoff"), sym("val")],
                [sym("b"), sym("val")],
                [sym("boff"), sym("val")],
                [sym("cnt"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("tailcall"),
                "rt_w1f_u8_byte_op",
                sym("op"),
                sym("dst"),
                sym("doff"),
                sym("a"),
                sym("aoff"),
                sym("b"),
                sym("boff"),
                sym("cnt"),
                sym("__aff__")
            ]
        ]
    ], [
        5,
        [sym("__name__"), sym("__p1__"), sym("__fn__"), sym("__aff__")],
        [
            sym("routine"),
            sym("__name__"),
            [
                [sym("dst"), sym("val")],
                [sym("doff"), sym("val")],
                [sym("src"), sym("val")],
                [sym("soff"), sym("val")],
                [sym("__p1__"), sym("val")],
                [sym("cnt"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("tailcall"),
                sym("__fn__"),
                sym("dst"),
                sym("doff"),
                sym("src"),
                sym("soff"),
                sym("__p1__"),
                sym("cnt"),
                sym("__aff__")
            ]
        ]
    ], [
        6,
        [sym("__name__"), sym("__p1__"), sym("__p2__"), sym("__p3__"), sym("__fn__"), sym("__aff__")],
        [
            sym("routine"),
            sym("__name__"),
            [
                [sym("dst"), sym("val")],
                [sym("doff"), sym("val")],
                [sym("__p1__"), sym("val")],
                [sym("__p2__"), sym("val")],
                [sym("__p3__"), sym("val")],
                [sym("ch"), sym("val")],
                [sym("cnt"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("tailcall"),
                sym("__fn__"),
                sym("dst"),
                sym("doff"),
                sym("__p1__"),
                sym("__p2__"),
                sym("__p3__"),
                sym("ch"),
                sym("cnt"),
                sym("__aff__")
            ]
        ]
    ], [
        7,
        [sym("__name__"), sym("__aff__")],
        [
            sym("routine"),
            sym("__name__"),
            [
                [sym("dst"), sym("val")],
                [sym("doff"), sym("val")],
                [sym("s0"), sym("val")],
                [sym("s1"), sym("val")],
                [sym("s2"), sym("val")],
                [sym("s3"), sym("val")],
                [sym("offs"), sym("val")],
                [sym("spec"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("tailcall"),
                "rt_w1f_u8_macc",
                sym("dst"),
                sym("doff"),
                sym("s0"),
                sym("s1"),
                sym("s2"),
                sym("s3"),
                sym("offs"),
                sym("spec"),
                sym("__aff__")
            ]
        ]
    ], [
        8,
        [sym("__name__"), sym("__p1__"), sym("__p2__"), sym("__p3__"), sym("__fn__"), sym("__aff__")],
        [
            sym("routine"),
            sym("__name__"),
            [
                [sym("__p1__"), sym("val")],
                [sym("doff"), sym("val")],
                [sym("__p2__"), sym("val")],
                [sym("__p3__"), sym("val")],
                [sym("tidx"), sym("val")],
                [sym("tw"), sym("val")],
                [sym("toff"), sym("val")],
                [sym("params"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("tailcall"),
                sym("__fn__"),
                sym("__p1__"),
                sym("doff"),
                sym("__p2__"),
                sym("__p3__"),
                sym("tidx"),
                sym("tw"),
                sym("toff"),
                sym("params"),
                sym("__aff__")
            ]
        ]
    ], [
        9,
        [sym("__name__"), sym("__body__")],
        [
            sym("routine"),
            sym("__name__"),
            [
                [sym("dst"), sym("val")],
                [sym("doff_v"), sym("val")],
                [sym("src"), sym("val")],
                [sym("soff_v"), sym("val")],
                [sym("cnt_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("dw"), sym("i64"), [sym("val->i64"), sym("dst")]],
                    [sym("sw"), sym("i64"), [sym("val->i64"), sym("src")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("dw"), 7], 5],
                    [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], -5], 248], 248],
                    [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("sw"), 7], 5],
                    [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], -5], 248], 248],
                    [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [
                            sym("and"),
                            [
                                sym("or"),
                                [sym("val->i64"), sym("doff_v")],
                                [sym("or"), [sym("val->i64"), sym("soff_v")], [sym("val->i64"), sym("cnt_v")]]
                            ],
                            7
                        ],
                        0
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                sym("__body__")
            ]
        ]
    ], [
        10,
        [sym("__name__"), sym("__body__")],
        [
            sym("routine"),
            sym("__name__"),
            [
                [sym("flt_v"), sym("val")],
                [sym("bpp_v"), sym("val")],
                [sym("dst"), sym("val")],
                [sym("doff_v"), sym("val")],
                [sym("raw"), sym("val")],
                [sym("roff_v"), sym("val")],
                [sym("prev"), sym("val")],
                [sym("poff_v"), sym("val")],
                [sym("rb_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("and"), [sym("or"), [sym("val->i64"), sym("flt_v")], [sym("val->i64"), sym("bpp_v")]], 7],
                    0
                ],
                [sym("tailcall"), "rt_w1d_err_not_num_val"]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [
                        sym("and"),
                        [
                            sym("or"),
                            [sym("val->i64"), sym("doff_v")],
                            [
                                sym("or"),
                                [sym("val->i64"), sym("roff_v")],
                                [sym("or"), [sym("val->i64"), sym("poff_v")], [sym("val->i64"), sym("rb_v")]]
                            ]
                        ],
                        7
                    ],
                    0
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("let-mv"),
                [[sym("dbase"), sym("i64")], [sym("dlen"), sym("i64")]],
                [sym("call"), "rt_mut_bytes_resolve", sym("dst")],
                [
                    sym("let-mv"),
                    [[sym("rbase"), sym("i64")], [sym("rlen"), sym("i64")]],
                    [sym("call"), "rt_mut_bytes_src_resolve", sym("raw")],
                    [
                        sym("let-mv"),
                        [[sym("pbase"), sym("i64")], [sym("plen"), sym("i64")]],
                        [sym("call"), "rt_mut_bytes_src_resolve", sym("prev")],
                        sym("__body__")
                    ]
                ]
            ]
        ]
    ], [
        11,
        [sym("__name__"), sym("__mode__")],
        [
            sym("routine"),
            sym("__name__"),
            [[sym("fd_v"), sym("val")], [sym("off_v"), sym("val")], [sym("len_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w1f_fallocate", sym("fd_v"), sym("off_v"), sym("len_v"), sym("__mode__")]
        ]
    ], [
        12,
        [sym("__name__"), sym("__len__"), sym("__tg__")],
        [
            sym("routine"),
            sym("__name__"),
            [[sym("dst"), sym("val")], [sym("dlen"), sym("i64")], [sym("sb"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("__len__"), 23], -8]]],
                [
                    sym("if"),
                    [sym("=="), sym("sb"), 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("shr"), sym("total"), 6]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("call"), "rt_alloc", sym("total")]],
                        [sym("dsrc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dst")], 5]]
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("obj"), 8]],
                        [sym("i64->ptr"), [sym("+"), sym("dsrc"), 8]],
                        [sym("-"), sym("total"), 8]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("obj")],
                        0,
                        [sym("or"), [sym("shl"), sym("total"), 8], sym("__tg__")]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("obj"), 5]]]
                ]
            ]
        ]
    ], [
        20,
        [sym("__n__")],
        [
            [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), sym("__n__")]]]
            ],
            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]]
        ]
    ], [
        21,
        [sym("__n__")],
        [
            [
                sym("store"),
                sym("i8"),
                sym("dptr"),
                sym("__n__"),
                [
                    sym("load"),
                    sym("i8"),
                    sym("lptr"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sptr"), sym("__n__")]]
                ]
            ]
        ]
    ], [
        22,
        [sym("__v__")],
        [
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), sym("__v__"), 7], 5],
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("__v__")], -5], 248], 248]
                ],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("__v__")]
            ]
        ]
    ], [
        23,
        [sym("__v__"), sym("__tg__")],
        [
            [sym("!="), [sym("and"), sym("__v__"), 7], 5],
            [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("__v__")], -5], 248],
                sym("__tg__")
            ]
        ]
    ], [
        24,
        [sym("__v__"), sym("__sp__"), sym("__n__")],
        [
            [
                sym("__v__"),
                [sym("vec"), sym("i32"), 4],
                [sym("vload"), [sym("vec"), sym("i32"), 4], sym("__sp__"), sym("__n__")]
            ]
        ]
    ], [
        25,
        [sym("__dp__"), sym("__n__"), sym("__v__")],
        [[sym("vstore"), [sym("vec"), sym("i32"), 4], sym("__dp__"), sym("__n__"), sym("__v__")]]
    ]]

# Static quoted AIR routine/sub-form template table part 2.
# local
def xa_air_rt_w1f_tmpls_2():
    return [
        [
            26,
            [sym("__v__"), sym("__sp__"), sym("__n__")],
            [
                [
                    sym("__v__"),
                    [sym("vec"), sym("i32"), 8],
                    [sym("vload"), [sym("vec"), sym("i32"), 8], sym("__sp__"), sym("__n__")]
                ]
            ]
        ],
        [
            27,
            [sym("__dp__"), sym("__n__"), sym("__v__")],
            [[sym("vstore"), [sym("vec"), sym("i32"), 8], sym("__dp__"), sym("__n__"), sym("__v__")]]
        ],
        [
            28,
            [sym("__w__"), sym("__n__")],
            [[sym("vstore"), [sym("vec"), sym("i64"), sym("__w__")], sym("dp"), sym("__n__"), sym("v")]]
        ],
        [
            29,
            [sym("__dp__"), sym("__sp__"), sym("__n__"), sym("__dend__"), sym("__send__")],
            [
                sym("let*"),
                [
                    [sym("adv"), sym("i64"), [sym("-"), 32, [sym("and"), sym("d"), 31]]],
                    [sym("__dp__"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("d"), sym("adv")]]],
                    [sym("__sp__"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("s"), sym("adv")]]],
                    [sym("rem"), sym("i64"), [sym("-"), sym("__n__"), sym("adv")]]
                ],
                [
                    sym("vstore"),
                    [sym("vec"), sym("i32"), 8],
                    [sym("i64->ptr"), sym("d")],
                    0,
                    [sym("vload"), [sym("vec"), sym("i32"), 8], [sym("i64->ptr"), sym("s")], 0]
                ],
                [
                    sym("while"),
                    [sym("u>="), sym("rem"), 256],
                    [
                        sym("let"),
                        [
                            [
                                sym("$x1"),
                                26,
                                [
                                    [sym("v0"), sym("__sp__"), 0],
                                    [sym("v1"), sym("__sp__"), 32],
                                    [sym("v2"), sym("__sp__"), 64],
                                    [sym("v3"), sym("__sp__"), 96]
                                ]
                            ]
                        ],
                        [
                            sym("$x1"),
                            27,
                            [
                                [sym("__dp__"), 0, sym("v0")],
                                [sym("__dp__"), 32, sym("v1")],
                                [sym("__dp__"), 64, sym("v2")],
                                [sym("__dp__"), 96, sym("v3")]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("$x1"),
                                26,
                                [
                                    [sym("v4"), sym("__sp__"), 128],
                                    [sym("v5"), sym("__sp__"), 160],
                                    [sym("v6"), sym("__sp__"), 192],
                                    [sym("v7"), sym("__sp__"), 224]
                                ]
                            ]
                        ],
                        [
                            sym("$x1"),
                            27,
                            [
                                [sym("__dp__"), 128, sym("v4")],
                                [sym("__dp__"), 160, sym("v5")],
                                [sym("__dp__"), 192, sym("v6")],
                                [sym("__dp__"), 224, sym("v7")]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("__dp__"), [sym("ptr+"), sym("__dp__"), 256]],
                    [sym("set!"), sym("__sp__"), [sym("ptr+"), sym("__sp__"), 256]],
                    [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 256]]
                ],
                [
                    sym("while"),
                    [sym("u>="), sym("rem"), 32],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i32"), 8],
                        sym("__dp__"),
                        0,
                        [sym("vload"), [sym("vec"), sym("i32"), 8], sym("__sp__"), 0]
                    ],
                    [sym("set!"), sym("__dp__"), [sym("ptr+"), sym("__dp__"), 32]],
                    [sym("set!"), sym("__sp__"), [sym("ptr+"), sym("__sp__"), 32]],
                    [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 32]]
                ],
                [
                    sym("vstore"),
                    [sym("vec"), sym("i32"), 8],
                    sym("__dend__"),
                    0,
                    [sym("vload"), [sym("vec"), sym("i32"), 8], sym("__send__"), 0]
                ]
            ]
        ],
        [
            30,
            [sym("__dp__"), sym("__sp__"), sym("__n__"), sym("__dend__"), sym("__send__")],
            [
                sym("let"),
                [
                    [sym("__dp__"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                    [sym("__sp__"), sym("ptr"), [sym("i64->ptr"), sym("s")]],
                    [sym("rem"), sym("i64"), sym("__n__")]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("rem"), 64],
                    [
                        sym("let"),
                        [
                            [
                                sym("v0"),
                                [sym("vec"), sym("i32"), 8],
                                [sym("vload"), [sym("vec"), sym("i32"), 8], sym("__sp__"), 0]
                            ],
                            [
                                sym("v1"),
                                [sym("vec"), sym("i32"), 8],
                                [sym("vload"), [sym("vec"), sym("i32"), 8], sym("__sp__"), 32]
                            ]
                        ],
                        [sym("vstore"), [sym("vec"), sym("i32"), 8], sym("__dp__"), 0, sym("v0")],
                        [sym("vstore"), [sym("vec"), sym("i32"), 8], sym("__dp__"), 32, sym("v1")],
                        [sym("set!"), sym("__dp__"), [sym("ptr+"), sym("__dp__"), 64]],
                        [sym("set!"), sym("__sp__"), [sym("ptr+"), sym("__sp__"), 64]],
                        [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 64]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("rem"), 32],
                    [
                        sym("progn"),
                        [
                            sym("vstore"),
                            [sym("vec"), sym("i32"), 8],
                            sym("__dp__"),
                            0,
                            [sym("vload"), [sym("vec"), sym("i32"), 8], sym("__sp__"), 0]
                        ],
                        [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 32]]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("rem"), 0],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i32"), 8],
                        sym("__dend__"),
                        0,
                        [sym("vload"), [sym("vec"), sym("i32"), 8], sym("__send__"), 0]
                    ]
                ]
            ]
        ],
        [
            31,
            [sym("__v__"), sym("__a__"), sym("__n__")],
            [
                [
                    sym("__v__"),
                    sym("i64"),
                    [
                        sym("zext"),
                        sym("i64"),
                        [
                            sym("load"),
                            sym("i32"),
                            [sym("i64->ptr"), [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), sym("__a__"), 255], 2]]],
                            sym("__n__")
                        ]
                    ]
                ]
            ]
        ],
        [
            32,
            [sym("__v__"), sym("__a__"), sym("__b__"), sym("__c0__")],
            [
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("__v__"), sym("__a__")], 0],
                    [sym("set!"), sym("__b__"), [sym("or"), sym("__b__"), sym("__c0__")]]
                ]
            ]
        ],
        [
            33,
            [sym("__v__")],
            [
                sym("impl"),
                [sym("wasm32"), [sym("progn")]],
                [sym("windows"), [sym("progn")]],
                [
                    sym("aarch64"),
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                        [sym("set!"), sym("__v__"), 1]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                        [sym("set!"), sym("__v__"), 1]
                    ]
                ]
            ]
        ],
        [
            34,
            [sym("__c0__"), sym("__a__"), sym("__b__")],
            [
                sym("impl"),
                [sym("wasm32"), [sym("progn")]],
                [sym("windows"), [sym("progn")]],
                [
                    sym("aarch64"),
                    [
                        sym("let*"),
                        [
                            [sym("fbm"), sym("i64"), sym("__c0__")],
                            [
                                sym("hd"),
                                sym("i64"),
                                [sym("call"), "rt_r5_color_hw", sym("fbm"), sym("dp_r"), sym("yp_r"), sym("__a__"), sym("__b__")]
                            ]
                        ],
                        [sym("if"), [sym(">"), sym("hd"), 0], [sym("set!"), sym("done"), sym("hd")]]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let*"),
                        [
                            [sym("fbm"), sym("i64"), sym("__c0__")],
                            [
                                sym("hd"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_r5_png_unfilter_hw",
                                    sym("fbm"),
                                    sym("dp_r"),
                                    sym("yp_r"),
                                    sym("__a__"),
                                    sym("__b__")
                                ]
                            ]
                        ],
                        [sym("if"), [sym(">"), sym("hd"), 0], [sym("set!"), sym("done"), sym("hd")]]
                    ]
                ]
            ]
        ],
        [
            35,
            [sym("__a__"), sym("__b__"), sym("__c0__")],
            [
                sym("while"),
                [sym("<"), sym("done"), sym("__a__")],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), sym("__b__")]],
                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                    [sym("if"), [sym("<"), sym("rc"), 0], sym("__c0__")],
                    [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                    [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
                ]
            ]
        ],
        [
            36,
            [sym("__v__"), sym("__p1__"), sym("__n__")],
            [
                [
                    sym("__v__"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("__p1__")], sym("__n__")]
                ]
            ]
        ],
        [
            37,
            [sym("__v__"), sym("__a__")],
            [[sym("__v__"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("__a__")], 3]]]
        ],
        [
            38,
            [sym("__p1__"), sym("__n__"), sym("__v__")],
            [[sym("store"), sym("i64"), [sym("i64->ptr"), sym("__p1__")], sym("__n__"), sym("__v__")]]
        ],
        [
            39,
            [sym("__n__"), sym("__s__")],
            [
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("ptrs")],
                    sym("__n__"),
                    [
                        sym("+"),
                        [sym("+"), [sym("val->i64"), sym("__s__")], 11],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("o2")], sym("__n__")]
                    ]
                ]
            ]
        ],
        [
            40,
            [sym("__v__"), sym("__s__")],
            [
                [
                    sym("__v__"),
                    sym("i8"),
                    [
                        sym("if"),
                        [sym("<"), sym("__s__"), 4],
                        [sym("load"), sym("i8"), sym("sptr"), sym("__s__")],
                        [sym("trunc"), sym("i8"), [sym("if"), [sym("=="), sym("__s__"), 4], 0, 255]]
                    ]
                ]
            ]
        ],
        [
            41,
            [sym("__n__"), sym("__ty__")],
            [
                [
                    sym("if"),
                    [sym("u>="), sym("n"), sym("__n__")],
                    [
                        sym("let"),
                        [
                            [sym("w0"), sym("__ty__"), [sym("load"), sym("__ty__"), sym("sp"), 0]],
                            [
                                sym("w1"),
                                sym("__ty__"),
                                [sym("load"), sym("__ty__"), sym("sp"), [sym("-"), sym("n"), sym("__n__")]]
                            ]
                        ],
                        [sym("store"), sym("__ty__"), sym("dp"), 0, sym("w0")],
                        [sym("store"), sym("__ty__"), sym("dp"), [sym("-"), sym("n"), sym("__n__")], sym("w1")],
                        [sym("ret"), sym("dst")]
                    ]
                ]
            ]
        ],
        [
            42,
            [sym("__a__"), sym("__n__")],
            [
                [
                    sym("store"),
                    sym("i16"),
                    [sym("i64->ptr"), sym("dp")],
                    sym("__a__"),
                    [
                        sym("trunc"),
                        sym("i16"),
                        [sym("if"), [sym("!="), [sym("and"), sym("bits"), sym("__n__")], 0], sym("v"), 0]
                    ]
                ]
            ]
        ],
        [44, [sym("__v__"), sym("__a__")], [[sym("__v__"), sym("i64"), [sym("val->i64"), sym("__a__")]]]],
        [
            46,
            [sym("__v__"), sym("__a__")],
            [[sym("__v__"), sym("i64"), [sym("+"), [sym("val->i64"), sym("__a__")], 11]]]
        ],
        [
            47,
            [sym("__body__")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_media_hw_flags"]]],
                    [sym("f"), sym("i64"), [sym("load-acq"), sym("i64"), sym("p"), 0]]
                ],
                [sym("if"), [sym("!="), sym("f"), 0], [sym("ret"), sym("f")]],
                sym("__body__")
            ]
        ]
    ]

# Look up a numeric template id in the static template table.
# local
def xa_air_rt_w1f_find(k, ts):
    if (ts is None):
        raise RuntimeError("xa-air-rt-w1f-find: unknown template")
    elif al_num_eq(head(head(ts)), k):
        return head(ts)
    else:
        return xa_air_rt_w1f_find(k, tail(ts))

# Prepend reversed lists of spliced forms onto `acc` (tail-recursive).
# local
def xa_air_rt_w1f_flat(xss, acc):
    if (xss is None):
        return acc
    else:
        return xa_air_rt_w1f_flat(tail(xss), xa_append_fast(head(xss), acc))

# Expand `$x0` (single-form template) and `$x1` (spliced multi-row template) forms in one tail-recursive pass.
# local
def xa_air_rt_w1f_walk(pending, done, stk, tmpls):
    if (pending is None):
        built = reverse(done)
        if (stk is None):
            return built
        else:
            up = head(stk)
            return xa_air_rt_w1f_walk(head(up), cons(built, tail(up)), tail(stk), tmpls)
    elif pairp(head(pending)):
        el = head(pending)
        if al_eq(head(el), sym("$x0")):
            e = xa_air_rt_w1f_find(nth(1, el), tmpls)
            sub = head(xa_air_rt_sub_rows(nth(2, e), nth(1, e), [tail(tail(el))], None))
            return xa_air_rt_w1f_walk(cons(sub, tail(pending)), done, stk, tmpls)
        elif al_eq(head(el), sym("$x1")):
            e = xa_air_rt_w1f_find(nth(1, el), tmpls)
            subs = xa_air_rt_sub_rows(nth(2, e), nth(1, e), nth(2, el), None)
            return xa_air_rt_w1f_walk(xa_air_rt_w1f_flat(reverse(subs), tail(pending)), done, stk, tmpls)
        else:
            return xa_air_rt_w1f_walk(el, None, cons(cons(tail(pending), done), stk), tmpls)
    else:
        return xa_air_rt_w1f_walk(tail(pending), cons(head(pending), done), stk, tmpls)

# Expand a list of static quoted part lists into verbatim AIR routines in a single pass.
# Items with `->` at index 3 are verbatim `(routine ...)` forms; others are `(routine name tid args...)`.
# local
def xa_air_rt_w1f_expand(parts, items, tmpls, acc):
    if (not (items is None)):
        it = head(items)
        r = (
            it
            if al_eq(nth(3, it), sym("->"))
            else (
                lambda e:
                    head(xa_air_rt_sub_rows(nth(2, e), nth(1, e), [cons(nth(1, it), tail(tail(tail(it))))], None))
            )(xa_air_rt_w1f_find(nth(2, it), tmpls))
        )
        return xa_air_rt_w1f_expand(parts, tail(items), tmpls, cons(xa_air_rt_w1f_walk(r, None, None, tmpls), acc))
    elif (parts is None):
        return reverse(acc)
    else:
        return xa_air_rt_w1f_expand(tail(parts), head(parts), tmpls, acc)

# Wave 1 fd/media/u8-vec AIR routine bundle part 1.
# local
def xa_air_rt_w1f_part_01():
    return [
        [
            sym("routine"),
            "rt_w1f_flags",
            [[sym("af"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [[sym("mode"), sym("i64"), [sym("and"), sym("af"), 3]], [sym("kf"), sym("i64"), sym("mode")]],
                [
                    sym("$x1"),
                    32,
                    [
                        [sym("af"), 4, sym("kf"), 64],
                        [sym("af"), 8, sym("kf"), 128],
                        [sym("af"), 16, sym("kf"), 512],
                        [sym("af"), 32, sym("kf"), 1024],
                        [sym("af"), 64, sym("kf"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 131072, 32768]],
                        [sym("af"), 128, sym("kf"), 2048],
                        [sym("af"), 384, sym("kf"), 256]
                    ]
                ],
                [sym("ret"), [sym("or"), sym("kf"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 524288, 524288]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_open",
            [[sym("path"), sym("val")], [sym("flags"), sym("val")], [sym("mode"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("path")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("flags")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("mode")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("$x1"), 37, [[sym("af"), sym("flags")], [sym("am"), sym("mode")]]],
                    [sym("kf"), sym("i64"), [sym("call"), "rt_w1f_flags", sym("af")]],
                    [sym("cpath"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16]],
                    [sym("rc"), sym("i64"), -4]
                ],
                [
                    sym("while"),
                    [sym("=="), sym("rc"), -4],
                    [sym("set!"), sym("rc"), [sym("sys"), sym("openat"), -100, sym("cpath"), sym("kf"), sym("am")]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("rc"), 0], [sym("!="), [sym("and"), sym("af"), 256], 0]],
                    [
                        sym("let*"),
                        [
                            [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                            [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("rc"), sym("st")]],
                            [
                                sym("fmode"),
                                sym("i64"),
                                [sym("if"), [sym("<"), sym("src"), 0], 0, [sym("load"), sym("i64"), sym("st"), 0]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("src"), 0], [sym("!="), [sym("and"), sym("fmode"), 61440], 32768]],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("rc")], [sym("set!"), sym("rc"), -22]]
                        ]
                    ]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_close",
            [[sym("fd_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [[sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]]],
                [
                    sym("if"),
                    [sym("u>"), sym("fd"), 2147483647],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
                ],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), [sym("sys"), sym("close"), sym("fd")]]],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_size",
            [[sym("fd_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [[sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]]],
                [
                    sym("if"),
                    [sym("u>"), sym("fd"), 2147483647],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                        [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]]
                    ],
                    [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]],
                    [
                        sym("let"),
                        [[sym("fsize"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">="), sym("fsize"), -1152921504606846976],
                                [sym("<="), sym("fsize"), 1152921504606846975]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("fsize"), 3]]],
                            [sym("tailcall"), "rt_i64_to_val", sym("fsize")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_pread",
            [[sym("fd_v"), sym("val")], [sym("len_v"), sym("val")], [sym("off_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x1"),
                        37,
                        [[sym("fd"), sym("fd_v")], [sym("rlen"), sym("len_v")], [sym("off"), sym("off_v")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("off"), 0], [sym("u>"), sym("fd"), 2147483647]],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("rlen"), 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [sym("if"), [sym("=="), sym("rlen"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("if"),
                    [sym("u>"), sym("rlen"), 67108864],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("rlen")]],
                        [sym("buf"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                        [sym("done"), sym("i64"), 0]
                    ],
                    [
                        sym("$x0"),
                        35,
                        sym("rlen"),
                        [
                            sym("sys"),
                            sym("pread64"),
                            sym("fd"),
                            [sym("+"), sym("buf"), sym("done")],
                            [sym("-"), sym("rlen"), sym("done")],
                            [sym("+"), sym("off"), sym("done")]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("done"), sym("rlen")],
                        [
                            sym("if"),
                            [sym("=="), sym("done"), 0],
                            [sym("ret"), [sym("data"), "rt_d_empty"]],
                            [
                                sym("let"),
                                [[sym("shrunk"), sym("val"), [sym("call"), "rt_str_alloc", sym("done")]]],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("shrunk")], 2], 16]],
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                                    sym("done")
                                ],
                                [sym("ret"), sym("shrunk")]
                            ]
                        ]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_pwrite",
            [[sym("fd_v"), sym("val")], [sym("data_v"), sym("val")], [sym("off_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("data_v")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("$x1"), 37, [[sym("fd"), sym("fd_v")], [sym("off"), sym("off_v")]]],
                    [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data_v")], 2]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8]],
                    [sym("buf"), sym("i64"), [sym("+"), sym("co"), 16]],
                    [sym("done"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("fd"), 2147483647],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
                ],
                [sym("if"), [sym("<"), sym("off"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]],
                [
                    sym("$x0"),
                    35,
                    sym("slen"),
                    [
                        sym("sys"),
                        sym("pwrite64"),
                        sym("fd"),
                        [sym("+"), sym("buf"), sym("done")],
                        [sym("-"), sym("slen"), sym("done")],
                        [sym("+"), sym("off"), sym("done")]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("done"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_write_append",
            [[sym("fd_v"), sym("val")], [sym("data_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("data_v")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                    [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data_v")], 2]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8]],
                    [sym("buf"), sym("i64"), [sym("+"), sym("co"), 16]],
                    [sym("done"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("fd"), 2147483647],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
                ],
                [
                    sym("$x0"),
                    35,
                    sym("slen"),
                    [
                        sym("sys"),
                        sym("write"),
                        sym("fd"),
                        [sym("+"), sym("buf"), sym("done")],
                        [sym("-"), sym("slen"), sym("done")]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("done"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_pread_u8",
            [[sym("fd_v"), sym("val")], [sym("len_v"), sym("val")], [sym("off_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x1"),
                        37,
                        [[sym("fd"), sym("fd_v")], [sym("rlen"), sym("len_v")], [sym("off"), sym("off_v")]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("<"), sym("off"), 0],
                        [sym("<"), sym("rlen"), 0],
                        [sym("u>"), sym("fd"), 2147483647]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("rlen"), 0],
                    [sym("ret"), [sym("call"), "rt_b_u8_vec_make", [sym("fix-word"), 0], [sym("fix-word"), 0]]]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("rlen"), 67108864],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("u8v"),
                            sym("val"),
                            [
                                sym("call"),
                                "rt_b_u8_vec_make",
                                [sym("fix-word"), [sym("shl"), sym("rlen"), 3]],
                                [sym("fix-word"), 0]
                            ]
                        ],
                        [sym("base"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u8v")], 5], 16]],
                        [sym("done"), sym("i64"), 0]
                    ],
                    [
                        sym("$x0"),
                        35,
                        sym("rlen"),
                        [
                            sym("sys"),
                            sym("pread64"),
                            sym("fd"),
                            [sym("+"), sym("base"), sym("done")],
                            [sym("-"), sym("rlen"), sym("done")],
                            [sym("+"), sym("off"), sym("done")]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("obj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("u8v")], 5]],
                            [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16, sym("done")], 7], -8]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                sym("totb"),
                                [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj0")], 0], 8]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                                ],
                                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 248]],
                                [sym("store"), sym("i64"), sym("pp"), 8, sym("done")],
                                [
                                    sym("if"),
                                    [sym(">"), sym("done"), 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8], 0],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), [sym("+"), sym("p"), 16]],
                                            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u8v")], 5], 16]],
                                            sym("done")
                                        ]
                                    ]
                                ],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj0")], 8, sym("done")],
                        [sym("ret"), sym("u8v")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_pwrite_u8",
            [
                [sym("fd_v"), sym("val")],
                [sym("buf_v"), sym("val")],
                [sym("boff_v"), sym("val")],
                [sym("blen_v"), sym("val")],
                [sym("foff_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("let"),
                [[sym("bw"), sym("i64"), [sym("val->i64"), sym("buf_v")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("bw"), 7], 5],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("boff_v")], 7], 0],
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("blen_v")], 7], 0],
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("foff_v")], 7], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("bw"), 5]]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0], 248], 248],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), sym("vp"), 8]],
                            [
                                sym("$x1"),
                                37,
                                [
                                    [sym("fd"), sym("fd_v")],
                                    [sym("boff"), sym("boff_v")],
                                    [sym("blen"), sym("blen_v")],
                                    [sym("foff"), sym("foff_v")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("<"), sym("boff"), 0],
                                [sym("<"), sym("blen"), 0],
                                [sym("u>"), [sym("+"), sym("boff"), sym("blen")], sym("vlen")]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), sym("fd"), 2147483647],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
                        ],
                        [sym("if"), [sym("<"), sym("foff"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]],
                        [
                            sym("let*"),
                            [
                                [sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("bw"), 5], 16, sym("boff")]],
                                [sym("done"), sym("i64"), 0]
                            ],
                            [
                                sym("$x0"),
                                35,
                                sym("blen"),
                                [
                                    sym("sys"),
                                    sym("pwrite64"),
                                    sym("fd"),
                                    [sym("+"), sym("base"), sym("done")],
                                    [sym("-"), sym("blen"), sym("done")],
                                    [sym("+"), sym("foff"), sym("done")]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("done"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_fdatasync",
            [[sym("fd_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                    [sym("rc"), sym("i64"), -4]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("fd"), 2147483647],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
                ],
                [
                    sym("while"),
                    [sym("=="), sym("rc"), -4],
                    [sym("set!"), sym("rc"), [sym("sys"), sym("fdatasync"), sym("fd")]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_ftruncate",
            [[sym("fd_v"), sym("val")], [sym("sz_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("sz_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("$x1"), 37, [[sym("fd"), sym("fd_v")], [sym("sz"), sym("sz_v")]]],
                    [sym("rc"), sym("i64"), -4]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("fd"), 2147483647],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
                ],
                [
                    sym("while"),
                    [sym("=="), sym("rc"), -4],
                    [sym("set!"), sym("rc"), [sym("sys"), sym("ftruncate"), sym("fd"), sym("sz")]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
            ]
        ]
    ]

# Wave 1 fd/media/u8-vec AIR routine bundle part 2.
# local
def xa_air_rt_w1f_part_02():
    return [
        [
            sym("routine"),
            "rt_b_fd_fsync_dir",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("path")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("cpath"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16]],
                    [sym("oflags"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 589824, 540672]],
                    [sym("fd"), sym("i64"), -4]
                ],
                [
                    sym("while"),
                    [sym("=="), sym("fd"), -4],
                    [sym("set!"), sym("fd"), [sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), 0]]
                ],
                [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("fd"), 3]]]],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), -4]],
                    [
                        sym("while"),
                        [sym("=="), sym("rc"), -4],
                        [sym("set!"), sym("rc"), [sym("sys"), sym("fsync"), sym("fd")]]
                    ],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fd_flock",
            [[sym("fd_v"), sym("val")], [sym("op_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("op_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [[sym("$x1"), 37, [[sym("fd"), sym("fd_v")], [sym("op"), sym("op_v")]]]],
                [
                    sym("if"),
                    [sym("u>"), sym("fd"), 2147483647],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 0], [sym("!="), [sym("and"), sym("op"), -16], 0]],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
                ],
                [
                    sym("let*"),
                    [[sym("kop"), sym("i64"), 0]],
                    [
                        sym("$x1"),
                        32,
                        [
                            [sym("op"), 1, sym("kop"), 1],
                            [sym("op"), 2, sym("kop"), 2],
                            [sym("op"), 4, sym("kop"), 4],
                            [sym("op"), 8, sym("kop"), 8]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), -4]],
                        [
                            sym("while"),
                            [sym("=="), sym("rc"), -4],
                            [sym("set!"), sym("rc"), [sym("sys"), sym("flock"), sym("fd"), sym("kop")]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1f_fallocate",
            [
                [sym("fd_v"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("len_v"), sym("val")],
                [sym("mode"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("$x1"), 37, [[sym("fd"), sym("fd_v")], [sym("off"), sym("off_v")], [sym("n"), sym("len_v")]]],
                    [sym("rc"), sym("i64"), -4]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("fd"), 2147483647],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("off"), 0], [sym("<="), sym("n"), 0]],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
                ],
                [
                    sym("while"),
                    [sym("=="), sym("rc"), -4],
                    [
                        sym("set!"),
                        sym("rc"),
                        [sym("sys"), sym("fallocate"), sym("fd"), sym("mode"), sym("off"), sym("n")]
                    ]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
            ]
        ],
        [sym("routine"), "rt_b_fd_fallocate", 11, 0],
        [sym("routine"), "rt_b_fd_fallocate_keep_size", 11, 1],
        [
            sym("routine"),
            "rt_crc32c_sw",
            [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let*"),
                [
                    [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295], 4294967295]],
                    [sym("tab"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1f_crc32c_tab"]]],
                    [sym("pos"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("pos"), 4], sym("len")],
                    [
                        sym("let"),
                        [
                            [
                                sym("x"),
                                sym("i64"),
                                [
                                    sym("xor"),
                                    sym("crc"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("pos")]], 0]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("crc"),
                            [
                                sym("xor"),
                                [
                                    sym("xor"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tab"), 3072]],
                                            [sym("shl"), [sym("and"), sym("x"), 255], 2]
                                        ]
                                    ],
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tab"), 2048]],
                                            [sym("shl"), [sym("and"), [sym("shr"), sym("x"), 8], 255], 2]
                                        ]
                                    ]
                                ],
                                [
                                    sym("xor"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tab"), 1024]],
                                            [sym("shl"), [sym("and"), [sym("shr"), sym("x"), 16], 255], 2]
                                        ]
                                    ],
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), sym("tab")],
                                            [sym("shl"), [sym("and"), [sym("shr"), sym("x"), 24], 255], 2]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4]]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("len")],
                    [
                        sym("let"),
                        [
                            [
                                sym("b"),
                                sym("i64"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("pos")]], 0]
                                ]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("crc"),
                            [
                                sym("xor"),
                                [sym("shr"), sym("crc"), 8],
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i32"),
                                        [sym("i64->ptr"), sym("tab")],
                                        [sym("shl"), [sym("and"), [sym("xor"), sym("crc"), sym("b")], 255], 2]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                    ]
                ],
                [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295], 4294967295]]
            ]
        ],
        [
            sym("routine"),
            "rt_crc32c_raw",
            [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [
                    sym("static"),
                    [
                        sym("let"),
                        [
                            [
                                sym("f"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sse42"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("f"), 3], 0],
                            [sym("set!"), sym("f"), [sym("call"), "rt_crc32c_hw", 0, 0, -1]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("f"), 1], 0],
                            [sym("tailcall"), "rt_crc32c_hw", [sym("and"), sym("seed"), 4294967295], sym("base"), sym("len")]
                        ],
                        [sym("tailcall"), "rt_crc32c_sw", sym("seed"), sym("base"), sym("len")]
                    ]
                ],
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [
                                sym("f"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sse42"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("f"), 3], 0],
                            [sym("set!"), sym("f"), [sym("call"), "rt_crc32c_hw", 0, 0, -1]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("f"), 1], 0],
                            [sym("tailcall"), "rt_crc32c_hw", [sym("and"), sym("seed"), 4294967295], sym("base"), sym("len")]
                        ],
                        [sym("tailcall"), "rt_crc32c_sw", sym("seed"), sym("base"), sym("len")]
                    ]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("let*"),
                        [
                            [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sse42"]]],
                            [sym("f"), sym("i64"), [sym("load-acq"), sym("i64"), sym("p"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("f"), 3], 0],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("p_ov"),
                                        sym("i64"),
                                        [
                                            sym("call-ext-raw"),
                                            "getenv",
                                            0,
                                            [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1f_a64_crc32"]], 14]
                                        ]
                                    ],
                                    [
                                        sym("dis"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("p_ov"), 0],
                                                [
                                                    sym("=="),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_ov")], 0]],
                                                    48
                                                ],
                                                [
                                                    sym("=="),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_ov")], 1]],
                                                    0
                                                ]
                                            ],
                                            1,
                                            0
                                        ]
                                    ],
                                    [
                                        sym("hw"),
                                        sym("i64"),
                                        [sym("if"), [sym("=="), sym("dis"), 0], [sym("call-ext-raw"), "getauxval", 0, 16], 0]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("f"),
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("=="), sym("dis"), 0], [sym("!="), [sym("and"), sym("hw"), 128], 0]],
                                        1,
                                        2
                                    ]
                                ],
                                [sym("store-rel"), sym("i64"), sym("p"), 0, sym("f")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("f"), 1], 0],
                            [sym("tailcall"), "rt_crc32c_hw", [sym("and"), sym("seed"), 4294967295], sym("base"), sym("len")]
                        ],
                        [sym("tailcall"), "rt_crc32c_sw", sym("seed"), sym("base"), sym("len")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [
                                sym("f"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sse42"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("f"), 3], 0],
                            [sym("set!"), sym("f"), [sym("call"), "rt_crc32c_hw", 0, 0, -1]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("f"), 1], 0],
                            [sym("tailcall"), "rt_crc32c_hw", [sym("and"), sym("seed"), 4294967295], sym("base"), sym("len")]
                        ],
                        [sym("tailcall"), "rt_crc32c_sw", sym("seed"), sym("base"), sym("len")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_crc32c_u8_vec",
            [
                [sym("seed_v"), sym("val")],
                [sym("buf_v"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("len_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("bw"), sym("i64"), [sym("val->i64"), sym("buf_v")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("bw"), 7], 5],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("seed_v")], 7], 0],
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0],
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0]
                    ],
                    [sym("tailcall"), "rt_err_not_num_val"]
                ],
                [
                    sym("let"),
                    [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("bw"), 5]]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0], 248], 248],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), sym("vp"), 8]],
                            [
                                sym("$x1"),
                                37,
                                [[sym("seed"), sym("seed_v")], [sym("off"), sym("off_v")], [sym("blen"), sym("len_v")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("<"), sym("off"), 0],
                                [sym("<"), sym("blen"), 0],
                                [sym("u>"), [sym("+"), sym("off"), sym("blen")], sym("vlen")]
                            ],
                            [sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        [
                            sym("let"),
                            [[sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("bw"), 5], 16, sym("off")]]],
                            [
                                sym("if"),
                                [sym("=="), sym("blen"), 0],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295], 3]]]
                            ],
                            [
                                sym("let"),
                                [[sym("crc"), sym("i64"), [sym("call"), "rt_crc32c_raw", sym("seed"), sym("base"), sym("blen")]]],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("crc"), 3]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_crc32c_str",
            [
                [sym("seed_v"), sym("val")],
                [sym("s_v"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("len_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sw"), sym("i64"), [sym("val->i64"), sym("s_v")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("sw"), 7], 2], [sym("tailcall"), "rt_err_not_str_val"]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("seed_v")], 7], 0],
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0],
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0]
                    ],
                    [sym("tailcall"), "rt_err_not_num_val"]
                ],
                [
                    sym("let*"),
                    [
                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("sw"), 2]]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8]],
                        [
                            sym("$x1"),
                            37,
                            [[sym("seed"), sym("seed_v")], [sym("off"), sym("off_v")], [sym("blen"), sym("len_v")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("off"), 0],
                            [sym("<"), sym("blen"), 0],
                            [sym("u>"), [sym("+"), sym("off"), sym("blen")], sym("slen")]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("let"),
                        [[sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("sw"), 2], 16, sym("off")]]],
                        [
                            sym("if"),
                            [sym("=="), sym("blen"), 0],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295], 3]]]
                        ],
                        [
                            sym("let"),
                            [[sym("crc"), sym("i64"), [sym("call"), "rt_crc32c_raw", sym("seed"), sym("base"), sym("blen")]]],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("crc"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_media_hw_probe",
            [[sym("envp"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [
                sym("attrs"),
                sym("noguard"),
                sym("no-tc"),
                sym("noinline"),
                sym("x64-hw-leaf"),
                sym("a64-media-hw")
            ],
            [sym("ret"), 1]
        ],
        [
            sym("routine"),
            "rt_crc32_ieee_hw",
            [
                [sym("seed"), sym("i64")],
                [sym("base"), sym("i64")],
                [sym("len"), sym("i64")],
                [sym("mode"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [
                sym("attrs"),
                sym("noguard"),
                sym("no-tc"),
                sym("noinline"),
                sym("x64-hw-leaf"),
                sym("a64-media-hw")
            ],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_adler32_hw",
            [
                [sym("state"), sym("i64")],
                [sym("base"), sym("i64")],
                [sym("len"), sym("i64")],
                [sym("mode"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
            [sym("ret"), 0]
        ]
    ]

# Wave 1 fd/media/u8-vec AIR routine bundle part 3.
# local
def xa_air_rt_w1f_part_03():
    return [[sym("routine"), "rt_w1f_media_hw_flags", None, sym("->"), [sym("i64")], [sym("attrs"), sym("noguard"), sym("no-tc")], [
        sym("impl"),
        [sym("wasm32"), [sym("ret"), [sym("call"), "rt_media_hw_probe", 0]]],
        [sym("windows"), [sym("ret"), 1]],
        [sym("freestanding"), [sym("ret"), 1]],
        [
            sym("apple"),
            [
                sym("$x0"),
                47,
                [
                    sym("let*"),
                    [
                        [
                            sym("p_no"),
                            sym("i64"),
                            [
                                sym("call-ext-raw"),
                                "getenv",
                                0,
                                [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1f_no_hw_media"]], 14]
                            ]
                        ],
                        [
                            sym("dis"),
                            sym("i64"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("p_no"), 0],
                                    [
                                        sym("=="),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_no")], 0]],
                                        49
                                    ],
                                    [
                                        sym("=="),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_no")], 1]],
                                        0
                                    ]
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            sym("v"),
                            sym("i64"),
                            [sym("if"), [sym("=="), sym("dis"), 1], 1, [sym("if"), [sym("=="), [sym("arch-id")], 1], 7, 1]]
                        ]
                    ],
                    [sym("store-rel"), sym("i64"), sym("p"), 0, sym("v")],
                    [sym("ret"), sym("v")]
                ]
            ]
        ],
        [
            sym("static"),
            [
                sym("$x0"),
                47,
                [
                    sym("let"),
                    [
                        [
                            sym("v"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_media_hw_probe",
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                            ]
                        ]
                    ],
                    [sym("store-rel"), sym("i64"), sym("p"), 0, sym("v")],
                    [sym("ret"), sym("v")]
                ]
            ]
        ],
        [
            sym("aarch64"),
            [
                sym("$x0"),
                47,
                [
                    sym("let*"),
                    [
                        [
                            sym("envp"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                        ],
                        [sym("v"), sym("i64"), 1]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("envp"), 0],
                        [sym("set!"), sym("v"), [sym("call"), "rt_media_hw_probe", sym("envp")]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("p_no"),
                                    sym("i64"),
                                    [
                                        sym("call-ext-raw"),
                                        "getenv",
                                        0,
                                        [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1f_no_hw_media"]], 14]
                                    ]
                                ],
                                [
                                    sym("dis"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("p_no"), 0],
                                            [
                                                sym("=="),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_no")], 0]],
                                                49
                                            ],
                                            [
                                                sym("=="),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_no")], 1]],
                                                0
                                            ]
                                        ],
                                        1,
                                        0
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("dis"), 0],
                                [
                                    sym("let"),
                                    [[sym("hw"), sym("i64"), [sym("call-ext-raw"), "getauxval", 0, 16]]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("hw"), 0], [sym("!="), [sym("and"), sym("hw"), 2], 0]],
                                        [sym("set!"), sym("v"), [sym("if"), [sym("!="), [sym("and"), sym("hw"), 16], 0], 7, 5]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("store-rel"), sym("i64"), sym("p"), 0, sym("v")],
                    [sym("ret"), sym("v")]
                ]
            ]
        ],
        [
            sym("portable"),
            [
                sym("$x0"),
                47,
                [
                    sym("let*"),
                    [
                        [
                            sym("envp"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                        ],
                        [sym("v"), sym("i64"), 1]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("envp"), 0],
                        [sym("set!"), sym("v"), [sym("call"), "rt_media_hw_probe", sym("envp")]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("p_no"),
                                    sym("i64"),
                                    [
                                        sym("call-ext-raw"),
                                        "getenv",
                                        0,
                                        [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1f_no_hw_media"]], 14]
                                    ]
                                ],
                                [
                                    sym("c0"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("!="), sym("p_no"), 0],
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_no")], 0]],
                                        0
                                    ]
                                ],
                                [
                                    sym("c1"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("c0"), 49], [sym("<="), sym("c0"), 51]],
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_no")], 1]],
                                        1
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("c0"), 49], [sym("=="), sym("c1"), 0]],
                                [sym("set!"), sym("v"), 1],
                                [
                                    sym("let"),
                                    [[sym("hw"), sym("i64"), [sym("call"), "rt_media_hw_probe", 0]]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("=="), sym("c0"), 50], [sym("=="), sym("c1"), 0]],
                                        [sym("set!"), sym("v"), [sym("and"), sym("hw"), -117]],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("=="), sym("c0"), 51], [sym("=="), sym("c1"), 0]],
                                            [sym("set!"), sym("v"), [sym("and"), sym("hw"), -113]],
                                            [sym("set!"), sym("v"), sym("hw")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("store-rel"), sym("i64"), sym("p"), 0, sym("v")],
                    [sym("ret"), sym("v")]
                ]
            ]
        ]
    ]], [sym("routine"), "rt_crc32_ieee_sw", [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard"), sym("no-tc")], [
        sym("impl"),
        [
            sym("wasm32"),
            [
                sym("let*"),
                [
                    [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295], 4294967295]],
                    [sym("tab"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1f_crc32_ieee_t0"]]],
                    [sym("p"), sym("i64"), sym("base")],
                    [sym("end"), sym("i64"), [sym("+"), sym("base"), sym("len")]],
                    [sym("lim4"), sym("i64"), [sym("-"), sym("end"), 3]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("p"), sym("lim4")],
                    [
                        sym("set!"),
                        sym("crc"),
                        [
                            sym("xor"),
                            sym("crc"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0]]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("crc"),
                        [
                            sym("xor"),
                            [sym("shr"), sym("crc"), 8],
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("tab")],
                                    [sym("shl"), [sym("and"), sym("crc"), 255], 2]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("crc"),
                        [
                            sym("xor"),
                            [sym("shr"), sym("crc"), 8],
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("tab")],
                                    [sym("shl"), [sym("and"), sym("crc"), 255], 2]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("crc"),
                        [
                            sym("xor"),
                            [sym("shr"), sym("crc"), 8],
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("tab")],
                                    [sym("shl"), [sym("and"), sym("crc"), 255], 2]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("crc"),
                        [
                            sym("xor"),
                            [sym("shr"), sym("crc"), 8],
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("tab")],
                                    [sym("shl"), [sym("and"), sym("crc"), 255], 2]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("p"), [sym("+"), sym("p"), 4]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("p"), sym("end")],
                    [
                        sym("let"),
                        [
                            [
                                sym("b"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("crc"),
                            [
                                sym("xor"),
                                [sym("shr"), sym("crc"), 8],
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i32"),
                                        [sym("i64->ptr"), sym("tab")],
                                        [sym("shl"), [sym("and"), [sym("xor"), sym("crc"), sym("b")], 255], 2]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]
                    ]
                ],
                [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295], 4294967295]]
            ]
        ],
        [
            sym("portable"),
            [
                sym("let*"),
                [
                    [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295], 4294967295]],
                    [sym("tbase"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1f_crc32_ieee_s8"]]],
                    [sym("p"), sym("i64"), sym("base")],
                    [sym("end"), sym("i64"), [sym("+"), sym("base"), sym("len")]],
                    [sym("lim8"), sym("i64"), [sym("-"), sym("end"), 7]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("p"), sym("lim8")],
                    [
                        sym("let*"),
                        [
                            [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0]],
                            [sym("lo"), sym("i64"), [sym("xor"), sym("crc"), [sym("and"), sym("w"), 4294967295]]],
                            [sym("hi"), sym("i64"), [sym("shr"), sym("w"), 32]],
                            [
                                sym("$x1"),
                                31,
                                [
                                    [sym("c7"), sym("lo"), 7168],
                                    [sym("c6"), [sym("shr"), sym("lo"), 8], 6144],
                                    [sym("c5"), [sym("shr"), sym("lo"), 16], 5120],
                                    [sym("c4"), [sym("shr"), sym("lo"), 24], 4096],
                                    [sym("c3"), sym("hi"), 3072],
                                    [sym("c2"), [sym("shr"), sym("hi"), 8], 2048],
                                    [sym("c1"), [sym("shr"), sym("hi"), 16], 1024],
                                    [sym("c0"), [sym("shr"), sym("hi"), 24], 0]
                                ]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("crc"),
                            [
                                sym("xor"),
                                [sym("xor"), [sym("xor"), sym("c7"), sym("c6")], [sym("xor"), sym("c5"), sym("c4")]],
                                [sym("xor"), [sym("xor"), sym("c3"), sym("c2")], [sym("xor"), sym("c1"), sym("c0")]]
                            ]
                        ],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 8]]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("p"), sym("end")],
                    [
                        sym("let"),
                        [
                            [
                                sym("b"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("crc"),
                            [
                                sym("xor"),
                                [sym("shr"), sym("crc"), 8],
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i32"),
                                        [
                                            sym("i64->ptr"),
                                            [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("xor"), sym("crc"), sym("b")], 255], 2]]
                                        ],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]
                    ]
                ],
                [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295], 4294967295]]
            ]
        ]
    ]], [
        sym("routine"),
        "rt_crc32_ieee_raw_slow",
        [
            [sym("seed"), sym("i64")],
            [sym("base"), sym("i64")],
            [sym("len"), sym("i64")],
            [sym("f"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
        [
            sym("if"),
            [sym("=="), sym("f"), 0],
            [sym("set!"), sym("f"), [sym("call"), "rt_w1f_media_hw_flags"]]
        ],
        [
            sym("if"),
            [sym("=="), [sym("and"), sym("f"), 10], 10],
            [
                sym("tailcall"),
                "rt_crc32_ieee_hw",
                [sym("and"), sym("seed"), 4294967295],
                sym("base"),
                sym("len"),
                sym("f")
            ]
        ],
        [
            sym("if"),
            [sym("!="), [sym("and"), sym("f"), 2], 0],
            [
                sym("let*"),
                [
                    [sym("n16"), sym("i64"), [sym("and"), sym("len"), -16]],
                    [
                        sym("crc"),
                        sym("i64"),
                        [
                            sym("call"),
                            "rt_crc32_ieee_hw",
                            [sym("and"), sym("seed"), 4294967295],
                            sym("base"),
                            sym("n16"),
                            sym("f")
                        ]
                    ],
                    [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n16")]]
                ],
                [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("crc")]],
                [sym("tailcall"), "rt_crc32_ieee_sw", sym("crc"), [sym("+"), sym("base"), sym("n16")], sym("rem")]
            ]
        ],
        [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]
    ], [
        sym("routine"),
        "rt_crc32_ieee_raw",
        [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
            sym("impl"),
            [sym("wasm32"), [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]],
            [sym("windows"), [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]],
            [
                sym("portable"),
                [
                    sym("if"),
                    [sym("<"), sym("len"), 16],
                    [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("f"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_media_hw_flags"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("f"), 10], 10],
                        [
                            sym("tailcall"),
                            "rt_crc32_ieee_hw",
                            [sym("and"), sym("seed"), 4294967295],
                            sym("base"),
                            sym("len"),
                            sym("f")
                        ]
                    ],
                    [sym("tailcall"), "rt_crc32_ieee_raw_slow", sym("seed"), sym("base"), sym("len"), sym("f")]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1f_crc32_ieee_sb",
        [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("blen"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard"), sym("noinline")],
        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("blen"), 6]]],
        [
            sym("ret"),
            [
                sym("fix-word"),
                [sym("shl"), [sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("base"), sym("blen")], 3]
            ]
        ]
    ], [
        sym("routine"),
        "rt_b_crc32_ieee_u8_vec",
        [
            [sym("seed_v"), sym("val")],
            [sym("buf_v"), sym("val")],
            [sym("off_v"), sym("val")],
            [sym("len_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("bw"), sym("i64"), [sym("val->i64"), sym("buf_v")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("bw"), 7], 5],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("let"),
                [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("bw"), 5]]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0], 248], 248],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [
                            sym("and"),
                            [
                                sym("or"),
                                [sym("or"), [sym("val->i64"), sym("seed_v")], [sym("val->i64"), sym("off_v")]],
                                [sym("val->i64"), sym("len_v")]
                            ],
                            7
                        ],
                        0
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), sym("vp"), 8]],
                        [
                            sym("$x1"),
                            37,
                            [[sym("seed"), sym("seed_v")], [sym("off"), sym("off_v")], [sym("blen"), sym("len_v")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), [sym("or"), sym("off"), sym("blen")], 0],
                            [sym("u>"), [sym("+"), sym("off"), sym("blen")], sym("vlen")]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("blen"), 0],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295], 3]]]
                    ],
                    [
                        sym("let"),
                        [[sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("bw"), 5], 16, sym("off")]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym("tailcall"), "rt_w1f_crc32_ieee_sb", sym("seed"), sym("base"), sym("blen")]
                        ],
                        [
                            sym("ret"),
                            [
                                sym("fix-word"),
                                [sym("shl"), [sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("base"), sym("blen")], 3]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_b_crc32_ieee_str",
        [
            [sym("seed_v"), sym("val")],
            [sym("s_v"), sym("val")],
            [sym("off_v"), sym("val")],
            [sym("len_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("sw"), sym("i64"), [sym("val->i64"), sym("s_v")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("sw"), 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [
                        sym("and"),
                        [
                            sym("or"),
                            [sym("or"), [sym("val->i64"), sym("seed_v")], [sym("val->i64"), sym("off_v")]],
                            [sym("val->i64"), sym("len_v")]
                        ],
                        7
                    ],
                    0
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("sw"), 2]]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8]],
                    [
                        sym("$x1"),
                        37,
                        [[sym("seed"), sym("seed_v")], [sym("off"), sym("off_v")], [sym("blen"), sym("len_v")]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("<"), [sym("or"), sym("off"), sym("blen")], 0],
                        [sym("u>"), [sym("+"), sym("off"), sym("blen")], sym("slen")]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("blen"), 0],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295], 3]]]
                ],
                [
                    sym("let"),
                    [[sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("sw"), 2], 16, sym("off")]]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("tailcall"), "rt_w1f_crc32_ieee_sb", sym("seed"), sym("base"), sym("blen")]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [sym("shl"), [sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("base"), sym("blen")], 3]
                        ]
                    ]
                ]
            ]
        ]
    ]]

# Wave 1 fd/media/u8-vec AIR routine bundle part 4.
# local
def xa_air_rt_w1f_part_04():
    return [
        [
            sym("routine"),
            "rt_adler32_sw",
            [[sym("state"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("a"), sym("i64"), [sym("and"), sym("state"), 65535]],
                    [sym("b"), sym("i64"), [sym("shr"), sym("state"), 16]],
                    [sym("p"), sym("i64"), sym("base")],
                    [sym("rem"), sym("i64"), sym("len")]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("rem"), 0],
                    [
                        sym("let"),
                        [[sym("k"), sym("i64"), [sym("if"), [sym("<"), sym("rem"), 5552], sym("rem"), 5552]]],
                        [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("k")]],
                        [
                            sym("while"),
                            [sym(">="), sym("k"), 16],
                            [
                                sym("let"),
                                [[sym("q"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                                [
                                    sym("$x1"),
                                    20,
                                    [[0], [1], [2], [3], [4], [5], [6], [7], [8], [9], [10], [11], [12], [13], [14], [15]]
                                ]
                            ],
                            [sym("set!"), sym("p"), [sym("+"), sym("p"), 16]],
                            [sym("set!"), sym("k"), [sym("-"), sym("k"), 16]]
                        ],
                        [
                            sym("while"),
                            [sym(">"), sym("k"), 0],
                            [
                                sym("set!"),
                                sym("a"),
                                [
                                    sym("+"),
                                    sym("a"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]]
                                ]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]],
                            [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]]
                        ],
                        [sym("set!"), sym("a"), [sym("urem"), sym("a"), 65521]],
                        [sym("set!"), sym("b"), [sym("urem"), sym("b"), 65521]]
                    ]
                ],
                [sym("ret"), [sym("or"), [sym("shl"), sym("b"), 16], sym("a")]]
            ]
        ],
        [
            sym("routine"),
            "rt_adler32_raw",
            [[sym("state"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("wasm32"), [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]],
                [sym("windows"), [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]],
                [
                    sym("aarch64"),
                    [
                        sym("if"),
                        [sym("<"), sym("len"), 16],
                        [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                    ],
                    [
                        sym("let"),
                        [[sym("f"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("f"), 4], 0],
                            [
                                sym("let*"),
                                [
                                    [sym("n16"), sym("i64"), [sym("and"), sym("len"), -16]],
                                    [sym("st"), sym("i64"), [sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n16"), 1]],
                                    [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n16")]]
                                ],
                                [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("st")]],
                                [sym("tailcall"), "rt_adler32_sw", sym("st"), [sym("+"), sym("base"), sym("n16")], sym("rem")]
                            ]
                        ],
                        [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("if"),
                        [sym("<"), sym("len"), 16],
                        [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                    ],
                    [
                        sym("let"),
                        [[sym("f"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), [sym("and"), sym("f"), 4], 0], [sym(">="), sym("len"), 32]],
                            [
                                sym("let*"),
                                [
                                    [sym("n32"), sym("i64"), [sym("and"), sym("len"), -32]],
                                    [sym("st"), sym("i64"), [sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n32"), 2]],
                                    [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n32")]]
                                ],
                                [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("st")]],
                                [sym("tailcall"), "rt_adler32_sw", sym("st"), [sym("+"), sym("base"), sym("n32")], sym("rem")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("f"), 8], 0],
                            [
                                sym("let*"),
                                [
                                    [sym("n16"), sym("i64"), [sym("and"), sym("len"), -16]],
                                    [sym("st"), sym("i64"), [sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n16"), 1]],
                                    [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n16")]]
                                ],
                                [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("st")]],
                                [sym("tailcall"), "rt_adler32_sw", sym("st"), [sym("+"), sym("base"), sym("n16")], sym("rem")]
                            ]
                        ],
                        [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_adler32_update",
            [
                [sym("adler_v"), sym("val")],
                [sym("s_v"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("len_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("sw"), sym("i64"), [sym("val->i64"), sym("s_v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("sw"), 7]],
                    [sym("slen"), sym("i64"), 0],
                    [sym("poff"), sym("i64"), 14]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 2],
                    [
                        sym("set!"),
                        sym("slen"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sw"), 2]], 8]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("tg"), 5],
                            [
                                sym("=="),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sw"), 5]], 0], 248],
                                248
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("set!"),
                                sym("slen"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sw"), 5]], 8]
                            ],
                            [sym("set!"), sym("poff"), 11]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("adler_v")], 7], 0],
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0],
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x1"),
                            37,
                            [[sym("state"), sym("adler_v")], [sym("off"), sym("off_v")], [sym("blen"), sym("len_v")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("state"), 4294967295],
                            [sym(">="), [sym("and"), sym("state"), 65535], 65521],
                            [sym(">="), [sym("shr"), sym("state"), 16], 65521]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_adler_state"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("off"), 0],
                            [sym("<"), sym("blen"), 0],
                            [sym("u>"), [sym("+"), sym("off"), sym("blen")], sym("slen")]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [sym("if"), [sym("=="), sym("blen"), 0], [sym("ret"), sym("adler_v")]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("blen"), 6]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("base"),
                                sym("i64"),
                                [sym("+"), [sym("+"), [sym("val->i64"), sym("s_v")], sym("poff")], sym("off")]
                            ],
                            [sym("res"), sym("i64"), [sym("call"), "rt_adler32_raw", sym("state"), sym("base"), sym("blen")]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("res"), 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_adler32_combine",
            [[sym("a1_v"), sym("val")], [sym("a2_v"), sym("val")], [sym("len2_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("a1_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("a2_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("len2_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [[sym("$x1"), 37, [[sym("s1"), sym("a1_v")], [sym("s2"), sym("a2_v")], [sym("len2"), sym("len2_v")]]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("s1"), 4294967295],
                        [sym(">="), [sym("and"), sym("s1"), 65535], 65521],
                        [sym(">="), [sym("shr"), sym("s1"), 16], 65521],
                        [sym("u>"), sym("s2"), 4294967295],
                        [sym(">="), [sym("and"), sym("s2"), 65535], 65521],
                        [sym(">="), [sym("shr"), sym("s2"), 16], 65521]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_adler_state"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("len2"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_adler_len"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("rem"), sym("i64"), [sym("urem"), sym("len2"), 65521]],
                        [sym("a1"), sym("i64"), [sym("and"), sym("s1"), 65535]],
                        [sym("sum2"), sym("i64"), [sym("urem"), [sym("*"), sym("rem"), sym("a1")], 65521]],
                        [sym("sum1"), sym("i64"), [sym("+"), [sym("+"), sym("a1"), [sym("and"), sym("s2"), 65535]], 65520]]
                    ],
                    [
                        sym("set!"),
                        sym("sum2"),
                        [
                            sym("-"),
                            [
                                sym("+"),
                                [sym("+"), [sym("+"), sym("sum2"), [sym("shr"), sym("s1"), 16]], [sym("shr"), sym("s2"), 16]],
                                65521
                            ],
                            sym("rem")
                        ]
                    ],
                    [
                        sym("if"),
                        [sym(">="), sym("sum1"), 131042],
                        [sym("set!"), sym("sum1"), [sym("-"), sym("sum1"), 131042]]
                    ],
                    [
                        sym("if"),
                        [sym(">="), sym("sum1"), 65521],
                        [sym("set!"), sym("sum1"), [sym("-"), sym("sum1"), 65521]]
                    ],
                    [
                        sym("if"),
                        [sym(">="), sym("sum2"), 131042],
                        [sym("set!"), sym("sum2"), [sym("-"), sym("sum2"), 131042]]
                    ],
                    [
                        sym("if"),
                        [sym(">="), sym("sum2"), 65521],
                        [sym("set!"), sym("sum2"), [sym("-"), sym("sum2"), 65521]]
                    ],
                    [
                        sym("ret"),
                        [sym("fix-word"), [sym("shl"), [sym("or"), [sym("shl"), sym("sum2"), 16], sym("sum1")], 3]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_u8_vec_u16_at",
            0,
            2,
            [
                sym("ret"),
                [
                    sym("fix-word"),
                    [
                        sym("shl"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("o")]], 11]
                        ],
                        3
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_u8_vec_u32_at",
            0,
            4,
            [
                sym("ret"),
                [
                    sym("fix-word"),
                    [
                        sym("shl"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("o")]], 11]
                        ],
                        3
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_u8_vec_u56_at",
            0,
            7,
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("o")]]],
                    [sym("lo"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 11]]],
                    [sym("mid"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("p"), 15]]],
                    [sym("hi"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 17]]]
                ],
                [
                    sym("ret"),
                    [
                        sym("fix-word"),
                        [
                            sym("shl"),
                            [sym("or"), [sym("or"), sym("lo"), [sym("shl"), sym("mid"), 32]], [sym("shl"), sym("hi"), 48]],
                            3
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1f_u8_set_word",
            [
                [sym("v"), sym("val")],
                [sym("off"), sym("val")],
                [sym("val_v"), sym("val")],
                [sym("width"), sym("i64")],
                [sym("affine"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 248],
                    [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                ],
                [
                    sym("let"),
                    [[sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]],
                    [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                    [
                        sym("let"),
                        [
                            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u>"), sym("o"), sym("n")],
                                [sym("u>"), sym("width"), [sym("-"), sym("n"), sym("o")]]
                            ],
                            [sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        [
                            sym("let"),
                            [[sym("wv"), sym("i64"), [sym("val->i64"), sym("val_v")]]],
                            [sym("if"), [sym("!="), [sym("and"), sym("wv"), 7], 0], [sym("tailcall"), "rt_w1d_err_not_num_val"]],
                            [
                                sym("let"),
                                [
                                    [sym("raw"), sym("i64"), [sym("sar"), sym("wv"), 3]],
                                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                                    [sym("obj"), sym("i64"), 0]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("affine"), 0],
                                        [sym("!="), sym("sb"), 2],
                                        [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("v")], 5]], 1]
                                    ],
                                    [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                    [
                                        sym("let"),
                                        [[sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 23], -8]]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("sb"), 2],
                                            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("total"), 6]]]
                                        ],
                                        [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                                        [
                                            sym("let"),
                                            [[sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]]],
                                            [
                                                sym("memcpy"),
                                                [sym("i64->ptr"), [sym("+"), sym("obj"), 8]],
                                                [sym("i64->ptr"), [sym("+"), sym("src"), 8]],
                                                [sym("-"), sym("total"), 8]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("obj")],
                                                0,
                                                [sym("or"), [sym("shl"), sym("total"), 8], 248]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("obj"), 16], sym("o")]]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("width"), 2],
                                        [sym("store"), sym("i16"), sym("dp"), 0, [sym("trunc"), sym("i16"), sym("raw")]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("width"), 4],
                                            [sym("store"), sym("i32"), sym("dp"), 0, [sym("trunc"), sym("i32"), sym("raw")]],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i32"), sym("dp"), 0, [sym("trunc"), sym("i32"), sym("raw")]],
                                                [sym("store"), sym("i16"), sym("dp"), 4, [sym("trunc"), sym("i16"), [sym("shr"), sym("raw"), 32]]],
                                                [sym("store"), sym("i8"), sym("dp"), 6, [sym("trunc"), sym("i8"), [sym("shr"), sym("raw"), 48]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("obj"), 5]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [sym("routine"), "rt_b_u8_vec_set_u16", 1, 2, 0],
        [sym("routine"), "rt_fbip_u8_vec_set_u16", 1, 2, 1],
        [sym("routine"), "rt_b_u8_vec_set_u32", 1, 4, 0],
        [sym("routine"), "rt_fbip_u8_vec_set_u32", 1, 4, 1],
        [sym("routine"), "rt_b_u8_vec_set_u56", 1, 7, 0],
        [sym("routine"), "rt_fbip_u8_vec_set_u56", 1, 7, 1]
    ]

# Wave 1 fd/media/u8-vec AIR routine bundle part 5.
# local
def xa_air_rt_w1f_part_05():
    return [
        [
            sym("routine"),
            "rt_w1f_u8_copy_avx",
            [[sym("d"), sym("i64")], [sym("s"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noinline")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("n")],
                        [
                            sym("progn"),
                            [
                                sym("let"),
                                [
                                    [sym("dp_end"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("d"), [sym("-"), sym("n"), 32]]]],
                                    [sym("sp_end"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("s"), [sym("-"), sym("n"), 32]]]]
                                ],
                                [
                                    sym("if"),
                                    [sym("u<"), sym("n"), 128],
                                    [sym("$x0"), 30, sym("dp"), sym("sp"), sym("n"), sym("dp_end"), sym("sp_end")],
                                    [sym("$x0"), 29, sym("dp"), sym("sp"), sym("n"), sym("dp_end"), sym("sp_end")]
                                ],
                                [sym("vzeroupper")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("let"),
                        [
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]],
                            [sym("rem"), sym("i64"), sym("n")],
                            [sym("dp_end"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("d"), [sym("-"), sym("n"), 16]]]],
                            [sym("sp_end"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("s"), [sym("-"), sym("n"), 16]]]]
                        ],
                        [
                            sym("while"),
                            [sym("u>="), sym("rem"), 64],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("$x1"),
                                        24,
                                        [
                                            [sym("v0"), sym("sp"), 0],
                                            [sym("v1"), sym("sp"), 16],
                                            [sym("v2"), sym("sp"), 32],
                                            [sym("v3"), sym("sp"), 48]
                                        ]
                                    ]
                                ],
                                [
                                    sym("$x1"),
                                    25,
                                    [
                                        [sym("dp"), 0, sym("v0")],
                                        [sym("dp"), 16, sym("v1")],
                                        [sym("dp"), 32, sym("v2")],
                                        [sym("dp"), 48, sym("v3")]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 64]],
                            [sym("set!"), sym("sp"), [sym("ptr+"), sym("sp"), 64]],
                            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 64]]
                        ],
                        [
                            sym("while"),
                            [sym("u>="), sym("rem"), 16],
                            [
                                sym("vstore"),
                                [sym("vec"), sym("i32"), 4],
                                sym("dp"),
                                0,
                                [sym("vload"), [sym("vec"), sym("i32"), 4], sym("sp"), 0]
                            ],
                            [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 16]],
                            [sym("set!"), sym("sp"), [sym("ptr+"), sym("sp"), 16]],
                            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 16]]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("rem"), 0],
                            [
                                sym("vstore"),
                                [sym("vec"), sym("i32"), 4],
                                sym("dp_end"),
                                0,
                                [sym("vload"), [sym("vec"), sym("i32"), 4], sym("sp_end"), 0]
                            ]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("n")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1f_u8_copy_avx_ret",
            [[sym("dst"), sym("val")], [sym("d"), sym("i64")], [sym("s"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noinline")],
            [sym("call-void"), "rt_w1f_u8_copy_avx", sym("d"), sym("s"), sym("n")],
            [sym("ret"), sym("dst")]
        ],
        [
            sym("routine"),
            "rt_w1f_u8_copy_short",
            [[sym("dst"), sym("val")], [sym("d"), sym("i64")], [sym("s"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("n"), 16],
                    [
                        sym("let"),
                        [
                            [sym("v0"), [sym("vec"), sym("i8"), 16], [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), 0]],
                            [
                                sym("v1"),
                                [sym("vec"), sym("i8"), 16],
                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), [sym("-"), sym("n"), 16]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), sym("n"), 32],
                            [
                                sym("let"),
                                [[sym("v2"), [sym("vec"), sym("i8"), 16], [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), 16]]],
                                [
                                    sym("if"),
                                    [sym("u>"), sym("n"), 48],
                                    [
                                        sym("let"),
                                        [[sym("v3"), [sym("vec"), sym("i8"), 16], [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), 32]]],
                                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), [sym("-"), sym("n"), 16], sym("v1")],
                                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), 32, sym("v3")],
                                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), 16, sym("v2")],
                                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), 0, sym("v0")],
                                        [sym("ret"), sym("dst")]
                                    ]
                                ],
                                [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), [sym("-"), sym("n"), 16], sym("v1")],
                                [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), 16, sym("v2")],
                                [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), 0, sym("v0")],
                                [sym("ret"), sym("dst")]
                            ]
                        ],
                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), [sym("-"), sym("n"), 16], sym("v1")],
                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), 0, sym("v0")],
                        [sym("ret"), sym("dst")]
                    ]
                ],
                [sym("$x1"), 41, [[8, sym("i64")], [4, sym("i32")], [2, sym("i16")]]],
                [sym("store"), sym("i8"), sym("dp"), 0, [sym("load"), sym("i8"), sym("sp"), 0]],
                [sym("ret"), sym("dst")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1f_blit2d_rows_avx",
            [
                [sym("dp"), sym("i64")],
                [sym("dst"), sym("i64")],
                [sym("sp"), sym("i64")],
                [sym("sst"), sym("i64")],
                [sym("w"), sym("i64")],
                [sym("rows"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noinline")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [sym("if"), [sym("<="), sym("rows"), 0], [sym("ret")]],
                    [
                        sym("let*"),
                        [
                            [sym("k"), sym("i64"), [sym("if"), [sym("u<"), sym("dst"), sym("w")], sym("dst"), sym("w")]],
                            [
                                sym("nmain"),
                                sym("i64"),
                                [sym("if"), [sym("=="), sym("k"), sym("w")], sym("rows"), [sym("-"), sym("rows"), 1]]
                            ],
                            [sym("r"), sym("i64"), sym("nmain")],
                            [sym("d"), sym("i64"), sym("dp")],
                            [sym("s"), sym("i64"), sym("sp")]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("k"), 128],
                            [
                                sym("while"),
                                [sym(">"), sym("r"), 0],
                                [
                                    sym("$x0"),
                                    30,
                                    sym("dp0"),
                                    sym("sp0"),
                                    sym("k"),
                                    [sym("i64->ptr"), [sym("+"), sym("d"), [sym("-"), sym("k"), 32]]],
                                    [sym("i64->ptr"), [sym("+"), sym("s"), [sym("-"), sym("k"), 32]]]
                                ],
                                [sym("set!"), sym("d"), [sym("+"), sym("d"), sym("dst")]],
                                [sym("set!"), sym("s"), [sym("+"), sym("s"), sym("sst")]],
                                [sym("set!"), sym("r"), [sym("-"), sym("r"), 1]]
                            ],
                            [
                                sym("while"),
                                [sym(">"), sym("r"), 0],
                                [
                                    sym("$x0"),
                                    29,
                                    sym("dp0"),
                                    sym("sp0"),
                                    sym("k"),
                                    [sym("i64->ptr"), [sym("+"), sym("d"), [sym("-"), sym("k"), 32]]],
                                    [sym("i64->ptr"), [sym("+"), sym("s"), [sym("-"), sym("k"), 32]]]
                                ],
                                [sym("set!"), sym("d"), [sym("+"), sym("d"), sym("dst")]],
                                [sym("set!"), sym("s"), [sym("+"), sym("s"), sym("sst")]],
                                [sym("set!"), sym("r"), [sym("-"), sym("r"), 1]]
                            ]
                        ],
                        [sym("vzeroupper")],
                        [
                            sym("if"),
                            [sym("!="), sym("k"), sym("w")],
                            [sym("tailcall"), "rt_w1f_u8_copy_avx", sym("d"), sym("s"), sym("w")]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [sym("k"), sym("i64"), [sym("if"), [sym("u<"), sym("dst"), sym("w")], sym("dst"), sym("w")]],
                            [sym("r"), sym("i64"), sym("rows")],
                            [sym("d"), sym("i64"), sym("dp")],
                            [sym("s"), sym("i64"), sym("sp")]
                        ],
                        [
                            sym("while"),
                            [sym(">"), sym("r"), 1],
                            [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("k")],
                            [sym("set!"), sym("d"), [sym("+"), sym("d"), sym("dst")]],
                            [sym("set!"), sym("s"), [sym("+"), sym("s"), sym("sst")]],
                            [sym("set!"), sym("r"), [sym("-"), sym("r"), 1]]
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("w")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1f_u8_fill_avx",
            [[sym("d"), sym("i64")], [sym("bv"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noinline")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ],
                        [sym("memset"), [sym("i64->ptr"), sym("d")], [sym("trunc"), sym("i8"), sym("bv")], sym("n")],
                        [
                            sym("let*"),
                            [
                                [sym("w64"), sym("i64"), [sym("*"), [sym("and"), sym("bv"), 255], 72340172838076673]],
                                [sym("v"), [sym("vec"), sym("i64"), 4], [sym("vbcast"), [sym("vec"), sym("i64"), 4], sym("w64")]],
                                [sym("dp_end"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("d"), [sym("-"), sym("n"), 32]]]],
                                [sym("adv"), sym("i64"), [sym("-"), 32, [sym("and"), sym("d"), 31]]],
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("d"), sym("adv")]]],
                                [sym("rem"), sym("i64"), [sym("-"), sym("n"), sym("adv")]]
                            ],
                            [sym("vstore"), [sym("vec"), sym("i64"), 4], [sym("i64->ptr"), sym("d")], 0, sym("v")],
                            [
                                sym("while"),
                                [sym("u>="), sym("rem"), 256],
                                [sym("$x1"), 28, [[4, 0], [4, 32], [4, 64], [4, 96], [4, 128], [4, 160], [4, 192], [4, 224]]],
                                [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 256]],
                                [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 256]]
                            ],
                            [
                                sym("while"),
                                [sym("u>="), sym("rem"), 32],
                                [sym("vstore"), [sym("vec"), sym("i64"), 4], sym("dp"), 0, sym("v")],
                                [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 32]],
                                [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 32]]
                            ],
                            [sym("vstore"), [sym("vec"), sym("i64"), 4], sym("dp_end"), 0, sym("v")],
                            [sym("vzeroupper")]
                        ]
                    ]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("let*"),
                        [
                            [sym("w64"), sym("i64"), [sym("*"), [sym("and"), sym("bv"), 255], 72340172838076673]],
                            [sym("v"), [sym("vec"), sym("i64"), 2], [sym("vbcast"), [sym("vec"), sym("i64"), 2], sym("w64")]],
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                            [sym("rem"), sym("i64"), sym("n")],
                            [sym("dp_end"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("d"), [sym("-"), sym("n"), 16]]]]
                        ],
                        [
                            sym("while"),
                            [sym("u>="), sym("rem"), 64],
                            [sym("$x1"), 28, [[2, 0], [2, 16], [2, 32], [2, 48]]],
                            [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 64]],
                            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 64]]
                        ],
                        [
                            sym("while"),
                            [sym("u>="), sym("rem"), 16],
                            [sym("vstore"), [sym("vec"), sym("i64"), 2], sym("dp"), 0, sym("v")],
                            [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 16]],
                            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 16]]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("rem"), 0],
                            [sym("vstore"), [sym("vec"), sym("i64"), 2], sym("dp_end"), 0, sym("v")]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("memset"), [sym("i64->ptr"), sym("d")], [sym("trunc"), sym("i8"), sym("bv")], sym("n")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1f_u8_fill_avx_ret",
            [[sym("retv"), sym("val")], [sym("d"), sym("i64")], [sym("bv"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noinline")],
            [sym("call-void"), "rt_w1f_u8_fill_avx", sym("d"), sym("bv"), sym("n")],
            [sym("ret"), sym("retv")]
        ],
        [
            sym("routine"),
            "rt_w1f_u8_fill_short",
            [[sym("retv"), sym("val")], [sym("d"), sym("i64")], [sym("bv"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                    [sym("w64"), sym("i64"), [sym("*"), [sym("and"), sym("bv"), 255], 72340172838076673]]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("n"), 16],
                    [
                        sym("impl"),
                        [
                            sym("x86-64"),
                            [
                                sym("let"),
                                [[sym("v"), [sym("vec"), sym("i64"), 2], [sym("vbcast"), [sym("vec"), sym("i64"), 2], sym("w64")]]],
                                [sym("vstore"), [sym("vec"), sym("i64"), 2], sym("dp"), 0, sym("v")],
                                [sym("vstore"), [sym("vec"), sym("i64"), 2], sym("dp"), [sym("-"), sym("n"), 16], sym("v")],
                                [
                                    sym("if"),
                                    [sym("u>"), sym("n"), 32],
                                    [
                                        sym("progn"),
                                        [sym("vstore"), [sym("vec"), sym("i64"), 2], sym("dp"), 16, sym("v")],
                                        [sym("vstore"), [sym("vec"), sym("i64"), 2], sym("dp"), [sym("-"), sym("n"), 32], sym("v")],
                                        [
                                            sym("if"),
                                            [sym("u>"), sym("n"), 64],
                                            [
                                                sym("progn"),
                                                [sym("$x1"), 28, [[2, 32], [2, 48], [2, [sym("-"), sym("n"), 64]], [2, [sym("-"), sym("n"), 48]]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("ret"), sym("retv")]
                            ]
                        ],
                        [
                            sym("aarch64"),
                            [
                                sym("let"),
                                [[sym("v"), [sym("vec"), sym("i64"), 2], [sym("vbcast"), [sym("vec"), sym("i64"), 2], sym("w64")]]],
                                [sym("vstore"), [sym("vec"), sym("i64"), 2], sym("dp"), 0, sym("v")],
                                [sym("vstore"), [sym("vec"), sym("i64"), 2], sym("dp"), [sym("-"), sym("n"), 16], sym("v")],
                                [
                                    sym("if"),
                                    [sym("u>"), sym("n"), 32],
                                    [
                                        sym("progn"),
                                        [sym("vstore"), [sym("vec"), sym("i64"), 2], sym("dp"), 16, sym("v")],
                                        [sym("vstore"), [sym("vec"), sym("i64"), 2], sym("dp"), [sym("-"), sym("n"), 32], sym("v")],
                                        [
                                            sym("if"),
                                            [sym("u>"), sym("n"), 64],
                                            [
                                                sym("progn"),
                                                [sym("$x1"), 28, [[2, 32], [2, 48], [2, [sym("-"), sym("n"), 64]], [2, [sym("-"), sym("n"), 48]]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("ret"), sym("retv")]
                            ]
                        ],
                        [
                            sym("portable"),
                            [
                                sym("progn"),
                                [sym("memset"), sym("dp"), [sym("trunc"), sym("i8"), sym("bv")], sym("n")],
                                [sym("ret"), sym("retv")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("n"), 8],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                        [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 8], sym("w64")],
                        [sym("ret"), sym("retv")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("n"), 4],
                    [
                        sym("let"),
                        [[sym("w32"), sym("i32"), [sym("trunc"), sym("i32"), sym("w64")]]],
                        [sym("store"), sym("i32"), sym("dp"), 0, sym("w32")],
                        [sym("store"), sym("i32"), sym("dp"), [sym("-"), sym("n"), 4], sym("w32")],
                        [sym("ret"), sym("retv")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("n"), 2],
                    [
                        sym("let"),
                        [[sym("w16"), sym("i16"), [sym("trunc"), sym("i16"), sym("w64")]]],
                        [sym("store"), sym("i16"), sym("dp"), 0, sym("w16")],
                        [sym("store"), sym("i16"), sym("dp"), [sym("-"), sym("n"), 2], sym("w16")],
                        [sym("ret"), sym("retv")]
                    ]
                ],
                [sym("store"), sym("i8"), sym("dp"), 0, [sym("trunc"), sym("i8"), sym("bv")]],
                [sym("ret"), sym("retv")]
            ]
        ]
    ]

# Wave 1 fd/media/u8-vec AIR routine bundle part 6.
# local
def xa_air_rt_w1f_part_06():
    return [[
        sym("routine"),
        "rt_w1f_u8_copy_overlap",
        [
            [sym("dst"), sym("val")],
            [sym("dp"), sym("i64")],
            [sym("sp"), sym("i64")],
            [sym("cnt"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard"), sym("noinline")],
        [
            sym("impl"),
            [
                sym("x86-64"),
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("u<"), sym("dp"), sym("sp")],
                        [sym("u>="), [sym("-"), sym("sp"), sym("dp")], 128],
                        [sym("u>="), sym("cnt"), 32],
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    [sym("tailcall"), "rt_w1f_u8_copy_avx_ret", sym("dst"), sym("dp"), sym("sp"), sym("cnt")]
                ]
            ],
            [
                sym("aarch64"),
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("u<"), sym("dp"), sym("sp")],
                        [sym("u>="), [sym("-"), sym("sp"), sym("dp")], 128],
                        [sym("u>="), sym("cnt"), 32]
                    ],
                    [sym("tailcall"), "rt_w1f_u8_copy_avx_ret", sym("dst"), sym("dp"), sym("sp"), sym("cnt")]
                ]
            ],
            [sym("portable"), [sym("progn")]]
        ],
        [sym("call-void"), "rt_w1d_u8_move", sym("dp"), sym("sp"), sym("cnt")],
        [sym("ret"), sym("dst")]
    ], [
        sym("routine"),
        "rt_w1f_u8_copy",
        [
            [sym("dst"), sym("val")],
            [sym("doff"), sym("i64")],
            [sym("src"), sym("val")],
            [sym("soff"), sym("i64")],
            [sym("cnt"), sym("i64")],
            [sym("affine"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard"), sym("noinline")],
        [
            sym("let"),
            [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), sym("affine"), 0],
                    [sym("!="), sym("sb"), 2],
                    [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("dst")], 5]], 1]
                ],
                [
                    sym("let"),
                    [
                        [sym("dp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("dst")], 11], sym("doff")]],
                        [sym("sp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("src")], 11], sym("soff")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), [sym("val->i64"), sym("dst")], [sym("val->i64"), sym("src")]],
                            [
                                sym("if"),
                                [sym("u<"), sym("doff"), sym("soff")],
                                [sym("u<"), [sym("-"), sym("soff"), sym("doff")], sym("cnt")],
                                [sym("u<"), [sym("-"), sym("doff"), sym("soff")], sym("cnt")]
                            ]
                        ],
                        [sym("tailcall"), "rt_w1f_u8_copy_overlap", sym("dst"), sym("dp"), sym("sp"), sym("cnt")]
                    ],
                    [
                        sym("if"),
                        [sym("u>="), sym("cnt"), 32],
                        [sym("tailcall"), "rt_w1f_u8_copy_avx_ret", sym("dst"), sym("dp"), sym("sp"), sym("cnt")]
                    ],
                    [sym("memcpy"), [sym("i64->ptr"), sym("dp")], [sym("i64->ptr"), sym("sp")], sym("cnt")],
                    [sym("ret"), sym("dst")]
                ]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("dlen"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("dst")]], 3]
                    ],
                    [sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("dlen"), 23], -8]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sb"), 2],
                    [
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        [sym("+"), 1, [sym("+"), [sym("shr"), sym("total"), 6], [sym("shr"), sym("cnt"), 6]]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("call"), "rt_alloc", sym("total")]],
                        [sym("dsrc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dst")], 5]]
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("obj"), 8]],
                        [sym("i64->ptr"), [sym("+"), sym("dsrc"), 8]],
                        [sym("-"), sym("total"), 8]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("obj")],
                        0,
                        [sym("or"), [sym("shl"), sym("total"), 8], 248]
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("obj"), 16], sym("doff")]],
                        [sym("i64->ptr"), [sym("+"), [sym("+"), [sym("val->i64"), sym("src")], 11], sym("soff")]],
                        sym("cnt")
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("obj"), 5]]]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_b_u8_vec_copy",
        9,
        [
            sym("let"),
            [
                [
                    sym("$x1"),
                    37,
                    [[sym("doff"), sym("doff_v")], [sym("soff"), sym("soff_v")], [sym("cnt"), sym("cnt_v")]]
                ]
            ],
            [
                sym("let"),
                [[sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("doff"), sym("dlen")],
                        [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("doff")]]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ]
            ],
            [
                sym("let"),
                [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], 3]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("soff"), sym("slen")],
                        [sym("u>"), sym("cnt"), [sym("-"), sym("slen"), sym("soff")]]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ]
            ],
            [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
            [
                sym("if"),
                [sym("and"), [sym("=="), sym("dw"), sym("sw")], [sym("=="), sym("doff"), sym("soff")]],
                [sym("ret"), sym("dst")]
            ],
            [sym("tailcall"), "rt_w1f_u8_copy", sym("dst"), sym("doff"), sym("src"), sym("soff"), sym("cnt"), 0]
        ]
    ], [sym("routine"), "rt_fbip_u8_vec_copy", 9, [sym("let"), [
        [
            sym("$x1"),
            37,
            [[sym("doff"), sym("doff_v")], [sym("soff"), sym("soff_v")], [sym("cnt"), sym("cnt_v")]]
        ]
    ], [
        sym("let"),
        [[sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]]],
        [
            sym("if"),
            [
                sym("or"),
                [sym("u>"), sym("doff"), sym("dlen")],
                [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("doff")]]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
        ]
    ], [
        sym("let"),
        [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], 3]]],
        [
            sym("if"),
            [
                sym("or"),
                [sym("u>"), sym("soff"), sym("slen")],
                [sym("u>"), sym("cnt"), [sym("-"), sym("slen"), sym("soff")]]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
        ]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("=="), sym("cnt"), 0],
            [sym("and"), [sym("=="), sym("dw"), sym("sw")], [sym("=="), sym("doff"), sym("soff")]]
        ],
        [sym("ret"), [sym("i64->val"), sym("dw")]]
    ], [
        sym("let"),
        [[sym("obj0"), sym("i64"), [sym("-"), sym("dw"), 5]]],
        [
            sym("if"),
            [
                sym("or"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("u<"), sym("obj0"), [sym("tc-load"), sym("nursery-start")]],
                [sym("u<"), sym("obj0"), [sym("tc-load"), sym("arena-base")]],
                [sym("u>="), sym("obj0"), [sym("tc-load"), sym("nursery-end")]]
            ],
            [
                sym("tailcall"),
                "rt_w1f_u8_copy",
                [sym("i64->val"), sym("dw")],
                sym("doff"),
                [sym("i64->val"), sym("sw")],
                sym("soff"),
                sym("cnt"),
                1
            ]
        ]
    ], [sym("let"), [
        [sym("dp"), sym("i64"), [sym("+"), [sym("+"), sym("dw"), 11], sym("doff")]],
        [sym("sp"), sym("i64"), [sym("+"), [sym("+"), sym("sw"), 11], sym("soff")]]
    ], [
        sym("if"),
        [sym("=="), sym("dw"), sym("sw")],
        [
            sym("if"),
            [
                sym("if"),
                [sym("u<"), sym("doff"), sym("soff")],
                [sym("u<"), [sym("-"), sym("soff"), sym("doff")], sym("cnt")],
                [sym("u<"), [sym("-"), sym("doff"), sym("soff")], sym("cnt")]
            ],
            [
                sym("tailcall"),
                "rt_w1f_u8_copy_overlap",
                [sym("i64->val"), sym("dw")],
                sym("dp"),
                sym("sp"),
                sym("cnt")
            ]
        ]
    ], [
        sym("if"),
        [sym("u>"), sym("cnt"), 192],
        [
            sym("tailcall"),
            "rt_w1f_u8_copy_avx_ret",
            [sym("i64->val"), sym("dw")],
            sym("dp"),
            sym("sp"),
            sym("cnt")
        ]
    ], [sym("let"), [
        [sym("dptr"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
        [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("sp")]]
    ], [sym("if"), [sym("u>="), sym("cnt"), 16], [
        sym("impl"),
        [
            sym("x86-64"),
            [
                sym("if"),
                [sym("u>="), sym("cnt"), 128],
                [
                    sym("let*"),
                    [
                        [sym("de"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("dp"), [sym("-"), sym("cnt"), 64]]]],
                        [sym("se"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("-"), sym("cnt"), 64]]]],
                        [
                            sym("$x1"),
                            24,
                            [
                                [sym("v0"), sym("sptr"), 0],
                                [sym("v1"), sym("sptr"), 16],
                                [sym("v2"), sym("sptr"), 32],
                                [sym("v3"), sym("sptr"), 48],
                                [sym("v4"), sym("sptr"), 64],
                                [sym("v5"), sym("sptr"), 80],
                                [sym("v6"), sym("sptr"), 96],
                                [sym("v7"), sym("sptr"), 112]
                            ]
                        ]
                    ],
                    [
                        sym("$x1"),
                        25,
                        [
                            [sym("dptr"), 0, sym("v0")],
                            [sym("dptr"), 16, sym("v1")],
                            [sym("dptr"), 32, sym("v2")],
                            [sym("dptr"), 48, sym("v3")],
                            [sym("dptr"), 64, sym("v4")],
                            [sym("dptr"), 80, sym("v5")],
                            [sym("dptr"), 96, sym("v6")],
                            [sym("dptr"), 112, sym("v7")]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x1"),
                                24,
                                [
                                    [sym("t0"), sym("se"), 0],
                                    [sym("t1"), sym("se"), 16],
                                    [sym("t2"), sym("se"), 32],
                                    [sym("t3"), sym("se"), 48]
                                ]
                            ]
                        ],
                        [
                            sym("$x1"),
                            25,
                            [
                                [sym("de"), 0, sym("t0")],
                                [sym("de"), 16, sym("t1")],
                                [sym("de"), 32, sym("t2")],
                                [sym("de"), 48, sym("t3")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("cnt"), 64],
                    [
                        sym("let*"),
                        [
                            [sym("de"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("dp"), [sym("-"), sym("cnt"), 64]]]],
                            [sym("se"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("-"), sym("cnt"), 64]]]],
                            [
                                sym("$x1"),
                                24,
                                [
                                    [sym("v0"), sym("sptr"), 0],
                                    [sym("v1"), sym("sptr"), 16],
                                    [sym("v2"), sym("sptr"), 32],
                                    [sym("v3"), sym("sptr"), 48],
                                    [sym("v4"), sym("se"), 0],
                                    [sym("v5"), sym("se"), 16],
                                    [sym("v6"), sym("se"), 32],
                                    [sym("v7"), sym("se"), 48]
                                ]
                            ]
                        ],
                        [
                            sym("$x1"),
                            25,
                            [
                                [sym("dptr"), 0, sym("v0")],
                                [sym("dptr"), 16, sym("v1")],
                                [sym("dptr"), 32, sym("v2")],
                                [sym("dptr"), 48, sym("v3")],
                                [sym("de"), 0, sym("v4")],
                                [sym("de"), 16, sym("v5")],
                                [sym("de"), 32, sym("v6")],
                                [sym("de"), 48, sym("v7")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u>="), sym("cnt"), 32],
                        [
                            sym("let*"),
                            [
                                [sym("de"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("dp"), [sym("-"), sym("cnt"), 32]]]],
                                [sym("se"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("-"), sym("cnt"), 32]]]],
                                [
                                    sym("$x1"),
                                    24,
                                    [
                                        [sym("v0"), sym("sptr"), 0],
                                        [sym("v1"), sym("sptr"), 16],
                                        [sym("v2"), sym("se"), 0],
                                        [sym("v3"), sym("se"), 16]
                                    ]
                                ]
                            ],
                            [
                                sym("$x1"),
                                25,
                                [
                                    [sym("dptr"), 0, sym("v0")],
                                    [sym("dptr"), 16, sym("v1")],
                                    [sym("de"), 0, sym("v2")],
                                    [sym("de"), 16, sym("v3")]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("de"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("dp"), [sym("-"), sym("cnt"), 16]]]],
                                [sym("se"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("-"), sym("cnt"), 16]]]],
                                [sym("$x1"), 24, [[sym("v0"), sym("sptr"), 0], [sym("v1"), sym("se"), 0]]]
                            ],
                            [sym("$x1"), 25, [[sym("dptr"), 0, sym("v0")], [sym("de"), 0, sym("v1")]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("aarch64"),
            [
                sym("if"),
                [sym("u>="), sym("cnt"), 128],
                [
                    sym("let*"),
                    [
                        [sym("de"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("dp"), [sym("-"), sym("cnt"), 64]]]],
                        [sym("se"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("-"), sym("cnt"), 64]]]],
                        [
                            sym("$x1"),
                            24,
                            [
                                [sym("v0"), sym("sptr"), 0],
                                [sym("v1"), sym("sptr"), 16],
                                [sym("v2"), sym("sptr"), 32],
                                [sym("v3"), sym("sptr"), 48],
                                [sym("v4"), sym("sptr"), 64],
                                [sym("v5"), sym("sptr"), 80],
                                [sym("v6"), sym("sptr"), 96],
                                [sym("v7"), sym("sptr"), 112]
                            ]
                        ]
                    ],
                    [
                        sym("$x1"),
                        25,
                        [
                            [sym("dptr"), 0, sym("v0")],
                            [sym("dptr"), 16, sym("v1")],
                            [sym("dptr"), 32, sym("v2")],
                            [sym("dptr"), 48, sym("v3")],
                            [sym("dptr"), 64, sym("v4")],
                            [sym("dptr"), 80, sym("v5")],
                            [sym("dptr"), 96, sym("v6")],
                            [sym("dptr"), 112, sym("v7")]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x1"),
                                24,
                                [
                                    [sym("t0"), sym("se"), 0],
                                    [sym("t1"), sym("se"), 16],
                                    [sym("t2"), sym("se"), 32],
                                    [sym("t3"), sym("se"), 48]
                                ]
                            ]
                        ],
                        [
                            sym("$x1"),
                            25,
                            [
                                [sym("de"), 0, sym("t0")],
                                [sym("de"), 16, sym("t1")],
                                [sym("de"), 32, sym("t2")],
                                [sym("de"), 48, sym("t3")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("cnt"), 64],
                    [
                        sym("let*"),
                        [
                            [sym("de"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("dp"), [sym("-"), sym("cnt"), 64]]]],
                            [sym("se"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("-"), sym("cnt"), 64]]]],
                            [
                                sym("$x1"),
                                24,
                                [
                                    [sym("v0"), sym("sptr"), 0],
                                    [sym("v1"), sym("sptr"), 16],
                                    [sym("v2"), sym("sptr"), 32],
                                    [sym("v3"), sym("sptr"), 48],
                                    [sym("v4"), sym("se"), 0],
                                    [sym("v5"), sym("se"), 16],
                                    [sym("v6"), sym("se"), 32],
                                    [sym("v7"), sym("se"), 48]
                                ]
                            ]
                        ],
                        [
                            sym("$x1"),
                            25,
                            [
                                [sym("dptr"), 0, sym("v0")],
                                [sym("dptr"), 16, sym("v1")],
                                [sym("dptr"), 32, sym("v2")],
                                [sym("dptr"), 48, sym("v3")],
                                [sym("de"), 0, sym("v4")],
                                [sym("de"), 16, sym("v5")],
                                [sym("de"), 32, sym("v6")],
                                [sym("de"), 48, sym("v7")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u>="), sym("cnt"), 32],
                        [
                            sym("let*"),
                            [
                                [sym("de"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("dp"), [sym("-"), sym("cnt"), 32]]]],
                                [sym("se"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("-"), sym("cnt"), 32]]]],
                                [
                                    sym("$x1"),
                                    24,
                                    [
                                        [sym("v0"), sym("sptr"), 0],
                                        [sym("v1"), sym("sptr"), 16],
                                        [sym("v2"), sym("se"), 0],
                                        [sym("v3"), sym("se"), 16]
                                    ]
                                ]
                            ],
                            [
                                sym("$x1"),
                                25,
                                [
                                    [sym("dptr"), 0, sym("v0")],
                                    [sym("dptr"), 16, sym("v1")],
                                    [sym("de"), 0, sym("v2")],
                                    [sym("de"), 16, sym("v3")]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("de"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("dp"), [sym("-"), sym("cnt"), 16]]]],
                                [sym("se"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("-"), sym("cnt"), 16]]]],
                                [sym("$x1"), 24, [[sym("v0"), sym("sptr"), 0], [sym("v1"), sym("se"), 0]]]
                            ],
                            [sym("$x1"), 25, [[sym("dptr"), 0, sym("v0")], [sym("de"), 0, sym("v1")]]]
                        ]
                    ]
                ]
            ]
        ],
        [sym("portable"), [sym("memcpy"), sym("dptr"), sym("sptr"), sym("cnt")]]
    ], [
        sym("if"),
        [sym("u>="), sym("cnt"), 8],
        [
            sym("let"),
            [[sym("t1"), sym("i64"), [sym("-"), sym("cnt"), 8]]],
            [sym("store"), sym("i64"), sym("dptr"), 0, [sym("load"), sym("i64"), sym("sptr"), 0]],
            [
                sym("store"),
                sym("i64"),
                sym("dptr"),
                sym("t1"),
                [sym("load"), sym("i64"), sym("sptr"), sym("t1")]
            ]
        ],
        [
            sym("if"),
            [sym("u>="), sym("cnt"), 4],
            [
                sym("let"),
                [[sym("t1"), sym("i64"), [sym("-"), sym("cnt"), 4]]],
                [sym("store"), sym("i32"), sym("dptr"), 0, [sym("load"), sym("i32"), sym("sptr"), 0]],
                [
                    sym("store"),
                    sym("i32"),
                    sym("dptr"),
                    sym("t1"),
                    [sym("load"), sym("i32"), sym("sptr"), sym("t1")]
                ]
            ],
            [
                sym("if"),
                [sym("u>="), sym("cnt"), 2],
                [
                    sym("let"),
                    [[sym("t1"), sym("i64"), [sym("-"), sym("cnt"), 2]]],
                    [sym("store"), sym("i16"), sym("dptr"), 0, [sym("load"), sym("i16"), sym("sptr"), 0]],
                    [
                        sym("store"),
                        sym("i16"),
                        sym("dptr"),
                        sym("t1"),
                        [sym("load"), sym("i16"), sym("sptr"), sym("t1")]
                    ]
                ],
                [sym("store"), sym("i8"), sym("dptr"), 0, [sym("load"), sym("i8"), sym("sptr"), 0]]
            ]
        ]
    ]]], [sym("ret"), [sym("i64->val"), sym("dw")]]]]]]

# Wave 1 fd/media/u8-vec AIR routine bundle part 7.
# local
def xa_air_rt_w1f_part_07():
    return [
        [
            sym("routine"),
            "rt_w1f_u8_fill",
            [
                [sym("dst"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("cnt_v"), sym("val")],
                [sym("byte_v"), sym("val")],
                [sym("affine"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("dw"), sym("i64"), [sym("val->i64"), sym("dst")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("dw"), 7], 5],
                    [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], -5], 248], 248],
                    [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("and"), [sym("or"), [sym("val->i64"), sym("off_v")], [sym("val->i64"), sym("cnt_v")]], 7],
                        0
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("let"),
                    [
                        [sym("$x1"), 37, [[sym("off"), sym("off_v")], [sym("cnt"), sym("cnt_v")]]],
                        [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("off"), sym("dlen")],
                            [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("off")]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("byte_v")], 7], 0],
                        [sym("tailcall"), "rt_w1d_err_not_num_val"]
                    ],
                    [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
                    [
                        sym("let"),
                        [
                            [sym("bv"), sym("i8"), [sym("trunc"), sym("i8"), [sym("sar"), [sym("val->i64"), sym("byte_v")], 3]]],
                            [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                            [sym("obj"), sym("i64"), 0]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("affine"), 0],
                                [sym("!="), sym("sb"), 2],
                                [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("dst")], 5]], 1]
                            ],
                            [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("dst")], 5]],
                            [
                                sym("let"),
                                [[sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("dlen"), 23], -8]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sb"), 2],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_sb_charge",
                                        [sym("+"), 1, [sym("+"), [sym("shr"), sym("total"), 6], [sym("shr"), sym("cnt"), 6]]]
                                    ]
                                ],
                                [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                                [
                                    sym("let"),
                                    [[sym("dsrc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dst")], 5]]],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), [sym("+"), sym("obj"), 8]],
                                        [sym("i64->ptr"), [sym("+"), sym("dsrc"), 8]],
                                        [sym("-"), sym("total"), 8]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("obj")],
                                        0,
                                        [sym("or"), [sym("shl"), sym("total"), 8], 248]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("dp"), sym("i64"), [sym("+"), [sym("+"), sym("obj"), 16], sym("off")]],
                                [sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("obj"), 5]]]
                            ],
                            [
                                sym("if"),
                                [sym("u>"), sym("cnt"), 128],
                                [
                                    sym("tailcall"),
                                    "rt_w1f_u8_fill_avx_ret",
                                    sym("res"),
                                    sym("dp"),
                                    [sym("zext"), sym("i64"), sym("bv")],
                                    sym("cnt")
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_w1f_u8_fill_short",
                                    sym("res"),
                                    sym("dp"),
                                    [sym("zext"), sym("i64"), sym("bv")],
                                    sym("cnt")
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_u8_vec_fill",
            [
                [sym("dst"), sym("val")],
                [sym("off"), sym("val")],
                [sym("cnt"), sym("val")],
                [sym("b"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off"), sym("cnt"), sym("b"), 0]
        ],
        [
            sym("routine"),
            "rt_fbip_u8_vec_fill",
            [
                [sym("dst"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("cnt_v"), sym("val")],
                [sym("byte_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("$x1"),
                        44,
                        [
                            [sym("dw"), sym("dst")],
                            [sym("wo"), sym("off_v")],
                            [sym("wc"), sym("cnt_v")],
                            [sym("wb"), sym("byte_v")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("dw"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], -5], 248], 248],
                        [sym("!="), [sym("and"), [sym("or"), [sym("or"), sym("wo"), sym("wc")], sym("wb")], 7], 0]
                    ],
                    [sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off_v"), sym("cnt_v"), sym("byte_v"), 1]
                ],
                [
                    sym("let"),
                    [
                        [sym("off"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("cnt"), sym("i64"), [sym("sar"), sym("wc"), 3]],
                        [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("off"), sym("dlen")],
                            [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("off")]]
                        ],
                        [sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off_v"), sym("cnt_v"), sym("byte_v"), 1]
                    ],
                    [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
                    [
                        sym("let"),
                        [[sym("obj0"), sym("i64"), [sym("-"), sym("dw"), 5]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("u<"), sym("obj0"), [sym("tc-load"), sym("nursery-start")]],
                                [sym("u<"), sym("obj0"), [sym("tc-load"), sym("arena-base")]],
                                [sym("u>="), sym("obj0"), [sym("tc-load"), sym("nursery-end")]]
                            ],
                            [sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off_v"), sym("cnt_v"), sym("byte_v"), 1]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("dp"), sym("i64"), [sym("+"), [sym("+"), sym("dw"), 11], sym("off")]],
                            [sym("bv"), sym("i64"), [sym("and"), [sym("sar"), sym("wb"), 3], 255]]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), sym("cnt"), 128],
                            [sym("tailcall"), "rt_w1f_u8_fill_avx_ret", sym("dst"), sym("dp"), sym("bv"), sym("cnt")],
                            [sym("tailcall"), "rt_w1f_u8_fill_short", sym("dst"), sym("dp"), sym("bv"), sym("cnt")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1f_u8_eq_range_sb",
            [
                [sym("a"), sym("val")],
                [sym("aoff"), sym("i64")],
                [sym("b"), sym("val")],
                [sym("boff"), sym("i64")],
                [sym("cnt"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("cnt"), 6]]],
            [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), [sym("true")]]],
            [
                sym("let"),
                [
                    [sym("aw"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("bw"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("aw"), sym("bw")], [sym("=="), sym("aoff"), sym("boff")]],
                    [sym("ret"), [sym("true")]]
                ],
                [
                    sym("tailcall"),
                    "rt_w1d_eq_bytes_val",
                    [sym("+"), [sym("+"), sym("aw"), 11], sym("aoff")],
                    sym("cnt"),
                    [sym("+"), [sym("+"), sym("bw"), 11], sym("boff")],
                    sym("cnt")
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_u8_vec_eq_range",
            [
                [sym("a"), sym("val")],
                [sym("aoff_v"), sym("val")],
                [sym("b"), sym("val")],
                [sym("boff_v"), sym("val")],
                [sym("cnt_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("aw"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("bw"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("or"), [sym("and"), sym("aw"), 7], [sym("shl"), [sym("and"), sym("bw"), 7], 3]],
                        45
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("aw"), 7], 5],
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], -5], 248], 248]
                        ],
                        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("aw")],
                        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("bw")]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [
                            sym("or"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], -5], 248],
                            [sym("shl"), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bw")], -5], 248], 8]
                        ],
                        63736
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_err_not_u8v_val",
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], -5], 248], 248],
                            sym("aw"),
                            sym("bw")
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [
                            sym("and"),
                            [
                                sym("or"),
                                [sym("val->i64"), sym("aoff_v")],
                                [sym("or"), [sym("val->i64"), sym("boff_v")], [sym("val->i64"), sym("cnt_v")]]
                            ],
                            7
                        ],
                        0
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("$x1"),
                            37,
                            [[sym("aoff"), sym("aoff_v")], [sym("boff"), sym("boff_v")], [sym("cnt"), sym("cnt_v")]]
                        ],
                        [sym("alen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], 3]],
                        [sym("blen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bw")], 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("aoff"), sym("alen")],
                            [sym("u>"), sym("boff"), sym("blen")],
                            [sym("u>"), sym("cnt"), [sym("-"), sym("alen"), sym("aoff")]],
                            [sym("u>"), sym("cnt"), [sym("-"), sym("blen"), sym("boff")]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("tailcall"), "rt_w1f_u8_eq_range_sb", sym("a"), sym("aoff"), sym("b"), sym("boff"), sym("cnt")]
                    ],
                    [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), [sym("true")]]],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("aw"), sym("bw")], [sym("=="), sym("aoff"), sym("boff")]],
                        [sym("ret"), [sym("true")]]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("pa"), sym("i64"), [sym("+"), [sym("+"), sym("aw"), 11], sym("aoff")]],
                            [sym("pb"), sym("i64"), [sym("+"), [sym("+"), sym("bw"), 11], sym("boff")]]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("x86-64"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym(">="), sym("cnt"), 64],
                                        [
                                            sym("!="),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                            0
                                        ]
                                    ],
                                    [
                                        sym("tailcall"),
                                        "rt_w1x_eq_bytes_avx_val",
                                        [sym("i64->ptr"), sym("pa")],
                                        [sym("i64->ptr"), sym("pb")],
                                        sym("cnt")
                                    ]
                                ],
                                [sym("tailcall"), "rt_w1d_eq_bytes_val", sym("pa"), sym("cnt"), sym("pb"), sym("cnt")]
                            ],
                            [
                                sym("portable"),
                                [sym("tailcall"), "rt_w1d_eq_bytes_val", sym("pa"), sym("cnt"), sym("pb"), sym("cnt")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [sym("routine"), "rt_w1f_clone_u8v", 12, sym("dlen"), 248],
        [sym("routine"), "rt_w1f_clone_i32v", 12, [sym("shl"), sym("dlen"), 2], 184],
        [
            sym("routine"),
            "rt_w1f_u8_byte_op_sw",
            [
                [sym("op"), sym("i64")],
                [sym("dp"), sym("i64")],
                [sym("ap"), sym("i64")],
                [sym("bp"), sym("i64")],
                [sym("cnt"), sym("i64")],
                [sym("bwd"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("i"), sym("i64"), [sym("if"), [sym("!="), sym("bwd"), 0], [sym("-"), sym("cnt"), 1], 0]],
                    [sym("step"), sym("i64"), [sym("if"), [sym("!="), sym("bwd"), 0], -1, 1]],
                    [sym("rem"), sym("i64"), sym("cnt")]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("rem"), 0],
                    [
                        sym("let*"),
                        [
                            [
                                sym("x"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ap")], sym("i")]]
                            ],
                            [
                                sym("y"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("bp")], sym("i")]]
                            ],
                            [
                                sym("r"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("op"), 0],
                                    [sym("+"), sym("x"), sym("y")],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("op"), 1],
                                        [sym("-"), sym("x"), sym("y")],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("op"), 2],
                                            [sym("shr"), [sym("+"), sym("x"), sym("y")], 1],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("op"), 3],
                                                [
                                                    sym("if"),
                                                    [sym(">="), sym("x"), sym("y")],
                                                    [sym("-"), sym("x"), sym("y")],
                                                    [sym("-"), sym("y"), sym("x")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("op"), 4],
                                                    [sym("if"), [sym("<"), sym("x"), sym("y")], sym("x"), sym("y")],
                                                    [sym("if"), [sym(">"), sym("x"), sym("y")], sym("x"), sym("y")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("dp")],
                            sym("i"),
                            [sym("trunc"), sym("i8"), sym("r")]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("step")]],
                    [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1]]
                ]
            ]
        ]
    ]

# Wave 1 fd/media/u8-vec AIR routine bundle part 8.
# local
def xa_air_rt_w1f_part_08():
    return [[sym("routine"), "rt_w1f_u8_byte_op", [
        [sym("op_v"), sym("val")],
        [sym("dst"), sym("val")],
        [sym("doff_v"), sym("val")],
        [sym("a"), sym("val")],
        [sym("aoff_v"), sym("val")],
        [sym("b"), sym("val")],
        [sym("boff_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("affine"), sym("i64")]
    ], sym("->"), [sym("val")], [sym("let"), [[sym("$x1"), 44, [[sym("dw"), sym("dst")], [sym("aw"), sym("a")], [sym("bw"), sym("b")]]]], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("dw"), 7], 5],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], -5], 248], 248]
        ],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
    ], [sym("let"), [
        [sym("atg"), sym("i64"), [sym("and"), sym("aw"), 7]],
        [sym("btg"), sym("i64"), [sym("and"), sym("bw"), 7]]
    ], [
        sym("if"),
        [
            sym("and"),
            [sym("!="), sym("atg"), 2],
            [
                sym("or"),
                [sym("!="), sym("atg"), 5],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], -5], 248], 248]
            ]
        ],
        [sym("tailcall"), "rt_err_type_val"]
    ], [
        sym("if"),
        [
            sym("and"),
            [sym("!="), sym("btg"), 2],
            [
                sym("or"),
                [sym("!="), sym("btg"), 5],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bw")], -5], 248], 248]
            ]
        ],
        [sym("tailcall"), "rt_err_type_val"]
    ], [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("op_v")], 7], 0],
        [sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], [
        sym("if"),
        [
            sym("!="),
            [
                sym("and"),
                [
                    sym("or"),
                    [sym("val->i64"), sym("doff_v")],
                    [
                        sym("or"),
                        [sym("val->i64"), sym("aoff_v")],
                        [sym("or"), [sym("val->i64"), sym("boff_v")], [sym("val->i64"), sym("cnt_v")]]
                    ]
                ],
                7
            ],
            0
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [
        sym("let*"),
        [
            [
                sym("$x1"),
                37,
                [
                    [sym("op"), sym("op_v")],
                    [sym("doff"), sym("doff_v")],
                    [sym("aoff"), sym("aoff_v")],
                    [sym("boff"), sym("boff_v")],
                    [sym("cnt"), sym("cnt_v")]
                ]
            ],
            [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]],
            [
                sym("alen"),
                sym("i64"),
                [
                    sym("if"),
                    [sym("=="), sym("atg"), 2],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], 6],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], 3]
                ]
            ],
            [
                sym("blen"),
                sym("i64"),
                [
                    sym("if"),
                    [sym("=="), sym("btg"), 2],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bw")], 6],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bw")], 3]
                ]
            ],
            [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
        ],
        [
            sym("if"),
            [
                sym("or"),
                [sym("u>"), sym("op"), 5],
                [sym("u>"), sym("doff"), sym("dlen")],
                [sym("u>"), sym("aoff"), sym("alen")],
                [sym("u>"), sym("boff"), sym("blen")],
                [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("doff")]],
                [sym("u>"), sym("cnt"), [sym("-"), sym("alen"), sym("aoff")]],
                [sym("u>"), sym("cnt"), [sym("-"), sym("blen"), sym("boff")]]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
        [
            sym("if"),
            [sym("=="), sym("sb"), 2],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("cnt"), 6]]]
        ],
        [
            sym("let*"),
            [
                [
                    sym("bwd_a"),
                    sym("i64"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("dw"), sym("aw")],
                            [sym("u<"), sym("aoff"), sym("doff")],
                            [sym("u<"), [sym("-"), sym("doff"), sym("aoff")], sym("cnt")]
                        ],
                        1,
                        0
                    ]
                ],
                [
                    sym("fwd_a"),
                    sym("i64"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("dw"), sym("aw")],
                            [sym("u<"), sym("doff"), sym("aoff")],
                            [sym("u<"), [sym("-"), sym("aoff"), sym("doff")], sym("cnt")]
                        ],
                        1,
                        0
                    ]
                ],
                [
                    sym("bwd_b"),
                    sym("i64"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("dw"), sym("bw")],
                            [sym("u<"), sym("boff"), sym("doff")],
                            [sym("u<"), [sym("-"), sym("doff"), sym("boff")], sym("cnt")]
                        ],
                        1,
                        0
                    ]
                ],
                [
                    sym("fwd_b"),
                    sym("i64"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("dw"), sym("bw")],
                            [sym("u<"), sym("doff"), sym("boff")],
                            [sym("u<"), [sym("-"), sym("boff"), sym("doff")], sym("cnt")]
                        ],
                        1,
                        0
                    ]
                ],
                [sym("any_bwd"), sym("i64"), [sym("or"), sym("bwd_a"), sym("bwd_b")]],
                [sym("any_fwd"), sym("i64"), [sym("or"), sym("fwd_a"), sym("fwd_b")]],
                [sym("conflict"), sym("i64"), [sym("and"), sym("any_bwd"), sym("any_fwd")]],
                [
                    sym("in_p"),
                    sym("i64"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("affine"), 0],
                            [sym("!="), sym("sb"), 2],
                            [sym("=="), sym("conflict"), 0],
                            [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), sym("dw"), 5]], 1]
                        ],
                        1,
                        0
                    ]
                ],
                [
                    sym("out"),
                    sym("val"),
                    [
                        sym("if"),
                        [sym("!="), sym("in_p"), 0],
                        sym("dst"),
                        [sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                    ]
                ],
                [sym("dp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("out")], 11], sym("doff")]],
                [
                    sym("ap"),
                    sym("i64"),
                    [
                        sym("+"),
                        [sym("+"), [sym("val->i64"), sym("a")], [sym("if"), [sym("=="), sym("atg"), 2], 14, 11]],
                        sym("aoff")
                    ]
                ],
                [
                    sym("bp"),
                    sym("i64"),
                    [
                        sym("+"),
                        [sym("+"), [sym("val->i64"), sym("b")], [sym("if"), [sym("=="), sym("btg"), 2], 14, 11]],
                        sym("boff")
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("and"), [sym("!="), sym("in_p"), 0], [sym("!="), sym("any_bwd"), 0]],
                [
                    sym("progn"),
                    [
                        sym("call-void"),
                        "rt_w1f_u8_byte_op_sw",
                        sym("op"),
                        sym("dp"),
                        sym("ap"),
                        sym("bp"),
                        sym("cnt"),
                        1
                    ],
                    [sym("ret"), sym("out")]
                ]
            ],
            [
                sym("let"),
                [[sym("done"), sym("i64"), 0]],
                [
                    sym("impl"),
                    [
                        sym("wasm32"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">="), sym("cnt"), 16],
                                [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                            ],
                            [
                                sym("progn"),
                                [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -16]],
                                [sym("call"), "rt_r4_byte_op_hw", sym("op"), sym("dp"), sym("ap"), sym("bp"), sym("done"), 1]
                            ]
                        ]
                    ],
                    [sym("windows"), [sym("progn")]],
                    [
                        sym("aarch64"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">="), sym("cnt"), 16],
                                [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                            ],
                            [
                                sym("progn"),
                                [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -16]],
                                [sym("call"), "rt_r4_byte_op_hw", sym("op"), sym("dp"), sym("ap"), sym("bp"), sym("done"), 1]
                            ]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("if"),
                            [sym(">="), sym("cnt"), 16],
                            [
                                sym("let"),
                                [[sym("fl"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), [sym("and"), sym("fl"), 4], 0], [sym(">="), sym("cnt"), 32]],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -32]],
                                        [sym("call"), "rt_r4_byte_op_hw", sym("op"), sym("dp"), sym("ap"), sym("bp"), sym("done"), 2]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("fl"), 8], 0],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -16]],
                                            [sym("call"), "rt_r4_byte_op_hw", sym("op"), sym("dp"), sym("ap"), sym("bp"), sym("done"), 1]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("done"), sym("cnt")],
                    [
                        sym("call-void"),
                        "rt_w1f_u8_byte_op_sw",
                        sym("op"),
                        [sym("+"), sym("dp"), sym("done")],
                        [sym("+"), sym("ap"), sym("done")],
                        [sym("+"), sym("bp"), sym("done")],
                        [sym("-"), sym("cnt"), sym("done")],
                        0
                    ]
                ],
                [sym("ret"), sym("out")]
            ]
        ]
    ]]]], [
        sym("routine"),
        "rt_w1f_u8_lut256",
        [
            [sym("dst"), sym("val")],
            [sym("doff_v"), sym("val")],
            [sym("src"), sym("val")],
            [sym("soff_v"), sym("val")],
            [sym("lut"), sym("val")],
            [sym("cnt_v"), sym("val")],
            [sym("affine"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [[sym("$x1"), 44, [[sym("dw"), sym("dst")], [sym("sw"), sym("src")], [sym("lw"), sym("lut")]]]],
            [sym("$x1"), 22, [[sym("dw")], [sym("sw")], [sym("lw")]]],
            [
                sym("if"),
                [
                    sym("!="),
                    [
                        sym("and"),
                        [
                            sym("or"),
                            [sym("val->i64"), sym("doff_v")],
                            [sym("or"), [sym("val->i64"), sym("soff_v")], [sym("val->i64"), sym("cnt_v")]]
                        ],
                        7
                    ],
                    0
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x1"),
                        37,
                        [[sym("doff"), sym("doff_v")], [sym("soff"), sym("soff_v")], [sym("cnt"), sym("cnt_v")]]
                    ],
                    [
                        sym("$x1"),
                        36,
                        [[sym("dlen"), sym("dw"), 3], [sym("slen"), sym("sw"), 3], [sym("llen"), sym("lw"), 3]]
                    ],
                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u<"), sym("llen"), 256],
                        [sym("u>"), sym("doff"), sym("dlen")],
                        [sym("u>"), sym("soff"), sym("slen")],
                        [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("doff")]],
                        [sym("u>"), sym("cnt"), [sym("-"), sym("slen"), sym("soff")]]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
                [
                    sym("if"),
                    [sym("=="), sym("sb"), 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("cnt"), 6]]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("ov_lut"),
                            sym("i64"),
                            [sym("if"), [sym("and"), [sym("=="), sym("dw"), sym("lw")], [sym("u<"), sym("doff"), 256]], 1, 0]
                        ],
                        [
                            sym("ov_src"),
                            sym("i64"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("dw"), sym("sw")],
                                    [sym("u<"), sym("soff"), sym("doff")],
                                    [sym("u<"), [sym("-"), sym("doff"), sym("soff")], sym("cnt")]
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            sym("in_p"),
                            sym("i64"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("affine"), 0],
                                    [sym("!="), sym("sb"), 2],
                                    [sym("=="), sym("ov_lut"), 0],
                                    [sym("=="), sym("ov_src"), 0],
                                    [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), sym("dw"), 5]], 1]
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            sym("out"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("!="), sym("in_p"), 0],
                                sym("dst"),
                                [sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                            ]
                        ],
                        [sym("dp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("out")], 11], sym("doff")]],
                        [sym("sp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("src")], 11], sym("soff")]],
                        [sym("lp"), sym("i64"), [sym("+"), [sym("val->i64"), sym("lut")], 11]],
                        [sym("i"), sym("i64"), 0],
                        [sym("lim8"), sym("i64"), [sym("and"), sym("cnt"), -8]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("lim8")],
                        [
                            sym("let"),
                            [
                                [sym("sptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sp"), sym("i")]]],
                                [sym("dptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("dp"), sym("i")]]],
                                [sym("lptr"), sym("ptr"), [sym("i64->ptr"), sym("lp")]]
                            ],
                            [sym("$x1"), 21, [[0], [1], [2], [3], [4], [5], [6], [7]]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("cnt")],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("dp")],
                            sym("i"),
                            [
                                sym("load"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("lp")],
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp")], sym("i")]]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1f_u8_swizzle4_sw",
        [
            [sym("dp"), sym("i64")],
            [sym("sp"), sym("i64")],
            [sym("perm"), sym("i64")],
            [sym("cnt"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [sym("s0"), sym("i64"), [sym("and"), sym("perm"), 7]],
                [sym("s1"), sym("i64"), [sym("and"), [sym("shr"), sym("perm"), 3], 7]],
                [sym("s2"), sym("i64"), [sym("and"), [sym("shr"), sym("perm"), 6], 7]],
                [sym("s3"), sym("i64"), [sym("and"), [sym("shr"), sym("perm"), 9], 7]],
                [sym("i"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                    sym("let*"),
                    [
                        [sym("off"), sym("i64"), [sym("shl"), sym("i"), 2]],
                        [sym("sptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sp"), sym("off")]]],
                        [sym("dptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("dp"), sym("off")]]],
                        [
                            sym("$x1"),
                            40,
                            [[sym("b0"), sym("s0")], [sym("b1"), sym("s1")], [sym("b2"), sym("s2")], [sym("b3"), sym("s3")]]
                        ]
                    ],
                    [sym("store"), sym("i8"), sym("dptr"), 0, sym("b0")],
                    [sym("store"), sym("i8"), sym("dptr"), 1, sym("b1")],
                    [sym("store"), sym("i8"), sym("dptr"), 2, sym("b2")],
                    [sym("store"), sym("i8"), sym("dptr"), 3, sym("b3")]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ]
        ]
    ], [sym("routine"), "rt_w1f_u8_swizzle4", [
        [sym("dst"), sym("val")],
        [sym("doff_v"), sym("val")],
        [sym("src"), sym("val")],
        [sym("soff_v"), sym("val")],
        [sym("perm_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("affine"), sym("i64")]
    ], sym("->"), [sym("val")], [
        sym("let"),
        [
            [sym("dw"), sym("i64"), [sym("val->i64"), sym("dst")]],
            [sym("sw"), sym("i64"), [sym("val->i64"), sym("src")]]
        ],
        [sym("$x1"), 22, [[sym("dw")], [sym("sw")]]],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("perm_v")], 7], 0],
            [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
            sym("if"),
            [
                sym("!="),
                [
                    sym("and"),
                    [
                        sym("or"),
                        [sym("val->i64"), sym("doff_v")],
                        [sym("or"), [sym("val->i64"), sym("soff_v")], [sym("val->i64"), sym("cnt_v")]]
                    ],
                    7
                ],
                0
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
            sym("let*"),
            [
                [
                    sym("$x1"),
                    37,
                    [
                        [sym("doff"), sym("doff_v")],
                        [sym("soff"), sym("soff_v")],
                        [sym("perm"), sym("perm_v")],
                        [sym("cnt"), sym("cnt_v")]
                    ]
                ],
                [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]],
                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], 3]],
                [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("shr"), sym("perm"), 12], 0],
                    [sym("u>"), [sym("and"), sym("perm"), 7], 5],
                    [sym("u>"), [sym("and"), [sym("shr"), sym("perm"), 3], 7], 5],
                    [sym("u>"), [sym("and"), [sym("shr"), sym("perm"), 6], 7], 5],
                    [sym("u>"), [sym("and"), [sym("shr"), sym("perm"), 9], 7], 5],
                    [sym("u>"), sym("doff"), sym("dlen")],
                    [sym("u>"), sym("soff"), sym("slen")],
                    [sym("u>"), sym("cnt"), [sym("shr"), [sym("-"), sym("dlen"), sym("doff")], 2]],
                    [sym("u>"), sym("cnt"), [sym("shr"), [sym("-"), sym("slen"), sym("soff")], 2]]
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
            [
                sym("if"),
                [sym("=="), sym("sb"), 2],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), [sym("shl"), sym("cnt"), 2], 6]]]
            ],
            [
                sym("let*"),
                [
                    [sym("nb"), sym("i64"), [sym("shl"), sym("cnt"), 2]],
                    [
                        sym("ov"),
                        sym("i64"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("dw"), sym("sw")],
                                [sym("!="), sym("doff"), sym("soff")],
                                [
                                    sym("if"),
                                    [sym("u<"), sym("doff"), sym("soff")],
                                    [sym("u<"), [sym("-"), sym("soff"), sym("doff")], sym("nb")],
                                    [sym("u<"), [sym("-"), sym("doff"), sym("soff")], sym("nb")]
                                ]
                            ],
                            1,
                            0
                        ]
                    ],
                    [
                        sym("in_p"),
                        sym("i64"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("affine"), 0],
                                [sym("!="), sym("sb"), 2],
                                [sym("=="), sym("ov"), 0],
                                [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), sym("dw"), 5]], 1]
                            ],
                            1,
                            0
                        ]
                    ],
                    [
                        sym("out"),
                        sym("val"),
                        [
                            sym("if"),
                            [sym("!="), sym("in_p"), 0],
                            sym("dst"),
                            [sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                        ]
                    ],
                    [sym("dp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("out")], 11], sym("doff")]],
                    [sym("sp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("src")], 11], sym("soff")]],
                    [sym("done"), sym("i64"), 0]
                ],
                [
                    sym("impl"),
                    [
                        sym("wasm32"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">="), sym("cnt"), 4],
                                [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                            ],
                            [
                                sym("progn"),
                                [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -4]],
                                [sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                            ]
                        ]
                    ],
                    [sym("windows"), [sym("progn")]],
                    [
                        sym("aarch64"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">="), sym("cnt"), 4],
                                [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                            ],
                            [
                                sym("progn"),
                                [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -4]],
                                [sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                            ]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("if"),
                            [sym(">="), sym("cnt"), 4],
                            [
                                sym("let"),
                                [[sym("fl"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), [sym("and"), sym("fl"), 4], 0], [sym(">="), sym("cnt"), 8]],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -8]],
                                        [sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 2]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("fl"), 8], 0],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -4]],
                                            [sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("done"), sym("cnt")],
                    [
                        sym("call-void"),
                        "rt_w1f_u8_swizzle4_sw",
                        [sym("+"), sym("dp"), [sym("shl"), sym("done"), 2]],
                        [sym("+"), sym("sp"), [sym("shl"), sym("done"), 2]],
                        sym("perm"),
                        [sym("-"), sym("cnt"), sym("done")]
                    ]
                ],
                [sym("ret"), sym("out")]
            ]
        ]
    ]]]

# Wave 1 fd/media/u8-vec AIR routine bundle part 9.
# local
def xa_air_rt_w1f_part_09():
    return [[
        sym("routine"),
        "rt_mut_bytes_swizzle4",
        [
            [sym("dst"), sym("val")],
            [sym("doff_v"), sym("val")],
            [sym("src"), sym("val")],
            [sym("soff_v"), sym("val")],
            [sym("perm_v"), sym("val")],
            [sym("cnt_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("perm_v")], 7], 0],
            [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
            sym("if"),
            [
                sym("!="),
                [
                    sym("and"),
                    [
                        sym("or"),
                        [sym("val->i64"), sym("doff_v")],
                        [sym("or"), [sym("val->i64"), sym("soff_v")], [sym("val->i64"), sym("cnt_v")]]
                    ],
                    7
                ],
                0
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
            sym("let-mv"),
            [[sym("dbase"), sym("i64")], [sym("dlen"), sym("i64")]],
            [sym("call"), "rt_mut_bytes_resolve", sym("dst")],
            [
                sym("let-mv"),
                [[sym("sbase"), sym("i64")], [sym("slen"), sym("i64")]],
                [sym("call"), "rt_mut_bytes_src_resolve", sym("src")],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x1"),
                            37,
                            [
                                [sym("doff"), sym("doff_v")],
                                [sym("soff"), sym("soff_v")],
                                [sym("perm"), sym("perm_v")],
                                [sym("cnt"), sym("cnt_v")]
                            ]
                        ],
                        [sym("nb"), sym("i64"), [sym("shl"), sym("cnt"), 2]],
                        [sym("dp"), sym("i64"), [sym("+"), sym("dbase"), sym("doff")]],
                        [sym("sp"), sym("i64"), [sym("+"), sym("sbase"), sym("soff")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("shr"), sym("perm"), 12], 0],
                            [sym("u>"), [sym("and"), sym("perm"), 7], 5],
                            [sym("u>"), [sym("and"), [sym("shr"), sym("perm"), 3], 7], 5],
                            [sym("u>"), [sym("and"), [sym("shr"), sym("perm"), 6], 7], 5],
                            [sym("u>"), [sym("and"), [sym("shr"), sym("perm"), 9], 7], 5],
                            [sym("u>"), sym("doff"), sym("dlen")],
                            [sym("u>"), sym("soff"), sym("slen")],
                            [sym("u>"), sym("cnt"), [sym("shr"), [sym("-"), sym("dlen"), sym("doff")], 2]],
                            [sym("u>"), sym("cnt"), [sym("shr"), [sym("-"), sym("slen"), sym("soff")], 2]],
                            [
                                sym("and"),
                                [sym("!="), sym("dp"), sym("sp")],
                                [
                                    sym("if"),
                                    [sym("u<"), sym("dp"), sym("sp")],
                                    [sym("u<"), [sym("-"), sym("sp"), sym("dp")], sym("nb")],
                                    [sym("u<"), [sym("-"), sym("dp"), sym("sp")], sym("nb")]
                                ]
                            ]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
                    [
                        sym("let"),
                        [[sym("done"), sym("i64"), 0]],
                        [
                            sym("impl"),
                            [
                                sym("wasm32"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym(">="), sym("cnt"), 4],
                                        [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -4]],
                                        [sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                                    ]
                                ]
                            ],
                            [sym("windows"), [sym("progn")]],
                            [
                                sym("aarch64"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym(">="), sym("cnt"), 4],
                                        [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -4]],
                                        [sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                                    ]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("let"),
                                    [[sym("fl"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("cnt"), 8], [sym("!="), [sym("and"), sym("fl"), 4], 0]],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -8]],
                                            [sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 2]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym(">="), sym("cnt"), 4], [sym("!="), [sym("and"), sym("fl"), 8], 0]],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("done"), [sym("and"), sym("cnt"), -4]],
                                                [sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("done"), sym("cnt")],
                            [
                                sym("call-void"),
                                "rt_w1f_u8_swizzle4_sw",
                                [sym("+"), sym("dp"), [sym("shl"), sym("done"), 2]],
                                [sym("+"), sym("sp"), [sym("shl"), sym("done"), 2]],
                                sym("perm"),
                                [sym("-"), sym("cnt"), sym("done")]
                            ]
                        ],
                        [sym("ret"), sym("dst")]
                    ]
                ]
            ]
        ]
    ], [sym("routine"), "rt_mut_bytes_vp8_fancy_strip", [
        [sym("dst"), sym("val")],
        [sym("dbase"), sym("i64")],
        [sym("dlen"), sym("i64")],
        [sym("doff"), sym("i64")],
        [sym("rbase"), sym("i64")],
        [sym("rlen"), sym("i64")],
        [sym("roff"), sym("i64")],
        [sym("pbase"), sym("i64")],
        [sym("plen"), sym("i64")],
        [sym("poff"), sym("i64")],
        [sym("rb"), sym("i64")]
    ], sym("->"), [sym("val")], [sym("attrs"), sym("noguard")], [
        sym("let*"),
        [
            [sym("slot"), sym("i64"), [sym("and"), sym("roff"), 255]],
            [sym("rend"), sym("i64"), [sym("and"), [sym("shr"), sym("roff"), 8], 255]],
            [sym("hnext"), sym("i64"), [sym("and"), [sym("shr"), sym("roff"), 16], 1]],
            [sym("htop"), sym("i64"), [sym("and"), [sym("shr"), sym("roff"), 17], 1]],
            [sym("nf"), sym("i64"), [sym("and"), [sym("shr"), sym("roff"), 18], 1]],
            [sym("yst"), sym("i64"), [sym("shr"), sym("roff"), 24]],
            [sym("uvst"), sym("i64"), sym("poff")]
        ],
        [
            sym("if"),
            [
                sym("or"),
                [sym("<"), sym("roff"), 0],
                [sym("<"), sym("rb"), 1],
                [sym(">"), sym("rb"), 16384],
                [sym("<"), sym("yst"), sym("rb")],
                [sym(">"), sym("yst"), 32768],
                [sym("<"), sym("uvst"), [sym("shr"), [sym("+"), sym("rb"), 1], 1]],
                [sym(">"), sym("uvst"), 16384],
                [sym("<"), sym("slot"), 0],
                [sym(">"), sym("slot"), 1],
                [sym("<"), sym("rend"), 1],
                [sym(">"), sym("rend"), 16],
                [sym("u>"), sym("doff"), sym("dlen")]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
            sym("let*"),
            [
                [sym("dreq"), sym("i64"), [sym("*"), sym("rend"), [sym("shl"), sym("rb"), 2]]],
                [
                    sym("rreq"),
                    sym("i64"),
                    [sym("*"), [sym("+"), [sym("shl"), sym("slot"), 4], sym("rend")], sym("yst")]
                ],
                [sym("preq"), sym("i64"), [sym("*"), 20, sym("uvst")]],
                [sym("dp_b"), sym("i64"), [sym("+"), sym("dbase"), sym("doff")]],
                [
                    sym("yp_b"),
                    sym("i64"),
                    [sym("+"), sym("rbase"), [sym("*"), [sym("shl"), sym("slot"), 4], sym("yst")]]
                ],
                [sym("uv_b"), sym("i64"), sym("pbase")]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("u>"), sym("dreq"), [sym("-"), sym("dlen"), sym("doff")]],
                    [sym("u>"), sym("rreq"), sym("rlen")],
                    [sym("u>"), sym("preq"), sym("plen")],
                    [
                        sym("if"),
                        [sym("u<"), sym("dp_b"), sym("rbase")],
                        [sym("u<"), [sym("-"), sym("rbase"), sym("dp_b")], sym("dreq")],
                        [sym("u<"), [sym("-"), sym("dp_b"), sym("rbase")], sym("rreq")]
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("dp_b"), sym("uv_b")],
                        [sym("u<"), [sym("-"), sym("uv_b"), sym("dp_b")], sym("dreq")],
                        [sym("u<"), [sym("-"), sym("dp_b"), sym("uv_b")], sym("preq")]
                    ]
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("let"),
                [
                    [sym("v_off"), sym("i64"), [sym("*"), 10, sym("uvst")]],
                    [sym("use_avx"), sym("i64"), 0],
                    [sym("r"), sym("i64"), 0]
                ],
                [sym("$x0"), 33, sym("use_avx")],
                [
                    sym("while"),
                    [sym("<"), sym("r"), sym("rend")],
                    [
                        sym("let*"),
                        [
                            [sym("dp_r"), sym("i64"), [sym("+"), sym("dp_b"), [sym("*"), sym("r"), [sym("shl"), sym("rb"), 2]]]],
                            [sym("yp_r"), sym("i64"), [sym("+"), sym("yp_b"), [sym("*"), sym("r"), sym("yst")]]],
                            [
                                sym("u0p"),
                                sym("i64"),
                                [sym("+"), sym("uv_b"), [sym("*"), [sym("+"), 1, [sym("shr"), sym("r"), 1]], sym("uvst")]]
                            ],
                            [
                                sym("dmode"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("nf"), 0],
                                    3,
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), sym("r"), 1], 0],
                                        [sym("if"), [sym("or"), [sym(">"), sym("r"), 0], [sym("!="), sym("htop"), 0]], 2, 0],
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("<"), [sym("+"), sym("r"), 1], sym("rend")], [sym("!="), sym("hnext"), 0]],
                                            1,
                                            0
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("u1p"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("dmode"), 1],
                                    [sym("+"), sym("u0p"), sym("uvst")],
                                    [sym("if"), [sym("=="), sym("dmode"), 2], [sym("-"), sym("u0p"), sym("uvst")], sym("u0p")]
                                ]
                            ],
                            [sym("v0p"), sym("i64"), [sym("+"), sym("u0p"), sym("v_off")]],
                            [sym("v1p"), sym("i64"), [sym("+"), sym("u1p"), sym("v_off")]],
                            [sym("done"), sym("i64"), 0]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("use_avx"), 1],
                            [
                                sym("$x0"),
                                34,
                                [
                                    sym("or"),
                                    10,
                                    [
                                        sym("or"),
                                        [sym("shl"), 15, 4],
                                        [sym("or"), 512, [sym("or"), [sym("shl"), sym("dmode"), 12], [sym("shl"), sym("uvst"), 16]]]
                                    ]
                                ],
                                sym("u0p"),
                                sym("rb")
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("done"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("d2"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym(">"), [sym("+"), sym("done"), 2], sym("rb")],
                                            [sym("-"), sym("rb"), 2],
                                            sym("done")
                                        ]
                                    ]
                                ],
                                [
                                    sym("call-void"),
                                    "rt_w1r5_vp8_fancy_dir_sw",
                                    sym("dp_r"),
                                    sym("yp_r"),
                                    sym("u0p"),
                                    sym("u1p"),
                                    sym("v0p"),
                                    sym("v1p"),
                                    sym("rb"),
                                    0,
                                    2,
                                    sym("nf")
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("+"), sym("d2"), 2], sym("rb")],
                                    [
                                        sym("call-void"),
                                        "rt_w1r5_vp8_fancy_dir_sw",
                                        sym("dp_r"),
                                        sym("yp_r"),
                                        sym("u0p"),
                                        sym("u1p"),
                                        sym("v0p"),
                                        sym("v1p"),
                                        sym("rb"),
                                        [sym("+"), sym("d2"), 2],
                                        sym("rb"),
                                        sym("nf")
                                    ]
                                ]
                            ],
                            [
                                sym("call-void"),
                                "rt_w1r5_vp8_fancy_dir_sw",
                                sym("dp_r"),
                                sym("yp_r"),
                                sym("u0p"),
                                sym("u1p"),
                                sym("v0p"),
                                sym("v1p"),
                                sym("rb"),
                                0,
                                sym("rb"),
                                sym("nf")
                            ]
                        ]
                    ],
                    [sym("set!"), sym("r"), [sym("+"), sym("r"), 1]]
                ],
                [sym("ret"), sym("dst")]
            ]
        ]
    ]], [sym("routine"), "rt_mut_bytes_color_strip420", [
        [sym("dst"), sym("val")],
        [sym("dbase"), sym("i64")],
        [sym("dlen"), sym("i64")],
        [sym("doff"), sym("i64")],
        [sym("rbase"), sym("i64")],
        [sym("rlen"), sym("i64")],
        [sym("roff"), sym("i64")],
        [sym("pbase"), sym("i64")],
        [sym("plen"), sym("i64")],
        [sym("poff"), sym("i64")],
        [sym("rb"), sym("i64")]
    ], sym("->"), [sym("val")], [sym("attrs"), sym("noguard")], [sym("let*"), [
        [sym("r0"), sym("i64"), [sym("and"), sym("roff"), 255]],
        [sym("r1"), sym("i64"), [sym("and"), [sym("shr"), sym("roff"), 8], 255]],
        [sym("hprev"), sym("i64"), [sym("and"), [sym("shr"), sym("roff"), 16], 1]],
        [sym("pw_s"), sym("i64"), [sym("shr"), sym("roff"), 24]],
        [sym("cw_s"), sym("i64"), sym("poff")],
        [sym("nr"), sym("i64"), [sym("-"), sym("r1"), sym("r0")]]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("<"), sym("roff"), 0],
            [sym("<"), sym("rb"), 1],
            [sym(">"), sym("rb"), 65536],
            [sym("<"), sym("pw_s"), sym("rb")],
            [sym(">"), sym("pw_s"), 65536],
            [sym("<"), sym("cw_s"), [sym("shr"), [sym("+"), sym("rb"), 1], 1]],
            [sym(">"), sym("cw_s"), 32768],
            [sym("<"), sym("r0"), 0],
            [sym(">"), sym("r1"), 16],
            [sym("<"), sym("nr"), 0],
            [sym("u>"), sym("doff"), sym("dlen")]
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [
        sym("let*"),
        [
            [sym("dreq"), sym("i64"), [sym("*"), sym("nr"), [sym("*"), sym("rb"), 3]]],
            [sym("rreq"), sym("i64"), [sym("+"), [sym("shl"), sym("pw_s"), 4], [sym("shl"), sym("cw_s"), 4]]],
            [sym("preq"), sym("i64"), [sym("+"), sym("pw_s"), [sym("shl"), sym("cw_s"), 1]]],
            [sym("dp_b"), sym("i64"), [sym("+"), sym("dbase"), sym("doff")]]
        ],
        [
            sym("if"),
            [
                sym("or"),
                [sym("u>"), sym("dreq"), [sym("-"), sym("dlen"), sym("doff")]],
                [sym("u>"), sym("rreq"), sym("rlen")],
                [sym("and"), [sym("!="), sym("hprev"), 0], [sym("u>"), sym("preq"), sym("plen")]],
                [
                    sym("and"),
                    [sym(">"), sym("nr"), 0],
                    [
                        sym("if"),
                        [sym("u<"), sym("dp_b"), sym("rbase")],
                        [sym("u<"), [sym("-"), sym("rbase"), sym("dp_b")], sym("dreq")],
                        [sym("u<"), [sym("-"), sym("dp_b"), sym("rbase")], sym("rreq")]
                    ]
                ],
                [
                    sym("and"),
                    [sym(">"), sym("nr"), 0],
                    [sym("!="), sym("hprev"), 0],
                    [
                        sym("if"),
                        [sym("u<"), sym("dp_b"), sym("pbase")],
                        [sym("u<"), [sym("-"), sym("pbase"), sym("dp_b")], sym("dreq")],
                        [sym("u<"), [sym("-"), sym("dp_b"), sym("pbase")], sym("preq")]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [sym("if"), [sym("=="), sym("nr"), 0], [sym("ret"), sym("dst")]],
        [
            sym("let"),
            [
                [sym("cb_b"), sym("i64"), [sym("+"), sym("rbase"), [sym("shl"), sym("pw_s"), 4]]],
                [
                    sym("cr_b"),
                    sym("i64"),
                    [sym("+"), [sym("+"), sym("rbase"), [sym("shl"), sym("pw_s"), 4]], [sym("shl"), sym("cw_s"), 3]]
                ],
                [sym("use_avx"), sym("i64"), 0],
                [sym("r"), sym("i64"), sym("r0")]
            ],
            [sym("$x0"), 33, sym("use_avx")],
            [
                sym("while"),
                [sym("<"), sym("r"), sym("r1")],
                [
                    sym("let*"),
                    [
                        [
                            sym("dp_r"),
                            sym("i64"),
                            [sym("+"), sym("dp_b"), [sym("*"), [sym("-"), sym("r"), sym("r0")], [sym("*"), sym("rb"), 3]]]
                        ],
                        [sym("yp_r"), sym("i64"), [sym("+"), sym("rbase"), [sym("*"), sym("r"), sym("pw_s")]]],
                        [
                            sym("cb0p"),
                            sym("i64"),
                            [sym("+"), sym("cb_b"), [sym("*"), [sym("shr"), sym("r"), 1], sym("cw_s")]]
                        ],
                        [
                            sym("cr0p"),
                            sym("i64"),
                            [sym("+"), sym("cr_b"), [sym("*"), [sym("shr"), sym("r"), 1], sym("cw_s")]]
                        ],
                        [
                            sym("is_r0p"),
                            sym("i64"),
                            [sym("if"), [sym("and"), [sym("=="), sym("r"), 0], [sym("!="), sym("hprev"), 0]], 1, 0]
                        ],
                        [
                            sym("dmode"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("!="), sym("is_r0p"), 0],
                                3,
                                [
                                    sym("if"),
                                    [sym("=="), [sym("and"), sym("r"), 1], 0],
                                    [sym("if"), [sym(">"), sym("r"), 0], 2, 0],
                                    [sym("if"), [sym("<"), [sym("+"), sym("r"), 1], sym("r1")], 1, 0]
                                ]
                            ]
                        ],
                        [
                            sym("cb1p"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("is_r0p"), 1],
                                [sym("+"), sym("pbase"), sym("pw_s")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("dmode"), 1],
                                    [sym("+"), sym("cb0p"), sym("cw_s")],
                                    [sym("if"), [sym("=="), sym("dmode"), 2], [sym("-"), sym("cb0p"), sym("cw_s")], sym("cb0p")]
                                ]
                            ]
                        ],
                        [
                            sym("cr1p"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("is_r0p"), 1],
                                [sym("+"), [sym("+"), sym("pbase"), sym("pw_s")], sym("cw_s")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("dmode"), 1],
                                    [sym("+"), sym("cr0p"), sym("cw_s")],
                                    [sym("if"), [sym("=="), sym("dmode"), 2], [sym("-"), sym("cr0p"), sym("cw_s")], sym("cr0p")]
                                ]
                            ]
                        ],
                        [sym("done"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("use_avx"), 1], [sym("<"), sym("dmode"), 3]],
                        [
                            sym("$x0"),
                            34,
                            [
                                sym("or"),
                                10,
                                [
                                    sym("or"),
                                    [sym("shl"), 11, 4],
                                    [sym("or"), 512, [sym("or"), [sym("shl"), sym("dmode"), 12], [sym("shl"), sym("cw_s"), 16]]]
                                ]
                            ],
                            sym("cb0p"),
                            sym("rb")
                        ]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("done"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("d2"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym(">"), [sym("+"), sym("done"), 2], sym("rb")],
                                        [sym("-"), sym("rb"), 2],
                                        sym("done")
                                    ]
                                ]
                            ],
                            [
                                sym("call-void"),
                                "rt_w1r5_color420_dir_sw",
                                sym("dp_r"),
                                sym("yp_r"),
                                sym("cb0p"),
                                sym("cb1p"),
                                sym("cr0p"),
                                sym("cr1p"),
                                sym("rb"),
                                0,
                                2
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("+"), sym("d2"), 2], sym("rb")],
                                [
                                    sym("call-void"),
                                    "rt_w1r5_color420_dir_sw",
                                    sym("dp_r"),
                                    sym("yp_r"),
                                    sym("cb0p"),
                                    sym("cb1p"),
                                    sym("cr0p"),
                                    sym("cr1p"),
                                    sym("rb"),
                                    [sym("+"), sym("d2"), 2],
                                    sym("rb")
                                ]
                            ]
                        ],
                        [
                            sym("call-void"),
                            "rt_w1r5_color420_dir_sw",
                            sym("dp_r"),
                            sym("yp_r"),
                            sym("cb0p"),
                            sym("cb1p"),
                            sym("cr0p"),
                            sym("cr1p"),
                            sym("rb"),
                            0,
                            sym("rb")
                        ]
                    ]
                ],
                [sym("set!"), sym("r"), [sym("+"), sym("r"), 1]]
            ],
            [sym("ret"), sym("dst")]
        ]
    ]]]]

# Wave 1 fd/media/u8-vec AIR routine bundle part 10.
# local
def xa_air_rt_w1f_part_10():
    return [[sym("routine"), "rt_mut_bytes_color_conv", 10, [sym("let*"), [
        [
            sym("$x1"),
            37,
            [
                [sym("flt"), sym("flt_v")],
                [sym("bpp"), sym("bpp_v")],
                [sym("doff"), sym("doff_v")],
                [sym("roff"), sym("roff_v")],
                [sym("poff"), sym("poff_v")],
                [sym("rb"), sym("rb_v")]
            ]
        ]
    ], [
        sym("if"),
        [sym("and"), [sym("=="), sym("flt"), 10], [sym("=="), sym("bpp"), 11]],
        [
            sym("tailcall"),
            "rt_mut_bytes_color_strip420",
            sym("dst"),
            sym("dbase"),
            sym("dlen"),
            sym("doff"),
            sym("rbase"),
            sym("rlen"),
            sym("roff"),
            sym("pbase"),
            sym("plen"),
            sym("poff"),
            sym("rb")
        ]
    ], [
        sym("if"),
        [sym("and"), [sym("=="), sym("flt"), 10], [sym("=="), sym("bpp"), 15]],
        [
            sym("tailcall"),
            "rt_mut_bytes_vp8_fancy_strip",
            sym("dst"),
            sym("dbase"),
            sym("dlen"),
            sym("doff"),
            sym("rbase"),
            sym("rlen"),
            sym("roff"),
            sym("pbase"),
            sym("plen"),
            sym("poff"),
            sym("rb")
        ]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("<"), sym("rb"), 0],
            [sym("u>"), sym("doff"), sym("dlen")],
            [sym("u>"), sym("roff"), sym("rlen")],
            [sym("u>"), sym("poff"), sym("plen")]
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [
        sym("let"),
        [[sym("dreq"), sym("i64"), 0], [sym("rreq"), sym("i64"), 0], [sym("preq"), sym("i64"), 0]],
        [
            sym("if"),
            [sym("=="), sym("flt"), 9],
            [
                sym("progn"),
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("bpp"), 3], [sym("!="), sym("bpp"), 4], [sym("!="), sym("bpp"), 5]],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("let"),
                    [[sym("db"), sym("i64"), [sym("if"), [sym("=="), sym("bpp"), 3], 3, 4]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("rb"), [sym("udiv"), [sym("-"), sym("dlen"), sym("doff")], sym("db")]],
                            [sym("u>"), sym("rb"), [sym("-"), sym("rlen"), sym("roff")]],
                            [sym("u>"), sym("rb"), [sym("shr"), [sym("-"), sym("plen"), sym("poff")], 1]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [sym("set!"), sym("dreq"), [sym("*"), sym("rb"), sym("db")]],
                    [sym("set!"), sym("rreq"), sym("rb")],
                    [sym("set!"), sym("preq"), [sym("shl"), sym("rb"), 1]]
                ]
            ],
            [
                sym("if"),
                [sym("=="), sym("flt"), 10],
                [
                    sym("progn"),
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("bpp"), 3], [sym("!="), sym("bpp"), 4], [sym("!="), sym("bpp"), 5]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("cw"), sym("i64"), [sym("shr"), [sym("+"), sym("rb"), 1], 1]],
                            [sym("db"), sym("i64"), [sym("if"), [sym("=="), sym("bpp"), 3], 3, 4]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u>"), sym("rb"), [sym("udiv"), [sym("-"), sym("dlen"), sym("doff")], sym("db")]],
                                [sym("u>"), sym("rb"), [sym("-"), sym("rlen"), sym("roff")]],
                                [sym("u>"), sym("cw"), [sym("shr"), [sym("-"), sym("plen"), sym("poff")], 2]]
                            ],
                            [sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        [sym("set!"), sym("dreq"), [sym("*"), sym("rb"), sym("db")]],
                        [sym("set!"), sym("rreq"), sym("rb")],
                        [sym("set!"), sym("preq"), [sym("shl"), sym("cw"), 2]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("flt"), 11],
                    [
                        sym("progn"),
                        [sym("if"), [sym("!="), sym("bpp"), 3], [sym("tailcall"), "rt_prim_oob_val"]],
                        [
                            sym("let"),
                            [[sym("w2"), sym("i64"), [sym("shr"), sym("rb"), 1]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("u>"), sym("rb"), [sym("udiv"), [sym("-"), sym("rlen"), sym("roff")], 3]],
                                    [sym("u>"), sym("rb"), [sym("udiv"), [sym("-"), sym("plen"), sym("poff")], 3]],
                                    [
                                        sym("u>"),
                                        [sym("+"), [sym("shl"), sym("rb"), 1], [sym("shl"), sym("w2"), 1]],
                                        [sym("-"), sym("dlen"), sym("doff")]
                                    ]
                                ],
                                [sym("tailcall"), "rt_prim_oob_val"]
                            ],
                            [sym("set!"), sym("dreq"), [sym("+"), [sym("shl"), sym("rb"), 1], [sym("shl"), sym("w2"), 1]]],
                            [sym("set!"), sym("rreq"), [sym("*"), sym("rb"), 3]],
                            [sym("set!"), sym("preq"), [sym("*"), sym("rb"), 3]]
                        ]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ]
            ]
        ],
        [sym("if"), [sym("=="), sym("rb"), 0], [sym("ret"), sym("dst")]],
        [
            sym("let"),
            [
                [sym("dp"), sym("i64"), [sym("+"), sym("dbase"), sym("doff")]],
                [sym("rp"), sym("i64"), [sym("+"), sym("rbase"), sym("roff")]],
                [sym("pp"), sym("i64"), [sym("+"), sym("pbase"), sym("poff")]],
                [sym("done"), sym("i64"), 0]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [
                        sym("if"),
                        [sym("u<"), sym("dp"), sym("rp")],
                        [sym("u<"), [sym("-"), sym("rp"), sym("dp")], sym("dreq")],
                        [sym("u<"), [sym("-"), sym("dp"), sym("rp")], sym("rreq")]
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("dp"), sym("pp")],
                        [sym("u<"), [sym("-"), sym("pp"), sym("dp")], sym("dreq")],
                        [sym("u<"), [sym("-"), sym("dp"), sym("pp")], sym("preq")]
                    ]
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("impl"),
                [sym("wasm32"), [sym("progn")]],
                [sym("windows"), [sym("progn")]],
                [sym("aarch64"), [sym("progn")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("fl"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("fl"), 4], 0],
                            [
                                sym("let*"),
                                [
                                    [sym("fbm"), sym("i64"), [sym("or"), sym("flt"), [sym("or"), [sym("shl"), sym("bpp"), 4], 512]]],
                                    [
                                        sym("hd"),
                                        sym("i64"),
                                        [sym("call"), "rt_r5_png_unfilter_hw", sym("fbm"), sym("dp"), sym("rp"), sym("pp"), sym("rb")]
                                    ]
                                ],
                                [sym("if"), [sym(">"), sym("hd"), 0], [sym("set!"), sym("done"), sym("hd")]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("and"), [sym("=="), sym("flt"), 10], [sym(">"), sym("done"), 0]],
                [
                    sym("let"),
                    [
                        [
                            sym("d2"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym(">"), [sym("+"), sym("done"), 2], sym("rb")],
                                [sym("-"), sym("rb"), 2],
                                sym("done")
                            ]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1r5_color_sw",
                        sym("flt"),
                        sym("bpp"),
                        sym("dp"),
                        sym("rp"),
                        sym("pp"),
                        sym("rb"),
                        0,
                        2
                    ],
                    [
                        sym("if"),
                        [sym("<"), [sym("+"), sym("d2"), 2], sym("rb")],
                        [
                            sym("call-void"),
                            "rt_w1r5_color_sw",
                            sym("flt"),
                            sym("bpp"),
                            sym("dp"),
                            sym("rp"),
                            sym("pp"),
                            sym("rb"),
                            [sym("+"), sym("d2"), 2],
                            sym("rb")
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("done"), sym("rb")],
                    [
                        sym("call-void"),
                        "rt_w1r5_color_sw",
                        sym("flt"),
                        sym("bpp"),
                        sym("dp"),
                        sym("rp"),
                        sym("pp"),
                        sym("rb"),
                        sym("done"),
                        sym("rb")
                    ]
                ]
            ],
            [sym("ret"), sym("dst")]
        ]
    ]]], [sym("routine"), "rt_mut_bytes_png_unfilter", 10, [
        sym("let*"),
        [
            [
                sym("$x1"),
                37,
                [
                    [sym("flt"), sym("flt_v")],
                    [sym("bpp"), sym("bpp_v")],
                    [sym("doff"), sym("doff_v")],
                    [sym("roff"), sym("roff_v")],
                    [sym("poff"), sym("poff_v")],
                    [sym("rb"), sym("rb_v")]
                ]
            ],
            [
                sym("bpp_ok"),
                sym("i64"),
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("bpp"), 1],
                        [sym("=="), sym("bpp"), 2],
                        [sym("=="), sym("bpp"), 3],
                        [sym("=="), sym("bpp"), 4],
                        [sym("=="), sym("bpp"), 6],
                        [sym("=="), sym("bpp"), 8]
                    ],
                    1,
                    0
                ]
            ],
            [
                sym("uprev"),
                sym("i64"),
                [sym("if"), [sym("and"), [sym(">="), sym("flt"), 2], [sym("<="), sym("flt"), 4]], 1, 0]
            ]
        ],
        [
            sym("if"),
            [
                sym("or"),
                [sym("u>"), sym("flt"), 6],
                [sym("=="), sym("bpp_ok"), 0],
                [sym("u>"), sym("doff"), sym("dlen")],
                [sym("u>"), sym("rb"), [sym("-"), sym("dlen"), sym("doff")]],
                [sym("u>"), sym("roff"), sym("rlen")],
                [sym("u>"), sym("rb"), [sym("-"), sym("rlen"), sym("roff")]],
                [sym("u>"), sym("poff"), sym("plen")],
                [
                    sym("and"),
                    [sym("!="), sym("uprev"), 0],
                    [sym("u>"), sym("rb"), [sym("-"), sym("plen"), sym("poff")]]
                ]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [sym("if"), [sym("=="), sym("rb"), 0], [sym("ret"), sym("dst")]],
        [
            sym("let"),
            [
                [sym("dp"), sym("i64"), [sym("+"), sym("dbase"), sym("doff")]],
                [sym("rp"), sym("i64"), [sym("+"), sym("rbase"), sym("roff")]],
                [sym("pp"), sym("i64"), [sym("+"), sym("pbase"), sym("poff")]],
                [sym("done"), sym("i64"), 0]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [
                        sym("and"),
                        [sym("!="), sym("uprev"), 0],
                        [
                            sym("if"),
                            [sym("u<"), sym("dp"), sym("pp")],
                            [sym("u<"), [sym("-"), sym("pp"), sym("dp")], sym("rb")],
                            [sym("u<"), [sym("-"), sym("dp"), sym("pp")], sym("rb")]
                        ]
                    ],
                    [
                        sym("and"),
                        [sym("!="), sym("dp"), sym("rp")],
                        [
                            sym("if"),
                            [sym("u<"), sym("dp"), sym("rp")],
                            [sym("u<"), [sym("-"), sym("rp"), sym("dp")], sym("rb")],
                            [sym("u<"), [sym("-"), sym("dp"), sym("rp")], sym("rb")]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("if"),
                [sym("=="), sym("flt"), 0],
                [
                    sym("if"),
                    [sym("=="), sym("dp"), sym("rp")],
                    [sym("set!"), sym("done"), sym("rb")],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u<="), [sym("+"), sym("dp"), sym("rb")], sym("rp")],
                            [sym("u<="), [sym("+"), sym("rp"), sym("rb")], sym("dp")]
                        ],
                        [
                            sym("progn"),
                            [sym("memcpy"), [sym("i64->ptr"), sym("dp")], [sym("i64->ptr"), sym("rp")], sym("rb")],
                            [sym("set!"), sym("done"), sym("rb")]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("disj"),
                            sym("i64"),
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("u<="), [sym("+"), sym("dp"), sym("rb")], sym("rp")],
                                    [sym("u<="), [sym("+"), sym("rp"), sym("rb")], sym("dp")]
                                ],
                                4096,
                                0
                            ]
                        ],
                        [
                            sym("fb"),
                            sym("i64"),
                            [sym("or"), sym("flt"), [sym("or"), [sym("shl"), sym("bpp"), 4], sym("disj")]]
                        ]
                    ],
                    [
                        sym("impl"),
                        [
                            sym("wasm32"),
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 1], 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("hd"),
                                            sym("i64"),
                                            [
                                                sym("call"),
                                                "rt_r5_png_unfilter_hw",
                                                [sym("or"), sym("fb"), 256],
                                                sym("dp"),
                                                sym("rp"),
                                                sym("pp"),
                                                sym("rb")
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym(">"), sym("hd"), 0], [sym("set!"), sym("done"), sym("hd")]]
                                ]
                            ]
                        ],
                        [sym("windows"), [sym("progn")]],
                        [
                            sym("aarch64"),
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("hd"),
                                            sym("i64"),
                                            [
                                                sym("call"),
                                                "rt_r5_png_unfilter_hw",
                                                [sym("or"), sym("fb"), 256],
                                                sym("dp"),
                                                sym("rp"),
                                                sym("pp"),
                                                sym("rb")
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym(">"), sym("hd"), 0], [sym("set!"), sym("done"), sym("hd")]]
                                ]
                            ]
                        ],
                        [
                            sym("portable"),
                            [
                                sym("let"),
                                [[sym("fl"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("fl"), 12], 0],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("hm"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("fl"), 4], 0], 2, 1]],
                                            [
                                                sym("hd"),
                                                sym("i64"),
                                                [
                                                    sym("call"),
                                                    "rt_r5_png_unfilter_hw",
                                                    [sym("or"), sym("fb"), [sym("shl"), sym("hm"), 8]],
                                                    sym("dp"),
                                                    sym("rp"),
                                                    sym("pp"),
                                                    sym("rb")
                                                ]
                                            ]
                                        ],
                                        [sym("if"), [sym(">"), sym("hd"), 0], [sym("set!"), sym("done"), sym("hd")]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("<"), sym("done"), sym("rb")],
                [
                    sym("call-void"),
                    "rt_w1r5_png_unfilter_sw",
                    sym("flt"),
                    sym("bpp"),
                    sym("dp"),
                    sym("rp"),
                    sym("pp"),
                    sym("rb"),
                    sym("done")
                ]
            ],
            [sym("ret"), sym("dst")]
        ]
    ]], [
        sym("routine"),
        "rt_w1r5_nv12_sw",
        [
            [sym("dp"), sym("i64")],
            [sym("yp"), sym("i64")],
            [sym("uvp"), sym("i64")],
            [sym("x0"), sym("i64")],
            [sym("x1"), sym("i64")],
            [sym("subm"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [sym("swap"), sym("i64"), [sym("and"), [sym("shr"), sym("subm"), 1], 1]],
                [sym("full"), sym("i64"), [sym("and"), sym("subm"), 1]],
                [sym("x"), sym("i64"), sym("x0")]
            ],
            [
                sym("while"),
                [sym("<"), sym("x"), sym("x1")],
                [
                    sym("let*"),
                    [
                        [
                            sym("y"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("yp")], sym("x")]]
                        ],
                        [sym("co"), sym("i64"), [sym("and"), sym("x"), -2]],
                        [
                            sym("b0"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("uvp")], sym("co")]]
                        ],
                        [
                            sym("b1"),
                            sym("i64"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("uvp")], [sym("+"), sym("co"), 1]]
                            ]
                        ],
                        [sym("u"), sym("i64"), [sym("if"), [sym("=="), sym("swap"), 0], sym("b0"), sym("b1")]],
                        [sym("v"), sym("i64"), [sym("if"), [sym("=="), sym("swap"), 0], sym("b1"), sym("b0")]],
                        [sym("r"), sym("i64"), 0],
                        [sym("g"), sym("i64"), 0],
                        [sym("b"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("full"), 0],
                        [
                            sym("let"),
                            [[sym("ym"), sym("i64"), [sym("shr"), [sym("*"), sym("y"), 19077], 8]]],
                            [
                                sym("set!"),
                                sym("r"),
                                [
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    [
                                        sym("sar"),
                                        [sym("+"), [sym("+"), sym("ym"), [sym("shr"), [sym("*"), sym("v"), 26149], 8]], -14234],
                                        6
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("g"),
                                [
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    [
                                        sym("sar"),
                                        [
                                            sym("+"),
                                            [
                                                sym("-"),
                                                [sym("-"), sym("ym"), [sym("shr"), [sym("*"), sym("u"), 6419], 8]],
                                                [sym("shr"), [sym("*"), sym("v"), 13320], 8]
                                            ],
                                            8708
                                        ],
                                        6
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b"),
                                [
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    [
                                        sym("sar"),
                                        [sym("+"), [sym("+"), sym("ym"), [sym("shr"), [sym("*"), sym("u"), 33050], 8]], -17685],
                                        6
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("cb"), sym("i64"), [sym("-"), sym("u"), 128]],
                                [sym("cr"), sym("i64"), [sym("-"), sym("v"), 128]]
                            ],
                            [
                                sym("set!"),
                                sym("r"),
                                [
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    [sym("+"), sym("y"), [sym("sar"), [sym("+"), [sym("*"), 91881, sym("cr")], 32768], 16]]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("g"),
                                [
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    [
                                        sym("+"),
                                        sym("y"),
                                        [
                                            sym("sar"),
                                            [sym("+"), [sym("+"), [sym("*"), -22554, sym("cb")], [sym("*"), -46802, sym("cr")]], 32768],
                                            16
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b"),
                                [
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    [sym("+"), sym("y"), [sym("sar"), [sym("+"), [sym("*"), 116130, sym("cb")], 32768], 16]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("dp")],
                        [sym("shl"), sym("x"), 2],
                        [
                            sym("trunc"),
                            sym("i32"),
                            [
                                sym("or"),
                                sym("r"),
                                [sym("or"), [sym("shl"), sym("g"), 8], [sym("or"), [sym("shl"), sym("b"), 16], -16777216]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("x"), [sym("+"), sym("x"), 1]]
                ]
            ],
            [sym("ret")]
        ]
    ]]

# Wave 1 fd/media/u8-vec AIR routine bundle part 11.
# local
def xa_air_rt_w1f_part_11():
    return [[
        sym("routine"),
        "rt_w1r5_nv12_rows",
        [
            [sym("dst"), sym("val")],
            [sym("dp"), sym("i64")],
            [sym("yp"), sym("i64")],
            [sym("up"), sym("i64")],
            [sym("dst_st"), sym("i64")],
            [sym("yst"), sym("i64")],
            [sym("uvst"), sym("i64")],
            [sym("whm"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("w"), sym("i64"), [sym("and"), sym("whm"), 65535]],
                [sym("h"), sym("i64"), [sym("and"), [sym("shr"), sym("whm"), 16], 65535]],
                [sym("subm"), sym("i64"), [sym("-"), [sym("shr"), sym("whm"), 32], 3]],
                [
                    sym("fbm"),
                    sym("i64"),
                    [sym("or"), 10, [sym("or"), [sym("shl"), 13, 4], [sym("or"), 512, [sym("shl"), sym("subm"), 12]]]]
                ],
                [sym("use_hw"), sym("i64"), 0],
                [sym("r"), sym("i64"), 0]
            ],
            [sym("$x0"), 33, sym("use_hw")],
            [
                sym("while"),
                [sym("<"), sym("r"), sym("h")],
                [
                    sym("let*"),
                    [
                        [sym("dp_r"), sym("i64"), [sym("+"), sym("dp"), [sym("*"), sym("r"), sym("dst_st")]]],
                        [sym("yp_r"), sym("i64"), [sym("+"), sym("yp"), [sym("*"), sym("r"), sym("yst")]]],
                        [sym("uvp"), sym("i64"), [sym("+"), sym("up"), [sym("*"), [sym("shr"), sym("r"), 1], sym("uvst")]]],
                        [sym("done"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("use_hw"), 1], [sym(">="), sym("w"), 16]],
                        [
                            sym("impl"),
                            [sym("wasm32"), [sym("progn")]],
                            [sym("windows"), [sym("progn")]],
                            [
                                sym("aarch64"),
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("hd"),
                                            sym("i64"),
                                            [sym("call"), "rt_r5_color_hw", sym("fbm"), sym("dp_r"), sym("yp_r"), sym("uvp"), sym("w")]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">"), sym("hd"), 0], [sym("<="), sym("hd"), sym("w")]],
                                        [sym("set!"), sym("done"), sym("hd")]
                                    ]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("hd"),
                                            sym("i64"),
                                            [sym("call"), "rt_r5_png_unfilter_hw", sym("fbm"), sym("dp_r"), sym("yp_r"), sym("uvp"), sym("w")]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">"), sym("hd"), 0], [sym("<="), sym("hd"), sym("w")]],
                                        [sym("set!"), sym("done"), sym("hd")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("done"), sym("w")],
                        [
                            sym("call-void"),
                            "rt_w1r5_nv12_sw",
                            sym("dp_r"),
                            sym("yp_r"),
                            sym("uvp"),
                            sym("done"),
                            sym("w"),
                            sym("subm")
                        ]
                    ]
                ],
                [sym("set!"), sym("r"), [sym("+"), sym("r"), 1]]
            ],
            [sym("ret"), sym("dst")]
        ]
    ], [sym("routine"), "rt_mut_bytes_yuv420_to_rgba", [
        [sym("dst"), sym("val")],
        [sym("doff_v"), sym("val")],
        [sym("y_v"), sym("val")],
        [sym("u_v"), sym("val")],
        [sym("v_v"), sym("val")],
        [sym("yost_v"), sym("val")],
        [sym("uost_v"), sym("val")],
        [sym("vods_v"), sym("val")],
        [sym("whm_v"), sym("val")]
    ], sym("->"), [sym("val")], [sym("attrs"), sym("noguard")], [
        sym("if"),
        [
            sym("!="),
            [
                sym("and"),
                [
                    sym("or"),
                    [sym("val->i64"), sym("doff_v")],
                    [
                        sym("or"),
                        [sym("val->i64"), sym("yost_v")],
                        [
                            sym("or"),
                            [sym("val->i64"), sym("uost_v")],
                            [sym("or"), [sym("val->i64"), sym("vods_v")], [sym("val->i64"), sym("whm_v")]]
                        ]
                    ]
                ],
                7
            ],
            0
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [sym("let*"), [
        [
            sym("$x1"),
            37,
            [
                [sym("doff"), sym("doff_v")],
                [sym("yost"), sym("yost_v")],
                [sym("uost"), sym("uost_v")],
                [sym("vods"), sym("vods_v")],
                [sym("whm"), sym("whm_v")]
            ]
        ],
        [sym("w"), sym("i64"), [sym("and"), sym("whm"), 65535]],
        [sym("h"), sym("i64"), [sym("and"), [sym("shr"), sym("whm"), 16], 65535]],
        [sym("mode"), sym("i64"), [sym("shr"), sym("whm"), 32]],
        [sym("yoff"), sym("i64"), [sym("and"), sym("yost"), 1073741823]],
        [sym("yst0"), sym("i64"), [sym("shr"), sym("yost"), 30]],
        [sym("uoff"), sym("i64"), [sym("and"), sym("uost"), 1073741823]],
        [sym("uvst0"), sym("i64"), [sym("shr"), sym("uost"), 30]],
        [sym("voff"), sym("i64"), [sym("and"), sym("vods"), 1073741823]],
        [sym("dst_st0"), sym("i64"), [sym("shr"), sym("vods"), 30]]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("<"), sym("doff"), 0],
            [sym("<"), sym("yost"), 0],
            [sym("<"), sym("uost"), 0],
            [sym("<"), sym("vods"), 0],
            [sym("<"), sym("whm"), 0],
            [sym("u>"), sym("mode"), 6],
            [sym("<"), sym("w"), 1],
            [sym(">"), sym("w"), 16384],
            [sym("<"), sym("h"), 1],
            [sym(">"), sym("h"), 16384]
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [sym("let*"), [
        [sym("semi"), sym("i64"), [sym("if"), [sym(">="), sym("mode"), 3], 1, 0]],
        [sym("dbpp"), sym("i64"), [sym("if"), [sym("=="), sym("mode"), 1], 3, 4]],
        [sym("nf"), sym("i64"), [sym("if"), [sym("=="), sym("mode"), 2], 1, 0]],
        [sym("cw"), sym("i64"), [sym("shr"), [sym("+"), sym("w"), 1], 1]],
        [sym("ch"), sym("i64"), [sym("shr"), [sym("+"), sym("h"), 1], 1]],
        [
            sym("uvrow"),
            sym("i64"),
            [sym("if"), [sym("!="), sym("semi"), 0], [sym("shl"), sym("cw"), 1], sym("cw")]
        ],
        [sym("uvmax"), sym("i64"), [sym("if"), [sym("!="), sym("semi"), 0], 65536, 32768]],
        [sym("yst"), sym("i64"), [sym("if"), [sym("=="), sym("yst0"), 0], sym("w"), sym("yst0")]],
        [sym("uvst"), sym("i64"), [sym("if"), [sym("=="), sym("uvst0"), 0], sym("uvrow"), sym("uvst0")]],
        [
            sym("dst_st"),
            sym("i64"),
            [sym("if"), [sym("=="), sym("dst_st0"), 0], [sym("*"), sym("w"), sym("dbpp")], sym("dst_st0")]
        ]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("<"), sym("yst"), sym("w")],
            [sym(">"), sym("yst"), 65536],
            [sym("<"), sym("uvst"), sym("uvrow")],
            [sym(">"), sym("uvst"), sym("uvmax")],
            [sym("<"), sym("dst_st"), [sym("*"), sym("w"), sym("dbpp")]],
            [sym(">"), sym("dst_st"), 262144]
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [sym("let-mv"), [[sym("dbase"), sym("i64")], [sym("dlen"), sym("i64")]], [sym("call"), "rt_mut_bytes_resolve", sym("dst")], [sym("let-mv"), [[sym("ybase"), sym("i64")], [sym("ylen"), sym("i64")]], [sym("call"), "rt_mut_bytes_src_resolve", sym("y_v")], [sym("let-mv"), [[sym("ubase"), sym("i64")], [sym("ulen"), sym("i64")]], [sym("call"), "rt_mut_bytes_src_resolve", sym("u_v")], [
        sym("let*"),
        [
            [
                sym("dreq"),
                sym("i64"),
                [sym("+"), [sym("*"), [sym("-"), sym("h"), 1], sym("dst_st")], [sym("*"), sym("w"), sym("dbpp")]]
            ],
            [sym("yreq"), sym("i64"), [sym("+"), [sym("*"), [sym("-"), sym("h"), 1], sym("yst")], sym("w")]],
            [
                sym("uvreq"),
                sym("i64"),
                [sym("+"), [sym("*"), [sym("-"), sym("ch"), 1], sym("uvst")], sym("uvrow")]
            ],
            [sym("dp"), sym("i64"), [sym("+"), sym("dbase"), sym("doff")]],
            [sym("yp"), sym("i64"), [sym("+"), sym("ybase"), sym("yoff")]],
            [sym("up"), sym("i64"), [sym("+"), sym("ubase"), sym("uoff")]]
        ],
        [
            sym("if"),
            [
                sym("or"),
                [sym("u>"), sym("doff"), sym("dlen")],
                [sym("u>"), sym("dreq"), [sym("-"), sym("dlen"), sym("doff")]],
                [sym("u>"), sym("yoff"), sym("ylen")],
                [sym("u>"), sym("yreq"), [sym("-"), sym("ylen"), sym("yoff")]],
                [sym("u>"), sym("uoff"), sym("ulen")],
                [sym("u>"), sym("uvreq"), [sym("-"), sym("ulen"), sym("uoff")]],
                [
                    sym("if"),
                    [sym("u<"), sym("dp"), sym("yp")],
                    [sym("u<"), [sym("-"), sym("yp"), sym("dp")], sym("dreq")],
                    [sym("u<"), [sym("-"), sym("dp"), sym("yp")], sym("yreq")]
                ],
                [
                    sym("if"),
                    [sym("u<"), sym("dp"), sym("up")],
                    [sym("u<"), [sym("-"), sym("up"), sym("dp")], sym("dreq")],
                    [sym("u<"), [sym("-"), sym("dp"), sym("up")], sym("uvreq")]
                ]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
            sym("if"),
            [sym("!="), sym("semi"), 0],
            [
                sym("tailcall"),
                "rt_w1r5_nv12_rows",
                sym("dst"),
                sym("dp"),
                sym("yp"),
                sym("up"),
                sym("dst_st"),
                sym("yst"),
                sym("uvst"),
                sym("whm")
            ]
        ],
        [
            sym("let-mv"),
            [[sym("vbase"), sym("i64")], [sym("vlen"), sym("i64")]],
            [sym("call"), "rt_mut_bytes_src_resolve", sym("v_v")],
            [
                sym("let"),
                [[sym("vp"), sym("i64"), [sym("+"), sym("vbase"), sym("voff")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("voff"), sym("vlen")],
                        [sym("u>"), sym("uvreq"), [sym("-"), sym("vlen"), sym("voff")]],
                        [
                            sym("if"),
                            [sym("u<"), sym("dp"), sym("vp")],
                            [sym("u<"), [sym("-"), sym("vp"), sym("dp")], sym("dreq")],
                            [sym("u<"), [sym("-"), sym("dp"), sym("vp")], sym("uvreq")]
                        ]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("let"),
                    [
                        [sym("ptrs"), sym("ptr"), [sym("alloca"), 32]],
                        [sym("use_hw"), sym("i64"), 0],
                        [
                            sym("fbm"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("mode"), 1],
                                [sym("or"), 10, [sym("or"), [sym("shl"), 12, 4], 512]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("mode"), 2],
                                    [sym("or"), 10, [sym("or"), [sym("shl"), 14, 4], [sym("or"), 512, [sym("shl"), 3, 12]]]],
                                    [sym("or"), 10, [sym("or"), [sym("shl"), 14, 4], 512]]
                                ]
                            ]
                        ],
                        [sym("r"), sym("i64"), 0]
                    ],
                    [sym("$x0"), 33, sym("use_hw")],
                    [
                        sym("while"),
                        [sym("<"), sym("r"), sym("h")],
                        [
                            sym("let*"),
                            [
                                [sym("cy"), sym("i64"), [sym("shr"), sym("r"), 1]],
                                [
                                    sym("cy1"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), sym("r"), 1], 0],
                                        [sym("if"), [sym(">"), sym("cy"), 0], [sym("-"), sym("cy"), 1], 0],
                                        [sym("if"), [sym("<"), [sym("+"), sym("cy"), 1], sym("ch")], [sym("+"), sym("cy"), 1], sym("cy")]
                                    ]
                                ],
                                [sym("dp_r"), sym("i64"), [sym("+"), sym("dp"), [sym("*"), sym("r"), sym("dst_st")]]],
                                [sym("yp_r"), sym("i64"), [sym("+"), sym("yp"), [sym("*"), sym("r"), sym("yst")]]],
                                [sym("u0p"), sym("i64"), [sym("+"), sym("up"), [sym("*"), sym("cy"), sym("uvst")]]],
                                [sym("u1p"), sym("i64"), [sym("+"), sym("up"), [sym("*"), sym("cy1"), sym("uvst")]]],
                                [sym("v0p"), sym("i64"), [sym("+"), sym("vp"), [sym("*"), sym("cy"), sym("uvst")]]],
                                [sym("v1p"), sym("i64"), [sym("+"), sym("vp"), [sym("*"), sym("cy1"), sym("uvst")]]],
                                [sym("done"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("use_hw"), 1],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), sym("ptrs"), 0, sym("u0p")],
                                    [sym("store"), sym("i64"), sym("ptrs"), 8, sym("u1p")],
                                    [sym("store"), sym("i64"), sym("ptrs"), 16, sym("v0p")],
                                    [sym("store"), sym("i64"), sym("ptrs"), 24, sym("v1p")],
                                    [
                                        sym("impl"),
                                        [sym("wasm32"), [sym("progn")]],
                                        [sym("windows"), [sym("progn")]],
                                        [sym("aarch64"), [sym("let"), [[sym("hd"), sym("i64"), [sym("call"), "rt_r5_color_hw", sym("fbm"), sym("dp_r"), sym("yp_r"), [sym("ptr->i64"), sym("ptrs")], sym("w")]]], [sym("if"), [sym(">"), sym("hd"), 0], [sym("set!"), sym("done"), sym("hd")]]]],
                                        [sym("portable"), [sym("let"), [[sym("hd"), sym("i64"), [sym("call"), "rt_r5_png_unfilter_hw", sym("fbm"), sym("dp_r"), sym("yp_r"), [sym("ptr->i64"), sym("ptrs")], sym("w")]]], [sym("if"), [sym(">"), sym("hd"), 0], [sym("set!"), sym("done"), sym("hd")]]]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("done"), 0],
                                [
                                    sym("let"),
                                    [[sym("d2"), sym("i64"), [sym("if"), [sym(">"), [sym("+"), sym("done"), 2], sym("w")], [sym("-"), sym("w"), 2], sym("done")]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("mode"), 1],
                                        [sym("progn"), [sym("call-void"), "rt_w1r5_vp8_fancy_dir_sw", sym("dp_r"), sym("yp_r"), sym("u0p"), sym("u1p"), sym("v0p"), sym("v1p"), sym("w"), 0, 2, sym("nf")], [sym("if"), [sym("<"), [sym("+"), sym("d2"), 2], sym("w")], [sym("call-void"), "rt_w1r5_vp8_fancy_dir_sw", sym("dp_r"), sym("yp_r"), sym("u0p"), sym("u1p"), sym("v0p"), sym("v1p"), sym("w"), [sym("+"), sym("d2"), 2], sym("w"), sym("nf")]]],
                                        [sym("progn"), [sym("call-void"), "rt_w1r5_color420_dir_sw", sym("dp_r"), sym("yp_r"), sym("u0p"), sym("u1p"), sym("v0p"), sym("v1p"), sym("w"), 0, 2], [sym("if"), [sym("<"), [sym("+"), sym("d2"), 2], sym("w")], [sym("call-void"), "rt_w1r5_color420_dir_sw", sym("dp_r"), sym("yp_r"), sym("u0p"), sym("u1p"), sym("v0p"), sym("v1p"), sym("w"), [sym("+"), sym("d2"), 2], sym("w")]]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("mode"), 1],
                                    [
                                        sym("call-void"),
                                        "rt_w1r5_vp8_fancy_dir_sw",
                                        sym("dp_r"),
                                        sym("yp_r"),
                                        sym("u0p"),
                                        sym("u1p"),
                                        sym("v0p"),
                                        sym("v1p"),
                                        sym("w"),
                                        0,
                                        sym("w"),
                                        sym("nf")
                                    ],
                                    [
                                        sym("call-void"),
                                        "rt_w1r5_color420_dir_sw",
                                        sym("dp_r"),
                                        sym("yp_r"),
                                        sym("u0p"),
                                        sym("u1p"),
                                        sym("v0p"),
                                        sym("v1p"),
                                        sym("w"),
                                        0,
                                        sym("w")
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("r"), [sym("+"), sym("r"), 1]]
                    ],
                    [sym("ret"), sym("dst")]
                ]
            ]
        ]
    ]]]]]]], [
        sym("routine"),
        "rt_w1r5_jpeg_prog_safe_sw",
        [
            [sym("dp"), sym("i64")],
            [sym("rp"), sym("i64")],
            [sym("pp"), sym("i64")],
            [sym("nblks"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("bi"), sym("i64"), 0], [sym("ok"), sym("i64"), 1]],
            [
                sym("while"),
                [sym("and"), [sym("<"), sym("bi"), sym("nblks")], [sym("=="), sym("ok"), 1]],
                [
                    sym("let"),
                    [
                        [sym("bp"), sym("i64"), [sym("+"), sym("rp"), [sym("shl"), sym("bi"), 7]]],
                        [
                            sym("ac_or"),
                            sym("i64"),
                            [
                                sym("shr"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("rp"), [sym("shl"), sym("bi"), 7]]], 0],
                                16
                            ]
                        ],
                        [sym("wi"), sym("i64"), 1]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("wi"), 16],
                        [
                            sym("set!"),
                            sym("ac_or"),
                            [
                                sym("or"),
                                sym("ac_or"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], [sym("shl"), sym("wi"), 3]]
                            ]
                        ],
                        [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 1]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("ac_or"), 0],
                        [
                            sym("let"),
                            [[sym("k"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("and"), [sym("<"), sym("k"), 64], [sym("=="), sym("ok"), 1]],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("c"),
                                            sym("i64"),
                                            [
                                                sym("sext"),
                                                sym("i64"),
                                                [sym("load"), sym("i16"), [sym("i64->ptr"), sym("bp")], [sym("shl"), sym("k"), 1]]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("c"), 0],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("p"),
                                                    sym("i64"),
                                                    [
                                                        sym("*"),
                                                        sym("c"),
                                                        [
                                                            sym("sext"),
                                                            sym("i64"),
                                                            [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pp")], [sym("shl"), sym("k"), 1]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("<"), sym("p"), -1024], [sym(">"), sym("p"), 1023]],
                                                [sym("set!"), sym("ok"), 0]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                            ]
                        ]
                    ]
                ],
                [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1]]
            ],
            [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("dp")],
                0,
                [sym("trunc"), sym("i8"), [sym("if"), [sym("=="), sym("ok"), 1], 1, 2]]
            ],
            [sym("ret")]
        ]
    ]]

# Wave 1 fd/media/u8-vec AIR routine bundle part 12.
# local
def xa_air_rt_w1f_part_12():
    return [[
        sym("routine"),
        "rt_w1r5_jprog_refill",
        [
            [sym("st"), sym("ptr")],
            [sym("rp"), sym("i64")],
            [sym("send"), sym("i64")],
            [sym("minb"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [sym("pos"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                [sym("bb"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8]],
                [sym("bc"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16]]
            ],
            [
                sym("if"),
                [sym("<"), sym("bc"), sym("minb")],
                [
                    sym("let"),
                    [[sym("go"), sym("i64"), 1]],
                    [
                        sym("while"),
                        [
                            sym("and"),
                            [sym("=="), sym("go"), 1],
                            [sym("and"), [sym("<="), sym("bc"), 56], [sym("<"), sym("pos"), sym("send")]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("b"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("rp")], sym("pos")]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("b"), 255],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("bb"), [sym("or"), [sym("shl"), sym("bb"), 8], sym("b")]],
                                    [sym("set!"), sym("bc"), [sym("+"), sym("bc"), 8]],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("<"), [sym("+"), sym("pos"), 1], sym("send")],
                                        [
                                            sym("=="),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("rp")], [sym("+"), sym("pos"), 1]]
                                            ],
                                            0
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("bb"), [sym("or"), [sym("shl"), sym("bb"), 8], 255]],
                                        [sym("set!"), sym("bc"), [sym("+"), sym("bc"), 8]],
                                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 2]]
                                    ],
                                    [sym("set!"), sym("go"), 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("store"), sym("i64"), sym("st"), 0, sym("pos")],
            [sym("store"), sym("i64"), sym("st"), 8, sym("bb")],
            [sym("store"), sym("i64"), sym("st"), 16, sym("bc")],
            [sym("ret")]
        ]
    ], [sym("routine"), "rt_w1r5_jpeg_prog_dc_sw", [
        [sym("dp"), sym("i64")],
        [sym("rp"), sym("i64")],
        [sym("pp"), sym("i64")],
        [sym("st_off"), sym("i64")]
    ], sym("->"), None, [sym("attrs"), sym("noguard")], [sym("let*"), [
        [sym("sp"), sym("i64"), [sym("+"), sym("dp"), sym("st_off")]],
        [
            sym("$x1"),
            36,
            [[sym("ah"), sym("sp"), 8], [sym("al"), sym("sp"), 16], [sym("gm"), sym("sp"), 24]]
        ],
        [sym("mc"), sym("i64"), [sym("and"), sym("gm"), 65535]],
        [sym("mr"), sym("i64"), [sym("and"), [sym("shr"), sym("gm"), 16], 65535]],
        [sym("bw0"), sym("i64"), [sym("and"), [sym("shr"), sym("gm"), 32], 65535]],
        [sym("bw1"), sym("i64"), [sym("and"), [sym("shr"), sym("gm"), 48], 65535]],
        [
            sym("$x1"),
            36,
            [
                [sym("off1"), sym("sp"), 32],
                [sym("off2"), sym("sp"), 40],
                [sym("tds"), sym("sp"), 48],
                [sym("send"), sym("sp"), 56]
            ]
        ],
        [sym("br"), sym("ptr"), [sym("alloca"), 24]],
        [sym("pdc"), sym("ptr"), [sym("alloca"), 24]],
        [sym("ok"), sym("i64"), 1],
        [sym("my"), sym("i64"), 0]
    ], [sym("store"), sym("i64"), sym("br"), 0, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]], [sym("store"), sym("i64"), sym("br"), 8, 0], [sym("store"), sym("i64"), sym("br"), 16, 0], [sym("store"), sym("i64"), sym("pdc"), 0, 0], [sym("store"), sym("i64"), sym("pdc"), 8, 0], [sym("store"), sym("i64"), sym("pdc"), 16, 0], [sym("while"), [sym("and"), [sym("<"), sym("my"), sym("mr")], [sym("=="), sym("ok"), 1]], [sym("let"), [[sym("mx"), sym("i64"), 0]], [sym("while"), [sym("and"), [sym("<"), sym("mx"), sym("mc")], [sym("=="), sym("ok"), 1]], [sym("if"), [sym("!="), sym("ah"), 0], [
        sym("progn"),
        [sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), 6],
        [
            sym("let"),
            [[sym("bc"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]]],
            [
                sym("if"),
                [sym("<"), sym("bc"), 6],
                [sym("set!"), sym("ok"), 0],
                [
                    sym("let*"),
                    [
                        [sym("bb"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 8]],
                        [sym("bc1"), sym("i64"), [sym("-"), sym("bc"), 6]],
                        [sym("bits"), sym("i64"), [sym("shr"), sym("bb"), sym("bc1")]],
                        [sym("v"), sym("i64"), [sym("shl"), 1, sym("al")]],
                        [
                            sym("yb"),
                            sym("i64"),
                            [
                                sym("shl"),
                                [sym("+"), [sym("*"), [sym("shl"), sym("my"), 1], sym("bw0")], [sym("shl"), sym("mx"), 1]],
                                1
                            ]
                        ],
                        [
                            sym("cb"),
                            sym("i64"),
                            [sym("+"), sym("off1"), [sym("shl"), [sym("+"), [sym("*"), sym("my"), sym("bw1")], sym("mx")], 1]]
                        ],
                        [
                            sym("cr"),
                            sym("i64"),
                            [sym("+"), sym("off2"), [sym("shl"), [sym("+"), [sym("*"), sym("my"), sym("bw1")], sym("mx")], 1]]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("br"), 16, sym("bc1")],
                    [
                        sym("$x1"),
                        42,
                        [
                            [sym("yb"), 32],
                            [[sym("+"), sym("yb"), 2], 16],
                            [[sym("+"), sym("yb"), [sym("shl"), sym("bw0"), 1]], 8],
                            [[sym("+"), [sym("+"), sym("yb"), [sym("shl"), sym("bw0"), 1]], 2], 4],
                            [sym("cb"), 2],
                            [sym("cr"), 1]
                        ]
                    ]
                ]
            ]
        ]
    ], [sym("let"), [[sym("b"), sym("i64"), 0]], [
        sym("while"),
        [sym("and"), [sym("<"), sym("b"), 6], [sym("=="), sym("ok"), 1]],
        [sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), 31],
        [
            sym("let*"),
            [
                [sym("c"), sym("i64"), [sym("if"), [sym("<"), sym("b"), 4], 0, [sym("-"), sym("b"), 3]]],
                [sym("td"), sym("i64"), [sym("and"), [sym("shr"), sym("tds"), [sym("shl"), sym("c"), 3]], 1]],
                [sym("ft"), sym("i64"), [sym("+"), sym("pp"), [sym("shl"), sym("td"), 12]]],
                [sym("st"), sym("i64"), [sym("+"), [sym("+"), sym("pp"), 8192], [sym("shl"), sym("td"), 9]]],
                [sym("bb"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 8]],
                [sym("bc"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]],
                [sym("got"), sym("i64"), 0],
                [sym("diff"), sym("i64"), 0],
                [sym("sym"), sym("i64"), -1]
            ],
            [
                sym("if"),
                [sym(">="), sym("bc"), 10],
                [
                    sym("let"),
                    [
                        [
                            sym("e"),
                            sym("i64"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("ft")],
                                    [sym("shl"), [sym("and"), [sym("shr"), sym("bb"), [sym("-"), sym("bc"), 10]], 1023], 2]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("e"), 0],
                        [
                            sym("let"),
                            [[sym("ln"), sym("i64"), [sym("and"), sym("e"), 31]]],
                            [
                                sym("if"),
                                [sym(">"), sym("ln"), sym("bc")],
                                [sym("set!"), sym("ok"), 0],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("bc"), [sym("-"), sym("bc"), sym("ln")]],
                                    [sym("if"), [sym("!="), [sym("and"), sym("e"), 32], 0], [sym("progn"), [sym("set!"), sym("diff"), [sym("-"), [sym("shr"), sym("e"), 10], 2048]], [sym("set!"), sym("got"), 1]], [sym("set!"), sym("sym"), [sym("shr"), sym("e"), 6]]]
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
                    [sym("=="), sym("ok"), 1],
                    [sym("and"), [sym("=="), sym("got"), 0], [sym("<"), sym("sym"), 0]]
                ],
                [
                    sym("let"),
                    [[sym("l"), sym("i64"), 1]],
                    [
                        sym("while"),
                        [sym("and"), [sym("<="), sym("l"), 16], [sym("<"), sym("sym"), 0]],
                        [
                            sym("if"),
                            [sym(">"), sym("l"), sym("bc")],
                            [sym("set!"), sym("l"), 17],
                            [
                                sym("let*"),
                                [
                                    [sym("cd"), sym("i64"), [sym("and"), [sym("shr"), sym("bb"), [sym("-"), sym("bc"), sym("l")]], [sym("-"), [sym("shl"), 1, sym("l")], 1]]],
                                    [sym("mc_l"), sym("i64"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("st")], [sym("shl"), [sym("-"), sym("l"), 1], 2]]]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), sym("cd"), sym("mc_l")],
                                    [sym("let"), [[sym("idx"), sym("i64"), [sym("+"), sym("cd"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("st")], [sym("+"), 64, [sym("shl"), [sym("-"), sym("l"), 1], 2]]]]]]], [sym("if"), [sym("or"), [sym("<"), sym("idx"), 0], [sym(">"), sym("idx"), 255]], [sym("set!"), sym("l"), 17], [sym("progn"), [sym("set!"), sym("bc"), [sym("-"), sym("bc"), sym("l")]], [sym("set!"), sym("sym"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("st")], [sym("+"), 128, sym("idx")]]]]]]],
                                    [sym("set!"), sym("l"), [sym("+"), sym("l"), 1]]
                                ]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("<"), sym("sym"), 0], [sym("set!"), sym("ok"), 0]]
                ]
            ],
            [sym("store"), sym("i64"), sym("br"), 16, sym("bc")],
            [
                sym("if"),
                [sym("and"), [sym("=="), sym("ok"), 1], [sym("=="), sym("got"), 0]],
                [
                    sym("if"),
                    [sym(">"), sym("sym"), 11],
                    [sym("set!"), sym("ok"), 0],
                    [
                        sym("if"),
                        [sym(">"), sym("sym"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), sym("sym")],
                            [
                                sym("let"),
                                [[sym("bc2"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("bc2"), sym("sym")],
                                    [sym("set!"), sym("ok"), 0],
                                    [sym("let*"), [[sym("bc3"), sym("i64"), [sym("-"), sym("bc2"), sym("sym")]], [sym("m"), sym("i64"), [sym("-"), [sym("shl"), 1, sym("sym")], 1]], [sym("ex"), sym("i64"), [sym("and"), [sym("shr"), [sym("load"), sym("i64"), sym("br"), 8], sym("bc3")], sym("m")]]], [sym("store"), sym("i64"), sym("br"), 16, sym("bc3")], [sym("set!"), sym("diff"), [sym("if"), [sym("<"), sym("ex"), [sym("shl"), 1, [sym("-"), sym("sym"), 1]]], [sym("-"), sym("ex"), sym("m")], sym("ex")]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("=="), sym("ok"), 1],
                [
                    sym("let*"),
                    [
                        [
                            sym("nv"),
                            sym("i64"),
                            [sym("+"), [sym("load"), sym("i64"), sym("pdc"), [sym("shl"), sym("c"), 3]], sym("diff")]
                        ],
                        [sym("sv"), sym("i64"), [sym("shl"), sym("nv"), sym("al")]]
                    ],
                    [sym("store"), sym("i64"), sym("pdc"), [sym("shl"), sym("c"), 3], sym("nv")],
                    [
                        sym("if"),
                        [sym("<"), sym("b"), 4],
                        [
                            sym("store"),
                            sym("i16"),
                            [sym("i64->ptr"), sym("dp")],
                            [
                                sym("shl"),
                                [
                                    sym("+"),
                                    [sym("*"), [sym("+"), [sym("shl"), sym("my"), 1], [sym("shr"), sym("b"), 1]], sym("bw0")],
                                    [sym("+"), [sym("shl"), sym("mx"), 1], [sym("and"), sym("b"), 1]]
                                ],
                                1
                            ],
                            [sym("trunc"), sym("i16"), sym("sv")]
                        ],
                        [
                            sym("store"),
                            sym("i16"),
                            [sym("i64->ptr"), sym("dp")],
                            [
                                sym("+"),
                                [sym("if"), [sym("=="), sym("b"), 4], sym("off1"), sym("off2")],
                                [sym("shl"), [sym("+"), [sym("*"), sym("my"), sym("bw1")], sym("mx")], 1]
                            ],
                            [sym("trunc"), sym("i16"), sym("sv")]
                        ]
                    ]
                ]
            ]
        ],
        [sym("set!"), sym("b"), [sym("+"), sym("b"), 1]]
    ]]], [sym("set!"), sym("mx"), [sym("+"), sym("mx"), 1]]]], [sym("set!"), sym("my"), [sym("+"), sym("my"), 1]]], [
        sym("store"),
        sym("i64"),
        [sym("i64->ptr"), sym("sp")],
        0,
        [
            sym("-"),
            [sym("load"), sym("i64"), sym("br"), 0],
            [sym("shr"), [sym("load"), sym("i64"), sym("br"), 16], 3]
        ]
    ], [
        sym("store"),
        sym("i64"),
        [sym("i64->ptr"), sym("sp")],
        56,
        [sym("if"), [sym("=="), sym("ok"), 1], 1, 2]
    ], [sym("ret")]]], [
        sym("routine"),
        "rt_w1r5_jprog_achuff",
        [
            [sym("br"), sym("ptr")],
            [sym("rp"), sym("i64")],
            [sym("pp"), sym("i64")],
            [sym("send"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), 31],
        [
            sym("let"),
            [
                [sym("bb"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 8]],
                [sym("bc"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]],
                [sym("sym"), sym("i64"), -1],
                [sym("bad"), sym("i64"), 0]
            ],
            [
                sym("if"),
                [sym(">="), sym("bc"), 10],
                [
                    sym("let"),
                    [
                        [
                            sym("e"),
                            sym("i64"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("pp")],
                                    [sym("shl"), [sym("and"), [sym("shr"), sym("bb"), [sym("-"), sym("bc"), 10]], 1023], 2]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("e"), 0],
                        [
                            sym("let"),
                            [[sym("ln"), sym("i64"), [sym("and"), sym("e"), 31]]],
                            [
                                sym("if"),
                                [sym("<="), sym("ln"), sym("bc")],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), sym("br"), 16, [sym("-"), sym("bc"), sym("ln")]],
                                    [sym("set!"), sym("sym"), [sym("shr"), sym("e"), 6]]
                                ],
                                [sym("set!"), sym("bad"), 1]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("and"), [sym("=="), sym("bad"), 0], [sym("<"), sym("sym"), 0]],
                [
                    sym("let"),
                    [[sym("l"), sym("i64"), 1]],
                    [
                        sym("while"),
                        [sym("and"), [sym("<="), sym("l"), 16], [sym("<"), sym("sym"), 0]],
                        [
                            sym("if"),
                            [sym(">"), sym("l"), sym("bc")],
                            [sym("set!"), sym("l"), 17],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("cd"),
                                        sym("i64"),
                                        [
                                            sym("and"),
                                            [sym("shr"), sym("bb"), [sym("-"), sym("bc"), sym("l")]],
                                            [sym("-"), [sym("shl"), 1, sym("l")], 1]
                                        ]
                                    ],
                                    [
                                        sym("mc_l"),
                                        sym("i64"),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [
                                                sym("load"),
                                                sym("i32"),
                                                [sym("i64->ptr"), sym("pp")],
                                                [sym("+"), 4096, [sym("shl"), [sym("-"), sym("l"), 1], 2]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), sym("cd"), sym("mc_l")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("idx"),
                                                sym("i64"),
                                                [
                                                    sym("+"),
                                                    sym("cd"),
                                                    [
                                                        sym("sext"),
                                                        sym("i64"),
                                                        [
                                                            sym("load"),
                                                            sym("i32"),
                                                            [sym("i64->ptr"), sym("pp")],
                                                            [sym("+"), 4160, [sym("shl"), [sym("-"), sym("l"), 1], 2]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("<"), sym("idx"), 0], [sym(">"), sym("idx"), 255]],
                                            [sym("set!"), sym("l"), 17],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), sym("br"), 16, [sym("-"), sym("bc"), sym("l")]],
                                                [
                                                    sym("set!"),
                                                    sym("sym"),
                                                    [
                                                        sym("zext"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pp")], [sym("+"), 4224, sym("idx")]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("l"), [sym("+"), sym("l"), 1]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("ret"), sym("sym")]
        ]
    ]]

# Wave 1 fd/media/u8-vec AIR routine bundle part 13.
# local
def xa_air_rt_w1f_part_13():
    return [[sym("routine"), "rt_w1r5_jpeg_prog_ac_sw", [
        [sym("mode"), sym("i64")],
        [sym("dp"), sym("i64")],
        [sym("rp"), sym("i64")],
        [sym("pp"), sym("i64")],
        [sym("st_off"), sym("i64")],
        [sym("send"), sym("i64")]
    ], sym("->"), None, [sym("attrs"), sym("noguard")], [sym("let*"), [
        [sym("sp"), sym("i64"), [sym("+"), sym("dp"), sym("st_off")]],
        [
            sym("$x1"),
            36,
            [
                [sym("blk"), sym("sp"), 24],
                [sym("nblks"), sym("sp"), 32],
                [sym("eb"), sym("sp"), 40],
                [sym("prm"), sym("sp"), 48]
            ]
        ],
        [sym("ss"), sym("i64"), [sym("and"), sym("prm"), 63]],
        [sym("se"), sym("i64"), [sym("and"), [sym("shr"), sym("prm"), 8], 63]],
        [sym("al"), sym("i64"), [sym("and"), [sym("shr"), sym("prm"), 16], 15]],
        [sym("p1v"), sym("i64"), [sym("shl"), 1, sym("al")]],
        [sym("m1v"), sym("i64"), [sym("-"), 0, sym("p1v")]],
        [sym("bw"), sym("i64"), [sym("and"), [sym("shr"), sym("prm"), 24], 65535]],
        [sym("cbw"), sym("i64"), [sym("and"), [sym("shr"), sym("prm"), 40], 65535]],
        [sym("by"), sym("i64"), [sym("udiv"), sym("blk"), sym("cbw")]],
        [sym("bx"), sym("i64"), [sym("-"), sym("blk"), [sym("*"), sym("by"), sym("cbw")]]],
        [sym("br"), sym("ptr"), [sym("alloca"), 24]],
        [sym("snap"), sym("ptr"), [sym("alloca"), 128]],
        [sym("ok"), sym("i64"), 1]
    ], [sym("store"), sym("i64"), sym("br"), 0, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]], [sym("store"), sym("i64"), sym("br"), 8, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8]], [
        sym("store"),
        sym("i64"),
        sym("br"),
        16,
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 16]
    ], [sym("while"), [sym("and"), [sym("<"), sym("blk"), sym("nblks")], [sym("=="), sym("ok"), 1]], [sym("let"), [
        [sym("s_pos"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 0]],
        [sym("s_bb"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 8]],
        [sym("s_bc"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]],
        [sym("s_eb"), sym("i64"), sym("eb")],
        [
            sym("bp"),
            sym("i64"),
            [sym("+"), sym("dp"), [sym("shl"), [sym("+"), [sym("*"), sym("by"), sym("bw")], sym("bx")], 7]]
        ],
        [sym("snapped"), sym("i64"), 0]
    ], [sym("if"), [sym("=="), sym("mode"), 0], [
        sym("if"),
        [sym(">"), sym("eb"), 0],
        [sym("set!"), sym("eb"), [sym("-"), sym("eb"), 1]],
        [
            sym("let"),
            [[sym("k"), sym("i64"), sym("ss")]],
            [
                sym("while"),
                [sym("and"), [sym("<="), sym("k"), sym("se")], [sym("=="), sym("ok"), 1]],
                [
                    sym("let"),
                    [
                        [
                            sym("sym"),
                            sym("i64"),
                            [sym("call"), "rt_w1r5_jprog_achuff", sym("br"), sym("rp"), sym("pp"), sym("send")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("sym"), 0],
                        [sym("set!"), sym("ok"), 0],
                        [
                            sym("let"),
                            [
                                [sym("r"), sym("i64"), [sym("shr"), sym("sym"), 4]],
                                [sym("sz"), sym("i64"), [sym("and"), sym("sym"), 15]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("sz"), 0],
                                [
                                    sym("if"),
                                    [sym("=="), sym("r"), 15],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 16]],
                                        [sym("if"), [sym(">"), sym("k"), [sym("+"), sym("se"), 1]], [sym("set!"), sym("ok"), 0]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("r"), 0],
                                        [sym("set!"), sym("k"), [sym("+"), sym("se"), 1]],
                                        [
                                            sym("let"),
                                            [[sym("bc"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]]],
                                            [sym("if"), [sym("<"), sym("bc"), sym("r")], [sym("set!"), sym("ok"), 0], [sym("let*"), [[sym("bc1"), sym("i64"), [sym("-"), sym("bc"), sym("r")]], [sym("ex"), sym("i64"), [sym("and"), [sym("shr"), [sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], [sym("-"), [sym("shl"), 1, sym("r")], 1]]]], [sym("store"), sym("i64"), sym("br"), 16, sym("bc1")], [sym("set!"), sym("eb"), [sym("-"), [sym("+"), [sym("shl"), 1, sym("r")], sym("ex")], 1]], [sym("set!"), sym("k"), [sym("+"), sym("se"), 1]]]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym(">"), sym("sz"), 10], [sym(">"), [sym("+"), sym("k"), sym("r")], sym("se")]],
                                    [sym("set!"), sym("ok"), 0],
                                    [
                                        sym("let"),
                                        [[sym("bc"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]]],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("bc"), sym("sz")],
                                            [sym("set!"), sym("ok"), 0],
                                            [sym("let*"), [[sym("bc1"), sym("i64"), [sym("-"), sym("bc"), sym("sz")]], [sym("m"), sym("i64"), [sym("-"), [sym("shl"), 1, sym("sz")], 1]], [sym("ex"), sym("i64"), [sym("and"), [sym("shr"), [sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], sym("m")]], [sym("v"), sym("i64"), [sym("shl"), [sym("if"), [sym("<"), sym("ex"), [sym("shl"), 1, [sym("-"), sym("sz"), 1]]], [sym("-"), sym("ex"), sym("m")], sym("ex")], sym("al")]]], [sym("store"), sym("i64"), sym("br"), 16, sym("bc1")], [sym("set!"), sym("k"), [sym("+"), sym("k"), sym("r")]], [sym("store"), sym("i16"), [sym("i64->ptr"), sym("bp")], [sym("shl"), sym("k"), 1], [sym("trunc"), sym("i16"), sym("v")]], [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], [
        sym("let"),
        [[sym("k"), sym("i64"), sym("ss")], [sym("ci"), sym("i64"), 0]],
        [
            sym("while"),
            [sym("<"), sym("ci"), 16],
            [
                sym("store"),
                sym("i64"),
                sym("snap"),
                [sym("shl"), sym("ci"), 3],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], [sym("shl"), sym("ci"), 3]]
            ],
            [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
        ],
        [sym("set!"), sym("snapped"), 1],
        [
            sym("if"),
            [sym("=="), sym("eb"), 0],
            [
                sym("while"),
                [
                    sym("and"),
                    [sym("<="), sym("k"), sym("se")],
                    [sym("and"), [sym("=="), sym("eb"), 0], [sym("=="), sym("ok"), 1]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("sym"),
                            sym("i64"),
                            [sym("call"), "rt_w1r5_jprog_achuff", sym("br"), sym("rp"), sym("pp"), sym("send")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("sym"), 0],
                        [sym("set!"), sym("ok"), 0],
                        [
                            sym("let"),
                            [
                                [sym("r"), sym("i64"), [sym("shr"), sym("sym"), 4]],
                                [sym("sz"), sym("i64"), [sym("and"), sym("sym"), 15]],
                                [sym("nv"), sym("i64"), 0],
                                [sym("ins"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("sz"), 1],
                                [sym("set!"), sym("ok"), 0],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sz"), 1],
                                    [
                                        sym("let"),
                                        [[sym("bc"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]]],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("bc"), 1],
                                            [sym("set!"), sym("ok"), 0],
                                            [sym("let"), [[sym("bc1"), sym("i64"), [sym("-"), sym("bc"), 1]]], [sym("store"), sym("i64"), sym("br"), 16, sym("bc1")], [sym("set!"), sym("nv"), [sym("if"), [sym("!="), [sym("and"), [sym("shr"), [sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], 1], 0], sym("p1v"), sym("m1v")]], [sym("set!"), sym("ins"), 1]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("r"), 15],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("r"), 0],
                                            [sym("set!"), sym("eb"), 1],
                                            [sym("let"), [[sym("bc"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]]], [sym("if"), [sym("<"), sym("bc"), sym("r")], [sym("set!"), sym("ok"), 0], [sym("let*"), [[sym("bc1"), sym("i64"), [sym("-"), sym("bc"), sym("r")]], [sym("ex"), sym("i64"), [sym("and"), [sym("shr"), [sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], [sym("-"), [sym("shl"), 1, sym("r")], 1]]]], [sym("store"), sym("i64"), sym("br"), 16, sym("bc1")], [sym("set!"), sym("eb"), [sym("+"), [sym("shl"), 1, sym("r")], sym("ex")]]]]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("ok"), 1], [sym("=="), sym("eb"), 0]],
                                [
                                    sym("let"),
                                    [[sym("rem"), sym("i64"), sym("r")], [sym("done_sc"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("and"), [sym("=="), sym("done_sc"), 0], [sym("=="), sym("ok"), 1]],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("k"), sym("se")],
                                            [sym("set!"), sym("ok"), 0],
                                            [sym("let"), [[sym("cv"), sym("i64"), [sym("sext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("bp")], [sym("shl"), sym("k"), 1]]]]], [sym("if"), [sym("!="), sym("cv"), 0], [sym("progn"), [sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), 1], [sym("let"), [[sym("bc"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]]], [sym("if"), [sym("<"), sym("bc"), 1], [sym("set!"), sym("ok"), 0], [sym("let"), [[sym("bc1"), sym("i64"), [sym("-"), sym("bc"), 1]]], [sym("store"), sym("i64"), sym("br"), 16, sym("bc1")], [sym("if"), [sym("!="), [sym("and"), [sym("shr"), [sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], 1], 0], [sym("store"), sym("i16"), [sym("i64->ptr"), sym("bp")], [sym("shl"), sym("k"), 1], [sym("trunc"), sym("i16"), [sym("+"), sym("cv"), [sym("if"), [sym("<"), sym("cv"), 0], sym("m1v"), sym("p1v")]]]]], [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]]]]], [sym("if"), [sym(">"), sym("rem"), 0], [sym("progn"), [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1]], [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]], [sym("progn"), [sym("if"), [sym("!="), sym("ins"), 0], [sym("store"), sym("i16"), [sym("i64->ptr"), sym("bp")], [sym("shl"), sym("k"), 1], [sym("trunc"), sym("i16"), sym("nv")]]], [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]], [sym("set!"), sym("done_sc"), 1]]]]]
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
            [sym("and"), [sym("=="), sym("ok"), 1], [sym(">"), sym("eb"), 0]],
            [
                sym("progn"),
                [
                    sym("while"),
                    [sym("and"), [sym("<="), sym("k"), sym("se")], [sym("=="), sym("ok"), 1]],
                    [
                        sym("let"),
                        [
                            [
                                sym("cv"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), sym("bp")], [sym("shl"), sym("k"), 1]]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("cv"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), 1],
                                [
                                    sym("let"),
                                    [[sym("bc"), sym("i64"), [sym("load"), sym("i64"), sym("br"), 16]]],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("bc"), 1],
                                        [sym("set!"), sym("ok"), 0],
                                        [
                                            sym("let"),
                                            [[sym("bc1"), sym("i64"), [sym("-"), sym("bc"), 1]]],
                                            [sym("store"), sym("i64"), sym("br"), 16, sym("bc1")],
                                            [sym("if"), [sym("!="), [sym("and"), [sym("shr"), [sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], 1], 0], [sym("store"), sym("i16"), [sym("i64->ptr"), sym("bp")], [sym("shl"), sym("k"), 1], [sym("trunc"), sym("i16"), [sym("+"), sym("cv"), [sym("if"), [sym("<"), sym("cv"), 0], sym("m1v"), sym("p1v")]]]]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ]
                ],
                [sym("if"), [sym("=="), sym("ok"), 1], [sym("set!"), sym("eb"), [sym("-"), sym("eb"), 1]]]
            ]
        ]
    ]], [
        sym("if"),
        [sym("=="), sym("ok"), 0],
        [
            sym("progn"),
            [
                sym("if"),
                [sym("!="), sym("snapped"), 0],
                [
                    sym("let"),
                    [[sym("ci"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("ci"), 16],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("bp")],
                            [sym("shl"), sym("ci"), 3],
                            [sym("load"), sym("i64"), sym("snap"), [sym("shl"), sym("ci"), 3]]
                        ],
                        [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
                    ]
                ]
            ],
            [sym("store"), sym("i64"), sym("br"), 0, sym("s_pos")],
            [sym("store"), sym("i64"), sym("br"), 8, sym("s_bb")],
            [sym("store"), sym("i64"), sym("br"), 16, sym("s_bc")],
            [sym("set!"), sym("eb"), sym("s_eb")]
        ],
        [
            sym("progn"),
            [sym("set!"), sym("blk"), [sym("+"), sym("blk"), 1]],
            [sym("set!"), sym("bx"), [sym("+"), sym("bx"), 1]],
            [
                sym("if"),
                [sym(">="), sym("bx"), sym("cbw")],
                [sym("progn"), [sym("set!"), sym("bx"), 0], [sym("set!"), sym("by"), [sym("+"), sym("by"), 1]]]
            ]
        ]
    ]]], [
        sym("$x1"),
        38,
        [
            [sym("sp"), 0, [sym("load"), sym("i64"), sym("br"), 0]],
            [sym("sp"), 8, [sym("load"), sym("i64"), sym("br"), 8]],
            [sym("sp"), 16, [sym("load"), sym("i64"), sym("br"), 16]],
            [sym("sp"), 24, sym("blk")],
            [sym("sp"), 40, sym("eb")],
            [sym("sp"), 56, [sym("if"), [sym("=="), sym("ok"), 1], 1, 2]]
        ]
    ], [sym("ret")]]]]

# Wave 1 fd/media/u8-vec AIR routine bundle part 14.
# local
def xa_air_rt_w1f_part_14():
    return [[
        sym("routine"),
        "rt_w1f_u8_deinterleave",
        2,
        [
            [sym("dst"), sym("val")],
            [sym("doff_v"), sym("val")],
            [sym("dstr_v"), sym("val")],
            [sym("src"), sym("val")],
            [sym("soff_v"), sym("val")],
            [sym("ch_v"), sym("val")],
            [sym("cnt_v"), sym("val")],
            [sym("affine"), sym("i64")]
        ],
        sym("dstr_v"),
        sym("soff_v"),
        [sym("dstr"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("dstr_v")], 3]],
        [sym("soff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("soff_v")], 3]],
        sym("dstr"),
        [sym("-"), sym("slen"), sym("soff")],
        [sym("-"), sym("dlen"), sym("doff")],
        [sym("+"), [sym("*"), [sym("-"), sym("ch"), 1], sym("dstr")], sym("cnt")],
        [sym("*"), sym("ch"), sym("cnt")],
        [sym("call"), "rt_r4_deinterleave_hw", sym("dp"), sym("dstr"), sym("sp"), sym("ch"), sym("done"), 1],
        [
            sym("call-void"),
            "rt_w1f_u8_deinterleave_sw",
            [sym("+"), sym("dp"), sym("done")],
            sym("dstr"),
            [sym("+"), sym("sp"), [sym("*"), sym("done"), sym("ch")]],
            sym("ch"),
            [sym("-"), sym("cnt"), sym("done")]
        ]
    ], [
        sym("routine"),
        "rt_w1f_u8_interleave",
        2,
        [
            [sym("dst"), sym("val")],
            [sym("doff_v"), sym("val")],
            [sym("src"), sym("val")],
            [sym("soff_v"), sym("val")],
            [sym("sstr_v"), sym("val")],
            [sym("ch_v"), sym("val")],
            [sym("cnt_v"), sym("val")],
            [sym("affine"), sym("i64")]
        ],
        sym("soff_v"),
        sym("sstr_v"),
        [sym("soff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("soff_v")], 3]],
        [sym("sstr"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("sstr_v")], 3]],
        sym("sstr"),
        [sym("-"), sym("dlen"), sym("doff")],
        [sym("-"), sym("slen"), sym("soff")],
        [sym("*"), sym("ch"), sym("cnt")],
        [sym("+"), [sym("*"), [sym("-"), sym("ch"), 1], sym("sstr")], sym("cnt")],
        [sym("call"), "rt_r4_interleave_hw", sym("dp"), sym("sp"), sym("sstr"), sym("ch"), sym("done"), 1],
        [
            sym("call-void"),
            "rt_w1f_u8_interleave_sw",
            [sym("+"), sym("dp"), [sym("*"), sym("done"), sym("ch")]],
            [sym("+"), sym("sp"), sym("done")],
            sym("sstr"),
            sym("ch"),
            [sym("-"), sym("cnt"), sym("done")]
        ]
    ], [
        sym("routine"),
        "rt_w1f_u8_macc_sw",
        [
            [sym("dp"), sym("i64")],
            [sym("ptrs"), sym("i64")],
            [sym("spec"), sym("i64")],
            [sym("start"), sym("i64")],
            [sym("cnt"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [
                    sym("$x1"),
                    36,
                    [[sym("nl"), sym("spec"), 0], [sym("bias"), sym("spec"), 80], [sym("sh"), sym("spec"), 88]]
                ],
                [sym("i"), sym("i64"), sym("start")],
                [sym("end"), sym("i64"), [sym("+"), sym("start"), sym("cnt")]]
            ],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("end")],
                [
                    sym("let"),
                    [[sym("acc"), sym("i64"), sym("bias")], [sym("k"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), sym("nl")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("$x1"),
                                    36,
                                    [
                                        [sym("sp"), sym("ptrs"), [sym("shl"), sym("k"), 3]],
                                        [sym("ck"), sym("spec"), [sym("shl"), [sym("+"), 2, sym("k")], 3]],
                                        [sym("stk"), sym("spec"), [sym("shl"), [sym("+"), 6, sym("k")], 3]]
                                    ]
                                ],
                                [
                                    sym("idx"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("stk"), 0],
                                        0,
                                        [
                                            sym("if"),
                                            [sym(">"), sym("stk"), 0],
                                            [sym("*"), sym("stk"), sym("i")],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("stk"), -2],
                                                [sym("shr"), sym("i"), 1],
                                                [sym("shl"), [sym("shr"), sym("i"), 1], 1]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("bv"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp")], sym("idx")]]
                                ]
                            ],
                            [sym("set!"), sym("acc"), [sym("+"), sym("acc"), [sym("*"), sym("ck"), sym("bv")]]]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("v"), sym("i64"), [sym("sar"), sym("acc"), sym("sh")]],
                            [
                                sym("cl"),
                                sym("i64"),
                                [sym("if"), [sym("<"), sym("v"), 0], 0, [sym("if"), [sym(">"), sym("v"), 255], 255, sym("v")]]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("dp")],
                            sym("i"),
                            [sym("trunc"), sym("i8"), sym("cl")]
                        ]
                    ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1f_u8_macc_lane_chk",
        [
            [sym("ck"), sym("i64")],
            [sym("stk"), sym("i64")],
            [sym("ok"), sym("i64")],
            [sym("slen"), sym("i64")],
            [sym("cnt"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [
                sym("or"),
                [sym("<"), sym("ck"), -65535],
                [sym(">"), sym("ck"), 65535],
                [sym("u>"), sym("ok"), sym("slen")]
            ],
            [sym("ret"), -1]
        ],
        [
            sym("if"),
            [
                sym("and"),
                [sym("!="), sym("stk"), 0],
                [sym("!="), sym("stk"), 1],
                [sym("!="), sym("stk"), 2],
                [sym("!="), sym("stk"), 3],
                [sym("!="), sym("stk"), 4],
                [sym("!="), sym("stk"), -2],
                [sym("!="), sym("stk"), -4]
            ],
            [sym("ret"), -1]
        ],
        [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), 0]],
        [
            sym("let"),
            [[sym("rem"), sym("i64"), [sym("-"), sym("slen"), sym("ok")]]],
            [
                sym("if"),
                [sym("=="), sym("stk"), 0],
                [sym("ret"), [sym("if"), [sym("u>="), sym("rem"), 1], 1, -1]]
            ],
            [
                sym("if"),
                [sym(">"), sym("stk"), 0],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("rem"), 0],
                        [sym("u>"), [sym("-"), sym("cnt"), 1], [sym("udiv"), [sym("-"), sym("rem"), 1], sym("stk")]]
                    ],
                    [sym("ret"), -1],
                    [sym("ret"), [sym("+"), [sym("*"), [sym("-"), sym("cnt"), 1], sym("stk")], 1]]
                ]
            ],
            [
                sym("let"),
                [
                    [
                        sym("req"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), sym("stk"), -2],
                            [sym("+"), [sym("shr"), [sym("-"), sym("cnt"), 1], 1], 1],
                            [sym("+"), [sym("shl"), [sym("shr"), [sym("-"), sym("cnt"), 1], 1], 1], 1]
                        ]
                    ]
                ],
                [sym("ret"), [sym("if"), [sym("u<="), sym("req"), sym("rem")], sym("req"), -1]]
            ]
        ]
    ], [sym("routine"), "rt_w1f_u8_macc", [
        [sym("dst"), sym("val")],
        [sym("doff_v"), sym("val")],
        [sym("s0"), sym("val")],
        [sym("s1"), sym("val")],
        [sym("s2"), sym("val")],
        [sym("s3"), sym("val")],
        [sym("offs"), sym("val")],
        [sym("spec"), sym("val")],
        [sym("affine"), sym("i64")]
    ], sym("->"), [sym("val")], [sym("let"), [
        [
            sym("$x1"),
            44,
            [
                [sym("dw"), sym("dst")],
                [sym("w0"), sym("s0")],
                [sym("w1"), sym("s1")],
                [sym("w2"), sym("s2")],
                [sym("w3"), sym("s3")],
                [sym("ow"), sym("offs")],
                [sym("pw"), sym("spec")]
            ]
        ]
    ], [sym("$x1"), 22, [[sym("dw")], [sym("w0")], [sym("w1")], [sym("w2")], [sym("w3")]]], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("ow"), 7], 5],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ow")], -5], 248], 136]
        ],
        [sym("tailcall"), "rt_err_type_val"]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("pw"), 7], 5],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pw")], -5], 248], 136]
        ],
        [sym("tailcall"), "rt_err_type_val"]
    ], [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("doff_v")], 7], 0],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ow")], 3], 4],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pw")], 3], 12]
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [sym("let*"), [
        [sym("doff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("doff_v")], 3]],
        [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]],
        [sym("sp_p"), sym("i64"), [sym("+"), sym("pw"), 11]],
        [sym("op_p"), sym("i64"), [sym("+"), sym("ow"), 11]],
        [
            sym("$x1"),
            36,
            [
                [sym("nl"), sym("sp_p"), 0],
                [sym("cnt"), sym("sp_p"), 8],
                [sym("bias"), sym("sp_p"), 80],
                [sym("sh"), sym("sp_p"), 88]
            ]
        ],
        [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("<"), sym("nl"), 1],
            [sym(">"), sym("nl"), 4],
            [sym("<"), sym("cnt"), 0],
            [sym("<"), sym("bias"), -536870912],
            [sym(">"), sym("bias"), 536870912],
            [sym("<"), sym("sh"), 0],
            [sym(">"), sym("sh"), 31],
            [sym("u>"), sym("doff"), sym("dlen")],
            [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("doff")]]
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [
        sym("let"),
        [
            [sym("ov"), sym("i64"), 0],
            [sym("wide"), sym("i64"), 0],
            [sym("hw_done"), sym("i64"), [sym("and"), sym("cnt"), -16]],
            [sym("k"), sym("i64"), 0]
        ],
        [
            sym("while"),
            [sym("<"), sym("k"), sym("nl")],
            [
                sym("let*"),
                [
                    [
                        sym("skw"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), sym("k"), 0],
                            sym("w0"),
                            [
                                sym("if"),
                                [sym("=="), sym("k"), 1],
                                sym("w1"),
                                [sym("if"), [sym("=="), sym("k"), 2], sym("w2"), sym("w3")]
                            ]
                        ]
                    ],
                    [
                        sym("$x1"),
                        36,
                        [
                            [sym("ck"), sym("sp_p"), [sym("shl"), [sym("+"), 2, sym("k")], 3]],
                            [sym("stk"), sym("sp_p"), [sym("shl"), [sym("+"), 6, sym("k")], 3]],
                            [sym("ok"), sym("op_p"), [sym("shl"), sym("k"), 3]],
                            [sym("slen"), sym("skw"), 3]
                        ]
                    ],
                    [
                        sym("req"),
                        sym("i64"),
                        [sym("call"), "rt_w1f_u8_macc_lane_chk", sym("ck"), sym("stk"), sym("ok"), sym("slen"), sym("cnt")]
                    ]
                ],
                [sym("if"), [sym("<"), sym("req"), 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("ck"), -32767], [sym(">"), sym("ck"), 32767]],
                    [sym("set!"), sym("wide"), 1]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym(">"), sym("hw_done"), 0],
                        [sym("or"), [sym("=="), sym("stk"), -4], [sym(">="), sym("stk"), 2]]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("need"),
                                sym("i64"),
                                [sym("if"), [sym("=="), sym("stk"), -4], sym("hw_done"), [sym("*"), sym("hw_done"), sym("stk")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), [sym("-"), sym("slen"), sym("ok")], sym("need")],
                            [sym("set!"), sym("hw_done"), [sym("and"), [sym("-"), sym("cnt"), 1], -16]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("dw"), sym("skw")],
                        [sym(">"), sym("cnt"), 0],
                        [sym("or"), [sym("!="), sym("stk"), 1], [sym("!="), sym("doff"), sym("ok")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("if"),
                            [sym("u<"), sym("doff"), sym("ok")],
                            [sym("u<"), [sym("-"), sym("ok"), sym("doff")], sym("cnt")],
                            [sym("u<"), [sym("-"), sym("doff"), sym("ok")], sym("req")]
                        ],
                        [sym("set!"), sym("ov"), 1]
                    ]
                ]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
        ],
        [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
        [
            sym("if"),
            [sym("=="), sym("sb"), 2],
            [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [sym("+"), 1, [sym("shr"), [sym("*"), sym("nl"), sym("cnt")], 6]]
            ]
        ],
        [
            sym("let*"),
            [
                [
                    sym("in_p"),
                    sym("i64"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("affine"), 0],
                            [sym("!="), sym("sb"), 2],
                            [sym("=="), sym("ov"), 0],
                            [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), sym("dw"), 5]], 1]
                        ],
                        1,
                        0
                    ]
                ],
                [
                    sym("out"),
                    sym("val"),
                    [
                        sym("if"),
                        [sym("!="), sym("in_p"), 0],
                        sym("dst"),
                        [sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                    ]
                ],
                [sym("dp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("out")], 11], sym("doff")]],
                [sym("o2"), sym("i64"), [sym("+"), [sym("val->i64"), sym("offs")], 11]],
                [sym("p2"), sym("i64"), [sym("+"), [sym("val->i64"), sym("spec")], 11]],
                [sym("ptrs"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                [sym("done"), sym("i64"), 0]
            ],
            [sym("$x1"), 39, [[0, sym("s0")], [8, sym("s1")], [16, sym("s2")], [24, sym("s3")]]],
            [
                sym("impl"),
                [
                    sym("wasm32"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym(">="), sym("hw_done"), 16],
                            [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                        ],
                        [
                            sym("progn"),
                            [sym("set!"), sym("done"), sym("hw_done")],
                            [sym("call"), "rt_r4_macc_u8_hw", sym("dp"), sym("ptrs"), sym("p2"), sym("done"), 1]
                        ]
                    ]
                ],
                [sym("windows"), [sym("progn")]],
                [
                    sym("aarch64"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym(">="), sym("hw_done"), 16],
                            [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                        ],
                        [
                            sym("progn"),
                            [sym("set!"), sym("done"), sym("hw_done")],
                            [sym("call"), "rt_r4_macc_u8_hw", sym("dp"), sym("ptrs"), sym("p2"), sym("done"), 1]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("if"),
                        [sym(">="), sym("hw_done"), 16],
                        [
                            sym("let"),
                            [[sym("fl"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("fl"), 4], 0],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("done"), sym("hw_done")],
                                    [sym("call"), "rt_r4_macc_u8_hw", sym("dp"), sym("ptrs"), sym("p2"), sym("done"), 2]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), [sym("and"), sym("fl"), 8], 0], [sym("=="), sym("wide"), 0]],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("done"), sym("hw_done")],
                                        [sym("call"), "rt_r4_macc_u8_hw", sym("dp"), sym("ptrs"), sym("p2"), sym("done"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("<"), sym("done"), sym("cnt")],
                [
                    sym("call-void"),
                    "rt_w1f_u8_macc_sw",
                    sym("dp"),
                    sym("ptrs"),
                    sym("p2"),
                    sym("done"),
                    [sym("-"), sym("cnt"), sym("done")]
                ]
            ],
            [sym("ret"), sym("out")]
        ]
    ]]]], [
        sym("routine"),
        "rt_w1f_resample_h_sw",
        [
            [sym("dp"), sym("i64")],
            [sym("sp"), sym("i64")],
            [sym("tidx"), sym("i64")],
            [sym("tw"), sym("i64")],
            [sym("toff"), sym("i64")],
            [sym("pp"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [
                    sym("$x1"),
                    36,
                    [
                        [sym("ocnt"), sym("pp"), 0],
                        [sym("ch"), sym("pp"), 8],
                        [sym("mode"), sym("pp"), 16],
                        [sym("rbias"), sym("pp"), 24],
                        [sym("sdiv"), sym("pp"), 32]
                    ]
                ],
                [sym("d"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("<"), sym("d"), sym("ocnt")],
                [
                    sym("let"),
                    [
                        [
                            sym("t0"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("toff")], [sym("shl"), sym("d"), 3]]
                        ],
                        [
                            sym("t1"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("toff")], [sym("shl"), [sym("+"), sym("d"), 1], 3]]
                        ],
                        [sym("c"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("c"), sym("ch")],
                        [
                            sym("let"),
                            [[sym("sum"), sym("i64"), 0], [True, sym("i64"), sym("t0")]],
                            [
                                sym("while"),
                                [sym("<"), True, sym("t1")],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("ti"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tidx")], [sym("shl"), True, 3]]
                                        ],
                                        [
                                            sym("w"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tw")], [sym("shl"), True, 3]]
                                        ],
                                        [
                                            sym("px"),
                                            sym("i64"),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [
                                                    sym("load"),
                                                    sym("i8"),
                                                    [sym("i64->ptr"), sym("sp")],
                                                    [sym("+"), [sym("*"), sym("ti"), sym("ch")], sym("c")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("sum"), [sym("+"), sym("sum"), [sym("*"), sym("w"), sym("px")]]]
                                ],
                                [sym("set!"), True, [sym("+"), True, 1]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("res"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("mode"), 0],
                                            [sym("sar"), [sym("+"), sym("sum"), sym("rbias")], sym("sdiv")],
                                            [sym("udiv"), [sym("+"), [sym("shl"), sym("sum"), 8], sym("rbias")], sym("sdiv")]
                                        ]
                                    ],
                                    [
                                        sym("cl"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("<"), sym("res"), -2147483648],
                                            -2147483648,
                                            [sym("if"), [sym(">"), sym("res"), 2147483647], 2147483647, sym("res")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("dp")],
                                    [sym("shl"), [sym("+"), [sym("*"), sym("d"), sym("ch")], sym("c")], 2],
                                    [sym("trunc"), sym("i32"), sym("cl")]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]]
                    ]
                ],
                [sym("set!"), sym("d"), [sym("+"), sym("d"), 1]]
            ]
        ]
    ]]

# Wave 1 fd/media/u8-vec AIR routine bundle part 15.
# local
def xa_air_rt_w1f_part_15():
    return [[
        sym("routine"),
        "rt_w1f_resample_h_chk",
        3,
        [
            [sym("ocnt"), sym("i64")],
            [sym("mode"), sym("i64")],
            [sym("max_px"), sym("i64")],
            [sym("tidx"), sym("i64")],
            [sym("tw"), sym("i64")],
            [sym("toff"), sym("i64")],
            [sym("min_t"), sym("i64")],
            [sym("sb"), sym("i64")]
        ],
        sym("ocnt"),
        sym("d"),
        0,
        [sym("shl"), [sym("+"), sym("d"), 1], 3],
        [sym("shl"), sym("d"), 3],
        [
            sym("let*"),
            [
                [
                    sym("ti"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tidx")], [sym("shl"), True, 3]]
                ],
                [
                    sym("w"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tw")], [sym("shl"), True, 3]]
                ],
                [sym("aw"), sym("i64"), [sym("if"), [sym("<"), sym("w"), 0], [sym("-"), 0, sym("w")], sym("w")]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("<"), sym("ti"), 0],
                    [sym("u>="), sym("ti"), sym("max_px")],
                    [sym("u>"), sym("aw"), 1048576],
                    [sym("and"), [sym("=="), sym("mode"), 1], [sym("<"), sym("w"), 0]]
                ],
                [sym("ret"), -1]
            ],
            [sym("set!"), sym("saw"), [sym("+"), sym("saw"), sym("aw")]],
            [sym("if"), [sym("u>"), sym("saw"), 1073741824], [sym("ret"), -1]]
        ]
    ], [sym("routine"), "rt_w1f_resample_h", [
        [sym("dst16"), sym("val")],
        [sym("doff_v"), sym("val")],
        [sym("src"), sym("val")],
        [sym("soff_v"), sym("val")],
        [sym("tidx"), sym("val")],
        [sym("tw"), sym("val")],
        [sym("toff"), sym("val")],
        [sym("params"), sym("val")],
        [sym("affine"), sym("i64")]
    ], sym("->"), [sym("val")], [
        sym("let"),
        [
            [
                sym("$x1"),
                44,
                [
                    [sym("dw"), sym("dst16")],
                    [sym("sw"), sym("src")],
                    [sym("iw"), sym("tidx")],
                    [sym("ww"), sym("tw")],
                    [sym("ow"), sym("toff")],
                    [sym("pw"), sym("params")]
                ]
            ]
        ],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), sym("dw"), 7], 5],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], -5], 248], 184]
            ],
            [sym("tailcall"), "rt_err_type_val"]
        ],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), sym("sw"), 7], 5],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], -5], 248], 248]
            ],
            [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
        ],
        [
            sym("if"),
            [
                sym("or"),
                [sym("$x1"), 23, [[sym("iw"), 136], [sym("ww"), 136], [sym("ow"), 136], [sym("pw"), 136]]]
            ],
            [sym("tailcall"), "rt_err_type_val"]
        ],
        [
            sym("if"),
            [
                sym("!="),
                [sym("and"), [sym("or"), [sym("val->i64"), sym("doff_v")], [sym("val->i64"), sym("soff_v")]], 7],
                0
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pw")], 3], 5],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
            sym("let*"),
            [
                [sym("$x1"), 37, [[sym("doff"), sym("doff_v")], [sym("soff"), sym("soff_v")]]],
                [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]],
                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], 3]],
                [sym("pp"), sym("i64"), [sym("+"), sym("pw"), 11]],
                [
                    sym("$x1"),
                    36,
                    [
                        [sym("ocnt"), sym("pp"), 0],
                        [sym("ch"), sym("pp"), 8],
                        [sym("mode"), sym("pp"), 16],
                        [sym("rbias"), sym("pp"), 24],
                        [sym("sdiv"), sym("pp"), 32]
                    ]
                ],
                [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("<"), sym("ch"), 1],
                    [sym(">"), sym("ch"), 4],
                    [sym("<"), sym("ocnt"), 0],
                    [sym("<"), sym("mode"), 0],
                    [sym(">"), sym("mode"), 1],
                    [sym("u>"), sym("soff"), sym("slen")],
                    [sym("u>"), sym("doff"), sym("dlen")],
                    [sym("u>"), sym("ocnt"), [sym("udiv"), [sym("-"), sym("dlen"), sym("doff")], sym("ch")]],
                    [sym("<"), sym("rbias"), -536870912],
                    [sym(">"), sym("rbias"), 536870912],
                    [
                        sym("if"),
                        [sym("=="), sym("mode"), 0],
                        [sym("or"), [sym("<"), sym("sdiv"), 0], [sym(">"), sym("sdiv"), 30]],
                        [sym("or"), [sym("<"), sym("sdiv"), 1], [sym("<"), sym("rbias"), 0]]
                    ],
                    [sym("u>="), sym("ocnt"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ow")], 3]]
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("let*"),
                [
                    [sym("il"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("iw")], 3]],
                    [sym("wl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ww")], 3]],
                    [sym("min_t"), sym("i64"), [sym("if"), [sym("<"), sym("il"), sym("wl")], sym("il"), sym("wl")]],
                    [
                        sym("tot"),
                        sym("i64"),
                        [
                            sym("call"),
                            "rt_w1f_resample_h_chk",
                            sym("ocnt"),
                            sym("mode"),
                            [sym("udiv"), [sym("-"), sym("slen"), sym("soff")], sym("ch")],
                            [sym("+"), sym("iw"), 11],
                            [sym("+"), sym("ww"), 11],
                            [sym("+"), sym("ow"), 11],
                            sym("min_t"),
                            sym("sb")
                        ]
                    ]
                ],
                [sym("if"), [sym("<"), sym("tot"), 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [sym("if"), [sym("=="), sym("ocnt"), 0], [sym("ret"), sym("dst16")]],
                [
                    sym("if"),
                    [sym("=="), sym("sb"), 2],
                    [
                        sym("let"),
                        [[sym("m"), sym("i64"), [sym("if"), [sym("u>"), sym("tot"), sym("ocnt")], sym("tot"), sym("ocnt")]]],
                        [
                            sym("if"),
                            [sym("u>"), sym("m"), [sym("udiv"), 72057594037927935, sym("ch")]],
                            [sym("call-void"), "rt_w1d_sb_charge", 72057594037927935],
                            [
                                sym("call-void"),
                                "rt_w1d_sb_charge",
                                [sym("+"), 1, [sym("shr"), [sym("*"), sym("ch"), sym("m")], 6]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("in_p"),
                            sym("i64"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("affine"), 0],
                                    [sym("!="), sym("sb"), 2],
                                    [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("dst16")], 5]], 1]
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            sym("out"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("!="), sym("in_p"), 0],
                                sym("dst16"),
                                [sym("call"), "rt_w1f_clone_i32v", sym("dst16"), sym("dlen"), sym("sb")]
                            ]
                        ],
                        [
                            sym("dp"),
                            sym("i64"),
                            [sym("+"), [sym("+"), [sym("val->i64"), sym("out")], 11], [sym("shl"), sym("doff"), 2]]
                        ],
                        [sym("sp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("src")], 11], sym("soff")]],
                        [
                            sym("$x1"),
                            46,
                            [
                                [sym("ip2"), sym("tidx")],
                                [sym("wp2"), sym("tw")],
                                [sym("op2"), sym("toff")],
                                [sym("pp2"), sym("params")]
                            ]
                        ],
                        [sym("ran_hw"), sym("i64"), 0]
                    ],
                    [
                        sym("impl"),
                        [
                            sym("wasm32"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("ch"), 4],
                                    [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("call"),
                                        "rt_r4_resample_h_hw",
                                        sym("dp"),
                                        sym("sp"),
                                        sym("ip2"),
                                        sym("wp2"),
                                        sym("op2"),
                                        sym("pp2")
                                    ],
                                    [sym("set!"), sym("ran_hw"), 1]
                                ]
                            ]
                        ],
                        [sym("windows"), [sym("progn")]],
                        [
                            sym("portable"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("ch"), 4],
                                    [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("call"),
                                        "rt_r4_resample_h_hw",
                                        sym("dp"),
                                        sym("sp"),
                                        sym("ip2"),
                                        sym("wp2"),
                                        sym("op2"),
                                        sym("pp2")
                                    ],
                                    [sym("set!"), sym("ran_hw"), 1]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("ran_hw"), 0],
                        [
                            sym("call-void"),
                            "rt_w1f_resample_h_sw",
                            sym("dp"),
                            sym("sp"),
                            sym("ip2"),
                            sym("wp2"),
                            sym("op2"),
                            sym("pp2")
                        ]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ]
    ]], [
        sym("routine"),
        "rt_w1f_resample_v16_sw",
        [
            [sym("dp"), sym("i64")],
            [sym("hp"), sym("i64")],
            [sym("hstr"), sym("i64")],
            [sym("tidx"), sym("i64")],
            [sym("tw"), sym("i64")],
            [sym("desc"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [
                    sym("$x1"),
                    36,
                    [
                        [sym("k0"), sym("desc"), 0],
                        [sym("re"), sym("desc"), 8],
                        [sym("t0"), sym("desc"), 16],
                        [sym("t1"), sym("desc"), 24],
                        [sym("sy0"), sym("desc"), 32],
                        [sym("mode"), sym("desc"), 40],
                        [sym("rbias"), sym("desc"), 48],
                        [sym("sdiv"), sym("desc"), 56]
                    ]
                ],
                [sym("k"), sym("i64"), sym("k0")]
            ],
            [
                sym("while"),
                [sym("<"), sym("k"), sym("re")],
                [
                    sym("let"),
                    [[sym("sum"), sym("i64"), 0], [True, sym("i64"), sym("t0")]],
                    [
                        sym("while"),
                        [sym("<"), True, sym("t1")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("ty"),
                                    sym("i64"),
                                    [
                                        sym("-"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tidx")], [sym("shl"), True, 3]],
                                        sym("sy0")
                                    ]
                                ],
                                [
                                    sym("w"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tw")], [sym("shl"), True, 3]]
                                ],
                                [
                                    sym("hv"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), sym("hp")],
                                            [sym("shl"), [sym("+"), [sym("*"), sym("ty"), sym("hstr")], sym("k")], 2]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("sum"), [sym("+"), sym("sum"), [sym("*"), sym("w"), sym("hv")]]]
                        ],
                        [sym("set!"), True, [sym("+"), True, 1]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("num"), sym("i64"), [sym("+"), sym("sum"), sym("rbias")]],
                            [
                                sym("v"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("mode"), 0],
                                    [sym("sar"), sym("num"), sym("sdiv")],
                                    [sym("if"), [sym("<="), sym("num"), 0], 0, [sym("udiv"), sym("num"), sym("sdiv")]]
                                ]
                            ],
                            [
                                sym("cl"),
                                sym("i64"),
                                [sym("if"), [sym("<"), sym("v"), 0], 0, [sym("if"), [sym(">"), sym("v"), 255], 255, sym("v")]]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("dp")],
                            sym("k"),
                            [sym("trunc"), sym("i8"), sym("cl")]
                        ]
                    ]
                ],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1f_resample_v16_chk",
        3,
        [
            [sym("dh"), sym("i64")],
            [sym("dw_pos"), sym("i64")],
            [sym("sy0"), sym("i64")],
            [sym("y0"), sym("i64")],
            [sym("h_rows"), sym("i64")],
            [sym("tidx"), sym("i64")],
            [sym("tw"), sym("i64")],
            [sym("toff"), sym("i64")],
            [sym("min_t"), sym("i64")],
            [sym("sb"), sym("i64")]
        ],
        sym("dh"),
        sym("r"),
        [sym("shl"), sym("y0"), 3],
        [sym("shl"), [sym("+"), [sym("+"), sym("y0"), sym("r")], 1], 3],
        [sym("shl"), [sym("+"), sym("y0"), sym("r")], 3],
        [
            sym("let*"),
            [
                [
                    sym("ti"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tidx")], [sym("shl"), True, 3]]
                ],
                [
                    sym("w"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tw")], [sym("shl"), True, 3]]
                ],
                [sym("aw"), sym("i64"), [sym("if"), [sym("<"), sym("w"), 0], [sym("-"), 0, sym("w")], sym("w")]]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), sym("dw_pos"), 0],
                    [
                        sym("or"),
                        [sym("<"), sym("ti"), sym("sy0")],
                        [sym("u>="), [sym("-"), sym("ti"), sym("sy0")], sym("h_rows")]
                    ]
                ],
                [sym("ret"), -1]
            ],
            [sym("if"), [sym("u>"), sym("aw"), 1048576], [sym("ret"), -1]],
            [sym("set!"), sym("saw"), [sym("+"), sym("saw"), sym("aw")]],
            [sym("if"), [sym("u>"), sym("saw"), 1073741824], [sym("ret"), -1]]
        ]
    ]]

# Wave 1 fd/media/u8-vec AIR routine bundle part 16.
# local
def xa_air_rt_w1f_part_16():
    return [[sym("routine"), "rt_w1f_resample_v16", [
        [sym("dst"), sym("val")],
        [sym("doff_v"), sym("val")],
        [sym("hbuf"), sym("val")],
        [sym("hstr_v"), sym("val")],
        [sym("tidx"), sym("val")],
        [sym("tw"), sym("val")],
        [sym("toff"), sym("val")],
        [sym("params"), sym("val")],
        [sym("affine"), sym("i64")]
    ], sym("->"), [sym("val")], [sym("let"), [
        [
            sym("$x1"),
            44,
            [
                [sym("dw"), sym("dst")],
                [sym("hw"), sym("hbuf")],
                [sym("iw"), sym("tidx")],
                [sym("ww"), sym("tw")],
                [sym("ow"), sym("toff")],
                [sym("pw"), sym("params")]
            ]
        ]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("dw"), 7], 5],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], -5], 248], 248]
        ],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("hw"), 7], 5],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hw")], -5], 248], 184]
        ],
        [sym("tailcall"), "rt_err_type_val"]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("$x1"), 23, [[sym("iw"), 136], [sym("ww"), 136], [sym("ow"), 136], [sym("pw"), 136]]]
        ],
        [sym("tailcall"), "rt_err_type_val"]
    ], [
        sym("if"),
        [
            sym("!="),
            [sym("and"), [sym("or"), [sym("val->i64"), sym("doff_v")], [sym("val->i64"), sym("hstr_v")]], 7],
            0
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [
        sym("if"),
        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pw")], 3], 9],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [sym("let*"), [
        [sym("$x1"), 37, [[sym("doff"), sym("doff_v")], [sym("hstr"), sym("hstr_v")]]],
        [
            sym("$x1"),
            36,
            [[sym("dlen"), sym("dw"), 3], [sym("hlen"), sym("hw"), 3], [sym("olen"), sym("ow"), 3]]
        ],
        [sym("pp"), sym("i64"), [sym("+"), sym("pw"), 11]],
        [
            sym("$x1"),
            36,
            [
                [sym("dst_w"), sym("pp"), 0],
                [sym("dst_h"), sym("pp"), 8],
                [sym("ch"), sym("pp"), 16],
                [sym("sy0"), sym("pp"), 24],
                [sym("y0"), sym("pp"), 32],
                [sym("dstr"), sym("pp"), 40],
                [sym("mode"), sym("pp"), 48],
                [sym("rbias"), sym("pp"), 56],
                [sym("sdiv"), sym("pp"), 64]
            ]
        ],
        [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("<"), sym("ch"), 1],
            [sym(">"), sym("ch"), 4],
            [sym("<"), sym("dst_w"), 0],
            [sym("<"), sym("dst_h"), 0],
            [sym("<"), sym("sy0"), 0],
            [sym("<"), sym("y0"), 0],
            [sym("<"), sym("mode"), 0],
            [sym(">"), sym("mode"), 1],
            [sym("u>"), sym("doff"), sym("dlen")],
            [sym("<"), sym("rbias"), -536870912],
            [sym(">"), sym("rbias"), 536870912],
            [
                sym("if"),
                [sym("=="), sym("mode"), 0],
                [sym("or"), [sym("<"), sym("sdiv"), 0], [sym(">"), sym("sdiv"), 30]],
                [sym("<"), sym("sdiv"), 1]
            ],
            [
                sym("and"),
                [sym(">"), sym("dst_w"), 0],
                [sym("u>"), sym("dst_w"), [sym("udiv"), 268435456, sym("ch")]]
            ],
            [sym("u>="), sym("y0"), sym("olen")],
            [sym("u>"), sym("dst_h"), [sym("-"), [sym("-"), sym("olen"), 1], sym("y0")]]
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [
        sym("let"),
        [[sym("re"), sym("i64"), [sym("*"), sym("dst_w"), sym("ch")]]],
        [
            sym("if"),
            [sym("or"), [sym("<"), sym("hstr"), sym("re")], [sym("<"), sym("dstr"), sym("re")]],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
            sym("if"),
            [sym("and"), [sym(">"), sym("dst_h"), 0], [sym(">"), sym("dst_w"), 0]],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("u>"), sym("re"), [sym("-"), sym("dlen"), sym("doff")]],
                    [
                        sym("u>"),
                        [sym("-"), sym("dst_h"), 1],
                        [sym("udiv"), [sym("-"), [sym("-"), sym("dlen"), sym("doff")], sym("re")], sym("dstr")]
                    ]
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ]
        ],
        [
            sym("let*"),
            [
                [
                    sym("h_rows"),
                    sym("i64"),
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("dst_w"), 0], [sym("u<"), sym("hlen"), sym("re")]],
                        0,
                        [
                            sym("+"),
                            1,
                            [
                                sym("if"),
                                [sym("=="), sym("hstr"), 0],
                                0,
                                [sym("udiv"), [sym("-"), sym("hlen"), sym("re")], sym("hstr")]
                            ]
                        ]
                    ]
                ],
                [sym("il"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("iw")], 3]],
                [sym("wl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ww")], 3]],
                [sym("min_t"), sym("i64"), [sym("if"), [sym("<"), sym("il"), sym("wl")], sym("il"), sym("wl")]],
                [
                    sym("tot"),
                    sym("i64"),
                    [
                        sym("call"),
                        "rt_w1f_resample_v16_chk",
                        sym("dst_h"),
                        [sym("if"), [sym(">"), sym("dst_w"), 0], 1, 0],
                        sym("sy0"),
                        sym("y0"),
                        sym("h_rows"),
                        [sym("+"), sym("iw"), 11],
                        [sym("+"), sym("ww"), 11],
                        [sym("+"), sym("ow"), 11],
                        sym("min_t"),
                        sym("sb")
                    ]
                ]
            ],
            [sym("if"), [sym("<"), sym("tot"), 0], [sym("tailcall"), "rt_prim_oob_val"]],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("dst_h"), 0], [sym("=="), sym("dst_w"), 0]],
                [sym("ret"), sym("dst")]
            ],
            [
                sym("if"),
                [sym("=="), sym("sb"), 2],
                [
                    sym("let"),
                    [[sym("m"), sym("i64"), [sym("if"), [sym("u>"), sym("tot"), sym("dst_h")], sym("tot"), sym("dst_h")]]],
                    [
                        sym("if"),
                        [sym("u>"), sym("m"), [sym("udiv"), 72057594037927935, sym("re")]],
                        [sym("call-void"), "rt_w1d_sb_charge", 72057594037927935],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("*"), sym("re"), sym("m")], 6]]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("in_p"),
                        sym("i64"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("affine"), 0],
                                [sym("!="), sym("sb"), 2],
                                [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("dst")], 5]], 1]
                            ],
                            1,
                            0
                        ]
                    ],
                    [
                        sym("out"),
                        sym("val"),
                        [
                            sym("if"),
                            [sym("!="), sym("in_p"), 0],
                            sym("dst"),
                            [sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                        ]
                    ],
                    [sym("dp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("out")], 11], sym("doff")]],
                    [
                        sym("$x1"),
                        46,
                        [
                            [sym("hp"), sym("hbuf")],
                            [sym("ip2"), sym("tidx")],
                            [sym("wp2"), sym("tw")],
                            [sym("op2"), sym("toff")]
                        ]
                    ],
                    [sym("desc"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64]]],
                    [sym("use_hw"), sym("i64"), 0],
                    [sym("r"), sym("i64"), 0]
                ],
                [
                    sym("impl"),
                    [
                        sym("wasm32"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">="), sym("re"), 4],
                                [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                            ],
                            [sym("set!"), sym("use_hw"), 1]
                        ]
                    ],
                    [sym("windows"), [sym("progn")]],
                    [
                        sym("portable"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">="), sym("re"), 4],
                                [sym("!="), [sym("and"), [sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                            ],
                            [sym("set!"), sym("use_hw"), 1]
                        ]
                    ]
                ],
                [
                    sym("$x1"),
                    38,
                    [
                        [sym("desc"), 32, sym("sy0")],
                        [sym("desc"), 40, sym("mode")],
                        [sym("desc"), 48, sym("rbias")],
                        [sym("desc"), 56, sym("sdiv")]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("r"), sym("dst_h")],
                    [
                        sym("let"),
                        [
                            [
                                sym("t0"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("op2")],
                                    [sym("shl"), [sym("+"), sym("y0"), sym("r")], 3]
                                ]
                            ],
                            [
                                sym("t1"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("op2")],
                                    [sym("shl"), [sym("+"), [sym("+"), sym("y0"), sym("r")], 1], 3]
                                ]
                            ],
                            [sym("rdp"), sym("i64"), [sym("+"), sym("dp"), [sym("*"), sym("r"), sym("dstr")]]],
                            [sym("done"), sym("i64"), 0]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("desc")], 16, sym("t0")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("desc")], 24, sym("t1")],
                        [
                            sym("if"),
                            [sym("!="), sym("use_hw"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("done"), [sym("and"), sym("re"), -4]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("desc")], 0, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("desc")], 8, sym("done")],
                                [
                                    sym("call"),
                                    "rt_r4_resample_v16_hw",
                                    sym("rdp"),
                                    sym("hp"),
                                    sym("hstr"),
                                    sym("ip2"),
                                    sym("wp2"),
                                    sym("desc")
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("done"), sym("re")],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("desc")], 0, sym("done")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("desc")], 8, sym("re")],
                                [
                                    sym("call-void"),
                                    "rt_w1f_resample_v16_sw",
                                    sym("rdp"),
                                    sym("hp"),
                                    sym("hstr"),
                                    sym("ip2"),
                                    sym("wp2"),
                                    sym("desc")
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("r"), [sym("+"), sym("r"), 1]]
                ],
                [sym("ret"), sym("out")]
            ]
        ]
    ]]]], [
        sym("routine"),
        "rt_r4_byte_op_hw",
        [
            [sym("op"), sym("i64")],
            [sym("dst"), sym("i64")],
            [sym("a"), sym("i64")],
            [sym("b"), sym("i64")],
            [sym("cnt"), sym("i64")],
            [sym("mode"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        [sym("ret"), 0]
    ], [
        sym("routine"),
        "rt_r4_swizzle4_hw",
        [
            [sym("dst"), sym("i64")],
            [sym("src"), sym("i64")],
            [sym("perm"), sym("i64")],
            [sym("cnt"), sym("i64")],
            [sym("mode"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        [sym("ret"), 0]
    ], [
        sym("routine"),
        "rt_r4_deinterleave_hw",
        [
            [sym("dst"), sym("i64")],
            [sym("dstr"), sym("i64")],
            [sym("src"), sym("i64")],
            [sym("ch"), sym("i64")],
            [sym("cnt"), sym("i64")],
            [sym("mode"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        [sym("ret"), 0]
    ], [
        sym("routine"),
        "rt_r4_interleave_hw",
        [
            [sym("dst"), sym("i64")],
            [sym("src"), sym("i64")],
            [sym("sstr"), sym("i64")],
            [sym("ch"), sym("i64")],
            [sym("cnt"), sym("i64")],
            [sym("mode"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        [sym("ret"), 0]
    ], [
        sym("routine"),
        "rt_r4_macc_u8_hw",
        [
            [sym("dst"), sym("i64")],
            [sym("ptrs"), sym("i64")],
            [sym("spec"), sym("i64")],
            [sym("cnt"), sym("i64")],
            [sym("mode"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        [sym("ret"), 0]
    ], [
        sym("routine"),
        "rt_r4_resample_h_hw",
        [
            [sym("dst16"), sym("i64")],
            [sym("src"), sym("i64")],
            [sym("tidx"), sym("i64")],
            [sym("tw"), sym("i64")],
            [sym("toff"), sym("i64")],
            [sym("params"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        [sym("ret"), 0]
    ], [
        sym("routine"),
        "rt_r4_resample_v16_hw",
        [
            [sym("dst"), sym("i64")],
            [sym("hbuf"), sym("i64")],
            [sym("hstr"), sym("i64")],
            [sym("tidx"), sym("i64")],
            [sym("tw"), sym("i64")],
            [sym("desc"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        [sym("ret"), 0]
    ], [
        sym("routine"),
        "rt_w1f_u8_deinterleave_sw",
        [
            [sym("dp"), sym("i64")],
            [sym("dstr"), sym("i64")],
            [sym("sp"), sym("i64")],
            [sym("ch"), sym("i64")],
            [sym("cnt"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("i"), sym("i64"), 0]],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                    sym("let"),
                    [
                        [sym("c"), sym("i64"), 0],
                        [sym("sb"), sym("i64"), [sym("+"), sym("sp"), [sym("*"), sym("i"), sym("ch")]]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("c"), sym("ch")],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), sym("dp"), [sym("*"), sym("c"), sym("dstr")]]],
                            sym("i"),
                            [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sb")], sym("c")]
                        ],
                        [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]]
                    ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1f_u8_interleave_sw",
        [
            [sym("dp"), sym("i64")],
            [sym("sp"), sym("i64")],
            [sym("sstr"), sym("i64")],
            [sym("ch"), sym("i64")],
            [sym("cnt"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("i"), sym("i64"), 0]],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                    sym("let"),
                    [
                        [sym("c"), sym("i64"), 0],
                        [sym("db"), sym("i64"), [sym("+"), sym("dp"), [sym("*"), sym("i"), sym("ch")]]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("c"), sym("ch")],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("db")],
                            sym("c"),
                            [
                                sym("load"),
                                sym("i8"),
                                [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("*"), sym("c"), sym("sstr")]]],
                                sym("i")
                            ]
                        ],
                        [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]]
                    ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ]
        ]
    ], [sym("routine"), "rt_b_u8_vec_byte_op", 4, 0], [sym("routine"), "rt_fbip_u8_vec_byte_op", 4, 1], [sym("routine"), "rt_b_u8_vec_lut256", 5, sym("lut"), "rt_w1f_u8_lut256", 0], [sym("routine"), "rt_fbip_u8_vec_lut256", 5, sym("lut"), "rt_w1f_u8_lut256", 1], [sym("routine"), "rt_b_u8_vec_swizzle4", 5, sym("perm"), "rt_w1f_u8_swizzle4", 0], [sym("routine"), "rt_fbip_u8_vec_swizzle4", 5, sym("perm"), "rt_w1f_u8_swizzle4", 1], [
        sym("routine"),
        "rt_b_u8_vec_deinterleave",
        6,
        sym("dstr"),
        sym("src"),
        sym("soff"),
        "rt_w1f_u8_deinterleave",
        0
    ], [
        sym("routine"),
        "rt_fbip_u8_vec_deinterleave",
        6,
        sym("dstr"),
        sym("src"),
        sym("soff"),
        "rt_w1f_u8_deinterleave",
        1
    ], [
        sym("routine"),
        "rt_b_u8_vec_interleave",
        6,
        sym("src"),
        sym("soff"),
        sym("sstr"),
        "rt_w1f_u8_interleave",
        0
    ], [
        sym("routine"),
        "rt_fbip_u8_vec_interleave",
        6,
        sym("src"),
        sym("soff"),
        sym("sstr"),
        "rt_w1f_u8_interleave",
        1
    ], [sym("routine"), "rt_b_u8_vec_macc_u8", 7, 0], [sym("routine"), "rt_fbip_u8_vec_macc_u8", 7, 1], [
        sym("routine"),
        "rt_b_u8_vec_resample_h",
        8,
        sym("dst16"),
        sym("src"),
        sym("soff"),
        "rt_w1f_resample_h",
        0
    ], [
        sym("routine"),
        "rt_fbip_u8_vec_resample_h",
        8,
        sym("dst16"),
        sym("src"),
        sym("soff"),
        "rt_w1f_resample_h",
        1
    ], [
        sym("routine"),
        "rt_b_u8_vec_resample_v16",
        8,
        sym("dst"),
        sym("hbuf"),
        sym("hstr"),
        "rt_w1f_resample_v16",
        0
    ], [
        sym("routine"),
        "rt_fbip_u8_vec_resample_v16",
        8,
        sym("dst"),
        sym("hbuf"),
        sym("hstr"),
        "rt_w1f_resample_v16",
        1
    ]]

# Expand a single `w1_fd` routine item `it` on demand using `tmpls` (called by `'w1f` lazy tag expansion).
def xa_air_rt_w1f_expand_one(it, tmpls):
    r = (
        it
        if al_eq(nth(3, it), sym("->"))
        else (
            lambda e:
                head(xa_air_rt_sub_rows(nth(2, e), nth(1, e), [cons(nth(1, it), tail(tail(tail(it))))], None))
        )(xa_air_rt_w1f_find(nth(2, it), tmpls))
    )
    return xa_air_rt_w1f_walk(r, None, None, tmpls)

# Public accessor returning the combined `w1_fd` template table for on-demand `'w1f` lazy expansion.
def xa_air_rt_w1f_tmpls():
    return xa_append_fast(xa_air_rt_w1f_tmpls_1(), xa_air_rt_w1f_tmpls_2())

# Zero-body-walk lazy wrapper for `w1_fd` part lists: verbatim `(routine ... -> ...)` headers are wrapped with
# `(xa-lazy-rt w1f it)` without walking bodies; template-headed items expand only their 1-line routine header.
# local
def xa_air_rt_w1f_lazy_expand(parts, items, tmpls, acc):
    if (not (items is None)):
        it = head(items)
        r = (
            (
                lambda r5:
                    (
                        lambda at:
                            (
                                lambda ltag:
                                    (
                                        [sym("routine"), nth(1, it), nth(2, it), sym("->"), nth(4, it), ltag]
                                        if (at is None)
                                        else [sym("routine"), nth(1, it), nth(2, it), sym("->"), nth(4, it), at, ltag]
                                    )
                            )([sym("xa-lazy-rt"), sym("w1f"), it])
                    )((head(r5) if (pairp(r5) and pairp(head(r5)) and al_eq(head(head(r5)), sym("attrs"))) else None))
            )(tail(tail(tail(tail(tail(it))))))
            if al_eq(nth(3, it), sym("->"))
            else xa_air_rt_w1f_expand_one(it, tmpls)
        )
        return xa_air_rt_w1f_lazy_expand(parts, tail(items), tmpls, cons(r, acc))
    elif (parts is None):
        return reverse(acc)
    else:
        return xa_air_rt_w1f_lazy_expand(tail(parts), head(parts), tmpls, acc)

# Returns the 16 `w1_fd` part lists in canonical order.
# local
def xa_air_rt_w1f_parts():
    return [
        xa_air_rt_w1f_part_01(),
        xa_air_rt_w1f_part_02(),
        xa_air_rt_w1f_part_03(),
        xa_air_rt_w1f_part_04(),
        xa_air_rt_w1f_part_05(),
        xa_air_rt_w1f_part_06(),
        xa_air_rt_w1f_part_07(),
        xa_air_rt_w1f_part_08(),
        xa_air_rt_w1f_part_09(),
        xa_air_rt_w1f_part_10(),
        xa_air_rt_w1f_part_11(),
        xa_air_rt_w1f_part_12(),
        xa_air_rt_w1f_part_13(),
        xa_air_rt_w1f_part_14(),
        xa_air_rt_w1f_part_15(),
        xa_air_rt_w1f_part_16()
    ]

# Assembles all fd I/O, CRC32C, IEEE CRC-32, Adler-32, u8-vec word/copy/fill, and R4 byte-lane routines into one flat list.
def xa_air_rt_w1f_routines():
    tmpls = xa_air_rt_w1f_tmpls()
    return xa_append_fast(
        xa_air_rt_w1f_expand(xa_air_rt_w1f_parts(), None, tmpls, None),
        xa_air_rt_w1r5_routines()
    )

# Lazy variant keeping verbatim `w1_fd` routine bodies unwalked until actually reachable.
def xa_air_rt_w1f_routines_lazy():
    tmpls = xa_air_rt_w1f_tmpls()
    return xa_append_fast(
        xa_air_rt_w1f_lazy_expand(xa_air_rt_w1f_parts(), None, tmpls, None),
        xa_air_rt_w1r5_routines()
    )

