# [Alien pure view (python) | 10 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# RFC 7693 Section 2.6 BLAKE2b IV[0..7] as (low32 high32) halves (Stage-0 stays in 61-bit fixnums).
# local
def xa_air_rt_w1d_b2b_iv_halves():
    return [
        [4089235720, 1779033703],
        [2227873595, 3144134277],
        [4271175723, 1013904242],
        [1595750129, 2773480762],
        [2917565137, 1359893119],
        [725511199, 2600822924],
        [4215389547, 528734635],
        [327033209, 1541459225]
    ]

# Serialize a list of (low32 high32) 64-bit word pairs into little-endian bytes for static .rodata.
# local
def xa_air_rt_w1d_b2b_u64_bytes(hs, acc):
    if (hs is None):
        return reverse(acc)
    else:
        p = head(hs)
        lo = head(p)
        hi = head(tail(p))
        return xa_air_rt_w1d_b2b_u64_bytes(tail(hs), cons(
            ((hi >> 24) & 255),
            cons(
                ((hi >> 16) & 255),
                cons(
                    ((hi >> 8) & 255),
                    cons(
                        (hi & 255),
                        cons(((lo >> 24) & 255), cons(((lo >> 16) & 255), cons(((lo >> 8) & 255), cons((lo & 255), acc))))
                    )
                )
            )
        ))

# Static BLAKE2b data: 64-byte little-endian IV table and parameter validation error message.
def xa_air_rt_w1d_blake2b_data():
    return [
        [
            sym("data"),
            "rt_d_blake2b_iv",
            "raw",
            xa_air_rt_w1d_b2b_u64_bytes(xa_air_rt_w1d_b2b_iv_halves(), None)
        ],
        [
            sym("data"),
            "rt_d_blake2b_bad",
            "string",
            "bytes-blake2b: invalid out-len (1..64), key (0..64), salt (0..16), or personal (0..16)\n"
        ]
    ]

# RFC 7693 Section 2.7 message-word permutation rows for rounds 0..11 (rows 10 and 11 repeat 0 and 1).
# local
def xa_air_rt_w1d_b2b_sigma():
    return [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3],
        [11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4],
        [7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8],
        [9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13],
        [2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9],
        [12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11],
        [13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10],
        [6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5],
        [10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0],
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3]
    ]

# Emit one RFC 7693 G(v, a, b, c, d, m[mx], m[my]) quarter-round; two-step rotates match xa-air-rotl-match.
# local
def xa_air_rt_w1d_b2b_g(va, vb, vc, vd, mx, my):
    return [
        [sym("set!"), va, [sym("+"), [sym("+"), va, vb], [sym("load"), sym("i64"), sym("bp"), (mx * 8)]]],
        [sym("set!"), vd, [sym("xor"), vd, va]],
        [sym("set!"), vd, [sym("or"), [sym("shr"), vd, 32], [sym("shl"), vd, 32]]],
        [sym("set!"), vc, [sym("+"), vc, vd]],
        [sym("set!"), vb, [sym("xor"), vb, vc]],
        [sym("set!"), vb, [sym("or"), [sym("shr"), vb, 24], [sym("shl"), vb, 40]]],
        [sym("set!"), va, [sym("+"), [sym("+"), va, vb], [sym("load"), sym("i64"), sym("bp"), (my * 8)]]],
        [sym("set!"), vd, [sym("xor"), vd, va]],
        [sym("set!"), vd, [sym("or"), [sym("shr"), vd, 16], [sym("shl"), vd, 48]]],
        [sym("set!"), vc, [sym("+"), vc, vd]],
        [sym("set!"), vb, [sym("xor"), vb, vc]],
        [sym("set!"), vb, [sym("or"), [sym("shr"), vb, 63], [sym("shl"), vb, 1]]]
    ]

# Emit all eight G quarter-rounds (four column, four diagonal) for one SIGMA row.
# local
def xa_air_rt_w1d_b2b_round(row):
    __th_1 = xa_air_rt_w1d_b2b_g(sym("v3"), sym("v4"), sym("v9"), sym("v14"), nth(14, row), nth(15, row))
    __th_2 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v2"), sym("v7"), sym("v8"), sym("v13"), nth(12, row), nth(13, row)),
        __th_1
    )
    __th_3 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v1"), sym("v6"), sym("v11"), sym("v12"), nth(10, row), nth(11, row)),
        __th_2
    )
    __th_4 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v0"), sym("v5"), sym("v10"), sym("v15"), nth(8, row), nth(9, row)),
        __th_3
    )
    __th_5 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v3"), sym("v7"), sym("v11"), sym("v15"), nth(6, row), nth(7, row)),
        __th_4
    )
    __th_6 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v2"), sym("v6"), sym("v10"), sym("v14"), nth(4, row), nth(5, row)),
        __th_5
    )
    __th_7 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v1"), sym("v5"), sym("v9"), sym("v13"), nth(2, row), nth(3, row)),
        __th_6
    )
    return xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v0"), sym("v4"), sym("v8"), sym("v12"), nth(0, row), nth(1, row)),
        __th_7
    )

# Flatten all twelve unrolled BLAKE2b rounds in order with compile-time constant message offsets.
# local
def xa_air_rt_w1d_b2b_rounds(rows, acc):
    if (rows is None):
        return acc
    else:
        return xa_air_rt_w1d_b2b_rounds(tail(rows), xa_append_fast(acc, xa_air_rt_w1d_b2b_round(head(rows))))

# Fully unrolled constant-time 12-round RFC 7693 compression function `rt_w1d_blake2b_compress`.
# local
def xa_air_rt_w1d_blake2b_compress_routine():
    rounds = xa_air_rt_w1d_b2b_rounds(xa_air_rt_w1d_b2b_sigma(), None)
    return [
        sym("routine"),
        "rt_w1d_blake2b_compress",
        [
            [sym("st"), sym("ptr")],
            [sym("blk"), sym("i64")],
            [sym("t0"), sym("i64")],
            [sym("t1"), sym("i64")],
            [sym("f0"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
                [sym("iv"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_blake2b_iv"]]]],
                [sym("v0"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                [sym("v1"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8]],
                [sym("v2"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16]],
                [sym("v3"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24]],
                [sym("v4"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32]],
                [sym("v5"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 40]],
                [sym("v6"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 48]],
                [sym("v7"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 56]],
                [sym("v8"), sym("i64"), [sym("load"), sym("i64"), sym("iv"), 0]],
                [sym("v9"), sym("i64"), [sym("load"), sym("i64"), sym("iv"), 8]],
                [sym("v10"), sym("i64"), [sym("load"), sym("i64"), sym("iv"), 16]],
                [sym("v11"), sym("i64"), [sym("load"), sym("i64"), sym("iv"), 24]],
                [sym("v12"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("iv"), 32], sym("t0")]],
                [sym("v13"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("iv"), 40], sym("t1")]],
                [sym("v14"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("iv"), 48], sym("f0")]],
                [sym("v15"), sym("i64"), [sym("load"), sym("i64"), sym("iv"), 56]]
            ],
            cons(sym("progn"), rounds),
            [
                sym("store"),
                sym("i64"),
                sym("st"),
                0,
                [sym("xor"), [sym("load"), sym("i64"), sym("st"), 0], [sym("xor"), sym("v0"), sym("v8")]]
            ],
            [
                sym("store"),
                sym("i64"),
                sym("st"),
                8,
                [sym("xor"), [sym("load"), sym("i64"), sym("st"), 8], [sym("xor"), sym("v1"), sym("v9")]]
            ],
            [
                sym("store"),
                sym("i64"),
                sym("st"),
                16,
                [sym("xor"), [sym("load"), sym("i64"), sym("st"), 16], [sym("xor"), sym("v2"), sym("v10")]]
            ],
            [
                sym("store"),
                sym("i64"),
                sym("st"),
                24,
                [sym("xor"), [sym("load"), sym("i64"), sym("st"), 24], [sym("xor"), sym("v3"), sym("v11")]]
            ],
            [
                sym("store"),
                sym("i64"),
                sym("st"),
                32,
                [sym("xor"), [sym("load"), sym("i64"), sym("st"), 32], [sym("xor"), sym("v4"), sym("v12")]]
            ],
            [
                sym("store"),
                sym("i64"),
                sym("st"),
                40,
                [sym("xor"), [sym("load"), sym("i64"), sym("st"), 40], [sym("xor"), sym("v5"), sym("v13")]]
            ],
            [
                sym("store"),
                sym("i64"),
                sym("st"),
                48,
                [sym("xor"), [sym("load"), sym("i64"), sym("st"), 48], [sym("xor"), sym("v6"), sym("v14")]]
            ],
            [
                sym("store"),
                sym("i64"),
                sym("st"),
                56,
                [sym("xor"), [sym("load"), sym("i64"), sym("st"), 56], [sym("xor"), sym("v7"), sym("v15")]]
            ]
        ]
    ]

# BLAKE2b multi-block driver and builtin entrypoints (`bytes-blake2b` and `bytes-blake2b-param`).
# local
def xa_air_rt_w1d_blake2b_drivers():
    return [
        [
            sym("routine"),
            "rt_w1d_blake2b_zero128",
            [[sym("p"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("store"), sym("i64"), sym("p"), 0, 0],
            [sym("store"), sym("i64"), sym("p"), 8, 0],
            [sym("store"), sym("i64"), sym("p"), 16, 0],
            [sym("store"), sym("i64"), sym("p"), 24, 0],
            [sym("store"), sym("i64"), sym("p"), 32, 0],
            [sym("store"), sym("i64"), sym("p"), 40, 0],
            [sym("store"), sym("i64"), sym("p"), 48, 0],
            [sym("store"), sym("i64"), sym("p"), 56, 0],
            [sym("store"), sym("i64"), sym("p"), 64, 0],
            [sym("store"), sym("i64"), sym("p"), 72, 0],
            [sym("store"), sym("i64"), sym("p"), 80, 0],
            [sym("store"), sym("i64"), sym("p"), 88, 0],
            [sym("store"), sym("i64"), sym("p"), 96, 0],
            [sym("store"), sym("i64"), sym("p"), 104, 0],
            [sym("store"), sym("i64"), sym("p"), 112, 0],
            [sym("store"), sym("i64"), sym("p"), 120, 0]
        ],
        [
            sym("routine"),
            "rt_w1d_blake2b_raw",
            [
                [sym("od"), sym("i64")],
                [sym("ok"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("op"), sym("i64")],
                [sym("oo"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("od")], 8]],
                    [sym("klen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok")], 8]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8]],
                    [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op")], 8]],
                    [sym("olen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8]],
                    [sym("iv"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_blake2b_iv"]]]],
                    [sym("scr"), sym("ptr"), [sym("alloca"), 192]],
                    [sym("st"), sym("ptr"), sym("scr")],
                    [sym("blk"), sym("ptr"), [sym("ptr+"), sym("scr"), 64]],
                    [sym("t0"), sym("i64"), 0],
                    [sym("t1"), sym("i64"), 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("st"),
                    0,
                    [
                        sym("xor"),
                        [sym("load"), sym("i64"), sym("iv"), 0],
                        [sym("or"), [sym("or"), sym("olen"), [sym("shl"), sym("klen"), 8]], 16842752]
                    ]
                ],
                [sym("store"), sym("i64"), sym("st"), 8, [sym("load"), sym("i64"), sym("iv"), 8]],
                [sym("store"), sym("i64"), sym("st"), 16, [sym("load"), sym("i64"), sym("iv"), 16]],
                [sym("store"), sym("i64"), sym("st"), 24, [sym("load"), sym("i64"), sym("iv"), 24]],
                [sym("store"), sym("i64"), sym("st"), 32, [sym("load"), sym("i64"), sym("iv"), 32]],
                [sym("store"), sym("i64"), sym("st"), 40, [sym("load"), sym("i64"), sym("iv"), 40]],
                [sym("store"), sym("i64"), sym("st"), 48, [sym("load"), sym("i64"), sym("iv"), 48]],
                [sym("store"), sym("i64"), sym("st"), 56, [sym("load"), sym("i64"), sym("iv"), 56]],
                [
                    sym("if"),
                    [sym(">"), sym("slen"), 0],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("blk"), 0, 0],
                        [sym("store"), sym("i64"), sym("blk"), 8, 0],
                        [sym("memcpy"), sym("blk"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("slen")],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("st"),
                            32,
                            [sym("xor"), [sym("load"), sym("i64"), sym("st"), 32], [sym("load"), sym("i64"), sym("blk"), 0]]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("st"),
                            40,
                            [sym("xor"), [sym("load"), sym("i64"), sym("st"), 40], [sym("load"), sym("i64"), sym("blk"), 8]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("plen"), 0],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("blk"), 0, 0],
                        [sym("store"), sym("i64"), sym("blk"), 8, 0],
                        [sym("memcpy"), sym("blk"), [sym("i64->ptr"), [sym("+"), sym("op"), 16]], sym("plen")],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("st"),
                            48,
                            [sym("xor"), [sym("load"), sym("i64"), sym("st"), 48], [sym("load"), sym("i64"), sym("blk"), 0]]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("st"),
                            56,
                            [sym("xor"), [sym("load"), sym("i64"), sym("st"), 56], [sym("load"), sym("i64"), sym("blk"), 8]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("klen"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1d_blake2b_zero128", sym("blk")],
                        [sym("memcpy"), sym("blk"), [sym("i64->ptr"), [sym("+"), sym("ok"), 16]], sym("klen")],
                        [sym("set!"), sym("t0"), 128],
                        [
                            sym("if"),
                            [sym("=="), sym("dlen"), 0],
                            [sym("call-void"), "rt_w1d_blake2b_compress", sym("st"), [sym("ptr->i64"), sym("blk")], 128, 0, -1],
                            [sym("call-void"), "rt_w1d_blake2b_compress", sym("st"), [sym("ptr->i64"), sym("blk")], 128, 0, 0]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym(">"), sym("dlen"), 0], [sym("=="), sym("klen"), 0]],
                    [
                        sym("let"),
                        [[sym("pos"), sym("i64"), 0], [sym("dp"), sym("i64"), [sym("+"), sym("od"), 16]]],
                        [
                            sym("while"),
                            [sym(">"), [sym("-"), sym("dlen"), sym("pos")], 128],
                            [
                                sym("let"),
                                [[sym("nt0"), sym("i64"), [sym("+"), sym("t0"), 128]]],
                                [
                                    sym("set!"),
                                    sym("t1"),
                                    [sym("+"), sym("t1"), [sym("select"), [sym("u<"), sym("nt0"), sym("t0")], 1, 0]]
                                ],
                                [sym("set!"), sym("t0"), sym("nt0")]
                            ],
                            [
                                sym("call-void"),
                                "rt_w1d_blake2b_compress",
                                sym("st"),
                                [sym("+"), sym("dp"), sym("pos")],
                                sym("t0"),
                                sym("t1"),
                                0
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 128]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("rem"), sym("i64"), [sym("-"), sym("dlen"), sym("pos")]],
                                [sym("nt0"), sym("i64"), [sym("+"), sym("t0"), sym("rem")]]
                            ],
                            [
                                sym("set!"),
                                sym("t1"),
                                [sym("+"), sym("t1"), [sym("select"), [sym("u<"), sym("nt0"), sym("t0")], 1, 0]]
                            ],
                            [sym("set!"), sym("t0"), sym("nt0")],
                            [
                                sym("if"),
                                [sym("=="), sym("rem"), 128],
                                [
                                    sym("call-void"),
                                    "rt_w1d_blake2b_compress",
                                    sym("st"),
                                    [sym("+"), sym("dp"), sym("pos")],
                                    sym("t0"),
                                    sym("t1"),
                                    -1
                                ],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1d_blake2b_zero128", sym("blk")],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("rem"), 0],
                                        [sym("memcpy"), sym("blk"), [sym("i64->ptr"), [sym("+"), sym("dp"), sym("pos")]], sym("rem")]
                                    ],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_blake2b_compress",
                                        sym("st"),
                                        [sym("ptr->i64"), sym("blk")],
                                        sym("t0"),
                                        sym("t1"),
                                        -1
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("memcpy"), [sym("i64->ptr"), [sym("+"), sym("oo"), 16]], sym("st"), sym("olen")],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("scr"), 192],
                [sym("call-void"), "rt_w1d_blake2b_compress", sym("st"), [sym("ptr->i64"), sym("blk")], 0, 0, 0],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("st"), 64]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_blake2b_param",
            [
                [sym("data"), sym("val")],
                [sym("olen_v"), sym("val")],
                [sym("key"), sym("val")],
                [sym("salt"), sym("val")],
                [sym("pers"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wd"), sym("i64"), [sym("val->i64"), sym("data")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("olen_v")]],
                    [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("salt")]],
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pers")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wd"), 7], 2],
                        [sym("!="), [sym("and"), sym("wk"), 7], 2],
                        [sym("!="), [sym("and"), sym("ws"), 7], 2],
                        [sym("!="), [sym("and"), sym("wp"), 7], 2]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_w1d_err_not_num_val"]],
                [
                    sym("let"),
                    [
                        [sym("olen"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 2]], 8]],
                        [sym("klen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2]], 8]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]],
                        [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 2]], 8]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), [sym("-"), sym("olen"), 1], 63],
                            [sym("u>"), sym("klen"), 64],
                            [sym("u>"), sym("slen"), 16],
                            [sym("u>"), sym("plen"), 16]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_blake2b_bad"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [
                                sym("+"),
                                [sym("+"), 1, [sym("select"), [sym(">"), sym("klen"), 0], 1, 0]],
                                [sym("shr"), sym("dlen"), 7]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("olen")]],
                            [sym("od"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data")], 2]],
                            [sym("ok"), sym("i64"), [sym("-"), [sym("val->i64"), sym("key")], 2]],
                            [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("salt")], 2]],
                            [sym("op"), sym("i64"), [sym("-"), [sym("val->i64"), sym("pers")], 2]],
                            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                        ],
                        [sym("call-void"), "rt_w1d_blake2b_raw", sym("od"), sym("ok"), sym("os"), sym("op"), sym("oo")],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_blake2b",
            [[sym("data"), sym("val")], [sym("olen_v"), sym("val")], [sym("key"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("tailcall"),
                "rt_b_bytes_blake2b_param",
                sym("data"),
                sym("olen_v"),
                sym("key"),
                [sym("data"), "rt_d_empty"],
                [sym("data"), "rt_d_empty"]
            ]
        ]
    ]

# Complete BLAKE2b routine list merged into `xa-air-rt-w1d-routines`.
def xa_air_rt_w1d_blake2b_routines():
    return cons(xa_air_rt_w1d_blake2b_compress_routine(), xa_air_rt_w1d_blake2b_drivers())

