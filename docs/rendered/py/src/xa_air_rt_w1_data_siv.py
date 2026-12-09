# [Alien pure view (python) | 9 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Static data for AES-256-GCM-SIV and the lazily mapped non-moving SecretSlot table.
def xa_air_rt_w1d_siv_data():
    return [
        [
            sym("data"),
            "rt_d_sslot_hdr",
            "raw",
            [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        ],
        [
            sym("data"),
            "rt_d_sslot_bad",
            "string",
            "secret-slot: invalid handle, length, algorithm, or table full\n"
        ]
    ]

# local
def xa_air_rt_w1d_siv_core():
    return [
        [
            sym("routine"),
            "rt_w1d_siv_rev16",
            [[sym("src"), sym("i64")], [sym("dst"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]], [sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 16],
                    [
                        sym("store"),
                        sym("i8"),
                        sym("dst"),
                        sym("i"),
                        [sym("load"), sym("i8"), sym("sp"), [sym("-"), 15, sym("i")]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_siv_mulx_ghash",
            [[sym("h"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("lsb"),
                        sym("i64"),
                        [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("h"), 15]], 1]
                    ],
                    [sym("mask"), sym("i64"), [sym("-"), 0, sym("lsb")]],
                    [sym("i"), sym("i64"), 15]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("i"), 0],
                    [
                        sym("let"),
                        [
                            [sym("cur"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("h"), sym("i")]]],
                            [
                                sym("prev"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("h"), [sym("-"), sym("i"), 1]]]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("h"),
                            sym("i"),
                            [
                                sym("trunc"),
                                sym("i8"),
                                [sym("or"), [sym("shr"), sym("cur"), 1], [sym("shl"), [sym("and"), sym("prev"), 1], 7]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("b0"),
                            sym("i64"),
                            [sym("shr"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("h"), 0]], 1]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i8"),
                        sym("h"),
                        0,
                        [sym("trunc"), sym("i8"), [sym("xor"), sym("b0"), [sym("and"), 225, sym("mask")]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_siv_pv_buf",
            [[sym("acc"), sym("ptr")], [sym("h"), sym("ptr")], [sym("p"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("blk"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("rev"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("off"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("off"), 16], sym("n")],
                    [sym("call-void"), "rt_w1d_siv_rev16", [sym("+"), sym("p"), sym("off")], sym("rev")],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("acc"),
                        0,
                        [
                            sym("xor"),
                            [sym("load"), sym("i64"), sym("acc"), 0],
                            [sym("bswap64"), [sym("load"), sym("i64"), sym("rev"), 0]]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("acc"),
                        8,
                        [
                            sym("xor"),
                            [sym("load"), sym("i64"), sym("acc"), 8],
                            [sym("bswap64"), [sym("load"), sym("i64"), sym("rev"), 8]]
                        ]
                    ],
                    [sym("call-void"), "rt_w1d_ghash_mul_sw", sym("acc"), sym("h")],
                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 16]]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("off"), sym("n")],
                    [
                        sym("let"),
                        [[sym("rem"), sym("i64"), [sym("-"), sym("n"), sym("off")]]],
                        [sym("store"), sym("i64"), sym("blk"), 0, 0],
                        [sym("store"), sym("i64"), sym("blk"), 8, 0],
                        [sym("memcpy"), sym("blk"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("off")]], sym("rem")],
                        [sym("call-void"), "rt_w1d_siv_rev16", [sym("ptr->i64"), sym("blk")], sym("rev")],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("acc"),
                            0,
                            [
                                sym("xor"),
                                [sym("load"), sym("i64"), sym("acc"), 0],
                                [sym("bswap64"), [sym("load"), sym("i64"), sym("rev"), 0]]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("acc"),
                            8,
                            [
                                sym("xor"),
                                [sym("load"), sym("i64"), sym("acc"), 8],
                                [sym("bswap64"), [sym("load"), sym("i64"), sym("rev"), 8]]
                            ]
                        ],
                        [sym("call-void"), "rt_w1d_ghash_mul_sw", sym("acc"), sym("h")]
                    ]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("blk"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rev"), 16]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_siv_ctr_sw",
            [
                [sym("rk"), sym("ptr")],
                [sym("ctr"), sym("ptr")],
                [sym("ip"), sym("i64")],
                [sym("ilen"), sym("i64")],
                [sym("op"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ks"), sym("ptr"), [sym("alloca"), 16]], [sym("off"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("off"), sym("ilen")],
                    [
                        sym("call-void"),
                        "rt_w1d_aes_enc_sw",
                        sym("rk"),
                        14,
                        [sym("ptr->i64"), sym("ctr")],
                        [sym("ptr->i64"), sym("ks")]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("c32"),
                                sym("i64"),
                                [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("ctr"), 0]], 1]
                            ]
                        ],
                        [sym("store"), sym("i32"), sym("ctr"), 0, [sym("trunc"), sym("i32"), sym("c32")]]
                    ],
                    [
                        sym("let"),
                        [[sym("rem"), sym("i64"), [sym("-"), sym("ilen"), sym("off")]], [sym("k"), sym("i64"), 0]],
                        [sym("if"), [sym(">"), sym("rem"), 16], [sym("set!"), sym("rem"), 16]],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("rem")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("b"),
                                        sym("i64"),
                                        [
                                            sym("xor"),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [
                                                    sym("load"),
                                                    sym("i8"),
                                                    [sym("i64->ptr"), [sym("+"), sym("ip"), [sym("+"), sym("off"), sym("k")]]],
                                                    0
                                                ]
                                            ],
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ks"), sym("k")]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), [sym("+"), sym("op"), [sym("+"), sym("off"), sym("k")]]],
                                    0,
                                    [sym("trunc"), sym("i8"), sym("b")]
                                ]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ]
                    ],
                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 16]]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ks"), 16]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_siv_tag_sw",
            [
                [sym("h"), sym("ptr")],
                [sym("rk"), sym("ptr")],
                [sym("np"), sym("i64")],
                [sym("ap"), sym("i64")],
                [sym("alen"), sym("i64")],
                [sym("pp"), sym("i64")],
                [sym("plen"), sym("i64")],
                [sym("out_tag"), sym("ptr")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("acc"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("accb"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("lblk"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("s"), sym("ptr"), [sym("alloca"), 16]]
                ],
                [sym("store"), sym("i64"), sym("acc"), 0, 0],
                [sym("store"), sym("i64"), sym("acc"), 8, 0],
                [sym("call-void"), "rt_w1d_siv_pv_buf", sym("acc"), sym("h"), sym("ap"), sym("alen")],
                [sym("call-void"), "rt_w1d_siv_pv_buf", sym("acc"), sym("h"), sym("pp"), sym("plen")],
                [sym("store"), sym("i64"), sym("lblk"), 0, [sym("shl"), sym("alen"), 3]],
                [sym("store"), sym("i64"), sym("lblk"), 8, [sym("shl"), sym("plen"), 3]],
                [sym("call-void"), "rt_w1d_siv_pv_buf", sym("acc"), sym("h"), [sym("ptr->i64"), sym("lblk")], 16],
                [
                    sym("store"),
                    sym("i64"),
                    sym("accb"),
                    0,
                    [sym("bswap64"), [sym("load"), sym("i64"), sym("acc"), 0]]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("accb"),
                    8,
                    [sym("bswap64"), [sym("load"), sym("i64"), sym("acc"), 8]]
                ],
                [sym("call-void"), "rt_w1d_siv_rev16", [sym("ptr->i64"), sym("accb")], sym("s")],
                [
                    sym("store"),
                    sym("i64"),
                    sym("s"),
                    0,
                    [
                        sym("xor"),
                        [sym("load"), sym("i64"), sym("s"), 0],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("np")], 0]
                    ]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("s"),
                    8,
                    [
                        sym("trunc"),
                        sym("i32"),
                        [
                            sym("xor"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("s"), 8]],
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("np")], 8]]
                        ]
                    ]
                ],
                [
                    sym("store"),
                    sym("i8"),
                    sym("s"),
                    15,
                    [
                        sym("trunc"),
                        sym("i8"),
                        [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("s"), 15]], 127]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_w1d_aes_enc_sw",
                    sym("rk"),
                    14,
                    [sym("ptr->i64"), sym("s")],
                    [sym("ptr->i64"), sym("out_tag")]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("acc"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("accb"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("lblk"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("s"), 16]
            ]
        ]
    ]

# local
def xa_air_rt_w1d_siv_drivers():
    return [
        [
            sym("routine"),
            "rt_w1d_aes256_gcm_siv_sw",
            [[sym("ctx"), sym("ptr")]],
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
                    [sym("ip"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 32]],
                    [sym("ilen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40]],
                    [sym("op"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 48]],
                    [sym("tagp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 56]],
                    [sym("isdec"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 64]],
                    [sym("rk"), sym("ptr"), [sym("alloca"), 240]],
                    [sym("blk"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("tmp"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("akey"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("ekey"), sym("ptr"), [sym("alloca"), 32]],
                    [sym("h"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("ctr"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("etag"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("bi"), sym("i64"), 0],
                    [sym("ok"), sym("i64"), 1]
                ],
                [sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), sym("rk")],
                [sym("memcpy"), [sym("ptr+"), sym("blk"), 4], [sym("i64->ptr"), sym("np")], 12],
                [
                    sym("while"),
                    [sym("<"), sym("bi"), 6],
                    [sym("store"), sym("i32"), sym("blk"), 0, [sym("trunc"), sym("i32"), sym("bi")]],
                    [
                        sym("call-void"),
                        "rt_w1d_aes_enc_sw",
                        sym("rk"),
                        14,
                        [sym("ptr->i64"), sym("blk")],
                        [sym("ptr->i64"), sym("tmp")]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("bi"), 2],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("akey"),
                            [sym("shl"), sym("bi"), 3],
                            [sym("load"), sym("i64"), sym("tmp"), 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("ekey"),
                            [sym("shl"), [sym("-"), sym("bi"), 2], 3],
                            [sym("load"), sym("i64"), sym("tmp"), 0]
                        ]
                    ],
                    [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1]]
                ],
                [sym("call-void"), "rt_w1d_aes256_expand_sw", [sym("ptr->i64"), sym("ekey")], sym("rk")],
                [sym("call-void"), "rt_w1d_siv_rev16", [sym("ptr->i64"), sym("akey")], sym("h")],
                [sym("call-void"), "rt_w1d_siv_mulx_ghash", sym("h")],
                [sym("store"), sym("i64"), sym("h"), 0, [sym("bswap64"), [sym("load"), sym("i64"), sym("h"), 0]]],
                [sym("store"), sym("i64"), sym("h"), 8, [sym("bswap64"), [sym("load"), sym("i64"), sym("h"), 8]]],
                [
                    sym("if"),
                    [sym("=="), sym("isdec"), 0],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_w1d_siv_tag_sw",
                            sym("h"),
                            sym("rk"),
                            sym("np"),
                            sym("ap"),
                            sym("alen"),
                            sym("ip"),
                            sym("ilen"),
                            sym("etag")
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("tagp")], sym("etag"), 16],
                        [sym("memcpy"), sym("ctr"), sym("etag"), 16],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("ctr"),
                            15,
                            [
                                sym("trunc"),
                                sym("i8"),
                                [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ctr"), 15]], 128]
                            ]
                        ],
                        [sym("call-void"), "rt_w1d_siv_ctr_sw", sym("rk"), sym("ctr"), sym("ip"), sym("ilen"), sym("op")]
                    ],
                    [
                        sym("progn"),
                        [sym("memcpy"), sym("ctr"), [sym("i64->ptr"), sym("tagp")], 16],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("ctr"),
                            15,
                            [
                                sym("trunc"),
                                sym("i8"),
                                [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ctr"), 15]], 128]
                            ]
                        ],
                        [sym("call-void"), "rt_w1d_siv_ctr_sw", sym("rk"), sym("ctr"), sym("ip"), sym("ilen"), sym("op")],
                        [
                            sym("call-void"),
                            "rt_w1d_siv_tag_sw",
                            sym("h"),
                            sym("rk"),
                            sym("np"),
                            sym("ap"),
                            sym("alen"),
                            sym("op"),
                            sym("ilen"),
                            sym("etag")
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_w1d_aead_tag_eq", [sym("ptr->i64"), sym("etag")], sym("tagp")], 1],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym(">"), sym("ilen"), 0],
                                    [sym("memset"), [sym("i64->ptr"), sym("op")], [sym("trunc"), sym("i8"), 0], sym("ilen")]
                                ],
                                [sym("set!"), sym("ok"), 0]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 240],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("blk"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("akey"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ekey"), 32],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("h"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ctr"), 16],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("etag"), 16],
                [sym("ret"), sym("ok")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_aes256_gcm_siv_run",
            [
                [sym("kp"), sym("i64")],
                [sym("np"), sym("i64")],
                [sym("ap"), sym("i64")],
                [sym("alen"), sym("i64")],
                [sym("ip"), sym("i64")],
                [sym("ilen"), sym("i64")],
                [sym("op"), sym("i64")],
                [sym("tagp"), sym("i64")],
                [sym("isdec"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("flags"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]],
                    [sym("ctx"), sym("ptr"), [sym("alloca"), 80]]
                ],
                [sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                [sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
                [sym("store"), sym("i64"), sym("ctx"), 16, sym("ap")],
                [sym("store"), sym("i64"), sym("ctx"), 24, sym("alen")],
                [sym("store"), sym("i64"), sym("ctx"), 32, sym("ip")],
                [sym("store"), sym("i64"), sym("ctx"), 40, sym("ilen")],
                [sym("store"), sym("i64"), sym("ctx"), 48, sym("op")],
                [sym("store"), sym("i64"), sym("ctx"), 56, sym("tagp")],
                [sym("store"), sym("i64"), sym("ctx"), 64, sym("isdec")],
                [sym("store"), sym("i64"), sym("ctx"), 72, sym("flags")],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("flags"), 2], 0],
                    [
                        sym("let"),
                        [[sym("r"), sym("i64"), [sym("call"), "rt_aead_aes256_gcm_siv_hw", [sym("ptr->i64"), sym("ctx")]]]],
                        [sym("if"), [sym(">="), sym("r"), 0], [sym("ret"), sym("r")]]
                    ]
                ],
                [sym("ret"), [sym("call"), "rt_w1d_aes256_gcm_siv_sw", sym("ctx")]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_aes256_gcm_siv_seal",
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
                        [sym("or"), [sym(">"), sym("plen"), 68719476736], [sym(">"), sym("alen"), 68719476736]],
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
                            [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]]
                        ],
                        [
                            sym("call"),
                            "rt_w1d_aes256_gcm_siv_run",
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16],
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2], 16],
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2], 16],
                            sym("alen"),
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("pt")], 2], 16],
                            sym("plen"),
                            sym("op"),
                            [sym("+"), sym("op"), sym("plen")],
                            0
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_aes256_gcm_siv_open",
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
                    [
                        sym("let"),
                        [[sym("clen"), sym("i64"), [sym("-"), sym("clen0"), 16]]],
                        [
                            sym("if"),
                            [sym("or"), [sym(">"), sym("clen"), 68719476736], [sym(">"), sym("alen"), 68719476736]],
                            [sym("ret"), [None]]
                        ],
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
                                [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                                [
                                    sym("ok"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_w1d_aes256_gcm_siv_run",
                                        [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16],
                                        [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2], 16],
                                        [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2], 16],
                                        sym("alen"),
                                        sym("cp"),
                                        sym("clen"),
                                        sym("op"),
                                        [sym("+"), sym("cp"), sym("clen")],
                                        1
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("ok"), 1], [sym("ret"), sym("out")], [sym("ret"), [None]]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# local
def xa_air_rt_w1d_sslot_core():
    return [
        [
            sym("routine"),
            "rt_w1d_sslot_hdr",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("noinline")],
            [sym("ret"), [sym("val->i64"), [sym("data"), "rt_d_sslot_hdr"]]]
        ],
        [
            sym("routine"),
            "rt_w1d_sslot_lock",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("wasm32"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]]],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let-mv"),
                                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                                [sym("if"), sym("ok"), [sym("break")]]
                            ],
                            [sym("spin-hint")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_sslot_unlock",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("wasm32"), [sym("ret")]],
                [
                    sym("portable"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]], 0, 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_sslot_table",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
                    [sym("tbl"), sym("i64"), [sym("load"), sym("i64"), sym("hdr"), 8]]
                ],
                [sym("if"), [sym("!="), sym("tbl"), 0], [sym("ret"), sym("tbl")]],
                [
                    sym("let"),
                    [[sym("m"), sym("i64"), [sym("call"), "rt_pal_mmap_anon", 524288]]],
                    [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], [sym("ret"), 0]],
                    [sym("call"), "rt_pal_madvise", sym("m"), 524288, 16],
                    [sym("call"), "rt_pal_madvise", sym("m"), 524288, 18],
                    [sym("store"), sym("i64"), sym("hdr"), 8, sym("m")],
                    [sym("store"), sym("i64"), sym("hdr"), 16, 1],
                    [sym("store"), sym("i64"), sym("hdr"), 24, 0],
                    [sym("ret"), sym("m")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_sslot_alloc_copy",
            [[sym("src"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w1d_sslot_lock"],
            [
                sym("let*"),
                [
                    [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
                    [sym("tbl"), sym("i64"), [sym("call"), "rt_w1d_sslot_table"]],
                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hdr"), 24]],
                    [sym("k"), sym("i64"), 0],
                    [sym("h"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("tbl"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), 4096],
                        [
                            sym("let*"),
                            [
                                [sym("idx"), sym("i64"), [sym("and"), [sym("+"), sym("cur"), sym("k")], 4095]],
                                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 7]]]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0], 0],
                                [
                                    sym("let"),
                                    [[sym("g"), sym("i64"), [sym("load"), sym("i64"), sym("hdr"), 16]]],
                                    [sym("store"), sym("i64"), sym("hdr"), 16, [sym("+"), sym("g"), 1]],
                                    [sym("store"), sym("i64"), sym("hdr"), 24, [sym("and"), [sym("+"), sym("idx"), 1], 4095]],
                                    [sym("store"), sym("i64"), sym("sp"), 0, sym("g")],
                                    [sym("store"), sym("i64"), sym("sp"), 8, sym("n")],
                                    [sym("memcpy"), [sym("ptr+"), sym("sp"), 16], [sym("i64->ptr"), sym("src")], sym("n")],
                                    [sym("set!"), sym("h"), [sym("or"), [sym("shl"), sym("g"), 12], sym("idx")]],
                                    [sym("set!"), sym("k"), 4096]
                                ],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w1d_sslot_unlock"],
                [sym("ret"), sym("h")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_sslot_read",
            [[sym("h"), sym("i64")], [sym("dst"), sym("ptr")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<="), sym("h"), 0], [sym("ret"), -1]],
            [
                sym("let"),
                [
                    [sym("idx"), sym("i64"), [sym("and"), sym("h"), 4095]],
                    [sym("gen"), sym("i64"), [sym("shr"), sym("h"), 12]],
                    [sym("n"), sym("i64"), -1]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym(">="), sym("idx"), 4096], [sym("<="), sym("gen"), 0]],
                    [sym("ret"), -1]
                ],
                [sym("call-void"), "rt_w1d_sslot_lock"],
                [
                    sym("let"),
                    [
                        [
                            sym("tbl"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]], 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("tbl"), 0],
                        [
                            sym("let"),
                            [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 7]]]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0], sym("gen")],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("n"), [sym("load"), sym("i64"), sym("sp"), 8]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("n"), 1], [sym("<="), sym("n"), 96]],
                                        [sym("memcpy"), sym("dst"), [sym("ptr+"), sym("sp"), 16], sym("n")],
                                        [sym("set!"), sym("n"), -1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w1d_sslot_unlock"],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_sslot_hmac_raw",
            [
                [sym("alg"), sym("i64")],
                [sym("kp"), sym("i64")],
                [sym("klen"), sym("i64")],
                [sym("mp"), sym("i64")],
                [sym("mlen"), sym("i64")],
                [sym("op"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("alg"), 1],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_hmac_sha256_raw", sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op")],
                    [sym("ret"), 32]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("olen"), sym("i64"), [sym("if"), [sym("=="), sym("alg"), 2], 48, 64]],
                    [sym("kblk"), sym("ptr"), [sym("alloca"), 128]],
                    [sym("ipad"), sym("ptr"), [sym("alloca"), 128]],
                    [sym("opad"), sym("ptr"), [sym("alloca"), 128]],
                    [sym("inner"), sym("ptr"), [sym("alloca"), 64]],
                    [sym("obuf"), sym("ptr"), [sym("alloca"), 192]],
                    [sym("i"), sym("i64"), 0]
                ],
                [sym("memset"), sym("kblk"), [sym("trunc"), sym("i8"), 0], 128],
                [
                    sym("if"),
                    [sym(">"), sym("klen"), 128],
                    [
                        sym("call-void"),
                        "rt_w1d_sha512_raw",
                        sym("kp"),
                        sym("klen"),
                        [sym("ptr->i64"), sym("kblk")],
                        sym("olen")
                    ],
                    [sym("memcpy"), sym("kblk"), [sym("i64->ptr"), sym("kp")], sym("klen")]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 128],
                    [
                        sym("let"),
                        [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("kblk"), sym("i")]]]],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("ipad"),
                            sym("i"),
                            [sym("trunc"), sym("i8"), [sym("xor"), sym("b"), 54]]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("opad"),
                            sym("i"),
                            [sym("trunc"), sym("i8"), [sym("xor"), sym("b"), 92]]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ilen"), sym("i64"), [sym("+"), 128, sym("mlen")]],
                        [
                            sym("ibuf"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("<="), sym("ilen"), 512],
                                [sym("ptr->i64"), [sym("alloca"), 512]],
                                [sym("call"), "rt_pal_mmap_anon", [sym("and"), [sym("+"), sym("ilen"), 4095], -4096]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("ibuf"), 0], [sym("u>"), sym("ibuf"), -4096]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kblk"), 128],
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ipad"), 128],
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("opad"), 128],
                            [sym("ret"), 0]
                        ]
                    ],
                    [sym("memcpy"), [sym("i64->ptr"), sym("ibuf")], sym("ipad"), 128],
                    [
                        sym("if"),
                        [sym(">"), sym("mlen"), 0],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("ibuf"), 128]],
                            [sym("i64->ptr"), sym("mp")],
                            sym("mlen")
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_sha512_raw",
                        sym("ibuf"),
                        sym("ilen"),
                        [sym("ptr->i64"), sym("inner")],
                        sym("olen")
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_aead_zero_buf",
                        [sym("i64->ptr"), sym("ibuf")],
                        [sym("and"), [sym("+"), sym("ilen"), 7], -8]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("ilen"), 512],
                        [sym("call"), "rt_pal_munmap", sym("ibuf"), [sym("and"), [sym("+"), sym("ilen"), 4095], -4096]]
                    ]
                ],
                [sym("memcpy"), sym("obuf"), sym("opad"), 128],
                [sym("memcpy"), [sym("ptr+"), sym("obuf"), 128], sym("inner"), sym("olen")],
                [
                    sym("call-void"),
                    "rt_w1d_sha512_raw",
                    [sym("ptr->i64"), sym("obuf")],
                    [sym("+"), 128, sym("olen")],
                    sym("op"),
                    sym("olen")
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kblk"), 128],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ipad"), 128],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("opad"), 128],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("inner"), 64],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("obuf"), 192],
                [sym("ret"), sym("olen")]
            ]
        ]
    ]

# local
def xa_air_rt_w1d_sslot_builtins():
    return [
        [
            sym("routine"),
            "rt_b_secret_slot_from_bytes",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("n"), 1], [sym(">"), sym("n"), 96]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("h"),
                                sym("i64"),
                                [sym("call"), "rt_w1d_sslot_alloc_copy", [sym("+"), [sym("-"), sym("ws"), 2], 16], sym("n")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("h"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("h"), 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_random",
            [[sym("nv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [
                sym("let"),
                [[sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wn"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("n"), 1], [sym(">"), sym("n"), 96]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("buf"), sym("ptr"), [sym("alloca"), 96]], [sym("off"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("off"), sym("n")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("got"),
                                        sym("i64"),
                                        [
                                            sym("sys"),
                                            sym("getrandom"),
                                            [sym("+"), [sym("ptr->i64"), sym("buf")], sym("off")],
                                            [sym("-"), sym("n"), sym("off")],
                                            0
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("got"), -4], [sym("continue")]],
                                [
                                    sym("if"),
                                    [sym("<="), sym("got"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("buf"), 96],
                                        [sym("call-void"), "rt_w1s_io_err"],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("got")]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("h"),
                                    sym("i64"),
                                    [sym("call"), "rt_w1d_sslot_alloc_copy", [sym("ptr->i64"), sym("buf")], sym("n")]
                                ]
                            ],
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("buf"), 96],
                            [
                                sym("if"),
                                [sym("=="), sym("h"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("h"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_len",
            [[sym("hv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wh"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tmp"), sym("ptr"), [sym("alloca"), 96]],
                        [sym("n"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", [sym("sar"), sym("wh"), 3], sym("tmp")]]
                    ],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 96],
                    [
                        sym("if"),
                        [sym("<"), sym("n"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_wipe",
            [[sym("hv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wh"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3]],
                        [sym("idx"), sym("i64"), [sym("and"), sym("h"), 4095]],
                        [sym("gen"), sym("i64"), [sym("shr"), sym("h"), 12]],
                        [sym("wiped"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym(">"), sym("h"), 0], [sym("<"), sym("idx"), 4096], [sym(">"), sym("gen"), 0]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1d_sslot_lock"],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("tbl"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]], 8]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("tbl"), 0],
                                    [
                                        sym("let"),
                                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 7]]]]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0], sym("gen")],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_w1d_aead_zero_buf", [sym("ptr+"), sym("sp"), 16], 96],
                                                [sym("store-rel"), sym("i64"), sym("sp"), 8, 0],
                                                [sym("store-rel"), sym("i64"), sym("sp"), 0, 0],
                                                [sym("fence")],
                                                [sym("set!"), sym("wiped"), 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_w1d_sslot_unlock"]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("wiped"), 1], [sym("ret"), [sym("true")]], [sym("ret"), [None]]]
                ]
            ]
        ]
    ]

# local
def xa_air_rt_w1d_sslot_aead():
    return [
        [
            sym("routine"),
            "rt_b_secret_slot_aead_seal",
            [
                [sym("algv"), sym("val")],
                [sym("hv"), sym("val")],
                [sym("nonce"), sym("val")],
                [sym("aad"), sym("val")],
                [sym("pt"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
                    [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]],
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pt")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wa0"), 7], 0], [sym("!="), [sym("and"), sym("wh"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wn"), 7], 2],
                        [sym("or"), [sym("!="), [sym("and"), sym("wa"), 7], 2], [sym("!="), [sym("and"), sym("wp"), 7], 2]]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3]],
                        [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("alg"), 1], [sym(">"), sym("alg"), 4]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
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
                            [sym("or"), [sym(">"), sym("plen"), 68719476704], [sym(">"), sym("alen"), 68719476736]],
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
                                [sym("wantk"), sym("i64"), [sym("if"), [sym("=="), sym("alg"), 1], 16, 32]],
                                [sym("kbuf"), sym("ptr"), [sym("alloca"), 96]],
                                [sym("klen"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", sym("h"), sym("kbuf")]],
                                [sym("kp"), sym("i64"), [sym("ptr->i64"), sym("kbuf")]],
                                [sym("np"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2], 16]],
                                [sym("ap"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2], 16]],
                                [sym("pp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("pt")], 2], 16]],
                                [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("klen"), sym("wantk")],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("alg"), 1], [sym("=="), sym("alg"), 2]],
                                [
                                    sym("let"),
                                    [[sym("ctx"), sym("ptr"), [sym("alloca"), 96]]],
                                    [sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                                    [sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
                                    [sym("store"), sym("i64"), sym("ctx"), 16, sym("ap")],
                                    [sym("store"), sym("i64"), sym("ctx"), 24, sym("alen")],
                                    [sym("store"), sym("i64"), sym("ctx"), 32, sym("pp")],
                                    [sym("store"), sym("i64"), sym("ctx"), 40, sym("plen")],
                                    [sym("store"), sym("i64"), sym("ctx"), 48, sym("op")],
                                    [sym("store"), sym("i64"), sym("ctx"), 56, [sym("+"), sym("op"), sym("plen")]],
                                    [sym("store"), sym("i64"), sym("ctx"), 64, 0],
                                    [sym("store"), sym("i64"), sym("ctx"), 80, 12],
                                    [
                                        sym("call"),
                                        "rt_w1d_aes_gcm_dispatch",
                                        sym("ctx"),
                                        [sym("if"), [sym("=="), sym("alg"), 1], 10, 14]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("alg"), 3],
                                    [
                                        sym("let"),
                                        [[sym("otk"), sym("ptr"), [sym("alloca"), 64]], [sym("done"), sym("i64"), 0]],
                                        [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), [sym("call"), "rt_w1d_aead_hw_flags"], 68], 0],
                                            [
                                                sym("let"),
                                                [[sym("ctx"), sym("ptr"), [sym("alloca"), 88]]],
                                                [sym("call-void"), "rt_w1d_cc_ctx_init", sym("ctx"), sym("kp"), sym("np"), sym("ap"), sym("alen")],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("=="),
                                                        [sym("call"), "rt_w1d_cc_aead_hw", sym("ctx"), sym("pp"), sym("plen"), sym("op"), 0, sym("otk")],
                                                        1
                                                    ],
                                                    [sym("set!"), sym("done"), 1]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("done"), 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym(">"), sym("plen"), 0],
                                                    [
                                                        sym("call-void"),
                                                        "rt_w1d_chacha20_xor_sw",
                                                        sym("kp"),
                                                        sym("np"),
                                                        1,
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
                                                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("call"),
                                        "rt_w1d_aes256_gcm_siv_run",
                                        sym("kp"),
                                        sym("np"),
                                        sym("ap"),
                                        sym("alen"),
                                        sym("pp"),
                                        sym("plen"),
                                        sym("op"),
                                        [sym("+"), sym("op"), sym("plen")],
                                        0
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_aead_open",
            [
                [sym("algv"), sym("val")],
                [sym("hv"), sym("val")],
                [sym("nonce"), sym("val")],
                [sym("aad"), sym("val")],
                [sym("ct"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
                    [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]],
                    [sym("wc"), sym("i64"), [sym("val->i64"), sym("ct")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wa0"), 7], 0], [sym("!="), [sym("and"), sym("wh"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wn"), 7], 2],
                        [sym("or"), [sym("!="), [sym("and"), sym("wa"), 7], 2], [sym("!="), [sym("and"), sym("wc"), 7], 2]]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3]],
                        [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("alg"), 1], [sym(">"), sym("alg"), 4]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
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
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("<"), sym("clen0"), 16],
                                [sym(">"), sym("alen"), 68719476736],
                                [sym(">"), [sym("-"), sym("clen0"), 16], 68719476704]
                            ],
                            [sym("ret"), [None]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [
                                sym("call-void"),
                                "rt_w1d_sb_charge",
                                [sym("+"), 1, [sym("shr"), [sym("+"), sym("alen"), [sym("-"), sym("clen0"), 16]], 4]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("clen"), sym("i64"), [sym("-"), sym("clen0"), 16]],
                                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("clen")]],
                                [sym("wantk"), sym("i64"), [sym("if"), [sym("=="), sym("alg"), 1], 16, 32]],
                                [sym("kbuf"), sym("ptr"), [sym("alloca"), 96]],
                                [sym("klen"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", sym("h"), sym("kbuf")]],
                                [sym("kp"), sym("i64"), [sym("ptr->i64"), sym("kbuf")]],
                                [sym("np"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2], 16]],
                                [sym("ap"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2], 16]],
                                [sym("cp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ct")], 2], 16]],
                                [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                                [sym("ok"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("klen"), sym("wantk")],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("alg"), 1], [sym("=="), sym("alg"), 2]],
                                [
                                    sym("let"),
                                    [[sym("ctx"), sym("ptr"), [sym("alloca"), 96]]],
                                    [sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                                    [sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
                                    [sym("store"), sym("i64"), sym("ctx"), 16, sym("ap")],
                                    [sym("store"), sym("i64"), sym("ctx"), 24, sym("alen")],
                                    [sym("store"), sym("i64"), sym("ctx"), 32, sym("cp")],
                                    [sym("store"), sym("i64"), sym("ctx"), 40, sym("clen")],
                                    [sym("store"), sym("i64"), sym("ctx"), 48, sym("op")],
                                    [sym("store"), sym("i64"), sym("ctx"), 56, [sym("+"), sym("cp"), sym("clen")]],
                                    [sym("store"), sym("i64"), sym("ctx"), 64, 1],
                                    [sym("store"), sym("i64"), sym("ctx"), 80, 12],
                                    [
                                        sym("set!"),
                                        sym("ok"),
                                        [
                                            sym("call"),
                                            "rt_w1d_aes_gcm_dispatch",
                                            sym("ctx"),
                                            [sym("if"), [sym("=="), sym("alg"), 1], 10, 14]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("alg"), 3],
                                    [
                                        sym("let"),
                                        [
                                            [sym("otk"), sym("ptr"), [sym("alloca"), 64]],
                                            [sym("tag"), sym("ptr"), [sym("alloca"), 16]],
                                            [sym("tried"), sym("i64"), 0]
                                        ],
                                        [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), [sym("call"), "rt_w1d_aead_hw_flags"], 68], 0],
                                            [
                                                sym("let"),
                                                [[sym("ctx"), sym("ptr"), [sym("alloca"), 88]]],
                                                [sym("call-void"), "rt_w1d_cc_ctx_init", sym("ctx"), sym("kp"), sym("np"), sym("ap"), sym("alen")],
                                                [
                                                    sym("set!"),
                                                    sym("ok"),
                                                    [sym("call"), "rt_w1d_cc_aead_hw", sym("ctx"), sym("cp"), sym("clen"), sym("op"), 1, sym("otk")]
                                                ],
                                                [sym("set!"), sym("tried"), 1]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("tried"), 0],
                                            [
                                                sym("progn"),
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
                                                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("=="),
                                                        [
                                                            sym("call"),
                                                            "rt_w1d_aead_tag_eq",
                                                            [sym("ptr->i64"), sym("tag")],
                                                            [sym("+"), sym("cp"), sym("clen")]
                                                        ],
                                                        1
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("if"),
                                                            [sym(">"), sym("clen"), 0],
                                                            [
                                                                sym("call-void"),
                                                                "rt_w1d_chacha20_xor_sw",
                                                                sym("kp"),
                                                                sym("np"),
                                                                1,
                                                                sym("cp"),
                                                                sym("clen"),
                                                                sym("op")
                                                            ]
                                                        ],
                                                        [sym("set!"), sym("ok"), 1]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tag"), 16]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("set!"),
                                        sym("ok"),
                                        [
                                            sym("call"),
                                            "rt_w1d_aes256_gcm_siv_run",
                                            sym("kp"),
                                            sym("np"),
                                            sym("ap"),
                                            sym("alen"),
                                            sym("cp"),
                                            sym("clen"),
                                            sym("op"),
                                            [sym("+"), sym("cp"), sym("clen")],
                                            1
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                            [sym("if"), [sym("=="), sym("ok"), 1], [sym("ret"), sym("out")], [sym("ret"), [None]]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# local
def xa_air_rt_w1d_sslot_kdf():
    return [
        [
            sym("routine"),
            "rt_b_secret_slot_hmac_into",
            [[sym("algv"), sym("val")], [sym("hv"), sym("val")], [sym("msg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
                    [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
                    [sym("wm"), sym("i64"), [sym("val->i64"), sym("msg")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wa0"), 7], 0], [sym("!="), [sym("and"), sym("wh"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wm"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3]],
                        [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wm"), 2]], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("alg"), 1], [sym(">"), sym("alg"), 3]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("mlen"), 6]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("kbuf"), sym("ptr"), [sym("alloca"), 96]],
                            [sym("obuf"), sym("ptr"), [sym("alloca"), 64]],
                            [
                                sym("klen"),
                                sym("i64"),
                                [sym("call"), "rt_w1d_sslot_read", [sym("sar"), sym("wh"), 3], sym("kbuf")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("klen"), 1],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("olen"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_w1d_sslot_hmac_raw",
                                        sym("alg"),
                                        [sym("ptr->i64"), sym("kbuf")],
                                        sym("klen"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), sym("msg")], 2], 16],
                                        sym("mlen"),
                                        [sym("ptr->i64"), sym("obuf")]
                                    ]
                                ],
                                [
                                    sym("nh"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym(">"), sym("olen"), 0],
                                        [sym("call"), "rt_w1d_sslot_alloc_copy", [sym("ptr->i64"), sym("obuf")], sym("olen")],
                                        0
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("obuf"), 64],
                            [
                                sym("if"),
                                [sym("=="), sym("nh"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("nh"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_hkdf_expand",
            [
                [sym("algv"), sym("val")],
                [sym("hv"), sym("val")],
                [sym("info"), sym("val")],
                [sym("olenv"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
                    [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("info")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("olenv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wa0"), 7], 0],
                        [sym("or"), [sym("!="), [sym("and"), sym("wh"), 7], 0], [sym("!="), [sym("and"), sym("wo"), 7], 0]]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3]],
                        [sym("olen"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("ilen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wi"), 2]], 8]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("alg"), 1],
                            [sym(">"), sym("alg"), 3],
                            [sym("<"), sym("olen"), 1],
                            [sym(">"), sym("olen"), 96],
                            [sym(">"), sym("ilen"), 400]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", 16]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("kbuf"), sym("ptr"), [sym("alloca"), 96]],
                            [
                                sym("klen"),
                                sym("i64"),
                                [sym("call"), "rt_w1d_sslot_read", [sym("sar"), sym("wh"), 3], sym("kbuf")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("klen"), 1],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("hlen"),
                                    sym("i64"),
                                    [sym("if"), [sym("=="), sym("alg"), 1], 32, [sym("if"), [sym("=="), sym("alg"), 2], 48, 64]]
                                ],
                                [sym("tprev"), sym("ptr"), [sym("alloca"), 64]],
                                [sym("mbuf"), sym("ptr"), [sym("alloca"), 512]],
                                [sym("okm"), sym("ptr"), [sym("alloca"), 128]],
                                [sym("pos"), sym("i64"), 0],
                                [sym("ctr"), sym("i64"), 1]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("pos"), sym("olen")],
                                [
                                    sym("let"),
                                    [[sym("ml"), sym("i64"), 0]],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("ctr"), 1],
                                        [
                                            sym("progn"),
                                            [sym("memcpy"), sym("mbuf"), sym("tprev"), sym("hlen")],
                                            [sym("set!"), sym("ml"), sym("hlen")]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("ilen"), 0],
                                        [
                                            sym("progn"),
                                            [
                                                sym("memcpy"),
                                                [sym("ptr+"), sym("mbuf"), sym("ml")],
                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("info")], 2], 16]],
                                                sym("ilen")
                                            ],
                                            [sym("set!"), sym("ml"), [sym("+"), sym("ml"), sym("ilen")]]
                                        ]
                                    ],
                                    [sym("store"), sym("i8"), sym("mbuf"), sym("ml"), [sym("trunc"), sym("i8"), sym("ctr")]],
                                    [sym("set!"), sym("ml"), [sym("+"), sym("ml"), 1]],
                                    [
                                        sym("call"),
                                        "rt_w1d_sslot_hmac_raw",
                                        sym("alg"),
                                        [sym("ptr->i64"), sym("kbuf")],
                                        sym("klen"),
                                        [sym("ptr->i64"), sym("mbuf")],
                                        sym("ml"),
                                        [sym("ptr->i64"), sym("tprev")]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("take"), sym("i64"), [sym("-"), sym("olen"), sym("pos")]]],
                                        [sym("if"), [sym(">"), sym("take"), sym("hlen")], [sym("set!"), sym("take"), sym("hlen")]],
                                        [sym("memcpy"), [sym("ptr+"), sym("okm"), sym("pos")], sym("tprev"), sym("take")],
                                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), sym("take")]]
                                    ],
                                    [sym("set!"), sym("ctr"), [sym("+"), sym("ctr"), 1]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("nh"),
                                        sym("i64"),
                                        [sym("call"), "rt_w1d_sslot_alloc_copy", [sym("ptr->i64"), sym("okm")], sym("olen")]
                                    ]
                                ],
                                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tprev"), 64],
                                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("mbuf"), 512],
                                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("okm"), 128],
                                [
                                    sym("if"),
                                    [sym("=="), sym("nh"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("nh"), 3]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_hkdf_iv12",
            [[sym("algv"), sym("val")], [sym("hv"), sym("val")], [sym("info"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
                    [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("info")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wa0"), 7], 0], [sym("!="), [sym("and"), sym("wh"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3]],
                        [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3]],
                        [sym("ilen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wi"), 2]], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("alg"), 1], [sym(">"), sym("alg"), 3], [sym(">"), sym("ilen"), 400]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", 8]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 12]],
                            [sym("kbuf"), sym("ptr"), [sym("alloca"), 96]],
                            [sym("mbuf"), sym("ptr"), [sym("alloca"), 448]],
                            [sym("obuf"), sym("ptr"), [sym("alloca"), 64]],
                            [sym("klen"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", sym("h"), sym("kbuf")]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("klen"), 1],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("ilen"), 0],
                            [
                                sym("memcpy"),
                                sym("mbuf"),
                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("info")], 2], 16]],
                                sym("ilen")
                            ]
                        ],
                        [sym("store"), sym("i8"), sym("mbuf"), sym("ilen"), [sym("trunc"), sym("i8"), 1]],
                        [
                            sym("call"),
                            "rt_w1d_sslot_hmac_raw",
                            sym("alg"),
                            [sym("ptr->i64"), sym("kbuf")],
                            sym("klen"),
                            [sym("ptr->i64"), sym("mbuf")],
                            [sym("+"), sym("ilen"), 1],
                            [sym("ptr->i64"), sym("obuf")]
                        ],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                            sym("obuf"),
                            12
                        ],
                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("mbuf"), 448],
                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("obuf"), 64],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_aes128_ecb",
            [[sym("hv"), sym("val")], [sym("blk"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("blk")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wh"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wb"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2]], 8], 16],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", 4]
                ],
                [
                    sym("let*"),
                    [
                        [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3]],
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 16]],
                        [sym("kbuf"), sym("ptr"), [sym("alloca"), 96]],
                        [sym("klen"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", sym("h"), sym("kbuf")]],
                        [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                        [sym("bp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("blk")], 2], 16]],
                        [sym("done"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("klen"), 16],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("call"), "rt_w1d_aead_hw_flags"], 2], 0],
                        [
                            sym("let"),
                            [[sym("ctx"), sym("ptr"), [sym("alloca"), 24]]],
                            [sym("store"), sym("i64"), sym("ctx"), 0, [sym("ptr->i64"), sym("kbuf")]],
                            [sym("store"), sym("i64"), sym("ctx"), 8, sym("bp")],
                            [sym("store"), sym("i64"), sym("ctx"), 16, sym("op")],
                            [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]], 1],
                                [sym("set!"), sym("done"), 1]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("done"), 0],
                        [
                            sym("let"),
                            [[sym("rk"), sym("ptr"), [sym("alloca"), 176]]],
                            [sym("call-void"), "rt_w1d_aes128_expand_sw", [sym("ptr->i64"), sym("kbuf")], sym("rk")],
                            [sym("call-void"), "rt_w1d_aes_enc_sw", sym("rk"), 10, sym("bp"), sym("op")],
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 176]
                        ]
                    ],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_ct_eq",
            [[sym("h1v"), sym("val")], [sym("h2v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("w1"), sym("i64"), [sym("val->i64"), sym("h1v")]],
                    [sym("w2"), sym("i64"), [sym("val->i64"), sym("h2v")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("w1"), 7], 0], [sym("!="), [sym("and"), sym("w2"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("b1"), sym("ptr"), [sym("alloca"), 96]],
                        [sym("b2"), sym("ptr"), [sym("alloca"), 96]],
                        [sym("n1"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", [sym("sar"), sym("w1"), 3], sym("b1")]],
                        [sym("n2"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", [sym("sar"), sym("w2"), 3], sym("b2")]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("n1"), 0], [sym("<"), sym("n2"), 0]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("b1"), 96],
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("b2"), 96],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("diff"), sym("i64"), [sym("xor"), sym("n1"), sym("n2")]], [sym("i"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym("=="), sym("n1"), sym("n2")],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("n1")],
                                [
                                    sym("set!"),
                                    sym("diff"),
                                    [
                                        sym("or"),
                                        sym("diff"),
                                        [
                                            sym("xor"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b1"), sym("i")]],
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b2"), sym("i")]]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("b1"), 96],
                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("b2"), 96],
                        [sym("if"), [sym("=="), sym("diff"), 0], [sym("ret"), [sym("true")]], [sym("ret"), [None]]]
                    ]
                ]
            ]
        ]
    ]

# Portable fallback stubs for the three x86-64 SIMD leaves (return -1 / 0 -> callers take AVX2/A64/SW paths).
def xa_air_rt_w1d_simd_x64_stubs():
    return [
        [
            sym("routine"),
            "rt_aead_chacha20_avx512",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -1]
        ],
        [
            sym("routine"),
            "rt_sha512_blocks_avx512",
            [[sym("st"), sym("i64")], [sym("blk"), sym("i64")], [sym("n"), sym("i64")], [sym("kp"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_aead_aes256_gcm_siv_hw",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -1]
        ]
    ]

# Complete routine list merged into `xa-air-rt-w1d-routines`.
def xa_air_rt_w1d_siv_routines():
    return xa_append_fast(
        xa_air_rt_w1d_siv_core(),
        xa_append_fast(
            xa_air_rt_w1d_siv_drivers(),
            xa_append_fast(
                xa_air_rt_w1d_sslot_core(),
                xa_append_fast(
                    xa_air_rt_w1d_sslot_builtins(),
                    xa_append_fast(xa_air_rt_w1d_sslot_aead(), xa_air_rt_w1d_sslot_kdf())
                )
            )
        )
    )

