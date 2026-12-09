# [Alien pure view (python) | 9 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)

# Serialize a list of unsigned 32-bit integers into little-endian bytes for static .rodata.
# local
def xa_air_rt_w1d_sha1_u32_bytes(ws, acc):
    if (ws is None):
        return reverse(acc)
    else:
        w = head(ws)
        return xa_air_rt_w1d_sha1_u32_bytes(tail(ws), cons(((w >> 24) & 255), cons(((w >> 16) & 255), cons(((w >> 8) & 255), cons((w & 255), acc)))))

# Static FIPS 180-4 Section 5.3.1 SHA-1 initial hash values H0..H4 in native little-endian u32 order.
def xa_air_rt_w1d_sha1_data():
    return [
        [
            sym("data"),
            "rt_d_sha1_iv",
            "raw",
            xa_air_rt_w1d_sha1_u32_bytes([1732584193, 4023233417, 2562383102, 271733878, 3285377520], None)
        ]
    ]

# Emit the core state-update pair for one SHA-1 round `rnd` using current schedule word `w`.
# local
def xa_air_rt_w1d_sha1_step(rnd, va, vb, vc, vd, ve):
    fexpr = ([sym("xor"), vd, [sym("and"), vb, [sym("xor"), vc, vd]]] if (rnd < 20) else ([sym("xor"), vb, [sym("xor"), vc, vd]] if (rnd < 40) else ([sym("or"), [sym("and"), vb, vc], [sym("and"), vd, [sym("or"), vb, vc]]] if (rnd < 60) else [sym("xor"), vb, [sym("xor"), vc, vd]])))
    kconst = (1518500249 if (rnd < 20) else (1859775393 if (rnd < 40) else (-1894007588 if (rnd < 60) else -899497514)))
    return [
        [
            sym("set!"),
            ve,
            [sym("+"), [sym("+"), [sym("+"), ve, [sym("rotr32"), va, 27]], [sym("+"), fexpr, kconst]], sym("w")]
        ],
        [sym("set!"), vb, [sym("rotr32"), vb, 2]]
    ]

# Emit cyclic 16-word message-schedule expansion and state update for SHA-1 round `rnd` in 16..79.
# local
def xa_air_rt_w1d_sha1_sched_step(rnd, va, vb, vc, vd, ve):
    s = (rnd & 15)
    i2 = ((s + 2) & 15)
    i8 = ((s + 8) & 15)
    i13 = ((s + 13) & 15)
    wload = [
        sym("set!"),
        sym("w"),
        [
            sym("rotr32"),
            [
                sym("xor"),
                [
                    sym("xor"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), (i13 * 4)]],
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), (i8 * 4)]]
                ],
                [
                    sym("xor"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), (i2 * 4)]],
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), (s * 4)]]
                ]
            ],
            31
        ]
    ]
    step = xa_air_rt_w1d_sha1_step(rnd, va, vb, vc, vd, ve)
    if (rnd < 77):
        return cons(
            wload,
            cons([sym("store"), sym("i32"), sym("wp"), (s * 4), [sym("trunc"), sym("i32"), sym("w")]], step)
        )
    else:
        return cons(wload, step)

# Flatten all 80 unrolled SHA-1 rounds while rotating the five working variable names each step.
# local
def xa_air_rt_w1d_sha1_rounds(rnd, stvars, acc):
    if (rnd >= 80):
        return acc
    else:
        va = nth(0, stvars)
        vb = nth(1, stvars)
        vc = nth(2, stvars)
        vd = nth(3, stvars)
        ve = nth(4, stvars)
        nst = [ve, va, vb, vc, vd]
        stmts = ((
            lambda step:
                (
                    cons(
                        [sym("set!"), sym("qw"), [sym("bswap64"), [sym("load"), sym("i64"), sym("bp"), (rnd * 4)]]],
                        cons(
                            [sym("set!"), sym("w"), [sym("shr"), sym("qw"), 32]],
                            cons([sym("store"), sym("i32"), sym("wp"), (rnd * 4), [sym("trunc"), sym("i32"), sym("w")]], step)
                        )
                    )
                    if al_num_eq((rnd & 1), 0)
                    else cons(
                        [sym("set!"), sym("w"), sym("qw")],
                        cons([sym("store"), sym("i32"), sym("wp"), (rnd * 4), [sym("trunc"), sym("i32"), sym("w")]], step)
                    )
                )
        )(xa_air_rt_w1d_sha1_step(rnd, va, vb, vc, vd, ve)) if (rnd < 16) else xa_air_rt_w1d_sha1_sched_step(rnd, va, vb, vc, vd, ve))
        return xa_air_rt_w1d_sha1_rounds((rnd + 1), nst, xa_append_fast(acc, stmts))

# Fully unrolled constant-time 80-round FIPS 180-4 SHA-1 multi-block compressor `rt_w1d_sha1_compress`.
# local
def xa_air_rt_w1d_sha1_compress_routine():
    rounds = xa_air_rt_w1d_sha1_rounds(0, [sym("a"), sym("b"), sym("c"), sym("d"), sym("e")], None)
    return [
        sym("routine"),
        "rt_w1d_sha1_compress",
        [
            [sym("st"), sym("ptr")],
            [sym("blk"), sym("i64")],
            [sym("nblks"), sym("i64")],
            [sym("wp"), sym("ptr")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
                [sym("rem"), sym("i64"), sym("nblks")],
                [sym("qw"), sym("i64"), 0],
                [sym("w"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym(">"), sym("rem"), 0],
                [
                    sym("let"),
                    [
                        [sym("a"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0]]],
                        [sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 4]]],
                        [sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 8]]],
                        [sym("d"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 12]]],
                        [sym("e"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 16]]]
                    ],
                    cons(sym("progn"), rounds),
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        0,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0]], sym("a")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        4,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 4]], sym("b")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        8,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 8]], sym("c")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        12,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 12]], sym("d")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        16,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 16]], sym("e")]
                        ]
                    ],
                    [sym("set!"), sym("bp"), [sym("ptr+"), sym("bp"), 64]],
                    [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1]]
                ]
            ]
        ]
    ]

# SHA-1 block-zero helper, HW leaf stub, raw driver and `bytes-sha1` builtin entrypoint.
# local
def xa_air_rt_w1d_sha1_hash_routines():
    return [
        [
            sym("routine"),
            "rt_sha1_blocks_shani",
            [[sym("st"), sym("ptr")], [sym("blk"), sym("i64")], [sym("nblks"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noinline"), sym("hw-sha1")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1d_sha1_zero64",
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
            [sym("store"), sym("i64"), sym("p"), 56, 0]
        ],
        [
            sym("routine"),
            "rt_w1d_sha1_raw",
            [[sym("mp"), sym("i64")], [sym("mlen"), sym("i64")], [sym("op"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("iv"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha1_iv"]]]],
                    [
                        sym("shani"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ],
                    [sym("scr"), sym("ptr"), [sym("alloca"), 224]],
                    [sym("st"), sym("ptr"), sym("scr")],
                    [sym("wp"), sym("ptr"), [sym("ptr+"), sym("scr"), 24]],
                    [sym("blk"), sym("ptr"), [sym("ptr+"), sym("scr"), 88]],
                    [sym("nfull"), sym("i64"), [sym("shr"), sym("mlen"), 6]],
                    [sym("rem"), sym("i64"), [sym("and"), sym("mlen"), 63]]
                ],
                [sym("store"), sym("i64"), sym("st"), 0, [sym("load"), sym("i64"), sym("iv"), 0]],
                [sym("store"), sym("i64"), sym("st"), 8, [sym("load"), sym("i64"), sym("iv"), 8]],
                [sym("store"), sym("i32"), sym("st"), 16, [sym("load"), sym("i32"), sym("iv"), 16]],
                [
                    sym("if"),
                    [sym(">"), sym("nfull"), 0],
                    [
                        sym("if"),
                        [sym("=="), sym("shani"), 1],
                        [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), sym("mp"), sym("nfull")],
                        [sym("call-void"), "rt_w1d_sha1_compress", sym("st"), sym("mp"), sym("nfull"), sym("wp")]
                    ]
                ],
                [sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
                [
                    sym("if"),
                    [sym(">="), sym("rem"), 56],
                    [sym("call-void"), "rt_w1d_sha1_zero64", [sym("ptr+"), sym("blk"), 64]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("rem"), 0],
                    [
                        sym("memcpy"),
                        sym("blk"),
                        [sym("i64->ptr"), [sym("+"), sym("mp"), [sym("shl"), sym("nfull"), 6]]],
                        sym("rem")
                    ]
                ],
                [sym("store"), sym("i8"), sym("blk"), sym("rem"), [sym("trunc"), sym("i8"), 128]],
                [
                    sym("let"),
                    [[sym("nb"), sym("i64"), [sym("if"), [sym(">="), sym("rem"), 56], 2, 1]]],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("blk"),
                        [sym("-"), [sym("shl"), sym("nb"), 6], 8],
                        [sym("bswap64"), [sym("shl"), sym("mlen"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("shani"), 1],
                        [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], sym("nb")],
                        [
                            sym("call-void"),
                            "rt_w1d_sha1_compress",
                            sym("st"),
                            [sym("ptr->i64"), sym("blk")],
                            sym("nb"),
                            sym("wp")
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("o"), sym("ptr"), [sym("i64->ptr"), sym("op")]]],
                    [sym("store"), sym("i32"), sym("o"), 0, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 0]]],
                    [sym("store"), sym("i32"), sym("o"), 4, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 4]]],
                    [sym("store"), sym("i32"), sym("o"), 8, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 8]]],
                    [sym("store"), sym("i32"), sym("o"), 12, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 12]]],
                    [sym("store"), sym("i32"), sym("o"), 16, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 16]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("shani"), 1],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("st"), 0, 0],
                        [sym("store"), sym("i64"), sym("st"), 8, 0],
                        [sym("store"), sym("i64"), sym("st"), 16, 0],
                        [sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
                        [
                            sym("if"),
                            [sym(">="), sym("rem"), 56],
                            [sym("call-void"), "rt_w1d_sha1_zero64", [sym("ptr+"), sym("blk"), 64]]
                        ]
                    ],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("scr"), 224]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_sha1",
            [[sym("data"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("wd"), sym("i64"), [sym("val->i64"), sym("data")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wd"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        [
                            sym("+"),
                            1,
                            [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 2]], 8], 6]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 20]],
                        [sym("od"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data")], 2]],
                        [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_sha1_raw",
                        [sym("+"), sym("od"), 16],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("od")], 8],
                        [sym("+"), sym("oo"), 16]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ]
    ]

# RFC 2104 HMAC-SHA1 raw driver and `bytes-hmac-sha1` builtin entrypoint.
# local
def xa_air_rt_w1d_hmac_sha1_routines():
    return [
        [
            sym("routine"),
            "rt_w1d_hmac_sha1_raw",
            [
                [sym("kp"), sym("i64")],
                [sym("klen"), sym("i64")],
                [sym("mp"), sym("i64")],
                [sym("mlen"), sym("i64")],
                [sym("op"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("iv"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha1_iv"]]]],
                    [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]],
                    [
                        sym("shani"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ],
                    [sym("ip_c"), sym("i64"), [sym("load"), sym("i64"), sym("hcp"), 0]],
                    [sym("op_c"), sym("i64"), [sym("load"), sym("i64"), sym("hcp"), 16]],
                    [sym("scr"), sym("ptr"), [sym("alloca"), 408]],
                    [sym("st"), sym("ptr"), sym("scr")],
                    [sym("wp"), sym("ptr"), [sym("ptr+"), sym("scr"), 24]],
                    [sym("ipad"), sym("ptr"), [sym("ptr+"), sym("scr"), 88]],
                    [sym("blk"), sym("ptr"), [sym("ptr+"), sym("scr"), 152]],
                    [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scr"), 280]],
                    [sym("oblk"), sym("ptr"), [sym("ptr+"), sym("scr"), 344]],
                    [sym("nfull"), sym("i64"), [sym("shr"), sym("mlen"), 6]],
                    [sym("rem"), sym("i64"), [sym("and"), sym("mlen"), 63]],
                    [sym("j"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_w1d_sha1_zero64", sym("ipad")],
                [
                    sym("if"),
                    [sym(">"), sym("klen"), 64],
                    [sym("call-void"), "rt_w1d_sha1_raw", sym("kp"), sym("klen"), [sym("ptr->i64"), sym("ipad")]],
                    [
                        sym("if"),
                        [sym(">"), sym("klen"), 0],
                        [sym("memcpy"), sym("ipad"), [sym("i64->ptr"), sym("kp")], sym("klen")]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("j"), 64],
                    [
                        sym("let"),
                        [[sym("kw"), sym("i64"), [sym("load"), sym("i64"), sym("ipad"), sym("j")]]],
                        [sym("store"), sym("i64"), sym("opad"), sym("j"), [sym("xor"), sym("kw"), sym("op_c")]],
                        [sym("store"), sym("i64"), sym("ipad"), sym("j"), [sym("xor"), sym("kw"), sym("ip_c")]]
                    ],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 8]]
                ],
                [sym("store"), sym("i64"), sym("st"), 0, [sym("load"), sym("i64"), sym("iv"), 0]],
                [sym("store"), sym("i64"), sym("st"), 8, [sym("load"), sym("i64"), sym("iv"), 8]],
                [sym("store"), sym("i32"), sym("st"), 16, [sym("load"), sym("i32"), sym("iv"), 16]],
                [sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
                [
                    sym("if"),
                    [sym(">="), sym("rem"), 56],
                    [sym("call-void"), "rt_w1d_sha1_zero64", [sym("ptr+"), sym("blk"), 64]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("rem"), 0],
                    [
                        sym("memcpy"),
                        sym("blk"),
                        [sym("i64->ptr"), [sym("+"), sym("mp"), [sym("shl"), sym("nfull"), 6]]],
                        sym("rem")
                    ]
                ],
                [sym("store"), sym("i8"), sym("blk"), sym("rem"), [sym("trunc"), sym("i8"), 128]],
                [
                    sym("let"),
                    [[sym("nb"), sym("i64"), [sym("if"), [sym(">="), sym("rem"), 56], 2, 1]]],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("blk"),
                        [sym("-"), [sym("shl"), sym("nb"), 6], 8],
                        [sym("bswap64"), [sym("shl"), [sym("+"), sym("mlen"), 64], 3]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("shani"), 1],
                        [
                            sym("if"),
                            [sym("=="), sym("nfull"), 0],
                            [
                                sym("call-void"),
                                "rt_sha1_blocks_shani",
                                sym("st"),
                                [sym("ptr->i64"), sym("ipad")],
                                [sym("+"), sym("nb"), 1]
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), [sym("ptr->i64"), sym("ipad")], 1],
                                [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), sym("mp"), sym("nfull")],
                                [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], sym("nb")]
                            ]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1d_sha1_compress", sym("st"), [sym("ptr->i64"), sym("ipad")], 1, sym("wp")],
                            [
                                sym("if"),
                                [sym(">"), sym("nfull"), 0],
                                [sym("call-void"), "rt_w1d_sha1_compress", sym("st"), sym("mp"), sym("nfull"), sym("wp")]
                            ],
                            [
                                sym("call-void"),
                                "rt_w1d_sha1_compress",
                                sym("st"),
                                [sym("ptr->i64"), sym("blk")],
                                sym("nb"),
                                sym("wp")
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w1d_sha1_zero64", sym("oblk")],
                [
                    sym("store"),
                    sym("i32"),
                    sym("oblk"),
                    0,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 0]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("oblk"),
                    4,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 4]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("oblk"),
                    8,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 8]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("oblk"),
                    12,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 12]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("oblk"),
                    16,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 16]]
                ],
                [sym("store"), sym("i8"), sym("oblk"), 20, [sym("trunc"), sym("i8"), 128]],
                [sym("store"), sym("i64"), sym("oblk"), 56, [sym("bswap64"), 672]],
                [sym("store"), sym("i64"), sym("st"), 0, [sym("load"), sym("i64"), sym("iv"), 0]],
                [sym("store"), sym("i64"), sym("st"), 8, [sym("load"), sym("i64"), sym("iv"), 8]],
                [sym("store"), sym("i32"), sym("st"), 16, [sym("load"), sym("i32"), sym("iv"), 16]],
                [
                    sym("if"),
                    [sym("=="), sym("shani"), 1],
                    [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), [sym("ptr->i64"), sym("opad")], 2],
                    [sym("call-void"), "rt_w1d_sha1_compress", sym("st"), [sym("ptr->i64"), sym("opad")], 2, sym("wp")]
                ],
                [
                    sym("let"),
                    [[sym("o"), sym("ptr"), [sym("i64->ptr"), sym("op")]]],
                    [sym("store"), sym("i32"), sym("o"), 0, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 0]]],
                    [sym("store"), sym("i32"), sym("o"), 4, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 4]]],
                    [sym("store"), sym("i32"), sym("o"), 8, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 8]]],
                    [sym("store"), sym("i32"), sym("o"), 12, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 12]]],
                    [sym("store"), sym("i32"), sym("o"), 16, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 16]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("shani"), 1],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("st"), 0, 0],
                        [sym("store"), sym("i64"), sym("st"), 8, 0],
                        [sym("store"), sym("i64"), sym("st"), 16, 0],
                        [sym("call-void"), "rt_w1d_sha1_zero64", sym("ipad")],
                        [sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
                        [
                            sym("if"),
                            [sym(">="), sym("rem"), 56],
                            [sym("call-void"), "rt_w1d_sha1_zero64", [sym("ptr+"), sym("blk"), 64]]
                        ],
                        [sym("call-void"), "rt_w1d_sha1_zero64", sym("opad")],
                        [sym("call-void"), "rt_w1d_sha1_zero64", sym("oblk")]
                    ],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("scr"), 408]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_hmac_sha1",
            [[sym("key"), sym("val")], [sym("msg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
                    [sym("wm"), sym("i64"), [sym("val->i64"), sym("msg")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wk"), 7], 2], [sym("!="), [sym("and"), sym("wm"), 7], 2]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("let*"),
                        [
                            [
                                sym("klen0"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2]], 8]
                            ],
                            [
                                sym("mlen0"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wm"), 2]], 8]
                            ],
                            [sym("kcost"), sym("i64"), [sym("select"), [sym(">"), sym("klen0"), 64], sym("klen0"), 0]]
                        ],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 2, [sym("shr"), [sym("+"), sym("kcost"), sym("mlen0")], 6]]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 20]],
                        [sym("ok"), sym("i64"), [sym("-"), [sym("val->i64"), sym("key")], 2]],
                        [sym("om"), sym("i64"), [sym("-"), [sym("val->i64"), sym("msg")], 2]],
                        [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_hmac_sha1_raw",
                        [sym("+"), sym("ok"), 16],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok")], 8],
                        [sym("+"), sym("om"), 16],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om")], 8],
                        [sym("+"), sym("oo"), 16]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ]
    ]

# Complete SHA-1 and HMAC-SHA1 routine list merged into `xa-air-rt-w1d-routines`.
def xa_air_rt_w1d_sha1_routines():
    return cons(
        xa_air_rt_w1d_sha1_compress_routine(),
        xa_append_fast(xa_air_rt_w1d_sha1_hash_routines(), xa_air_rt_w1d_hmac_sha1_routines())
    )

