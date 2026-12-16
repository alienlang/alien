# [Alien pure view (python) | 13 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)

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

# Compact constant-time 80-round FIPS 180-4 SHA-1 multi-block SW fallback compressor `rt_w1d_sha1_compress`.
# local
def xa_air_rt_w1d_sha1_compress_routine():
    return [
        sym("routine"),
        "rt_w1d_sha1_compress",
        [[sym("st"), sym("ptr")], [sym("$x7"), sym("blk"), sym("nblks")], [sym("wp"), sym("ptr")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]], [sym("rem"), sym("i64"), sym("nblks")]],
            [
                sym("while"),
                [sym(">"), sym("rem"), 0],
                [
                    sym("$x9"),
                    [
                        sym("a"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0]],
                        sym("b"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 4]],
                        sym("c"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 8]],
                        sym("d"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 12]],
                        sym("e"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 16]],
                        sym("rnd"),
                        0
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("rnd"), 80],
                        [
                            sym("$x8"),
                            [
                                sym("s"),
                                [sym("and"), sym("rnd"), 15],
                                sym("s4"),
                                [sym("shl"), sym("s"), 2],
                                sym("w"),
                                [
                                    sym("if"),
                                    [sym("<"), sym("rnd"), 16],
                                    [sym("zext"), sym("i64"), [sym("bswap32"), [sym("load"), sym("i32"), sym("bp"), sym("s4")]]],
                                    [
                                        sym("rotr32"),
                                        [
                                            sym("xor"),
                                            [
                                                sym("xor"),
                                                [
                                                    sym("zext"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i32"), sym("wp"), [sym("shl"), [sym("and"), [sym("+"), sym("s"), 13], 15], 2]]
                                                ],
                                                [
                                                    sym("zext"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i32"), sym("wp"), [sym("shl"), [sym("and"), [sym("+"), sym("s"), 8], 15], 2]]
                                                ]
                                            ],
                                            [
                                                sym("xor"),
                                                [
                                                    sym("zext"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i32"), sym("wp"), [sym("shl"), [sym("and"), [sym("+"), sym("s"), 2], 15], 2]]
                                                ],
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), sym("s4")]]
                                            ]
                                        ],
                                        31
                                    ]
                                ],
                                sym("f"),
                                [
                                    sym("if"),
                                    [sym("<"), sym("rnd"), 20],
                                    [sym("xor"), sym("d"), [sym("and"), sym("b"), [sym("xor"), sym("c"), sym("d")]]],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("rnd"), 40],
                                        [sym("xor"), sym("b"), [sym("xor"), sym("c"), sym("d")]],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("rnd"), 60],
                                            [
                                                sym("or"),
                                                [sym("and"), sym("b"), sym("c")],
                                                [sym("and"), sym("d"), [sym("or"), sym("b"), sym("c")]]
                                            ],
                                            [sym("xor"), sym("b"), [sym("xor"), sym("c"), sym("d")]]
                                        ]
                                    ]
                                ],
                                sym("k"),
                                [
                                    sym("if"),
                                    [sym("<"), sym("rnd"), 20],
                                    1518500249,
                                    [
                                        sym("if"),
                                        [sym("<"), sym("rnd"), 40],
                                        1859775393,
                                        [sym("if"), [sym("<"), sym("rnd"), 60], -1894007588, -899497514]
                                    ]
                                ],
                                sym("t0"),
                                [
                                    sym("+"),
                                    [sym("+"), [sym("+"), sym("e"), [sym("rotr32"), sym("a"), 27]], [sym("+"), sym("f"), sym("k")]],
                                    sym("w")
                                ]
                            ],
                            [sym("store"), sym("i32"), sym("wp"), sym("s4"), [sym("trunc"), sym("i32"), sym("w")]],
                            [
                                sym("$x10"),
                                sym("e"),
                                sym("d"),
                                sym("d"),
                                sym("c"),
                                sym("c"),
                                [sym("rotr32"), sym("b"), 2],
                                sym("b"),
                                sym("a"),
                                sym("a"),
                                sym("t0")
                            ],
                            [sym("$x23"), sym("rnd"), 1]
                        ]
                    ],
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
                    [sym("$x24"), sym("rem"), 1]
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
            [[sym("st"), sym("ptr")], [sym("$x7"), sym("blk"), sym("nblks")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("hw-sha1")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1d_sha1_zero64",
            [[sym("p"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("$x3"), sym("p"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0, 56, 0]
        ],
        [
            sym("routine"),
            "rt_w1d_sha1_raw",
            [[sym("$x7"), sym("mp"), sym("mlen"), sym("op")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("iv"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha1_iv"]]]],
                    [sym("shani"), sym("i64"), [sym("call"), "rt_w1d_sha256_hw_flag"]],
                    [sym("scr"), sym("ptr"), [sym("alloca"), 224]],
                    [sym("st"), sym("ptr"), sym("scr")],
                    [sym("wp"), sym("ptr"), [sym("ptr+"), sym("scr"), 24]],
                    [sym("blk"), sym("ptr"), [sym("ptr+"), sym("scr"), 88]],
                    [sym("$x2"), sym("nfull"), [sym("shr"), sym("mlen"), 6], sym("rem"), [sym("and"), sym("mlen"), 63]]
                ],
                [
                    sym("$x3"),
                    sym("st"),
                    0,
                    [sym("load"), sym("i64"), sym("iv"), 0],
                    8,
                    [sym("load"), sym("i64"), sym("iv"), 8]
                ],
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
                [sym("$x4"), sym("blk"), sym("rem"), 128],
                [
                    sym("$x9"),
                    [sym("nb"), [sym("if"), [sym(">="), sym("rem"), 56], 2, 1]],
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
                        [sym("$x3"), sym("st"), 0, 0, 8, 0, 16, 0],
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
                sym("$x9"),
                [sym("wd"), [sym("val->i64"), sym("data")]],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), sym("wd"), 7], 2],
                    [sym("call-void"), "rt_err_not_str"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        [sym("+"), 1, [sym("shr"), [sym("$x6"), [sym("-"), sym("wd"), 2], 8], 6]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 20]],
                        [
                            sym("$x2"),
                            sym("od"),
                            [sym("-"), [sym("val->i64"), sym("data")], 2],
                            sym("oo"),
                            [sym("-"), [sym("val->i64"), sym("out")], 2]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_sha1_raw",
                        [sym("+"), sym("od"), 16],
                        [sym("$x6"), sym("od"), 8],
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
    return [[
        sym("routine"),
        "rt_w1d_hmac_sha1_raw",
        [[sym("$x7"), sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("iv"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha1_iv"]]]],
                [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]],
                [
                    sym("$x2"),
                    sym("shani"),
                    [sym("call"), "rt_w1d_sha256_hw_flag"],
                    sym("ip_c"),
                    [sym("load"), sym("i64"), sym("hcp"), 0],
                    sym("op_c"),
                    [sym("load"), sym("i64"), sym("hcp"), 16]
                ],
                [sym("scr"), sym("ptr"), [sym("alloca"), 408]],
                [sym("st"), sym("ptr"), sym("scr")],
                [sym("wp"), sym("ptr"), [sym("ptr+"), sym("scr"), 24]],
                [sym("ipad"), sym("ptr"), [sym("ptr+"), sym("scr"), 88]],
                [sym("blk"), sym("ptr"), [sym("ptr+"), sym("scr"), 152]],
                [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scr"), 280]],
                [sym("oblk"), sym("ptr"), [sym("ptr+"), sym("scr"), 344]],
                [
                    sym("$x2"),
                    sym("nfull"),
                    [sym("shr"), sym("mlen"), 6],
                    sym("rem"),
                    [sym("and"), sym("mlen"), 63],
                    sym("j"),
                    0
                ]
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
                    sym("$x9"),
                    [sym("kw"), [sym("load"), sym("i64"), sym("ipad"), sym("j")]],
                    [sym("store"), sym("i64"), sym("opad"), sym("j"), [sym("xor"), sym("kw"), sym("op_c")]],
                    [sym("store"), sym("i64"), sym("ipad"), sym("j"), [sym("xor"), sym("kw"), sym("ip_c")]]
                ],
                [sym("$x23"), sym("j"), 8]
            ],
            [
                sym("$x3"),
                sym("st"),
                0,
                [sym("load"), sym("i64"), sym("iv"), 0],
                8,
                [sym("load"), sym("i64"), sym("iv"), 8]
            ],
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
            [sym("$x4"), sym("blk"), sym("rem"), 128],
            [
                sym("$x9"),
                [sym("nb"), [sym("if"), [sym(">="), sym("rem"), 56], 2, 1]],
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
                        sym("$x13"),
                        sym("nfull"),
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
            [sym("$x4"), sym("oblk"), 20, 128],
            [sym("store"), sym("i64"), sym("oblk"), 56, [sym("bswap64"), 672]],
            [
                sym("$x3"),
                sym("st"),
                0,
                [sym("load"), sym("i64"), sym("iv"), 0],
                8,
                [sym("load"), sym("i64"), sym("iv"), 8]
            ],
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
                    [sym("$x3"), sym("st"), 0, 0, 8, 0, 16, 0],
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
    ], [
        sym("routine"),
        "rt_b_bytes_hmac_sha1",
        [[sym("key"), sym("val")], [sym("msg"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
            sym("$x9"),
            [sym("wk"), [sym("val->i64"), sym("key")], sym("wm"), [sym("val->i64"), sym("msg")]],
            [
                sym("$x11"),
                [sym("or"), [sym("!="), [sym("and"), sym("wk"), 7], 2], [sym("!="), [sym("and"), sym("wm"), 7], 2]],
                [sym("call-void"), "rt_err_not_str"],
                [sym("ret"), [None]]
            ],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("$x8"),
                    [
                        sym("klen0"),
                        [sym("$x6"), [sym("-"), sym("wk"), 2], 8],
                        sym("mlen0"),
                        [sym("$x6"), [sym("-"), sym("wm"), 2], 8],
                        sym("kcost"),
                        [sym("select"), [sym(">"), sym("klen0"), 64], sym("klen0"), 0]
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
                    [
                        sym("$x2"),
                        sym("ok"),
                        [sym("-"), [sym("val->i64"), sym("key")], 2],
                        sym("om"),
                        [sym("-"), [sym("val->i64"), sym("msg")], 2],
                        sym("oo"),
                        [sym("-"), [sym("val->i64"), sym("out")], 2]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_w1d_hmac_sha1_raw",
                    [sym("+"), sym("ok"), 16],
                    [sym("$x6"), sym("ok"), 8],
                    [sym("+"), sym("om"), 16],
                    [sym("$x6"), sym("om"), 8],
                    [sym("+"), sym("oo"), 16]
                ],
                [sym("ret"), sym("out")]
            ]
        ]
    ]]

# Generated routine `rt_w1d_aes_dec_planes(rkp, nr, pl)`: constant-time 4-block bitsliced AES decryption in place.
# local
def xa_air_rt_w1d_aes_dec_planes_routine():
    return [sym("routine"), "rt_w1d_aes_dec_planes", [[sym("rkp"), sym("ptr")], [sym("nr"), sym("i64")], [sym("pl"), sym("ptr")]], sym("->"), None, [sym("attrs"), sym("noguard")], [sym("let*"), [
        [sym("top"), sym("i64"), [sym("shl"), sym("nr"), 6]],
        [sym("r"), sym("i64"), [sym("-"), sym("nr"), 1]]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        0,
        [
            sym("xor"),
            [sym("load"), sym("i64"), sym("pl"), 0],
            [sym("load"), sym("i64"), sym("rkp"), sym("top")]
        ]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        8,
        [
            sym("xor"),
            [sym("load"), sym("i64"), sym("pl"), 8],
            [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("top"), 8]]
        ]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        16,
        [
            sym("xor"),
            [sym("load"), sym("i64"), sym("pl"), 16],
            [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("top"), 16]]
        ]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        24,
        [
            sym("xor"),
            [sym("load"), sym("i64"), sym("pl"), 24],
            [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("top"), 24]]
        ]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        32,
        [
            sym("xor"),
            [sym("load"), sym("i64"), sym("pl"), 32],
            [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("top"), 32]]
        ]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        40,
        [
            sym("xor"),
            [sym("load"), sym("i64"), sym("pl"), 40],
            [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("top"), 40]]
        ]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        48,
        [
            sym("xor"),
            [sym("load"), sym("i64"), sym("pl"), 48],
            [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("top"), 48]]
        ]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        56,
        [
            sym("xor"),
            [sym("load"), sym("i64"), sym("pl"), 56],
            [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("top"), 56]]
        ]
    ], [sym("while"), [sym(">="), sym("r"), 0], [sym("let*"), [
        [sym("ro"), sym("i64"), [sym("shl"), sym("r"), 6]],
        [sym("q0"), sym("i64"), xa_air_rt_w1d_aes_isr([sym("load"), sym("i64"), sym("pl"), 0])],
        [sym("q1"), sym("i64"), xa_air_rt_w1d_aes_isr([sym("load"), sym("i64"), sym("pl"), 8])],
        [sym("q2"), sym("i64"), xa_air_rt_w1d_aes_isr([sym("load"), sym("i64"), sym("pl"), 16])],
        [sym("q3"), sym("i64"), xa_air_rt_w1d_aes_isr([sym("load"), sym("i64"), sym("pl"), 24])],
        [sym("q4"), sym("i64"), xa_air_rt_w1d_aes_isr([sym("load"), sym("i64"), sym("pl"), 32])],
        [sym("q5"), sym("i64"), xa_air_rt_w1d_aes_isr([sym("load"), sym("i64"), sym("pl"), 40])],
        [sym("q6"), sym("i64"), xa_air_rt_w1d_aes_isr([sym("load"), sym("i64"), sym("pl"), 48])],
        [sym("q7"), sym("i64"), xa_air_rt_w1d_aes_isr([sym("load"), sym("i64"), sym("pl"), 56])]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        0,
        [sym("xor"), [sym("xor"), sym("q7"), sym("q5")], [sym("xor"), sym("q2"), -1]]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        8,
        [sym("xor"), [sym("xor"), sym("q0"), sym("q6")], sym("q3")]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        16,
        [sym("xor"), [sym("xor"), sym("q1"), sym("q7")], [sym("xor"), sym("q4"), -1]]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        24,
        [sym("xor"), [sym("xor"), sym("q2"), sym("q0")], sym("q5")]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        32,
        [sym("xor"), [sym("xor"), sym("q3"), sym("q1")], sym("q6")]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        40,
        [sym("xor"), [sym("xor"), sym("q4"), sym("q2")], sym("q7")]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        48,
        [sym("xor"), [sym("xor"), sym("q5"), sym("q3")], sym("q0")]
    ], [
        sym("store"),
        sym("i64"),
        sym("pl"),
        56,
        [sym("xor"), [sym("xor"), sym("q6"), sym("q4")], sym("q1")]
    ], [sym("call-void"), "rt_w1d_aes_bp_sbox_planes", sym("pl"), -1], [
        sym("let*"),
        [
            [sym("s0"), sym("i64"), [sym("load"), sym("i64"), sym("pl"), 0]],
            [sym("s1"), sym("i64"), [sym("load"), sym("i64"), sym("pl"), 8]],
            [sym("s2"), sym("i64"), [sym("load"), sym("i64"), sym("pl"), 16]],
            [sym("s3"), sym("i64"), [sym("load"), sym("i64"), sym("pl"), 24]],
            [sym("s4"), sym("i64"), [sym("load"), sym("i64"), sym("pl"), 32]],
            [sym("s5"), sym("i64"), [sym("load"), sym("i64"), sym("pl"), 40]],
            [sym("s6"), sym("i64"), [sym("load"), sym("i64"), sym("pl"), 48]],
            [sym("s7"), sym("i64"), [sym("load"), sym("i64"), sym("pl"), 56]],
            [
                sym("c0"),
                sym("i64"),
                [
                    sym("xor"),
                    [sym("xor"), [sym("xor"), sym("s7"), sym("s5")], [sym("xor"), sym("s2"), -1]],
                    [sym("load"), sym("i64"), sym("rkp"), sym("ro")]
                ]
            ],
            [
                sym("c1"),
                sym("i64"),
                [
                    sym("xor"),
                    [sym("xor"), [sym("xor"), sym("s0"), sym("s6")], sym("s3")],
                    [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("ro"), 8]]
                ]
            ],
            [
                sym("c2"),
                sym("i64"),
                [
                    sym("xor"),
                    [sym("xor"), [sym("xor"), sym("s1"), sym("s7")], [sym("xor"), sym("s4"), -1]],
                    [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("ro"), 16]]
                ]
            ],
            [
                sym("c3"),
                sym("i64"),
                [
                    sym("xor"),
                    [sym("xor"), [sym("xor"), sym("s2"), sym("s0")], sym("s5")],
                    [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("ro"), 24]]
                ]
            ],
            [
                sym("c4"),
                sym("i64"),
                [
                    sym("xor"),
                    [sym("xor"), [sym("xor"), sym("s3"), sym("s1")], sym("s6")],
                    [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("ro"), 32]]
                ]
            ],
            [
                sym("c5"),
                sym("i64"),
                [
                    sym("xor"),
                    [sym("xor"), [sym("xor"), sym("s4"), sym("s2")], sym("s7")],
                    [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("ro"), 40]]
                ]
            ],
            [
                sym("c6"),
                sym("i64"),
                [
                    sym("xor"),
                    [sym("xor"), [sym("xor"), sym("s5"), sym("s3")], sym("s0")],
                    [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("ro"), 48]]
                ]
            ],
            [
                sym("c7"),
                sym("i64"),
                [
                    sym("xor"),
                    [sym("xor"), [sym("xor"), sym("s6"), sym("s4")], sym("s1")],
                    [sym("load"), sym("i64"), sym("rkp"), [sym("+"), sym("ro"), 56]]
                ]
            ]
        ],
        [
            sym("if"),
            [sym(">"), sym("r"), 0],
            [
                sym("let*"),
                [
                    [sym("d0"), sym("i64"), [sym("xor"), sym("c0"), xa_air_rt_w1d_aes_rr2(sym("c0"))]],
                    [sym("d1"), sym("i64"), [sym("xor"), sym("c1"), xa_air_rt_w1d_aes_rr2(sym("c1"))]],
                    [sym("d2"), sym("i64"), [sym("xor"), sym("c2"), xa_air_rt_w1d_aes_rr2(sym("c2"))]],
                    [sym("d3"), sym("i64"), [sym("xor"), sym("c3"), xa_air_rt_w1d_aes_rr2(sym("c3"))]],
                    [sym("d4"), sym("i64"), [sym("xor"), sym("c4"), xa_air_rt_w1d_aes_rr2(sym("c4"))]],
                    [sym("d5"), sym("i64"), [sym("xor"), sym("c5"), xa_air_rt_w1d_aes_rr2(sym("c5"))]],
                    [sym("d6"), sym("i64"), [sym("xor"), sym("c6"), xa_air_rt_w1d_aes_rr2(sym("c6"))]],
                    [sym("d7"), sym("i64"), [sym("xor"), sym("c7"), xa_air_rt_w1d_aes_rr2(sym("c7"))]],
                    [sym("b0"), sym("i64"), [sym("xor"), sym("c0"), sym("d6")]],
                    [sym("b1"), sym("i64"), [sym("xor"), sym("c1"), [sym("xor"), sym("d7"), sym("d6")]]],
                    [sym("b2"), sym("i64"), [sym("xor"), sym("c2"), [sym("xor"), sym("d0"), sym("d7")]]],
                    [sym("b3"), sym("i64"), [sym("xor"), sym("c3"), [sym("xor"), sym("d1"), sym("d6")]]],
                    [
                        sym("b4"),
                        sym("i64"),
                        [sym("xor"), sym("c4"), [sym("xor"), [sym("xor"), sym("d2"), sym("d7")], sym("d6")]]
                    ],
                    [sym("b5"), sym("i64"), [sym("xor"), sym("c5"), [sym("xor"), sym("d3"), sym("d7")]]],
                    [sym("b6"), sym("i64"), [sym("xor"), sym("c6"), sym("d4")]],
                    [sym("b7"), sym("i64"), [sym("xor"), sym("c7"), sym("d5")]],
                    [sym("v0"), sym("i64"), xa_air_rt_w1d_aes_rr1(sym("b0"))],
                    [sym("v1"), sym("i64"), xa_air_rt_w1d_aes_rr1(sym("b1"))],
                    [sym("v2"), sym("i64"), xa_air_rt_w1d_aes_rr1(sym("b2"))],
                    [sym("v3"), sym("i64"), xa_air_rt_w1d_aes_rr1(sym("b3"))],
                    [sym("v4"), sym("i64"), xa_air_rt_w1d_aes_rr1(sym("b4"))],
                    [sym("v5"), sym("i64"), xa_air_rt_w1d_aes_rr1(sym("b5"))],
                    [sym("v6"), sym("i64"), xa_air_rt_w1d_aes_rr1(sym("b6"))],
                    [sym("v7"), sym("i64"), xa_air_rt_w1d_aes_rr1(sym("b7"))],
                    [sym("t0"), sym("i64"), [sym("xor"), sym("b0"), sym("v0")]],
                    [sym("t1"), sym("i64"), [sym("xor"), sym("b1"), sym("v1")]],
                    [sym("t2"), sym("i64"), [sym("xor"), sym("b2"), sym("v2")]],
                    [sym("t3"), sym("i64"), [sym("xor"), sym("b3"), sym("v3")]],
                    [sym("t4"), sym("i64"), [sym("xor"), sym("b4"), sym("v4")]],
                    [sym("t5"), sym("i64"), [sym("xor"), sym("b5"), sym("v5")]],
                    [sym("t6"), sym("i64"), [sym("xor"), sym("b6"), sym("v6")]],
                    [sym("t7"), sym("i64"), [sym("xor"), sym("b7"), sym("v7")]]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("pl"),
                    0,
                    [sym("xor"), [sym("xor"), sym("t7"), sym("v0")], xa_air_rt_w1d_aes_rr2(sym("t0"))]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("pl"),
                    8,
                    [
                        sym("xor"),
                        [sym("xor"), [sym("xor"), sym("t0"), sym("t7")], sym("v1")],
                        xa_air_rt_w1d_aes_rr2(sym("t1"))
                    ]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("pl"),
                    16,
                    [sym("xor"), [sym("xor"), sym("t1"), sym("v2")], xa_air_rt_w1d_aes_rr2(sym("t2"))]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("pl"),
                    24,
                    [
                        sym("xor"),
                        [sym("xor"), [sym("xor"), sym("t2"), sym("t7")], sym("v3")],
                        xa_air_rt_w1d_aes_rr2(sym("t3"))
                    ]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("pl"),
                    32,
                    [
                        sym("xor"),
                        [sym("xor"), [sym("xor"), sym("t3"), sym("t7")], sym("v4")],
                        xa_air_rt_w1d_aes_rr2(sym("t4"))
                    ]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("pl"),
                    40,
                    [sym("xor"), [sym("xor"), sym("t4"), sym("v5")], xa_air_rt_w1d_aes_rr2(sym("t5"))]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("pl"),
                    48,
                    [sym("xor"), [sym("xor"), sym("t5"), sym("v6")], xa_air_rt_w1d_aes_rr2(sym("t6"))]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("pl"),
                    56,
                    [sym("xor"), [sym("xor"), sym("t6"), sym("v7")], xa_air_rt_w1d_aes_rr2(sym("t7"))]
                ]
            ],
            [
                sym("progn"),
                [sym("store"), sym("i64"), sym("pl"), 0, sym("c0")],
                [sym("store"), sym("i64"), sym("pl"), 8, sym("c1")],
                [sym("store"), sym("i64"), sym("pl"), 16, sym("c2")],
                [sym("store"), sym("i64"), sym("pl"), 24, sym("c3")],
                [sym("store"), sym("i64"), sym("pl"), 32, sym("c4")],
                [sym("store"), sym("i64"), sym("pl"), 40, sym("c5")],
                [sym("store"), sym("i64"), sym("pl"), 48, sym("c6")],
                [sym("store"), sym("i64"), sym("pl"), 56, sym("c7")]
            ]
        ]
    ]], [sym("set!"), sym("r"), [sym("-"), sym("r"), 1]]]]]

# Portable constant-time bitsliced AES-128/256 inverse block cipher and ECB builtins.
# local
def xa_air_rt_w1d_aes_blk_sw():
    return cons(
        xa_air_rt_w1d_aes_dec_planes_routine(),
        [
            [
                sym("routine"),
                "rt_w1d_aes_dec_sw",
                [[sym("rk"), sym("ptr")], [sym("$x7"), sym("nr"), sym("inp"), sym("outp")]],
                sym("->"),
                None,
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("rkp"), sym("ptr"), [sym("alloca"), 960]], [sym("pl"), sym("ptr"), [sym("alloca"), 64]]],
                    [sym("call-void"), "rt_w1d_aes_pack_rk", sym("rk"), sym("nr"), sym("rkp")],
                    [sym("call-void"), "rt_w1d_aes_pack1", sym("inp"), sym("pl"), 0],
                    [sym("call-void"), "rt_w1d_aes_dec_planes", sym("rkp"), sym("nr"), sym("pl")],
                    [sym("call-void"), "rt_w1d_aes_unpack1", sym("pl"), 0, sym("outp")],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("pl"), 64],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rkp"), 960]
                ]
            ],
            [
                sym("routine"),
                "rt_w1d_aes_ecb_dec_sw_run",
                [[sym("$x7"), sym("kp"), sym("nr"), sym("bp"), sym("op")]],
                sym("->"),
                None,
                [sym("attrs"), sym("noguard"), sym("noinline")],
                [
                    sym("let"),
                    [[sym("rk"), sym("ptr"), [sym("alloca"), 240]]],
                    [
                        sym("if"),
                        [sym("=="), sym("nr"), 14],
                        [sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), sym("rk")],
                        [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")]
                    ],
                    [sym("call-void"), "rt_w1d_aes_dec_sw", sym("rk"), sym("nr"), sym("bp"), sym("op")],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 240]
                ]
            ],
            [
                sym("routine"),
                "rt_w1d_aes_ecb_op",
                [[sym("key"), sym("val")], [sym("blk"), sym("val")], [sym("$x7"), sym("klen"), sym("isdec")]],
                sym("->"),
                [sym("val")],
                [
                    sym("$x9"),
                    [sym("wk"), [sym("val->i64"), sym("key")], sym("wb"), [sym("val->i64"), sym("blk")]],
                    [
                        sym("$x11"),
                        [sym("or"), [sym("!="), [sym("and"), sym("wk"), 7], 2], [sym("!="), [sym("and"), sym("wb"), 7], 2]],
                        [sym("call-void"), "rt_err_not_str"],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), [sym("$x6"), [sym("-"), sym("wk"), 2], 8], sym("klen")],
                        [
                            sym("$x13"),
                            sym("isdec"),
                            [
                                sym("if"),
                                [sym("=="), sym("klen"), 32],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes256_ecb_bad_key"]],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_key"]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("klen"), 32],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes256_dec_bad_key"]],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes128_dec_bad_key"]]
                            ]
                        ],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), [sym("$x6"), [sym("-"), sym("wb"), 2], 8], 16],
                        [
                            sym("$x13"),
                            sym("isdec"),
                            [
                                sym("if"),
                                [sym("=="), sym("klen"), 32],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes256_ecb_bad_blk"]],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_blk"]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("klen"), 32],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes256_dec_bad_blk"]],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes128_dec_bad_blk"]]
                            ]
                        ],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", 1]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 16]],
                            [
                                sym("$x2"),
                                sym("kp"),
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16],
                                sym("bp"),
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("blk")], 2], 16],
                                sym("op"),
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16],
                                sym("nr"),
                                [sym("if"), [sym("=="), sym("klen"), 32], 14, 10],
                                sym("fl"),
                                [sym("call"), "rt_w1d_aead_hw_flags"]
                            ]
                        ],
                        [
                            sym("$x12"),
                            [sym("and"), sym("fl"), 2],
                            [
                                sym("let"),
                                [[sym("ctx"), sym("ptr"), [sym("alloca"), 40]]],
                                [sym("$x3"), sym("ctx"), 0, sym("kp"), 8, sym("bp"), 16, sym("op"), 24, sym("nr"), 32, sym("isdec")],
                                [sym("call"), "rt_aead_aes_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("$x12"),
                                    sym("isdec"),
                                    [sym("call-void"), "rt_w1d_aes_ecb_dec_sw_run", sym("kp"), sym("nr"), sym("bp"), sym("op")],
                                    [sym("call-void"), "rt_w1d_aes_ecb_enc_sw_run", sym("kp"), sym("nr"), sym("bp"), sym("op")]
                                ],
                                [sym("call-void"), "rt_w1d_aes_scrub_stack"]
                            ]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_b_bytes_aes256_ecb_block",
                [[sym("key"), sym("val")], [sym("blk"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("tailcall"), "rt_w1d_aes_ecb_op", sym("key"), sym("blk"), 32, 0]
            ],
            [
                sym("routine"),
                "rt_b_bytes_aes128_ecb_decrypt_block",
                [[sym("key"), sym("val")], [sym("blk"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("tailcall"), "rt_w1d_aes_ecb_op", sym("key"), sym("blk"), 16, 1]
            ],
            [
                sym("routine"),
                "rt_b_bytes_aes256_ecb_decrypt_block",
                [[sym("key"), sym("val")], [sym("blk"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("tailcall"), "rt_w1d_aes_ecb_op", sym("key"), sym("blk"), 32, 1]
            ]
        ]
    )

# AES-128 CBC-MAC and AES-128 CTR32BE runtime builtins (`bytes-aes128-cbc-mac`, `bytes-aes128-ctr32be`).
# local
def xa_air_rt_w1d_aes_mode_builtins():
    return [
        [
            sym("routine"),
            "rt_w1d_aes_cbcmac_sw_run",
            [[sym("$x7"), sym("kp"), sym("bp"), sym("blen"), sym("op")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noinline")],
            [
                sym("let"),
                [
                    [sym("optr"), sym("ptr"), [sym("i64->ptr"), sym("op")]],
                    [sym("rk"), sym("ptr"), [sym("alloca"), 176]],
                    [sym("rkp"), sym("ptr"), [sym("alloca"), 704]],
                    [sym("pl"), sym("ptr"), [sym("alloca"), 64]],
                    [sym("tmp"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("pos"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")],
                [sym("call-void"), "rt_w1d_aes_pack_rk", sym("rk"), 10, sym("rkp")],
                [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("blen")],
                    [
                        sym("let"),
                        [[sym("cur"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), sym("pos")]]]],
                        [
                            sym("$x3"),
                            sym("tmp"),
                            0,
                            [sym("xor"), [sym("load"), sym("i64"), sym("optr"), 0], [sym("load"), sym("i64"), sym("cur"), 0]],
                            8,
                            [sym("xor"), [sym("load"), sym("i64"), sym("optr"), 8], [sym("load"), sym("i64"), sym("cur"), 8]]
                        ],
                        [sym("call-void"), "rt_w1d_aes_pack1", [sym("ptr->i64"), sym("tmp")], sym("pl"), 0],
                        [sym("call-void"), "rt_w1d_aes_enc_planes", sym("rkp"), 10, sym("pl")],
                        [sym("call-void"), "rt_w1d_aes_unpack1", sym("pl"), 0, sym("op")]
                    ],
                    [sym("$x23"), sym("pos"), 16]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("pl"), 64],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rkp"), 704],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 176]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes_ctr_sw_run",
            [[sym("$x7"), sym("kp"), sym("ivp"), sym("dp"), sym("dlen"), sym("op")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noinline")],
            [
                sym("let"),
                [
                    [sym("rk"), sym("ptr"), [sym("alloca"), 176]],
                    [sym("rkp"), sym("ptr"), [sym("alloca"), 704]],
                    [sym("pl"), sym("ptr"), [sym("alloca"), 64]],
                    [sym("ctr"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("ks"), sym("ptr"), [sym("alloca"), 64]],
                    [sym("pos"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")],
                [sym("call-void"), "rt_w1d_aes_pack_rk", sym("rk"), 10, sym("rkp")],
                [sym("memcpy"), sym("ctr"), [sym("i64->ptr"), sym("ivp")], 16],
                [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("dlen")],
                    [
                        sym("$x8"),
                        [
                            sym("rem"),
                            [sym("-"), sym("dlen"), sym("pos")],
                            sym("nb0"),
                            [sym("shr"), [sym("+"), sym("rem"), 15], 4],
                            sym("nb"),
                            [sym("if"), [sym(">"), sym("nb0"), 4], 4, sym("nb0")],
                            sym("l"),
                            0
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("l"), sym("nb")],
                            [
                                sym("call-void"),
                                "rt_w1d_aes_pack1",
                                [sym("ptr->i64"), sym("ctr")],
                                sym("pl"),
                                [sym("shl"), sym("l"), 4]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("ctr"),
                                12,
                                [
                                    sym("bswap32"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [
                                            sym("+"),
                                            [sym("zext"), sym("i64"), [sym("bswap32"), [sym("load"), sym("i32"), sym("ctr"), 12]]],
                                            1
                                        ]
                                    ]
                                ]
                            ],
                            [sym("$x23"), sym("l"), 1]
                        ],
                        [sym("call-void"), "rt_w1d_aes_enc_planes", sym("rkp"), 10, sym("pl")],
                        [sym("set!"), sym("l"), 0],
                        [
                            sym("while"),
                            [sym("<"), sym("l"), sym("nb")],
                            [
                                sym("call-void"),
                                "rt_w1d_aes_unpack1",
                                sym("pl"),
                                [sym("shl"), sym("l"), 4],
                                [sym("+"), [sym("ptr->i64"), sym("ks")], [sym("shl"), sym("l"), 4]]
                            ],
                            [sym("$x23"), sym("l"), 1]
                        ],
                        [
                            sym("$x9"),
                            [sym("chunk"), [sym("if"), [sym(">="), sym("rem"), 64], 64, sym("rem")], sym("j"), 0],
                            [
                                sym("while"),
                                [sym("<="), [sym("+"), sym("j"), 8], sym("chunk")],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("op"), [sym("+"), sym("pos"), sym("j")]]],
                                    0,
                                    [
                                        sym("xor"),
                                        [sym("$x6"), [sym("+"), sym("dp"), [sym("+"), sym("pos"), sym("j")]], 0],
                                        [sym("load"), sym("i64"), sym("ks"), sym("j")]
                                    ]
                                ],
                                [sym("$x23"), sym("j"), 8]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("j"), sym("chunk")],
                                [
                                    sym("$x4"),
                                    [sym("i64->ptr"), [sym("+"), sym("op"), [sym("+"), sym("pos"), sym("j")]]],
                                    0,
                                    [
                                        sym("xor"),
                                        [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("dp"), [sym("+"), sym("pos"), sym("j")]]], 0],
                                        [sym("$x5"), sym("ks"), sym("j")]
                                    ]
                                ],
                                [sym("$x23"), sym("j"), 1]
                            ],
                            [sym("$x23"), sym("pos"), sym("chunk")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ctr"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ks"), 64],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("pl"), 64],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rkp"), 704],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 176]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_aes128_cbc_mac",
            [[sym("key"), sym("val")], [sym("iv"), sym("val")], [sym("blks"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x9"),
                [
                    sym("wk"),
                    [sym("val->i64"), sym("key")],
                    sym("wi"),
                    [sym("val->i64"), sym("iv")],
                    sym("wb"),
                    [sym("val->i64"), sym("blks")]
                ],
                [
                    sym("$x11"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wk"), 7], 2],
                        [sym("or"), [sym("!="), [sym("and"), sym("wi"), 7], 2], [sym("!="), [sym("and"), sym("wb"), 7], 2]]
                    ],
                    [sym("call-void"), "rt_err_not_str"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x11"),
                    [sym("!="), [sym("$x6"), [sym("-"), sym("wk"), 2], 8], 16],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes128_cbc_bad_key"]],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("ilen"),
                        [sym("$x6"), [sym("-"), sym("wi"), 2], 8],
                        sym("blen"),
                        [sym("$x6"), [sym("-"), sym("wb"), 2], 8]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), sym("ilen"), 16],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes128_cbc_bad_iv"]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), [sym("and"), sym("blen"), 15], 0],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes128_cbc_bad_blks"]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("$x9"),
                        [sym("nblks"), [sym("shr"), sym("blen"), 4]],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, sym("nblks")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 16]],
                                [
                                    sym("$x2"),
                                    sym("kp"),
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16],
                                    sym("ivp"),
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("iv")], 2], 16],
                                    sym("bp"),
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("blks")], 2], 16],
                                    sym("op"),
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16],
                                    sym("fl"),
                                    [sym("call"), "rt_w1d_aead_hw_flags"]
                                ]
                            ],
                            [
                                sym("$x12"),
                                [sym("and"), sym("fl"), 2],
                                [
                                    sym("let"),
                                    [[sym("ctx"), sym("ptr"), [sym("alloca"), 40]]],
                                    [
                                        sym("$x3"),
                                        sym("ctx"),
                                        0,
                                        sym("kp"),
                                        8,
                                        sym("ivp"),
                                        16,
                                        sym("bp"),
                                        24,
                                        sym("nblks"),
                                        32,
                                        sym("op")
                                    ],
                                    [sym("call"), "rt_aead_aes128_cbcmac_hw", [sym("ptr->i64"), sym("ctx")]]
                                ],
                                [
                                    sym("progn"),
                                    [sym("memcpy"), [sym("i64->ptr"), sym("op")], [sym("i64->ptr"), sym("ivp")], 16],
                                    [
                                        sym("$x11"),
                                        [sym(">"), sym("nblks"), 0],
                                        [sym("call-void"), "rt_w1d_aes_cbcmac_sw_run", sym("kp"), sym("bp"), sym("blen"), sym("op")],
                                        [sym("call-void"), "rt_w1d_aes_scrub_stack"]
                                    ]
                                ]
                            ],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_aes128_ctr32be",
            [[sym("key"), sym("val")], [sym("iv"), sym("val")], [sym("data"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x9"),
                [
                    sym("wk"),
                    [sym("val->i64"), sym("key")],
                    sym("wi"),
                    [sym("val->i64"), sym("iv")],
                    sym("wd"),
                    [sym("val->i64"), sym("data")]
                ],
                [
                    sym("$x11"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wk"), 7], 2],
                        [sym("or"), [sym("!="), [sym("and"), sym("wi"), 7], 2], [sym("!="), [sym("and"), sym("wd"), 7], 2]]
                    ],
                    [sym("call-void"), "rt_err_not_str"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x11"),
                    [sym("!="), [sym("$x6"), [sym("-"), sym("wk"), 2], 8], 16],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes128_ctr_bad_key"]],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x11"),
                    [sym("!="), [sym("$x6"), [sym("-"), sym("wi"), 2], 8], 16],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aes128_ctr_bad_iv"]],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x9"),
                    [sym("dlen"), [sym("$x6"), [sym("-"), sym("wd"), 2], 8]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("dlen"), 4]]]
                    ],
                    [sym("$x14"), [sym("=="), sym("dlen"), 0], [sym("call"), "rt_str_alloc", 0]],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("dlen")]],
                            [
                                sym("$x2"),
                                sym("kp"),
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16],
                                sym("ivp"),
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("iv")], 2], 16],
                                sym("dp"),
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("data")], 2], 16],
                                sym("op"),
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16],
                                sym("fl"),
                                [sym("call"), "rt_w1d_aead_hw_flags"]
                            ]
                        ],
                        [
                            sym("$x12"),
                            [sym("and"), sym("fl"), 2],
                            [
                                sym("let"),
                                [[sym("ctx"), sym("ptr"), [sym("alloca"), 40]]],
                                [sym("$x3"), sym("ctx"), 0, sym("kp"), 8, sym("ivp"), 16, sym("dp"), 24, sym("dlen"), 32, sym("op")],
                                [sym("call"), "rt_aead_aes128_ctr_hw", [sym("ptr->i64"), sym("ctx")]]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("call-void"),
                                    "rt_w1d_aes_ctr_sw_run",
                                    sym("kp"),
                                    sym("ivp"),
                                    sym("dp"),
                                    sym("dlen"),
                                    sym("op")
                                ],
                                [sym("call-void"), "rt_w1d_aes_scrub_stack"]
                            ]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ]
    ]

# Variable-base 4-bit odd-signed-window P-256 scalar multiplication helper for `i64-vec-ecc` op 16 (e=1).
# local
def xa_air_rt_w1d_ecc_vmul_routine():
    return [
        [
            sym("routine"),
            "rt_w1d_ecc_p256_vmul",
            [[sym("$x7"), sym("sb"), sym("kp"), sym("hw")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("k"), sym("ptr"), [sym("i64->ptr"), sym("kp")]],
                    [
                        sym("$x2"),
                        sym("k0"),
                        [sym("load"), sym("i64"), sym("k"), 0],
                        sym("k1"),
                        [sym("load"), sym("i64"), sym("k"), 8],
                        sym("k2"),
                        [sym("load"), sym("i64"), sym("k"), 16],
                        sym("k3"),
                        [sym("load"), sym("i64"), sym("k"), 24],
                        sym("k4"),
                        [sym("load"), sym("i64"), sym("k"), 32],
                        sym("w0"),
                        [sym("or"), sym("k0"), [sym("shl"), sym("k1"), 52]],
                        sym("w1"),
                        [sym("or"), [sym("shr"), sym("k1"), 12], [sym("shl"), sym("k2"), 40]],
                        sym("w2"),
                        [sym("or"), [sym("shr"), sym("k2"), 24], [sym("shl"), sym("k3"), 28]],
                        sym("w3"),
                        [sym("or"), [sym("shr"), sym("k3"), 36], [sym("shl"), sym("k4"), 16]]
                    ],
                    [sym("qt"), sym("ptr"), [sym("alloca"), 512]],
                    [sym("qti"), sym("i64"), [sym("ptr->i64"), sym("qt")]],
                    [sym("u"), sym("ptr"), [sym("alloca"), 32]],
                    [sym("z0"), sym("ptr"), [sym("alloca"), 32]],
                    [sym("ny"), sym("ptr"), [sym("alloca"), 32]],
                    [
                        sym("$x2"),
                        sym("z0i"),
                        [sym("ptr->i64"), sym("z0")],
                        sym("nyi"),
                        [sym("ptr->i64"), sym("ny")],
                        sym("m"),
                        0
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("m"), 8],
                    [
                        sym("memcpy"),
                        [sym("ptr+"), sym("qt"), [sym("shl"), sym("m"), 6]],
                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("sb"), 800], [sym("*"), sym("m"), 96]]],
                        64
                    ],
                    [sym("$x23"), sym("m"), 1]
                ],
                [
                    sym("$x3"),
                    sym("u"),
                    0,
                    [sym("or"), [sym("shr"), sym("w0"), 1], [sym("shl"), sym("w1"), 63]],
                    8,
                    [sym("or"), [sym("shr"), sym("w1"), 1], [sym("shl"), sym("w2"), 63]],
                    16,
                    [sym("or"), [sym("shr"), sym("w2"), 1], [sym("shl"), sym("w3"), 63]],
                    24,
                    [sym("shr"), sym("w3"), 1]
                ],
                [sym("memset"), sym("z0"), 0, 32],
                [
                    sym("$x9"),
                    [sym("idx63"), [sym("and"), [sym("shr"), [sym("load"), sym("i64"), sym("u"), 24], 60], 7]],
                    [
                        sym("$x12"),
                        sym("hw"),
                        [sym("call-void"), "rt_ecc_lookup_hw", sym("sb"), sym("qti"), 2, 8, sym("idx63")],
                        [sym("call-void"), "rt_w1d_ecc_lookup", sym("sb"), sym("qti"), 8, 8, sym("idx63")]
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("sb"), 64]],
                        [sym("i64->ptr"), [sym("+"), sym("sb"), 672]],
                        32
                    ]
                ],
                [
                    sym("$x9"),
                    [sym("j"), 62],
                    [
                        sym("while"),
                        [sym(">="), sym("j"), 1],
                        [
                            sym("$x8"),
                            [
                                sym("wj"),
                                [sym("load"), sym("i64"), sym("u"), [sym("shl"), [sym("shr"), sym("j"), 4], 3]],
                                sym("vj"),
                                [sym("and"), [sym("shr"), sym("wj"), [sym("shl"), [sym("and"), sym("j"), 15], 2]], 15],
                                sym("neg"),
                                [sym("xor"), [sym("shr"), sym("vj"), 3], 1],
                                sym("idx"),
                                [sym("and"), [sym("xor"), sym("vj"), [sym("-"), 0, sym("neg")]], 7]
                            ],
                            [
                                sym("$x12"),
                                sym("hw"),
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_p256_dbl_hw", sym("sb"), 4],
                                    [sym("call-void"), "rt_ecc_lookup_hw", [sym("+"), sym("sb"), 96], sym("qti"), 2, 8, sym("idx")],
                                    [
                                        sym("call-void"),
                                        "rt_p256_madd_hw",
                                        sym("sb"),
                                        [sym("+"), sym("sb"), 96],
                                        sym("neg"),
                                        [sym("+"), sym("sb"), 320]
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1d_ecc_p256_dbl_sw", sym("sb"), 4],
                                    [sym("call-void"), "rt_w1d_ecc_lookup", [sym("+"), sym("sb"), 96], sym("qti"), 8, 8, sym("idx")],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_ecc_p256_madd_sw",
                                        sym("sb"),
                                        [sym("+"), sym("sb"), 96],
                                        sym("neg"),
                                        [sym("+"), sym("sb"), 320]
                                    ]
                                ]
                            ]
                        ],
                        [sym("$x24"), sym("j"), 1]
                    ]
                ],
                [
                    sym("$x8"),
                    [
                        sym("v0"),
                        [sym("and"), [sym("load"), sym("i64"), sym("u"), 0], 15],
                        sym("neg0"),
                        [sym("xor"), [sym("shr"), sym("v0"), 3], 1],
                        sym("idx0"),
                        [sym("and"), [sym("xor"), sym("v0"), [sym("-"), 0, sym("neg0")]], 7]
                    ],
                    [
                        sym("$x12"),
                        sym("hw"),
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_p256_dbl_hw", sym("sb"), 4],
                            [sym("call-void"), "rt_ecc_lookup_hw", [sym("+"), sym("sb"), 192], sym("qti"), 2, 8, sym("idx0")],
                            [sym("call-void"), "rt_p256_sub_hw", sym("nyi"), sym("z0i"), [sym("+"), sym("sb"), 224]]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1d_ecc_p256_dbl_sw", sym("sb"), 4],
                            [sym("call-void"), "rt_w1d_ecc_lookup", [sym("+"), sym("sb"), 192], sym("qti"), 8, 8, sym("idx0")],
                            [sym("call-void"), "rt_w1d_ecc_sub", sym("nyi"), sym("z0i"), [sym("+"), sym("sb"), 224], 1]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_ecc_cmov",
                        [sym("+"), sym("sb"), 224],
                        sym("nyi"),
                        4,
                        [sym("-"), 0, sym("neg0")]
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("sb"), 256]],
                        [sym("i64->ptr"), [sym("+"), sym("sb"), 672]],
                        32
                    ]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("qt"), 512],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("u"), 32],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ny"), 32]
            ]
        ]
    ]

# Target stubs for the AES ECB/CBC-MAC/CTR, fast cache-HIT GCM, and SIMD ChaCha20 leaves (`a64-p` selects `a64-aead-hw`).
def xa_air_rt_w1d_aes_blk_stubs(a64_p):
    if al_truthy(a64_p):
        return [
            [
                sym("routine"),
                "rt_aead_aes_ecb_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_aes256_ecb_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_aes128_gcm_fast_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_aes256_gcm_fast_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_aes128_cbcmac_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_aes128_ctr_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_chacha20_block_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_chacha20_xor_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                [sym("ret"), 0]
            ]
        ]
    else:
        return [
            [
                sym("routine"),
                "rt_aead_aes_ecb_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_aes256_ecb_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_aes128_gcm_fast_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_aes256_gcm_fast_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_aes128_cbcmac_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_aes128_ctr_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_chacha20_block_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_aead_chacha20_xor_hw",
                [[sym("ctx"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("ret"), 0]
            ]
        ]

# Unexpanded compact SHA-1, HMAC-SHA1, and AES block-mode routine list.
# local
def xa_air_rt_w1d_sha1_raw():
    return cons(
        xa_air_rt_w1d_sha1_compress_routine(),
        xa_append_fast(
            xa_air_rt_w1d_sha1_hash_routines(),
            xa_append_fast(
                xa_air_rt_w1d_hmac_sha1_routines(),
                xa_append_fast(
                    xa_air_rt_w1d_aes_blk_sw(),
                    xa_append_fast(xa_air_rt_w1d_aes_mode_builtins(), xa_air_rt_w1d_ecc_vmul_routine())
                )
            )
        )
    )

# Complete SHA-1, HMAC-SHA1, and AES block-mode routine list merged into `xa-air-rt-w1d-routines` (eagerly expanded).
def xa_air_rt_w1d_sha1_routines():
    return xa_air_rt_w1n_expand_list(xa_air_rt_w1d_sha1_raw(), None, xa_air_rt_w1n_stmpl(), None)

# Lazy SHA-1, HMAC-SHA1, and AES block-mode routine list merged into `xa-air-rt-w1d-routines-lazy` (expanded on demand).
def xa_air_rt_w1d_sha1_routines_lazy():
    return xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_sha1_raw(), sym("w2p"), None, None)

