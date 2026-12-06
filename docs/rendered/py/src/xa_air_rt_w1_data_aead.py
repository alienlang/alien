# [Alien pure view (python) | 10 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Data definitions for AEAD: lazy CPUID flag word, public AES Rcon, and error strings.
def xa_air_rt_w1d_aead_data():
    return [
        [sym("data"), "rt_d_aead_hw_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]],
        [sym("data"), "rt_d_aead_bad_key", "string", "AEAD: invalid key length\n"],
        [sym("data"), "rt_d_aead_bad_nonce", "string", "AEAD: invalid nonce length\n"],
        [sym("data"), "rt_d_aead_bad_blk", "string", "AES-128-ECB: block must be 16 bytes\n"],
        [
            sym("data"),
            "rt_d_aead_too_long",
            "string",
            "AEAD: plaintext exceeds the per-nonce length limit\n"
        ],
        [sym("data"), "rt_d_aes_rcon", "raw", [1, 2, 4, 8, 16, 32, 64, 128, 27, 54, 0, 0, 0, 0, 0, 0]]
    ]

# Portable AES-128/256 key expansion (16 B -> 176 B, 32 B -> 240 B) and single-block encryption with `nr` rounds.
# local
def xa_air_rt_w1d_aead_aes_sw():
    return [
        [
            sym("routine"),
            "rt_w1d_aes_gf8_mul",
            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("a"), sym("i64"), sym("x")],
                    [sym("b"), sym("i64"), sym("y")],
                    [sym("p"), sym("i64"), 0],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 8],
                    [
                        sym("let"),
                        [
                            [sym("lo"), sym("i64"), [sym("and"), sym("b"), 72340172838076673]],
                            [sym("hi"), sym("i64"), [sym("and"), [sym("shr"), sym("a"), 7], 72340172838076673]]
                        ],
                        [sym("set!"), sym("p"), [sym("xor"), sym("p"), [sym("and"), sym("a"), [sym("*"), sym("lo"), 255]]]],
                        [
                            sym("set!"),
                            sym("a"),
                            [sym("xor"), [sym("and"), [sym("shl"), sym("a"), 1], -72340172838076674], [sym("*"), sym("hi"), 27]]
                        ],
                        [sym("set!"), sym("b"), [sym("shr"), sym("b"), 1]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("p")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes_byte_rot",
            [[sym("x"), sym("i64")], [sym("n"), sym("i64")], [sym("mask"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [
                    sym("or"),
                    [sym("and"), [sym("shl"), sym("x"), sym("n")], sym("mask")],
                    [sym("and"), [sym("shr"), sym("x"), [sym("-"), 8, sym("n")]], [sym("xor"), sym("mask"), -1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes_sub_bytes",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("a2"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("x"), sym("x")]],
                    [sym("a3"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a2"), sym("x")]],
                    [sym("a6"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a3"), sym("a3")]],
                    [sym("a12"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a6"), sym("a6")]],
                    [sym("a15"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a12"), sym("a3")]],
                    [sym("a30"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a15"), sym("a15")]],
                    [sym("a60"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a30"), sym("a30")]],
                    [sym("a120"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a60"), sym("a60")]],
                    [sym("a240"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a120"), sym("a120")]],
                    [sym("a252"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a240"), sym("a12")]],
                    [sym("a"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a252"), sym("a2")]],
                    [sym("r1"), sym("i64"), [sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 1, -72340172838076674]],
                    [sym("r2"), sym("i64"), [sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 2, -217020518514230020]],
                    [sym("r3"), sym("i64"), [sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 3, -506381209866536712]],
                    [sym("r4"), sym("i64"), [sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 4, -1085102592571150096]]
                ],
                [
                    sym("ret"),
                    [
                        sym("xor"),
                        [sym("xor"), [sym("xor"), sym("a"), sym("r1")], [sym("xor"), sym("r2"), sym("r3")]],
                        [sym("xor"), sym("r4"), 7161677110969590627]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes128_expand_sw",
            [[sym("kp"), sym("i64")], [sym("rk"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("rc"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aes_rcon"]]]]],
                [sym("memcpy"), sym("rk"), [sym("i64->ptr"), sym("kp")], 16],
                [
                    sym("let"),
                    [[sym("r"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("r"), 10],
                        [
                            sym("let*"),
                            [
                                [sym("po"), sym("i64"), [sym("*"), sym("r"), 16]],
                                [sym("no"), sym("i64"), [sym("+"), sym("po"), 16]],
                                [
                                    sym("word"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("rk"), [sym("+"), sym("po"), 12]]]
                                ],
                                [sym("rot"), sym("i64"), [sym("or"), [sym("shr"), sym("word"), 8], [sym("shl"), sym("word"), 24]]],
                                [sym("sb"), sym("i64"), [sym("call"), "rt_w1d_aes_sub_bytes", sym("rot")]],
                                [
                                    sym("first"),
                                    sym("i32"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("xor"), sym("sb"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("rc"), sym("r")]]]
                                    ]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("rk"),
                                sym("no"),
                                [
                                    sym("trunc"),
                                    sym("i32"),
                                    [
                                        sym("xor"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("rk"), sym("po")]],
                                        [sym("zext"), sym("i64"), sym("first")]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("j"), sym("i64"), 4]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("j"), 16],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        sym("rk"),
                                        [sym("+"), sym("no"), sym("j")],
                                        [
                                            sym("trunc"),
                                            sym("i8"),
                                            [
                                                sym("xor"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("po"), sym("j")]]],
                                                [
                                                    sym("zext"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("no"), [sym("-"), sym("j"), 4]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("r"), [sym("+"), sym("r"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes256_expand_sw",
            [[sym("kp"), sym("i64")], [sym("rk"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("rc"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aes_rcon"]]]]],
                [sym("memcpy"), sym("rk"), [sym("i64->ptr"), sym("kp")], 32],
                [
                    sym("let"),
                    [[sym("i"), sym("i64"), 8]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), 60],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("prev"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i32"), sym("rk"), [sym("*"), [sym("-"), sym("i"), 1], 4]]
                                    ]
                                ],
                                [sym("m"), sym("i64"), [sym("and"), sym("i"), 7]],
                                [sym("rot"), sym("i64"), [sym("or"), [sym("shr"), sym("prev"), 8], [sym("shl"), sym("prev"), 24]]],
                                [
                                    sym("tw"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("m"), 0],
                                        [
                                            sym("xor"),
                                            [sym("call"), "rt_w1d_aes_sub_bytes", sym("rot")],
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i8"), sym("rc"), [sym("-"), [sym("shr"), sym("i"), 3], 1]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("m"), 4],
                                            [sym("call"), "rt_w1d_aes_sub_bytes", sym("prev")],
                                            sym("prev")
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("rk"),
                                [sym("*"), sym("i"), 4],
                                [
                                    sym("trunc"),
                                    sym("i32"),
                                    [
                                        sym("xor"),
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [sym("load"), sym("i32"), sym("rk"), [sym("*"), [sym("-"), sym("i"), 8], 4]]
                                        ],
                                        sym("tw")
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes_xtime",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("hi"), sym("i64"), [sym("and"), [sym("shr"), sym("x"), 7], 1]],
                    [sym("m"), sym("i64"), [sym("-"), 0, sym("hi")]]
                ],
                [sym("ret"), [sym("and"), [sym("xor"), [sym("shl"), sym("x"), 1], [sym("and"), sym("m"), 27]], 255]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes_enc_sw",
            [
                [sym("rk"), sym("ptr")],
                [sym("nr"), sym("i64")],
                [sym("inp"), sym("i64")],
                [sym("outp"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("st"), sym("ptr"), [sym("alloca"), 32]],
                    [sym("ip"), sym("ptr"), [sym("i64->ptr"), sym("inp")]],
                    [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("outp")]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 16],
                    [
                        sym("store"),
                        sym("i8"),
                        sym("st"),
                        sym("i"),
                        [
                            sym("trunc"),
                            sym("i8"),
                            [
                                sym("xor"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ip"), sym("i")]],
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("rk"), sym("i")]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("let"),
                    [[sym("r"), sym("i64"), 1]],
                    [
                        sym("while"),
                        [sym("<="), sym("r"), sym("nr")],
                        [
                            sym("let"),
                            [[sym("ro"), sym("i64"), [sym("*"), sym("r"), 16]]],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("st"),
                                0,
                                [sym("call"), "rt_w1d_aes_sub_bytes", [sym("load"), sym("i64"), sym("st"), 0]]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("st"),
                                8,
                                [sym("call"), "rt_w1d_aes_sub_bytes", [sym("load"), sym("i64"), sym("st"), 8]]
                            ],
                            [sym("store"), sym("i8"), sym("st"), 16, [sym("load"), sym("i8"), sym("st"), 0]],
                            [sym("store"), sym("i8"), sym("st"), 17, [sym("load"), sym("i8"), sym("st"), 5]],
                            [sym("store"), sym("i8"), sym("st"), 18, [sym("load"), sym("i8"), sym("st"), 10]],
                            [sym("store"), sym("i8"), sym("st"), 19, [sym("load"), sym("i8"), sym("st"), 15]],
                            [sym("store"), sym("i8"), sym("st"), 20, [sym("load"), sym("i8"), sym("st"), 4]],
                            [sym("store"), sym("i8"), sym("st"), 21, [sym("load"), sym("i8"), sym("st"), 9]],
                            [sym("store"), sym("i8"), sym("st"), 22, [sym("load"), sym("i8"), sym("st"), 14]],
                            [sym("store"), sym("i8"), sym("st"), 23, [sym("load"), sym("i8"), sym("st"), 3]],
                            [sym("store"), sym("i8"), sym("st"), 24, [sym("load"), sym("i8"), sym("st"), 8]],
                            [sym("store"), sym("i8"), sym("st"), 25, [sym("load"), sym("i8"), sym("st"), 13]],
                            [sym("store"), sym("i8"), sym("st"), 26, [sym("load"), sym("i8"), sym("st"), 2]],
                            [sym("store"), sym("i8"), sym("st"), 27, [sym("load"), sym("i8"), sym("st"), 7]],
                            [sym("store"), sym("i8"), sym("st"), 28, [sym("load"), sym("i8"), sym("st"), 12]],
                            [sym("store"), sym("i8"), sym("st"), 29, [sym("load"), sym("i8"), sym("st"), 1]],
                            [sym("store"), sym("i8"), sym("st"), 30, [sym("load"), sym("i8"), sym("st"), 6]],
                            [sym("store"), sym("i8"), sym("st"), 31, [sym("load"), sym("i8"), sym("st"), 11]],
                            [
                                sym("if"),
                                [sym("<"), sym("r"), sym("nr")],
                                [
                                    sym("let"),
                                    [[sym("c"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("c"), 16],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("a0"),
                                                    sym("i64"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("st"), [sym("+"), 16, sym("c")]]]
                                                ],
                                                [
                                                    sym("a1"),
                                                    sym("i64"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("st"), [sym("+"), 17, sym("c")]]]
                                                ],
                                                [
                                                    sym("a2"),
                                                    sym("i64"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("st"), [sym("+"), 18, sym("c")]]]
                                                ],
                                                [
                                                    sym("a3"),
                                                    sym("i64"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("st"), [sym("+"), 19, sym("c")]]]
                                                ],
                                                [
                                                    sym("t0"),
                                                    sym("i64"),
                                                    [sym("xor"), [sym("xor"), sym("a0"), sym("a1")], [sym("xor"), sym("a2"), sym("a3")]]
                                                ],
                                                [sym("x0"), sym("i64"), [sym("call"), "rt_w1d_aes_xtime", [sym("xor"), sym("a0"), sym("a1")]]],
                                                [sym("x1"), sym("i64"), [sym("call"), "rt_w1d_aes_xtime", [sym("xor"), sym("a1"), sym("a2")]]],
                                                [sym("x2"), sym("i64"), [sym("call"), "rt_w1d_aes_xtime", [sym("xor"), sym("a2"), sym("a3")]]],
                                                [sym("x3"), sym("i64"), [sym("call"), "rt_w1d_aes_xtime", [sym("xor"), sym("a3"), sym("a0")]]]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                sym("st"),
                                                sym("c"),
                                                [
                                                    sym("trunc"),
                                                    sym("i8"),
                                                    [
                                                        sym("xor"),
                                                        [sym("xor"), sym("a0"), [sym("xor"), sym("t0"), sym("x0")]],
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("ro"), sym("c")]]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                sym("st"),
                                                [sym("+"), sym("c"), 1],
                                                [
                                                    sym("trunc"),
                                                    sym("i8"),
                                                    [
                                                        sym("xor"),
                                                        [sym("xor"), sym("a1"), [sym("xor"), sym("t0"), sym("x1")]],
                                                        [
                                                            sym("zext"),
                                                            sym("i64"),
                                                            [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("ro"), [sym("+"), sym("c"), 1]]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                sym("st"),
                                                [sym("+"), sym("c"), 2],
                                                [
                                                    sym("trunc"),
                                                    sym("i8"),
                                                    [
                                                        sym("xor"),
                                                        [sym("xor"), sym("a2"), [sym("xor"), sym("t0"), sym("x2")]],
                                                        [
                                                            sym("zext"),
                                                            sym("i64"),
                                                            [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("ro"), [sym("+"), sym("c"), 2]]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                sym("st"),
                                                [sym("+"), sym("c"), 3],
                                                [
                                                    sym("trunc"),
                                                    sym("i8"),
                                                    [
                                                        sym("xor"),
                                                        [sym("xor"), sym("a3"), [sym("xor"), sym("t0"), sym("x3")]],
                                                        [
                                                            sym("zext"),
                                                            sym("i64"),
                                                            [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("ro"), [sym("+"), sym("c"), 3]]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("c"), [sym("+"), sym("c"), 4]]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("k"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("k"), 16],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            sym("op"),
                                            sym("k"),
                                            [
                                                sym("trunc"),
                                                sym("i8"),
                                                [
                                                    sym("xor"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("st"), [sym("+"), 16, sym("k")]]],
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("ro"), sym("k")]]]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("r"), [sym("+"), sym("r"), 1]]
                    ]
                ]
            ]
        ]
    ]

# Portable GHASH + AES-128/256-GCM fallback (`rt_w1d_ghash_mul_sw`, `rt_w1d_ghash_update_sw`, `rt_w1d_aes_gcm_sw`).
# local
def xa_air_rt_w1d_aead_gcm_sw():
    return [
        [
            sym("routine"),
            "rt_w1d_ghash_mul_sw",
            [[sym("x"), sym("ptr")], [sym("h"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("xh"), sym("i64"), [sym("load"), sym("i64"), sym("x"), 0]],
                    [sym("xl"), sym("i64"), [sym("load"), sym("i64"), sym("x"), 8]],
                    [sym("vh"), sym("i64"), [sym("load"), sym("i64"), sym("h"), 0]],
                    [sym("vl"), sym("i64"), [sym("load"), sym("i64"), sym("h"), 8]],
                    [sym("zh"), sym("i64"), 0],
                    [sym("zl"), sym("i64"), 0],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 128],
                    [
                        sym("let*"),
                        [
                            [
                                sym("bit"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("<"), sym("i"), 64],
                                    [sym("and"), [sym("shr"), sym("xh"), [sym("-"), 63, sym("i")]], 1],
                                    [sym("and"), [sym("shr"), sym("xl"), [sym("-"), 127, sym("i")]], 1]
                                ]
                            ],
                            [sym("mask"), sym("i64"), [sym("-"), 0, sym("bit")]]
                        ],
                        [sym("set!"), sym("zh"), [sym("xor"), sym("zh"), [sym("and"), sym("vh"), sym("mask")]]],
                        [sym("set!"), sym("zl"), [sym("xor"), sym("zl"), [sym("and"), sym("vl"), sym("mask")]]],
                        [
                            sym("let*"),
                            [
                                [sym("lsb"), sym("i64"), [sym("and"), sym("vl"), 1]],
                                [sym("rm"), sym("i64"), [sym("-"), 0, sym("lsb")]]
                            ],
                            [sym("set!"), sym("vl"), [sym("or"), [sym("shr"), sym("vl"), 1], [sym("shl"), sym("vh"), 63]]],
                            [
                                sym("set!"),
                                sym("vh"),
                                [sym("xor"), [sym("shr"), sym("vh"), 1], [sym("and"), sym("rm"), -2233785415175766016]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("store"), sym("i64"), sym("x"), 0, sym("zh")],
                [sym("store"), sym("i64"), sym("x"), 8, sym("zl")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_ghash_update_sw",
            [[sym("x"), sym("ptr")], [sym("h"), sym("ptr")], [sym("bp"), sym("i64")], [sym("blen"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("pos"), sym("i64"), 0], [sym("tmp"), sym("ptr"), [sym("alloca"), 16]]],
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("pos"), 16], sym("blen")],
                    [
                        sym("let*"),
                        [
                            [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), sym("pos")]]],
                            [sym("bh"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("p"), 0]]],
                            [sym("bl"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("p"), 8]]]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("x"),
                            0,
                            [sym("xor"), [sym("load"), sym("i64"), sym("x"), 0], sym("bh")]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("x"),
                            8,
                            [sym("xor"), [sym("load"), sym("i64"), sym("x"), 8], sym("bl")]
                        ],
                        [sym("call-void"), "rt_w1d_ghash_mul_sw", sym("x"), sym("h")]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("pos"), sym("blen")],
                    [
                        sym("let"),
                        [[sym("rem"), sym("i64"), [sym("-"), sym("blen"), sym("pos")]]],
                        [sym("store"), sym("i64"), sym("tmp"), 0, 0],
                        [sym("store"), sym("i64"), sym("tmp"), 8, 0],
                        [sym("memcpy"), sym("tmp"), [sym("i64->ptr"), [sym("+"), sym("bp"), sym("pos")]], sym("rem")],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("x"),
                            0,
                            [
                                sym("xor"),
                                [sym("load"), sym("i64"), sym("x"), 0],
                                [sym("bswap64"), [sym("load"), sym("i64"), sym("tmp"), 0]]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("x"),
                            8,
                            [
                                sym("xor"),
                                [sym("load"), sym("i64"), sym("x"), 8],
                                [sym("bswap64"), [sym("load"), sym("i64"), sym("tmp"), 8]]
                            ]
                        ],
                        [sym("call-void"), "rt_w1d_ghash_mul_sw", sym("x"), sym("h")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_gcm_tag_sw",
            [
                [sym("x"), sym("ptr")],
                [sym("h"), sym("ptr")],
                [sym("ej0"), sym("ptr")],
                [sym("alen"), sym("i64")],
                [sym("ilen"), sym("i64")],
                [sym("tp"), sym("ptr")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("store"),
                sym("i64"),
                sym("x"),
                0,
                [sym("xor"), [sym("load"), sym("i64"), sym("x"), 0], [sym("shl"), sym("alen"), 3]]
            ],
            [
                sym("store"),
                sym("i64"),
                sym("x"),
                8,
                [sym("xor"), [sym("load"), sym("i64"), sym("x"), 8], [sym("shl"), sym("ilen"), 3]]
            ],
            [sym("call-void"), "rt_w1d_ghash_mul_sw", sym("x"), sym("h")],
            [
                sym("store"),
                sym("i64"),
                sym("tp"),
                0,
                [
                    sym("xor"),
                    [sym("bswap64"), [sym("load"), sym("i64"), sym("x"), 0]],
                    [sym("load"), sym("i64"), sym("ej0"), 0]
                ]
            ],
            [
                sym("store"),
                sym("i64"),
                sym("tp"),
                8,
                [
                    sym("xor"),
                    [sym("bswap64"), [sym("load"), sym("i64"), sym("x"), 8]],
                    [sym("load"), sym("i64"), sym("ej0"), 8]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes_gcm_sw",
            [[sym("ctx"), sym("ptr")], [sym("nr"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("kp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 0]],
                    [sym("np"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 8]],
                    [sym("ap"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 16]],
                    [sym("alen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 24]],
                    [sym("inp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 32]],
                    [sym("ilen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40]],
                    [sym("outp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 48]],
                    [sym("tagp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 56]],
                    [sym("isdec"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 64]],
                    [sym("rk"), sym("ptr"), [sym("alloca"), 240]],
                    [sym("hraw"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("h"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("x"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("j0"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("ej0"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("ks"), sym("ptr"), [sym("alloca"), 16]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("nr"), 14],
                    [sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), sym("rk")],
                    [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")]
                ],
                [sym("store"), sym("i64"), sym("hraw"), 0, 0],
                [sym("store"), sym("i64"), sym("hraw"), 8, 0],
                [
                    sym("call-void"),
                    "rt_w1d_aes_enc_sw",
                    sym("rk"),
                    sym("nr"),
                    [sym("ptr->i64"), sym("hraw")],
                    [sym("ptr->i64"), sym("hraw")]
                ],
                [sym("store"), sym("i64"), sym("h"), 0, [sym("bswap64"), [sym("load"), sym("i64"), sym("hraw"), 0]]],
                [sym("store"), sym("i64"), sym("h"), 8, [sym("bswap64"), [sym("load"), sym("i64"), sym("hraw"), 8]]],
                [sym("memcpy"), sym("j0"), [sym("i64->ptr"), sym("np")], 12],
                [sym("store"), sym("i32"), sym("j0"), 12, [sym("bswap32"), [sym("trunc"), sym("i32"), 1]]],
                [
                    sym("call-void"),
                    "rt_w1d_aes_enc_sw",
                    sym("rk"),
                    sym("nr"),
                    [sym("ptr->i64"), sym("j0")],
                    [sym("ptr->i64"), sym("ej0")]
                ],
                [sym("store"), sym("i64"), sym("x"), 0, 0],
                [sym("store"), sym("i64"), sym("x"), 8, 0],
                [sym("call-void"), "rt_w1d_ghash_update_sw", sym("x"), sym("h"), sym("ap"), sym("alen")],
                [
                    sym("if"),
                    [sym("!="), sym("isdec"), 0],
                    [
                        sym("let"),
                        [[sym("tag"), sym("ptr"), [sym("alloca"), 16]]],
                        [sym("call-void"), "rt_w1d_ghash_update_sw", sym("x"), sym("h"), sym("inp"), sym("ilen")],
                        [
                            sym("call-void"),
                            "rt_w1d_gcm_tag_sw",
                            sym("x"),
                            sym("h"),
                            sym("ej0"),
                            sym("alen"),
                            sym("ilen"),
                            sym("tag")
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_w1d_aead_tag_eq", [sym("ptr->i64"), sym("tag")], sym("tagp")], 1],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("ctr"), sym("i64"), 2], [sym("pos"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("ilen")],
                        [sym("store"), sym("i32"), sym("j0"), 12, [sym("bswap32"), [sym("trunc"), sym("i32"), sym("ctr")]]],
                        [sym("set!"), sym("ctr"), [sym("and"), [sym("+"), sym("ctr"), 1], 4294967295]],
                        [
                            sym("call-void"),
                            "rt_w1d_aes_enc_sw",
                            sym("rk"),
                            sym("nr"),
                            [sym("ptr->i64"), sym("j0")],
                            [sym("ptr->i64"), sym("ks")]
                        ],
                        [
                            sym("let"),
                            [[sym("rem"), sym("i64"), [sym("-"), sym("ilen"), sym("pos")]]],
                            [
                                sym("if"),
                                [sym(">="), sym("rem"), 16],
                                [
                                    sym("let"),
                                    [
                                        [sym("ip"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("inp"), sym("pos")]]],
                                        [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("outp"), sym("pos")]]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        sym("op"),
                                        0,
                                        [sym("xor"), [sym("load"), sym("i64"), sym("ip"), 0], [sym("load"), sym("i64"), sym("ks"), 0]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        sym("op"),
                                        8,
                                        [sym("xor"), [sym("load"), sym("i64"), sym("ip"), 8], [sym("load"), sym("i64"), sym("ks"), 8]]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("k"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("k"), sym("rem")],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            [sym("i64->ptr"), [sym("+"), sym("outp"), [sym("+"), sym("pos"), sym("k")]]],
                                            0,
                                            [
                                                sym("trunc"),
                                                sym("i8"),
                                                [
                                                    sym("xor"),
                                                    [
                                                        sym("zext"),
                                                        sym("i64"),
                                                        [
                                                            sym("load"),
                                                            sym("i8"),
                                                            [sym("i64->ptr"), [sym("+"), sym("inp"), [sym("+"), sym("pos"), sym("k")]]],
                                                            0
                                                        ]
                                                    ],
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ks"), sym("k")]]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                    ],
                                    [sym("set!"), sym("pos"), sym("ilen")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("isdec"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1d_ghash_update_sw", sym("x"), sym("h"), sym("outp"), sym("ilen")],
                        [
                            sym("call-void"),
                            "rt_w1d_gcm_tag_sw",
                            sym("x"),
                            sym("h"),
                            sym("ej0"),
                            sym("alen"),
                            sym("ilen"),
                            [sym("i64->ptr"), sym("tagp")]
                        ]
                    ]
                ],
                [sym("ret"), 1]
            ]
        ]
    ]

# Portable RFC 8439 ChaCha20 1-block and XOR stream routines (`rt_w1d_chacha20_block_sw`, `rt_w1d_chacha20_xor_sw`).
# local
def xa_air_rt_w1d_aead_chacha_sw():
    return [
        [
            sym("routine"),
            "rt_w1d_chacha20_block_sw",
            [
                [sym("kp"), sym("i64")],
                [sym("np"), sym("i64")],
                [sym("ctr"), sym("i64")],
                [sym("out64"), sym("ptr")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("k"), sym("ptr"), [sym("i64->ptr"), sym("kp")]],
                    [sym("n"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
                    [sym("s0"), sym("i64"), 1634760805],
                    [sym("s1"), sym("i64"), 857760878],
                    [sym("s2"), sym("i64"), 2036477234],
                    [sym("s3"), sym("i64"), 1797285236],
                    [sym("s4"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 0]]],
                    [sym("s5"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 4]]],
                    [sym("s6"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 8]]],
                    [sym("s7"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 12]]],
                    [sym("s8"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 16]]],
                    [sym("s9"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 20]]],
                    [sym("s10"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 24]]],
                    [sym("s11"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 28]]],
                    [sym("s12"), sym("i64"), sym("ctr")],
                    [sym("s13"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("n"), 0]]],
                    [sym("s14"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("n"), 4]]],
                    [sym("s15"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("n"), 8]]],
                    [sym("x0"), sym("i64"), sym("s0")],
                    [sym("x1"), sym("i64"), sym("s1")],
                    [sym("x2"), sym("i64"), sym("s2")],
                    [sym("x3"), sym("i64"), sym("s3")],
                    [sym("x4"), sym("i64"), sym("s4")],
                    [sym("x5"), sym("i64"), sym("s5")],
                    [sym("x6"), sym("i64"), sym("s6")],
                    [sym("x7"), sym("i64"), sym("s7")],
                    [sym("x8"), sym("i64"), sym("s8")],
                    [sym("x9"), sym("i64"), sym("s9")],
                    [sym("x10"), sym("i64"), sym("s10")],
                    [sym("x11"), sym("i64"), sym("s11")],
                    [sym("x12"), sym("i64"), sym("s12")],
                    [sym("x13"), sym("i64"), sym("s13")],
                    [sym("x14"), sym("i64"), sym("s14")],
                    [sym("x15"), sym("i64"), sym("s15")],
                    [sym("r"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("r"), 10],
                    [sym("set!"), sym("x0"), [sym("+"), sym("x0"), sym("x4")]],
                    [sym("set!"), sym("x12"), [sym("rotr32"), [sym("xor"), sym("x12"), sym("x0")], 16]],
                    [sym("set!"), sym("x8"), [sym("+"), sym("x8"), sym("x12")]],
                    [sym("set!"), sym("x4"), [sym("rotr32"), [sym("xor"), sym("x4"), sym("x8")], 20]],
                    [sym("set!"), sym("x0"), [sym("+"), sym("x0"), sym("x4")]],
                    [sym("set!"), sym("x12"), [sym("rotr32"), [sym("xor"), sym("x12"), sym("x0")], 24]],
                    [sym("set!"), sym("x8"), [sym("+"), sym("x8"), sym("x12")]],
                    [sym("set!"), sym("x4"), [sym("rotr32"), [sym("xor"), sym("x4"), sym("x8")], 25]],
                    [sym("set!"), sym("x1"), [sym("+"), sym("x1"), sym("x5")]],
                    [sym("set!"), sym("x13"), [sym("rotr32"), [sym("xor"), sym("x13"), sym("x1")], 16]],
                    [sym("set!"), sym("x9"), [sym("+"), sym("x9"), sym("x13")]],
                    [sym("set!"), sym("x5"), [sym("rotr32"), [sym("xor"), sym("x5"), sym("x9")], 20]],
                    [sym("set!"), sym("x1"), [sym("+"), sym("x1"), sym("x5")]],
                    [sym("set!"), sym("x13"), [sym("rotr32"), [sym("xor"), sym("x13"), sym("x1")], 24]],
                    [sym("set!"), sym("x9"), [sym("+"), sym("x9"), sym("x13")]],
                    [sym("set!"), sym("x5"), [sym("rotr32"), [sym("xor"), sym("x5"), sym("x9")], 25]],
                    [sym("set!"), sym("x2"), [sym("+"), sym("x2"), sym("x6")]],
                    [sym("set!"), sym("x14"), [sym("rotr32"), [sym("xor"), sym("x14"), sym("x2")], 16]],
                    [sym("set!"), sym("x10"), [sym("+"), sym("x10"), sym("x14")]],
                    [sym("set!"), sym("x6"), [sym("rotr32"), [sym("xor"), sym("x6"), sym("x10")], 20]],
                    [sym("set!"), sym("x2"), [sym("+"), sym("x2"), sym("x6")]],
                    [sym("set!"), sym("x14"), [sym("rotr32"), [sym("xor"), sym("x14"), sym("x2")], 24]],
                    [sym("set!"), sym("x10"), [sym("+"), sym("x10"), sym("x14")]],
                    [sym("set!"), sym("x6"), [sym("rotr32"), [sym("xor"), sym("x6"), sym("x10")], 25]],
                    [sym("set!"), sym("x3"), [sym("+"), sym("x3"), sym("x7")]],
                    [sym("set!"), sym("x15"), [sym("rotr32"), [sym("xor"), sym("x15"), sym("x3")], 16]],
                    [sym("set!"), sym("x11"), [sym("+"), sym("x11"), sym("x15")]],
                    [sym("set!"), sym("x7"), [sym("rotr32"), [sym("xor"), sym("x7"), sym("x11")], 20]],
                    [sym("set!"), sym("x3"), [sym("+"), sym("x3"), sym("x7")]],
                    [sym("set!"), sym("x15"), [sym("rotr32"), [sym("xor"), sym("x15"), sym("x3")], 24]],
                    [sym("set!"), sym("x11"), [sym("+"), sym("x11"), sym("x15")]],
                    [sym("set!"), sym("x7"), [sym("rotr32"), [sym("xor"), sym("x7"), sym("x11")], 25]],
                    [sym("set!"), sym("x0"), [sym("+"), sym("x0"), sym("x5")]],
                    [sym("set!"), sym("x15"), [sym("rotr32"), [sym("xor"), sym("x15"), sym("x0")], 16]],
                    [sym("set!"), sym("x10"), [sym("+"), sym("x10"), sym("x15")]],
                    [sym("set!"), sym("x5"), [sym("rotr32"), [sym("xor"), sym("x5"), sym("x10")], 20]],
                    [sym("set!"), sym("x0"), [sym("+"), sym("x0"), sym("x5")]],
                    [sym("set!"), sym("x15"), [sym("rotr32"), [sym("xor"), sym("x15"), sym("x0")], 24]],
                    [sym("set!"), sym("x10"), [sym("+"), sym("x10"), sym("x15")]],
                    [sym("set!"), sym("x5"), [sym("rotr32"), [sym("xor"), sym("x5"), sym("x10")], 25]],
                    [sym("set!"), sym("x1"), [sym("+"), sym("x1"), sym("x6")]],
                    [sym("set!"), sym("x12"), [sym("rotr32"), [sym("xor"), sym("x12"), sym("x1")], 16]],
                    [sym("set!"), sym("x11"), [sym("+"), sym("x11"), sym("x12")]],
                    [sym("set!"), sym("x6"), [sym("rotr32"), [sym("xor"), sym("x6"), sym("x11")], 20]],
                    [sym("set!"), sym("x1"), [sym("+"), sym("x1"), sym("x6")]],
                    [sym("set!"), sym("x12"), [sym("rotr32"), [sym("xor"), sym("x12"), sym("x1")], 24]],
                    [sym("set!"), sym("x11"), [sym("+"), sym("x11"), sym("x12")]],
                    [sym("set!"), sym("x6"), [sym("rotr32"), [sym("xor"), sym("x6"), sym("x11")], 25]],
                    [sym("set!"), sym("x2"), [sym("+"), sym("x2"), sym("x7")]],
                    [sym("set!"), sym("x13"), [sym("rotr32"), [sym("xor"), sym("x13"), sym("x2")], 16]],
                    [sym("set!"), sym("x8"), [sym("+"), sym("x8"), sym("x13")]],
                    [sym("set!"), sym("x7"), [sym("rotr32"), [sym("xor"), sym("x7"), sym("x8")], 20]],
                    [sym("set!"), sym("x2"), [sym("+"), sym("x2"), sym("x7")]],
                    [sym("set!"), sym("x13"), [sym("rotr32"), [sym("xor"), sym("x13"), sym("x2")], 24]],
                    [sym("set!"), sym("x8"), [sym("+"), sym("x8"), sym("x13")]],
                    [sym("set!"), sym("x7"), [sym("rotr32"), [sym("xor"), sym("x7"), sym("x8")], 25]],
                    [sym("set!"), sym("x3"), [sym("+"), sym("x3"), sym("x4")]],
                    [sym("set!"), sym("x14"), [sym("rotr32"), [sym("xor"), sym("x14"), sym("x3")], 16]],
                    [sym("set!"), sym("x9"), [sym("+"), sym("x9"), sym("x14")]],
                    [sym("set!"), sym("x4"), [sym("rotr32"), [sym("xor"), sym("x4"), sym("x9")], 20]],
                    [sym("set!"), sym("x3"), [sym("+"), sym("x3"), sym("x4")]],
                    [sym("set!"), sym("x14"), [sym("rotr32"), [sym("xor"), sym("x14"), sym("x3")], 24]],
                    [sym("set!"), sym("x9"), [sym("+"), sym("x9"), sym("x14")]],
                    [sym("set!"), sym("x4"), [sym("rotr32"), [sym("xor"), sym("x4"), sym("x9")], 25]],
                    [sym("set!"), sym("r"), [sym("+"), sym("r"), 1]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    0,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x0"), sym("s0")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    4,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x1"), sym("s1")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    8,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x2"), sym("s2")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    12,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x3"), sym("s3")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    16,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x4"), sym("s4")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    20,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x5"), sym("s5")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    24,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x6"), sym("s6")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    28,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x7"), sym("s7")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    32,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x8"), sym("s8")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    36,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x9"), sym("s9")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    40,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x10"), sym("s10")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    44,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x11"), sym("s11")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    48,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x12"), sym("s12")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    52,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x13"), sym("s13")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    56,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x14"), sym("s14")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    60,
                    [sym("trunc"), sym("i32"), [sym("+"), sym("x15"), sym("s15")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_chacha20_xor_sw",
            [
                [sym("kp"), sym("i64")],
                [sym("np"), sym("i64")],
                [sym("ctr"), sym("i64")],
                [sym("inp"), sym("i64")],
                [sym("ilen"), sym("i64")],
                [sym("outp"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ks"), sym("ptr"), [sym("alloca"), 64]], [sym("pos"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("ilen")],
                    [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), sym("ctr"), sym("ks")],
                    [sym("set!"), sym("ctr"), [sym("and"), [sym("+"), sym("ctr"), 1], 4294967295]],
                    [
                        sym("let"),
                        [[sym("rem"), sym("i64"), [sym("-"), sym("ilen"), sym("pos")]]],
                        [
                            sym("if"),
                            [sym(">="), sym("rem"), 64],
                            [
                                sym("let"),
                                [[sym("j"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("j"), 64],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("outp"), [sym("+"), sym("pos"), sym("j")]]],
                                        0,
                                        [
                                            sym("xor"),
                                            [
                                                sym("load"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("inp"), [sym("+"), sym("pos"), sym("j")]]],
                                                0
                                            ],
                                            [sym("load"), sym("i64"), sym("ks"), sym("j")]
                                        ]
                                    ],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 8]]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 64]]
                            ],
                            [
                                sym("let"),
                                [[sym("k"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("rem")],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), [sym("+"), sym("outp"), [sym("+"), sym("pos"), sym("k")]]],
                                        0,
                                        [
                                            sym("trunc"),
                                            sym("i8"),
                                            [
                                                sym("xor"),
                                                [
                                                    sym("zext"),
                                                    sym("i64"),
                                                    [
                                                        sym("load"),
                                                        sym("i8"),
                                                        [sym("i64->ptr"), [sym("+"), sym("inp"), [sym("+"), sym("pos"), sym("k")]]],
                                                        0
                                                    ]
                                                ],
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ks"), sym("k")]]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ],
                                [sym("set!"), sym("pos"), sym("ilen")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Fast constant-time 5x26-bit Poly1305 (Donna layout) for RFC 8439 AEAD MAC.
# local
def xa_air_rt_w1d_aead_poly1305():
    return [
        [
            sym("routine"),
            "rt_w1d_poly1305_blk",
            [[sym("st"), sym("ptr")], [sym("bp"), sym("i64")], [sym("hibit"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("bp")]],
                    [sym("t0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 0]]],
                    [sym("t1"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 4]]],
                    [sym("t2"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8]]],
                    [sym("t3"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 12]]],
                    [
                        sym("h0"),
                        sym("i64"),
                        [sym("+"), [sym("load"), sym("i64"), sym("st"), 0], [sym("and"), sym("t0"), 67108863]]
                    ],
                    [
                        sym("h1"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("load"), sym("i64"), sym("st"), 8],
                            [sym("and"), [sym("or"), [sym("shr"), sym("t0"), 26], [sym("shl"), sym("t1"), 6]], 67108863]
                        ]
                    ],
                    [
                        sym("h2"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("load"), sym("i64"), sym("st"), 16],
                            [sym("and"), [sym("or"), [sym("shr"), sym("t1"), 20], [sym("shl"), sym("t2"), 12]], 67108863]
                        ]
                    ],
                    [
                        sym("h3"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("load"), sym("i64"), sym("st"), 24],
                            [sym("and"), [sym("or"), [sym("shr"), sym("t2"), 14], [sym("shl"), sym("t3"), 18]], 67108863]
                        ]
                    ],
                    [
                        sym("h4"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("load"), sym("i64"), sym("st"), 32],
                            [sym("or"), [sym("shr"), sym("t3"), 8], sym("hibit")]
                        ]
                    ],
                    [sym("r0"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 40]],
                    [sym("r1"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 48]],
                    [sym("r2"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 56]],
                    [sym("r3"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 64]],
                    [sym("r4"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 72]],
                    [sym("s1"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 80]],
                    [sym("s2"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 88]],
                    [sym("s3"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 96]],
                    [sym("s4"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 104]],
                    [
                        sym("d0"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("+"), [sym("*"), sym("h0"), sym("r0")], [sym("*"), sym("h1"), sym("s4")]],
                            [
                                sym("+"),
                                [sym("+"), [sym("*"), sym("h2"), sym("s3")], [sym("*"), sym("h3"), sym("s2")]],
                                [sym("*"), sym("h4"), sym("s1")]
                            ]
                        ]
                    ],
                    [
                        sym("d1"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("+"), [sym("*"), sym("h0"), sym("r1")], [sym("*"), sym("h1"), sym("r0")]],
                            [
                                sym("+"),
                                [sym("+"), [sym("*"), sym("h2"), sym("s4")], [sym("*"), sym("h3"), sym("s3")]],
                                [sym("*"), sym("h4"), sym("s2")]
                            ]
                        ]
                    ],
                    [
                        sym("d2"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("+"), [sym("*"), sym("h0"), sym("r2")], [sym("*"), sym("h1"), sym("r1")]],
                            [
                                sym("+"),
                                [sym("+"), [sym("*"), sym("h2"), sym("r0")], [sym("*"), sym("h3"), sym("s4")]],
                                [sym("*"), sym("h4"), sym("s3")]
                            ]
                        ]
                    ],
                    [
                        sym("d3"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("+"), [sym("*"), sym("h0"), sym("r3")], [sym("*"), sym("h1"), sym("r2")]],
                            [
                                sym("+"),
                                [sym("+"), [sym("*"), sym("h2"), sym("r1")], [sym("*"), sym("h3"), sym("r0")]],
                                [sym("*"), sym("h4"), sym("s4")]
                            ]
                        ]
                    ],
                    [
                        sym("d4"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("+"), [sym("*"), sym("h0"), sym("r4")], [sym("*"), sym("h1"), sym("r3")]],
                            [
                                sym("+"),
                                [sym("+"), [sym("*"), sym("h2"), sym("r2")], [sym("*"), sym("h3"), sym("r1")]],
                                [sym("*"), sym("h4"), sym("r0")]
                            ]
                        ]
                    ],
                    [sym("c"), sym("i64"), [sym("shr"), sym("d0"), 26]]
                ],
                [sym("set!"), sym("h0"), [sym("and"), sym("d0"), 67108863]],
                [sym("set!"), sym("d1"), [sym("+"), sym("d1"), sym("c")]],
                [sym("set!"), sym("c"), [sym("shr"), sym("d1"), 26]],
                [sym("set!"), sym("h1"), [sym("and"), sym("d1"), 67108863]],
                [sym("set!"), sym("d2"), [sym("+"), sym("d2"), sym("c")]],
                [sym("set!"), sym("c"), [sym("shr"), sym("d2"), 26]],
                [sym("set!"), sym("h2"), [sym("and"), sym("d2"), 67108863]],
                [sym("set!"), sym("d3"), [sym("+"), sym("d3"), sym("c")]],
                [sym("set!"), sym("c"), [sym("shr"), sym("d3"), 26]],
                [sym("set!"), sym("h3"), [sym("and"), sym("d3"), 67108863]],
                [sym("set!"), sym("d4"), [sym("+"), sym("d4"), sym("c")]],
                [sym("set!"), sym("c"), [sym("shr"), sym("d4"), 26]],
                [sym("set!"), sym("h4"), [sym("and"), sym("d4"), 67108863]],
                [sym("set!"), sym("h0"), [sym("+"), sym("h0"), [sym("*"), sym("c"), 5]]],
                [sym("set!"), sym("c"), [sym("shr"), sym("h0"), 26]],
                [sym("set!"), sym("h0"), [sym("and"), sym("h0"), 67108863]],
                [sym("set!"), sym("h1"), [sym("+"), sym("h1"), sym("c")]],
                [sym("store"), sym("i64"), sym("st"), 0, sym("h0")],
                [sym("store"), sym("i64"), sym("st"), 8, sym("h1")],
                [sym("store"), sym("i64"), sym("st"), 16, sym("h2")],
                [sym("store"), sym("i64"), sym("st"), 24, sym("h3")],
                [sym("store"), sym("i64"), sym("st"), 32, sym("h4")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_poly1305_padded",
            [[sym("st"), sym("ptr")], [sym("bp"), sym("i64")], [sym("blen"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("pos"), sym("i64"), 0], [sym("tmp"), sym("ptr"), [sym("alloca"), 16]]],
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("pos"), 16], sym("blen")],
                    [sym("call-void"), "rt_w1d_poly1305_blk", sym("st"), [sym("+"), sym("bp"), sym("pos")], 16777216],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("pos"), sym("blen")],
                    [
                        sym("let"),
                        [[sym("rem"), sym("i64"), [sym("-"), sym("blen"), sym("pos")]]],
                        [sym("store"), sym("i64"), sym("tmp"), 0, 0],
                        [sym("store"), sym("i64"), sym("tmp"), 8, 0],
                        [sym("memcpy"), sym("tmp"), [sym("i64->ptr"), [sym("+"), sym("bp"), sym("pos")]], sym("rem")],
                        [sym("call-void"), "rt_w1d_poly1305_blk", sym("st"), [sym("ptr->i64"), sym("tmp")], 16777216]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_poly1305_aead",
            [
                [sym("otk"), sym("ptr")],
                [sym("ap"), sym("i64")],
                [sym("alen"), sym("i64")],
                [sym("cp"), sym("i64")],
                [sym("clen"), sym("i64")],
                [sym("tagp"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("st"), sym("ptr"), [sym("alloca"), 128]],
                    [sym("lb"), sym("ptr"), [sym("alloca"), 16]],
                    [
                        sym("t0"),
                        sym("i64"),
                        [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 0]], 268435455]
                    ],
                    [
                        sym("t1"),
                        sym("i64"),
                        [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 4]], 268435452]
                    ],
                    [
                        sym("t2"),
                        sym("i64"),
                        [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 8]], 268435452]
                    ],
                    [
                        sym("t3"),
                        sym("i64"),
                        [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 12]], 268435452]
                    ],
                    [sym("r0"), sym("i64"), [sym("and"), sym("t0"), 67108863]],
                    [
                        sym("r1"),
                        sym("i64"),
                        [sym("and"), [sym("or"), [sym("shr"), sym("t0"), 26], [sym("shl"), sym("t1"), 6]], 67108863]
                    ],
                    [
                        sym("r2"),
                        sym("i64"),
                        [sym("and"), [sym("or"), [sym("shr"), sym("t1"), 20], [sym("shl"), sym("t2"), 12]], 67108863]
                    ],
                    [
                        sym("r3"),
                        sym("i64"),
                        [sym("and"), [sym("or"), [sym("shr"), sym("t2"), 14], [sym("shl"), sym("t3"), 18]], 67108863]
                    ],
                    [sym("r4"), sym("i64"), [sym("shr"), sym("t3"), 8]]
                ],
                [sym("store"), sym("i64"), sym("st"), 0, 0],
                [sym("store"), sym("i64"), sym("st"), 8, 0],
                [sym("store"), sym("i64"), sym("st"), 16, 0],
                [sym("store"), sym("i64"), sym("st"), 24, 0],
                [sym("store"), sym("i64"), sym("st"), 32, 0],
                [sym("store"), sym("i64"), sym("st"), 40, sym("r0")],
                [sym("store"), sym("i64"), sym("st"), 48, sym("r1")],
                [sym("store"), sym("i64"), sym("st"), 56, sym("r2")],
                [sym("store"), sym("i64"), sym("st"), 64, sym("r3")],
                [sym("store"), sym("i64"), sym("st"), 72, sym("r4")],
                [sym("store"), sym("i64"), sym("st"), 80, [sym("*"), sym("r1"), 5]],
                [sym("store"), sym("i64"), sym("st"), 88, [sym("*"), sym("r2"), 5]],
                [sym("store"), sym("i64"), sym("st"), 96, [sym("*"), sym("r3"), 5]],
                [sym("store"), sym("i64"), sym("st"), 104, [sym("*"), sym("r4"), 5]],
                [sym("call-void"), "rt_w1d_poly1305_padded", sym("st"), sym("ap"), sym("alen")],
                [sym("call-void"), "rt_w1d_poly1305_padded", sym("st"), sym("cp"), sym("clen")],
                [sym("store"), sym("i64"), sym("lb"), 0, sym("alen")],
                [sym("store"), sym("i64"), sym("lb"), 8, sym("clen")],
                [sym("call-void"), "rt_w1d_poly1305_blk", sym("st"), [sym("ptr->i64"), sym("lb")], 16777216],
                [
                    sym("let*"),
                    [
                        [sym("h0"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                        [sym("h1"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8]],
                        [sym("h2"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16]],
                        [sym("h3"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24]],
                        [sym("h4"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32]],
                        [sym("c"), sym("i64"), [sym("shr"), sym("h1"), 26]]
                    ],
                    [sym("set!"), sym("h1"), [sym("and"), sym("h1"), 67108863]],
                    [sym("set!"), sym("h2"), [sym("+"), sym("h2"), sym("c")]],
                    [sym("set!"), sym("c"), [sym("shr"), sym("h2"), 26]],
                    [sym("set!"), sym("h2"), [sym("and"), sym("h2"), 67108863]],
                    [sym("set!"), sym("h3"), [sym("+"), sym("h3"), sym("c")]],
                    [sym("set!"), sym("c"), [sym("shr"), sym("h3"), 26]],
                    [sym("set!"), sym("h3"), [sym("and"), sym("h3"), 67108863]],
                    [sym("set!"), sym("h4"), [sym("+"), sym("h4"), sym("c")]],
                    [sym("set!"), sym("c"), [sym("shr"), sym("h4"), 26]],
                    [sym("set!"), sym("h4"), [sym("and"), sym("h4"), 67108863]],
                    [sym("set!"), sym("h0"), [sym("+"), sym("h0"), [sym("*"), sym("c"), 5]]],
                    [sym("set!"), sym("c"), [sym("shr"), sym("h0"), 26]],
                    [sym("set!"), sym("h0"), [sym("and"), sym("h0"), 67108863]],
                    [sym("set!"), sym("h1"), [sym("+"), sym("h1"), sym("c")]],
                    [
                        sym("let*"),
                        [
                            [sym("g0"), sym("i64"), [sym("+"), sym("h0"), 5]],
                            [sym("gc"), sym("i64"), [sym("shr"), sym("g0"), 26]],
                            [sym("g1"), sym("i64"), [sym("+"), sym("h1"), sym("gc")]],
                            [sym("gc1"), sym("i64"), [sym("shr"), sym("g1"), 26]],
                            [sym("g2"), sym("i64"), [sym("+"), sym("h2"), sym("gc1")]],
                            [sym("gc2"), sym("i64"), [sym("shr"), sym("g2"), 26]],
                            [sym("g3"), sym("i64"), [sym("+"), sym("h3"), sym("gc2")]],
                            [sym("gc3"), sym("i64"), [sym("shr"), sym("g3"), 26]],
                            [sym("g4"), sym("i64"), [sym("-"), [sym("+"), sym("h4"), sym("gc3")], 67108864]],
                            [sym("mask"), sym("i64"), [sym("-"), [sym("shr"), sym("g4"), 63], 1]],
                            [sym("nmask"), sym("i64"), [sym("xor"), sym("mask"), -1]]
                        ],
                        [
                            sym("set!"),
                            sym("h0"),
                            [
                                sym("or"),
                                [sym("and"), sym("h0"), sym("nmask")],
                                [sym("and"), sym("g0"), [sym("and"), sym("mask"), 67108863]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("h1"),
                            [
                                sym("or"),
                                [sym("and"), sym("h1"), sym("nmask")],
                                [sym("and"), sym("g1"), [sym("and"), sym("mask"), 67108863]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("h2"),
                            [
                                sym("or"),
                                [sym("and"), sym("h2"), sym("nmask")],
                                [sym("and"), sym("g2"), [sym("and"), sym("mask"), 67108863]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("h3"),
                            [
                                sym("or"),
                                [sym("and"), sym("h3"), sym("nmask")],
                                [sym("and"), sym("g3"), [sym("and"), sym("mask"), 67108863]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("h4"),
                            [sym("or"), [sym("and"), sym("h4"), sym("nmask")], [sym("and"), sym("g4"), sym("mask")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("f0"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [sym("and"), [sym("or"), sym("h0"), [sym("shl"), sym("h1"), 26]], 4294967295],
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 16]]
                                    ]
                                ],
                                [
                                    sym("f1"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [
                                            sym("+"),
                                            [sym("and"), [sym("or"), [sym("shr"), sym("h1"), 6], [sym("shl"), sym("h2"), 20]], 4294967295],
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 20]]
                                        ],
                                        [sym("shr"), sym("f0"), 32]
                                    ]
                                ],
                                [
                                    sym("f2"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [
                                            sym("+"),
                                            [sym("and"), [sym("or"), [sym("shr"), sym("h2"), 12], [sym("shl"), sym("h3"), 14]], 4294967295],
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 24]]
                                        ],
                                        [sym("shr"), sym("f1"), 32]
                                    ]
                                ],
                                [
                                    sym("f3"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [
                                            sym("+"),
                                            [sym("and"), [sym("or"), [sym("shr"), sym("h3"), 18], [sym("shl"), sym("h4"), 8]], 4294967295],
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 28]]
                                        ],
                                        [sym("shr"), sym("f2"), 32]
                                    ]
                                ],
                                [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tagp")]]
                            ],
                            [sym("store"), sym("i32"), sym("tp"), 0, [sym("trunc"), sym("i32"), sym("f0")]],
                            [sym("store"), sym("i32"), sym("tp"), 4, [sym("trunc"), sym("i32"), sym("f1")]],
                            [sym("store"), sym("i32"), sym("tp"), 8, [sym("trunc"), sym("i32"), sym("f2")]],
                            [sym("store"), sym("i32"), sym("tp"), 12, [sym("trunc"), sym("i32"), sym("f3")]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Lazy HW capability fetch, CT tag compare, and AES-128 ECB plus AES-128/256 GCM builtin entrypoints.
# local
def xa_air_rt_w1d_aead_aes_builtins():
    return [
        [
            sym("routine"),
            "rt_w1d_aead_hw_flags",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aead_hw_flags"]]]],
                    [sym("f"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 0]]
                ],
                [sym("if"), [sym("!="), sym("f"), 0], [sym("ret"), sym("f")]],
                [
                    sym("let"),
                    [[sym("v"), sym("i64"), [sym("call"), "rt_aead_hw_probe", 0]]],
                    [sym("store"), sym("i64"), sym("p"), 0, sym("v")],
                    [sym("ret"), sym("v")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aead_tag_eq",
            [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("pa"), sym("ptr"), [sym("i64->ptr"), sym("a")]],
                    [sym("pb"), sym("ptr"), [sym("i64->ptr"), sym("b")]],
                    [
                        sym("d"),
                        sym("i64"),
                        [
                            sym("or"),
                            [sym("xor"), [sym("load"), sym("i64"), sym("pa"), 0], [sym("load"), sym("i64"), sym("pb"), 0]],
                            [sym("xor"), [sym("load"), sym("i64"), sym("pa"), 8], [sym("load"), sym("i64"), sym("pb"), 8]]
                        ]
                    ]
                ],
                [sym("ret"), [sym("if"), [sym("=="), sym("d"), 0], 1, 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes_gcm_dispatch",
            [[sym("ctx"), sym("ptr")], [sym("nr"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("call"), "rt_w1d_aead_hw_flags"], 2], 0],
                [
                    sym("if"),
                    [sym("=="), sym("nr"), 14],
                    [sym("ret"), [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("ctx")]]],
                    [sym("ret"), [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("ctx")]]]
                ]
            ],
            [sym("ret"), [sym("call"), "rt_w1d_aes_gcm_sw", sym("ctx"), sym("nr")]]
        ],
        [
            sym("routine"),
            "rt_b_bytes_aes128_ecb_block",
            [[sym("key"), sym("val")], [sym("blk"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("blk")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wk"), 7], 2], [sym("!="), [sym("and"), sym("wb"), 7], 2]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2]], 8], 16],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_key"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2]], 8], 16],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_blk"]],
                        [sym("ret"), [None]]
                    ]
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
                        [sym("kp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16]],
                        [sym("bp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("blk")], 2], 16]],
                        [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                        [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("fl"), 2], 0],
                        [
                            sym("let"),
                            [[sym("ctx"), sym("ptr"), [sym("alloca"), 24]]],
                            [sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                            [sym("store"), sym("i64"), sym("ctx"), 8, sym("bp")],
                            [sym("store"), sym("i64"), sym("ctx"), 16, sym("op")],
                            [
                                sym("let"),
                                [[sym("rc"), sym("i64"), [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]]]],
                                [sym("set!"), sym("rc"), sym("rc")]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("rk"), sym("ptr"), [sym("alloca"), 176]]],
                            [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")],
                            [sym("call-void"), "rt_w1d_aes_enc_sw", sym("rk"), 10, sym("bp"), sym("op")]
                        ]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes_gcm_seal_k",
            [
                [sym("key"), sym("val")],
                [sym("nonce"), sym("val")],
                [sym("aad"), sym("val")],
                [sym("pt"), sym("val")],
                [sym("klen"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]],
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pt")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wk"), 7], 2],
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("wn"), 7], 2],
                            [sym("or"), [sym("!="), [sym("and"), sym("wa"), 7], 2], [sym("!="), [sym("and"), sym("wp"), 7], 2]]
                        ]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2]], 8], sym("klen")],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_key"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2]], 8], 12],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_nonce"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("alen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2]], 8]],
                        [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 2]], 8]]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("plen"), 68719476704],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("+"), sym("alen"), sym("plen")], 4]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("plen"), 16]]],
                            [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                            [sym("ctx"), sym("ptr"), [sym("alloca"), 72]]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("ctx"),
                            0,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("ctx"),
                            8,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2], 16]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("ctx"),
                            16,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2], 16]
                        ],
                        [sym("store"), sym("i64"), sym("ctx"), 24, sym("alen")],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("ctx"),
                            32,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("pt")], 2], 16]
                        ],
                        [sym("store"), sym("i64"), sym("ctx"), 40, sym("plen")],
                        [sym("store"), sym("i64"), sym("ctx"), 48, sym("op")],
                        [sym("store"), sym("i64"), sym("ctx"), 56, [sym("+"), sym("op"), sym("plen")]],
                        [sym("store"), sym("i64"), sym("ctx"), 64, 0],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [
                                    sym("call"),
                                    "rt_w1d_aes_gcm_dispatch",
                                    sym("ctx"),
                                    [sym("if"), [sym("=="), sym("klen"), 32], 14, 10]
                                ],
                                1
                            ],
                            [sym("ret"), sym("out")],
                            [sym("ret"), [None]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes_gcm_open_k",
            [
                [sym("key"), sym("val")],
                [sym("nonce"), sym("val")],
                [sym("aad"), sym("val")],
                [sym("ct"), sym("val")],
                [sym("klen"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]],
                    [sym("wc"), sym("i64"), [sym("val->i64"), sym("ct")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wk"), 7], 2],
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("wn"), 7], 2],
                            [sym("or"), [sym("!="), [sym("and"), sym("wa"), 7], 2], [sym("!="), [sym("and"), sym("wc"), 7], 2]]
                        ]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2]], 8], sym("klen")],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_key"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2]], 8], 12],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_nonce"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("alen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2]], 8]],
                        [
                            sym("clen0"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wc"), 2]], 8]
                        ]
                    ],
                    [sym("if"), [sym("<"), sym("clen0"), 16], [sym("ret"), [None]]],
                    [sym("if"), [sym(">"), sym("clen0"), 68719476720], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [[sym("clen"), sym("i64"), [sym("-"), sym("clen0"), 16]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [
                                sym("call-void"),
                                "rt_w1d_sb_charge",
                                [sym("+"), 1, [sym("shr"), [sym("+"), sym("alen"), sym("clen")], 4]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("clen")]],
                                [sym("cp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ct")], 2], 16]],
                                [sym("ctx"), sym("ptr"), [sym("alloca"), 72]]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("ctx"),
                                0,
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("ctx"),
                                8,
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2], 16]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("ctx"),
                                16,
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2], 16]
                            ],
                            [sym("store"), sym("i64"), sym("ctx"), 24, sym("alen")],
                            [sym("store"), sym("i64"), sym("ctx"), 32, sym("cp")],
                            [sym("store"), sym("i64"), sym("ctx"), 40, sym("clen")],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("ctx"),
                                48,
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]
                            ],
                            [sym("store"), sym("i64"), sym("ctx"), 56, [sym("+"), sym("cp"), sym("clen")]],
                            [sym("store"), sym("i64"), sym("ctx"), 64, 1],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [
                                        sym("call"),
                                        "rt_w1d_aes_gcm_dispatch",
                                        sym("ctx"),
                                        [sym("if"), [sym("=="), sym("klen"), 32], 14, 10]
                                    ],
                                    1
                                ],
                                [sym("ret"), sym("out")],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_aes128_gcm_seal",
            [
                [sym("key"), sym("val")],
                [sym("nonce"), sym("val")],
                [sym("aad"), sym("val")],
                [sym("pt"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w1d_aes_gcm_seal_k", sym("key"), sym("nonce"), sym("aad"), sym("pt"), 16]
        ],
        [
            sym("routine"),
            "rt_b_bytes_aes128_gcm_open",
            [
                [sym("key"), sym("val")],
                [sym("nonce"), sym("val")],
                [sym("aad"), sym("val")],
                [sym("ct"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w1d_aes_gcm_open_k", sym("key"), sym("nonce"), sym("aad"), sym("ct"), 16]
        ],
        [
            sym("routine"),
            "rt_b_bytes_aes256_gcm_seal",
            [
                [sym("key"), sym("val")],
                [sym("nonce"), sym("val")],
                [sym("aad"), sym("val")],
                [sym("pt"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w1d_aes_gcm_seal_k", sym("key"), sym("nonce"), sym("aad"), sym("pt"), 32]
        ],
        [
            sym("routine"),
            "rt_b_bytes_aes256_gcm_open",
            [
                [sym("key"), sym("val")],
                [sym("nonce"), sym("val")],
                [sym("aad"), sym("val")],
                [sym("ct"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w1d_aes_gcm_open_k", sym("key"), sym("nonce"), sym("aad"), sym("ct"), 32]
        ]
    ]

# ChaCha20-Poly1305 XOR dispatcher and seal/open builtin entrypoints.
# local
def xa_air_rt_w1d_aead_cc_builtins():
    return [
        [
            sym("routine"),
            "rt_w1d_chacha20_xor_dispatch",
            [
                [sym("kp"), sym("i64")],
                [sym("np"), sym("i64")],
                [sym("inp"), sym("i64")],
                [sym("ilen"), sym("i64")],
                [sym("outp"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("done"), sym("i64"), 0], [sym("ctr"), sym("i64"), 1]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym(">="), sym("ilen"), 256],
                        [sym("!="), [sym("and"), [sym("call"), "rt_w1d_aead_hw_flags"], 4], 0]
                    ],
                    [
                        sym("let"),
                        [[sym("ctx"), sym("ptr"), [sym("alloca"), 48]]],
                        [sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                        [sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
                        [sym("store"), sym("i64"), sym("ctx"), 16, 1],
                        [sym("store"), sym("i64"), sym("ctx"), 24, sym("inp")],
                        [sym("store"), sym("i64"), sym("ctx"), 32, sym("ilen")],
                        [sym("store"), sym("i64"), sym("ctx"), 40, sym("outp")],
                        [sym("set!"), sym("done"), [sym("call"), "rt_aead_chacha20_avx2", [sym("ptr->i64"), sym("ctx")]]],
                        [sym("set!"), sym("ctr"), [sym("+"), 1, [sym("shr"), sym("done"), 6]]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("done"), sym("ilen")],
                    [
                        sym("call-void"),
                        "rt_w1d_chacha20_xor_sw",
                        sym("kp"),
                        sym("np"),
                        sym("ctr"),
                        [sym("+"), sym("inp"), sym("done")],
                        [sym("-"), sym("ilen"), sym("done")],
                        [sym("+"), sym("outp"), sym("done")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_chacha20_poly1305_seal",
            [
                [sym("key"), sym("val")],
                [sym("nonce"), sym("val")],
                [sym("aad"), sym("val")],
                [sym("pt"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]],
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pt")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wk"), 7], 2],
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("wn"), 7], 2],
                            [sym("or"), [sym("!="), [sym("and"), sym("wa"), 7], 2], [sym("!="), [sym("and"), sym("wp"), 7], 2]]
                        ]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2]], 8], 32],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_key"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2]], 8], 12],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_nonce"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("alen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2]], 8]],
                        [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 2]], 8]]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("plen"), 274877906880],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("+"), sym("alen"), sym("plen")], 5]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("plen"), 16]]],
                            [sym("kp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16]],
                            [sym("np"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2], 16]],
                            [sym("ap"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2], 16]],
                            [sym("pp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("pt")], 2], 16]],
                            [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                            [sym("otk"), sym("ptr"), [sym("alloca"), 64]]
                        ],
                        [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                        [
                            sym("if"),
                            [sym(">"), sym("plen"), 0],
                            [
                                sym("call-void"),
                                "rt_w1d_chacha20_xor_dispatch",
                                sym("kp"),
                                sym("np"),
                                sym("pp"),
                                sym("plen"),
                                sym("op")
                            ]
                        ],
                        [
                            sym("call-void"),
                            "rt_w1d_poly1305_aead",
                            sym("otk"),
                            sym("ap"),
                            sym("alen"),
                            sym("op"),
                            sym("plen"),
                            [sym("+"), sym("op"), sym("plen")]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_chacha20_poly1305_open",
            [
                [sym("key"), sym("val")],
                [sym("nonce"), sym("val")],
                [sym("aad"), sym("val")],
                [sym("ct"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]],
                    [sym("wc"), sym("i64"), [sym("val->i64"), sym("ct")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wk"), 7], 2],
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("wn"), 7], 2],
                            [sym("or"), [sym("!="), [sym("and"), sym("wa"), 7], 2], [sym("!="), [sym("and"), sym("wc"), 7], 2]]
                        ]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2]], 8], 32],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_key"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2]], 8], 12],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_nonce"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("alen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2]], 8]],
                        [
                            sym("clen0"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wc"), 2]], 8]
                        ]
                    ],
                    [sym("if"), [sym("<"), sym("clen0"), 16], [sym("ret"), [None]]],
                    [sym("if"), [sym(">"), sym("clen0"), 274877906896], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [[sym("clen"), sym("i64"), [sym("-"), sym("clen0"), 16]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [
                                sym("call-void"),
                                "rt_w1d_sb_charge",
                                [sym("+"), 1, [sym("shr"), [sym("+"), sym("alen"), sym("clen")], 5]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("clen")]],
                                [sym("kp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16]],
                                [sym("np"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2], 16]],
                                [sym("ap"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2], 16]],
                                [sym("cp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ct")], 2], 16]],
                                [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                                [sym("otk"), sym("ptr"), [sym("alloca"), 64]],
                                [sym("tag"), sym("ptr"), [sym("alloca"), 16]]
                            ],
                            [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                            [
                                sym("call-void"),
                                "rt_w1d_poly1305_aead",
                                sym("otk"),
                                sym("ap"),
                                sym("alen"),
                                sym("cp"),
                                sym("clen"),
                                [sym("ptr->i64"), sym("tag")]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("!="),
                                    [
                                        sym("call"),
                                        "rt_w1d_aead_tag_eq",
                                        [sym("ptr->i64"), sym("tag")],
                                        [sym("+"), sym("cp"), sym("clen")]
                                    ],
                                    1
                                ],
                                [sym("ret"), [None]]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("clen"), 0],
                                [
                                    sym("call-void"),
                                    "rt_w1d_chacha20_xor_dispatch",
                                    sym("kp"),
                                    sym("np"),
                                    sym("cp"),
                                    sym("clen"),
                                    sym("op")
                                ]
                            ],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Portable stubs for the 5 x86-64 HW leaf labels on targets without hand-written leaves (Apple, WASM, Windows).
def xa_air_rt_w1d_aead_nonx64_stubs():
    return [
        [
            sym("routine"),
            "rt_aead_hw_probe",
            [[sym("dummy"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 1]
        ],
        [
            sym("routine"),
            "rt_aead_aes128_ecb_hw",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_aead_aes128_gcm_hw",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_aead_aes256_gcm_hw",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_aead_chacha20_avx2",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ]
    ]

# Linux AArch64 HW leaf stubs: the `a64-aead-hw` attribute makes the AArch64 backend replace each body with the
# hand-written AESE/AESMC + PMULL/PMULL2 leaf from `xa_comp_aead_a64.aln` (tree-shaken with the AEAD builtins).
def xa_air_rt_w1d_aead_a64_stubs():
    return [
        [
            sym("routine"),
            "rt_aead_hw_probe",
            [[sym("dummy"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
            [sym("ret"), 1]
        ],
        [
            sym("routine"),
            "rt_aead_aes128_ecb_hw",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_aead_aes128_gcm_hw",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_aead_aes256_gcm_hw",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_aead_chacha20_avx2",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ]
    ]

# Complete AEAD routine list merged into `xa-air-rt-w1d-routines`.
def xa_air_rt_w1d_aead_routines():
    return xa_append_fast(
        xa_air_rt_w1d_aead_aes_sw(),
        xa_append_fast(
            xa_air_rt_w1d_aead_gcm_sw(),
            xa_append_fast(
                xa_air_rt_w1d_aead_chacha_sw(),
                xa_append_fast(
                    xa_air_rt_w1d_aead_poly1305(),
                    xa_append_fast(xa_air_rt_w1d_aead_aes_builtins(), xa_air_rt_w1d_aead_cc_builtins())
                )
            )
        )
    )

