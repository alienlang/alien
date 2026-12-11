# [Alien pure view (python) | 10 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Static error strings for invalid midstate/block arguments passed to HMAC-SHA256 and SHA-256 midstate builtins.
def xa_air_rt_w1d_hmac_data():
    return [
        [
            sym("data"),
            "rt_d_hmac_sha256_bad_st",
            "string",
            "bytes-hmac-sha256-mac: state must be 64 bytes\n"
        ],
        [
            sym("data"),
            "rt_d_sha256_mid_bad_blk",
            "string",
            "bytes-sha256-midstate: input length must be a positive multiple of 64\n"
        ],
        [
            sym("data"),
            "rt_d_sha256_mid_bad_arg",
            "string",
            "bytes-sha256-from-midstate: invalid state, prefix, or output length\n"
        ],
        [
            sym("data"),
            "rt_d_sha256_slice_bad_arg",
            "string",
            "bytes-sha256-slice: invalid offset, length, or total size\n"
        ]
    ]

# Precompute 64-byte opaque HMAC-SHA256 midstate `ipad_st[32] || opad_st[32]` into `out_obj + 16`, wiping scratch.
# local
def xa_air_rt_w1d_hmac_init_raw_routine():
    return [
        [
            sym("routine"),
            "rt_w1d_hmac_sha256_init_raw",
            [[sym("kp"), sym("i64")], [sym("klen"), sym("i64")], [sym("out_obj"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("scratch"), sym("ptr"), [sym("alloca"), 128]],
                    [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 64]],
                    [
                        sym("shani"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("klen"), 32],
                    [
                        sym("let*"),
                        [
                            [sym("kptr"), sym("ptr"), [sym("i64->ptr"), sym("kp")]],
                            [sym("k0"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 0]],
                            [sym("k1"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 8]],
                            [sym("k2"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 16]],
                            [sym("k3"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 24]],
                            [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]],
                            [
                                sym("ip16"),
                                [sym("vec"), sym("i8"), 16],
                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 0]
                            ],
                            [
                                sym("op16"),
                                [sym("vec"), sym("i8"), 16],
                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 16]
                            ]
                        ],
                        [sym("store"), sym("i64"), sym("scratch"), 0, [sym("xor"), sym("k0"), 3906369333256140342]],
                        [sym("store"), sym("i64"), sym("scratch"), 8, [sym("xor"), sym("k1"), 3906369333256140342]],
                        [sym("store"), sym("i64"), sym("scratch"), 16, [sym("xor"), sym("k2"), 3906369333256140342]],
                        [sym("store"), sym("i64"), sym("scratch"), 24, [sym("xor"), sym("k3"), 3906369333256140342]],
                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 32, sym("ip16")],
                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 48, sym("ip16")],
                        [sym("store"), sym("i64"), sym("scratch"), 64, [sym("xor"), sym("k0"), 6655295901103053916]],
                        [sym("store"), sym("i64"), sym("scratch"), 72, [sym("xor"), sym("k1"), 6655295901103053916]],
                        [sym("store"), sym("i64"), sym("scratch"), 80, [sym("xor"), sym("k2"), 6655295901103053916]],
                        [sym("store"), sym("i64"), sym("scratch"), 88, [sym("xor"), sym("k3"), 6655295901103053916]],
                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 96, sym("op16")],
                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 112, sym("op16")]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("klen"), 64],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_sha256_raw", sym("kp"), sym("klen"), [sym("ptr->i64"), sym("scratch")]],
                            [
                                sym("let*"),
                                [
                                    [sym("k0"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 0]],
                                    [sym("k1"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 8]],
                                    [sym("k2"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 16]],
                                    [sym("k3"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 24]],
                                    [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]],
                                    [
                                        sym("ip16"),
                                        [sym("vec"), sym("i8"), 16],
                                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 0]
                                    ],
                                    [
                                        sym("op16"),
                                        [sym("vec"), sym("i8"), 16],
                                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 16]
                                    ]
                                ],
                                [sym("store"), sym("i64"), sym("scratch"), 0, [sym("xor"), sym("k0"), 3906369333256140342]],
                                [sym("store"), sym("i64"), sym("scratch"), 8, [sym("xor"), sym("k1"), 3906369333256140342]],
                                [sym("store"), sym("i64"), sym("scratch"), 16, [sym("xor"), sym("k2"), 3906369333256140342]],
                                [sym("store"), sym("i64"), sym("scratch"), 24, [sym("xor"), sym("k3"), 3906369333256140342]],
                                [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 32, sym("ip16")],
                                [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 48, sym("ip16")],
                                [sym("store"), sym("i64"), sym("scratch"), 64, [sym("xor"), sym("k0"), 6655295901103053916]],
                                [sym("store"), sym("i64"), sym("scratch"), 72, [sym("xor"), sym("k1"), 6655295901103053916]],
                                [sym("store"), sym("i64"), sym("scratch"), 80, [sym("xor"), sym("k2"), 6655295901103053916]],
                                [sym("store"), sym("i64"), sym("scratch"), 88, [sym("xor"), sym("k3"), 6655295901103053916]],
                                [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 96, sym("op16")],
                                [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 112, sym("op16")]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("kptr"), sym("ptr"), [sym("i64->ptr"), sym("kp")]], [sym("i"), sym("i64"), 0]],
                            [sym("store"), sym("i64"), sym("scratch"), 0, 0],
                            [sym("store"), sym("i64"), sym("scratch"), 8, 0],
                            [sym("store"), sym("i64"), sym("scratch"), 16, 0],
                            [sym("store"), sym("i64"), sym("scratch"), 24, 0],
                            [sym("store"), sym("i64"), sym("scratch"), 32, 0],
                            [sym("store"), sym("i64"), sym("scratch"), 40, 0],
                            [sym("store"), sym("i64"), sym("scratch"), 48, 0],
                            [sym("store"), sym("i64"), sym("scratch"), 56, 0],
                            [
                                sym("while"),
                                [sym("<="), [sym("+"), sym("i"), 8], sym("klen")],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    sym("scratch"),
                                    sym("i"),
                                    [sym("load"), sym("i64"), sym("kptr"), sym("i")]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("klen")],
                                [sym("store"), sym("i8"), sym("scratch"), sym("i"), [sym("load"), sym("i8"), sym("kptr"), sym("i")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [
                                sym("let"),
                                [[sym("j"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("j"), 8],
                                    [
                                        sym("let"),
                                        [[sym("kw"), sym("i64"), [sym("loadx"), sym("i64"), sym("scratch"), sym("j"), 8, 0]]],
                                        [
                                            sym("storex"),
                                            sym("i64"),
                                            sym("scratch"),
                                            sym("j"),
                                            8,
                                            0,
                                            [sym("xor"), sym("kw"), 3906369333256140342]
                                        ],
                                        [
                                            sym("storex"),
                                            sym("i64"),
                                            sym("opad"),
                                            sym("j"),
                                            8,
                                            0,
                                            [sym("xor"), sym("kw"), 6655295901103053916]
                                        ]
                                    ],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
                        [
                            sym("h0a"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("h0p"), 0]
                        ],
                        [
                            sym("h0b"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("h0p"), 16]
                        ],
                        [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16]]]
                    ],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("op"), 0, sym("h0a")],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("op"), 16, sym("h0b")],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("op"), 32, sym("h0a")],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("op"), 48, sym("h0b")],
                    [
                        sym("if"),
                        [sym("!="), sym("shani"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_sha256_blocks_shani", sym("op"), [sym("ptr->i64"), sym("scratch")], 1],
                            [
                                sym("call-void"),
                                "rt_sha256_blocks_shani",
                                [sym("ptr+"), sym("op"), 32],
                                [sym("+"), [sym("ptr->i64"), sym("scratch")], 64],
                                1
                            ]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("op"), [sym("ptr->i64"), sym("scratch")], 1],
                            [
                                sym("call-void"),
                                "rt_w1d_sha256_blocks_scalar",
                                [sym("ptr+"), sym("op"), 32],
                                [sym("+"), [sym("ptr->i64"), sym("scratch")], 64],
                                1
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("base"), sym("i64"), [sym("ptr->i64"), sym("scratch")]], [sym("wi"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("wi"), 128],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("wi")]], 0, 0],
                        [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 8]]
                    ]
                ],
                [sym("fence")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2]]]
            ]
        ]
    ]

# Frameless tailcall entrypoint `bytes-hmac-sha256-init(key) -> str(64)` plus GC-safe slow/sandbox helper.
# local
def xa_air_rt_w1d_hmac_init_builtin():
    return [
        [
            sym("routine"),
            "rt_w1d_hmac_sha256_init_slow",
            [[sym("key"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("let*"),
                    [
                        [
                            sym("klen0"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("key")], 2]], 8]
                        ],
                        [sym("kcost"), sym("i64"), [sym("select"), [sym(">"), sym("klen0"), 64], sym("klen0"), 0]]
                    ],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 2, [sym("shr"), sym("kcost"), 6]]]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 64]],
                    [sym("ok"), sym("i64"), [sym("-"), [sym("val->i64"), sym("key")], 2]],
                    [sym("klen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok")], 8]],
                    [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                ],
                [sym("tailcall"), "rt_w1d_hmac_sha256_init_raw", [sym("+"), sym("ok"), 16], sym("klen"), sym("oo")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_hmac_sha256_init",
            [[sym("key"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("wk"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("let*"),
                    [
                        [sym("hp0"), sym("i64"), [sym("hp-get")]],
                        [sym("lim"), sym("i64"), [sym("hl-get")]],
                        [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 88]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                            [sym("u<"), sym("nxt"), sym("hp0")],
                            [sym("u>"), sym("nxt"), sym("lim")]
                        ],
                        [sym("tailcall"), "rt_w1d_hmac_sha256_init_slow", sym("key")]
                    ],
                    [sym("hp-set"), sym("nxt")],
                    [
                        sym("let*"),
                        [
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                            [sym("ok"), sym("i64"), [sym("-"), sym("wk"), 2]],
                            [sym("klen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok")], 8]]
                        ],
                        [sym("store"), sym("i64"), sym("op"), 0, 22544],
                        [sym("store"), sym("i64"), sym("op"), 8, 64],
                        [sym("store"), sym("i64"), sym("op"), 80, 0],
                        [sym("tailcall"), "rt_w1d_hmac_sha256_init_raw", [sym("+"), sym("ok"), 16], sym("klen"), sym("hp0")]
                    ]
                ]
            ]
        ]
    ]

# Compute 32-byte HMAC-SHA256 tag from precomputed 64-byte midstate `stp` into `out_obj + 16`, wiping scratch.
# local
def xa_air_rt_w1d_hmac_mac_raw_routine():
    return [
        [
            sym("routine"),
            "rt_w1d_hmac_sha256_mac_raw",
            [
                [sym("stp"), sym("i64")],
                [sym("mp"), sym("i64")],
                [sym("mlen"), sym("i64")],
                [sym("out_obj"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("scratch"), sym("ptr"), [sym("alloca"), 160]],
                    [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32]],
                    [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("stp")]],
                    [
                        sym("shani"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ],
                    [sym("pos"), sym("i64"), 0]
                ],
                [
                    sym("vstore"),
                    [sym("vec"), sym("i8"), 16],
                    sym("scratch"),
                    0,
                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sptr"), 0]
                ],
                [
                    sym("vstore"),
                    [sym("vec"), sym("i8"), 16],
                    sym("scratch"),
                    16,
                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sptr"), 16]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("mlen"), 64],
                    [
                        sym("let"),
                        [[sym("nblks"), sym("i64"), [sym("shr"), sym("mlen"), 6]]],
                        [
                            sym("if"),
                            [sym("!="), sym("shani"), 0],
                            [sym("call-void"), "rt_sha256_blocks_shani", sym("scratch"), sym("mp"), sym("nblks")],
                            [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("scratch"), sym("mp"), sym("nblks")]
                        ],
                        [sym("set!"), sym("pos"), [sym("shl"), sym("nblks"), 6]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("rem"), sym("i64"), [sym("-"), sym("mlen"), sym("pos")]],
                        [sym("mptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("mp"), sym("pos")]]]
                    ],
                    [
                        sym("if"),
                        [sym(">="), sym("rem"), 56],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("mblk"), 0, [sym("load"), sym("i64"), sym("mptr"), 0]],
                            [sym("store"), sym("i64"), sym("mblk"), 8, [sym("load"), sym("i64"), sym("mptr"), 8]],
                            [sym("store"), sym("i64"), sym("mblk"), 16, [sym("load"), sym("i64"), sym("mptr"), 16]],
                            [sym("store"), sym("i64"), sym("mblk"), 24, [sym("load"), sym("i64"), sym("mptr"), 24]],
                            [sym("store"), sym("i64"), sym("mblk"), 32, [sym("load"), sym("i64"), sym("mptr"), 32]],
                            [sym("store"), sym("i64"), sym("mblk"), 40, [sym("load"), sym("i64"), sym("mptr"), 40]],
                            [sym("store"), sym("i64"), sym("mblk"), 48, [sym("load"), sym("i64"), sym("mptr"), 48]],
                            [sym("store"), sym("i64"), sym("mblk"), 56, 0],
                            [
                                sym("let"),
                                [[sym("i"), sym("i64"), 56]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("rem")],
                                    [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ],
                            [sym("store"), sym("i8"), sym("mblk"), sym("rem"), [sym("trunc"), sym("i8"), 128]],
                            [sym("store"), sym("i64"), sym("mblk"), 64, 0],
                            [sym("store"), sym("i64"), sym("mblk"), 72, 0],
                            [sym("store"), sym("i64"), sym("mblk"), 80, 0],
                            [sym("store"), sym("i64"), sym("mblk"), 88, 0],
                            [sym("store"), sym("i64"), sym("mblk"), 96, 0],
                            [sym("store"), sym("i64"), sym("mblk"), 104, 0],
                            [sym("store"), sym("i64"), sym("mblk"), 112, 0],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("mblk"),
                                120,
                                [sym("bswap64"), [sym("shl"), [sym("+"), 64, sym("mlen")], 3]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("shani"), 0],
                                [
                                    sym("call-void"),
                                    "rt_sha256_blocks_shani",
                                    sym("scratch"),
                                    [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                    2
                                ],
                                [
                                    sym("call-void"),
                                    "rt_w1d_sha256_blocks_scalar",
                                    sym("scratch"),
                                    [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                    2
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<="), [sym("+"), sym("i"), 8], sym("rem")],
                                [sym("store"), sym("i64"), sym("mblk"), sym("i"), [sym("load"), sym("i64"), sym("mptr"), sym("i")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                            ],
                            [
                                sym("let"),
                                [[sym("z"), sym("i64"), sym("i")]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("z"), 56],
                                    [sym("store"), sym("i64"), sym("mblk"), sym("z"), 0],
                                    [sym("set!"), sym("z"), [sym("+"), sym("z"), 8]]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("rem")],
                                [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("store"), sym("i8"), sym("mblk"), sym("rem"), [sym("trunc"), sym("i8"), 128]],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("mblk"),
                                56,
                                [sym("bswap64"), [sym("shl"), [sym("+"), 64, sym("mlen")], 3]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("shani"), 0],
                                [
                                    sym("call-void"),
                                    "rt_sha256_blocks_shani",
                                    sym("scratch"),
                                    [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                    1
                                ],
                                [
                                    sym("call-void"),
                                    "rt_w1d_sha256_blocks_scalar",
                                    sym("scratch"),
                                    [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                    1
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    32,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 0]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    36,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 4]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    40,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 8]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    44,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 12]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    48,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 16]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    52,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 20]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    56,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 24]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    60,
                    [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 28]]
                ],
                [
                    sym("let"),
                    [[sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]]],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("scratch"),
                        64,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 32]
                    ],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("scratch"),
                        80,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 48]
                    ]
                ],
                [
                    sym("vstore"),
                    [sym("vec"), sym("i8"), 16],
                    sym("scratch"),
                    0,
                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sptr"), 32]
                ],
                [
                    sym("vstore"),
                    [sym("vec"), sym("i8"), 16],
                    sym("scratch"),
                    16,
                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sptr"), 48]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("shani"), 0],
                    [
                        sym("call-void"),
                        "rt_sha256_blocks_shani",
                        sym("scratch"),
                        [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                        1
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_sha256_blocks_scalar",
                        sym("scratch"),
                        [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                        1
                    ]
                ],
                [
                    sym("let"),
                    [[sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16]]]],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        0,
                        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 0]]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        4,
                        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 4]]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        8,
                        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 8]]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        12,
                        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 12]]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        16,
                        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 16]]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        20,
                        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 20]]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        24,
                        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 24]]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        28,
                        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 28]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("base"), sym("i64"), [sym("ptr->i64"), sym("scratch")]], [sym("wi"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("wi"), 160],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("wi")]], 0, 0],
                        [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 8]]
                    ]
                ],
                [sym("fence")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2]]]
            ]
        ]
    ]

# Frameless tailcall entrypoint `bytes-hmac-sha256-mac(state64, msg) -> str(32)` plus error and GC-safe slow helpers.
# local
def xa_air_rt_w1d_hmac_mac_builtin():
    return [
        [
            sym("routine"),
            "rt_w1d_hmac_sha256_bad_st",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hmac_sha256_bad_st"]],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_w1d_hmac_sha256_mac_slow",
            [[sym("state64"), sym("val")], [sym("msg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    [
                        sym("+"),
                        2,
                        [
                            sym("shr"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("msg")], 2]], 8],
                            6
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32]],
                    [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("state64")], 2]],
                    [sym("om"), sym("i64"), [sym("-"), [sym("val->i64"), sym("msg")], 2]],
                    [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om")], 8]],
                    [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                ],
                [
                    sym("tailcall"),
                    "rt_w1d_hmac_sha256_mac_raw",
                    [sym("+"), sym("os"), 16],
                    [sym("+"), sym("om"), 16],
                    sym("mlen"),
                    sym("oo")
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_hmac_sha256_mac",
            [[sym("state64"), sym("val")], [sym("msg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("state64")]],
                    [sym("wm"), sym("i64"), [sym("val->i64"), sym("msg")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("!="), [sym("and"), sym("wm"), 7], 2]],
                    [sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                [
                    sym("let"),
                    [
                        [sym("os0"), sym("i64"), [sym("-"), sym("ws"), 2]],
                        [sym("om0"), sym("i64"), [sym("-"), sym("wm"), 2]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8], 64],
                        [sym("tailcall"), "rt_w1d_hmac_sha256_bad_st"]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("hp0"), sym("i64"), [sym("hp-get")]],
                            [sym("lim"), sym("i64"), [sym("hl-get")]],
                            [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 56]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("u<"), sym("nxt"), sym("hp0")],
                                [sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            [sym("tailcall"), "rt_w1d_hmac_sha256_mac_slow", sym("state64"), sym("msg")]
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [
                                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                                [sym("mlen0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om0")], 8]]
                            ],
                            [sym("store"), sym("i64"), sym("op"), 0, 14352],
                            [sym("store"), sym("i64"), sym("op"), 8, 32],
                            [sym("store"), sym("i64"), sym("op"), 48, 0],
                            [
                                sym("tailcall"),
                                "rt_w1d_hmac_sha256_mac_raw",
                                [sym("+"), sym("os0"), 16],
                                [sym("+"), sym("om0"), 16],
                                sym("mlen0"),
                                sym("hp0")
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Compress `nblks` 64-byte blocks starting from SHA-256 IV into raw 32-byte midstate `out_obj + 16`.
# local
def xa_air_rt_w1d_sha256_midstate_routines():
    return [
        [
            sym("routine"),
            "rt_w1d_sha256_mid_bad_blk",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sha256_mid_bad_blk"]],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_w1d_sha256_midstate_raw",
            [[sym("bp"), sym("i64")], [sym("nblks"), sym("i64")], [sym("out_obj"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
                    [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16]]],
                    [
                        sym("shani"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ]
                ],
                [
                    sym("vstore"),
                    [sym("vec"), sym("i8"), 16],
                    sym("op"),
                    0,
                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("h0p"), 0]
                ],
                [
                    sym("vstore"),
                    [sym("vec"), sym("i8"), 16],
                    sym("op"),
                    16,
                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("h0p"), 16]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("shani"), 0],
                    [sym("call-void"), "rt_sha256_blocks_shani", sym("op"), sym("bp"), sym("nblks")],
                    [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("op"), sym("bp"), sym("nblks")]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_sha256_midstate_slow",
            [[sym("blk"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    [
                        sym("shr"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("blk")], 2]], 8],
                        6
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32]],
                    [sym("ob"), sym("i64"), [sym("-"), [sym("val->i64"), sym("blk")], 2]],
                    [
                        sym("nblks"),
                        sym("i64"),
                        [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob")], 8], 6]
                    ],
                    [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                ],
                [sym("tailcall"), "rt_w1d_sha256_midstate_raw", [sym("+"), sym("ob"), 16], sym("nblks"), sym("oo")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_sha256_midstate",
            [[sym("blk"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("wb"), sym("i64"), [sym("val->i64"), sym("blk")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("wb"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("let*"),
                    [
                        [sym("ob"), sym("i64"), [sym("-"), sym("wb"), 2]],
                        [sym("blen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob")], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("blen"), 0], [sym("!="), [sym("and"), sym("blen"), 63], 0]],
                        [sym("tailcall"), "rt_w1d_sha256_mid_bad_blk"]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("hp0"), sym("i64"), [sym("hp-get")]],
                            [sym("lim"), sym("i64"), [sym("hl-get")]],
                            [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 56]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("u<"), sym("nxt"), sym("hp0")],
                                [sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            [sym("tailcall"), "rt_w1d_sha256_midstate_slow", sym("blk")]
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
                            [sym("store"), sym("i64"), sym("op"), 0, 14352],
                            [sym("store"), sym("i64"), sym("op"), 8, 32],
                            [sym("store"), sym("i64"), sym("op"), 48, 0],
                            [
                                sym("tailcall"),
                                "rt_w1d_sha256_midstate_raw",
                                [sym("+"), sym("ob"), 16],
                                [sym("shr"), sym("blen"), 6],
                                sym("hp0")
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Finalize SHA-256 from precomputed 32-byte midstate over `hdr || span[mp_i64..mp_i64+mlen)` with total byte length
# `pfx + len(hdr) + mlen`, writing `out_len` (`1..32`) bytes into `out_obj + 16` and scrubbing stack scratch.
# local
def xa_air_rt_w1d_sha256_from_mid_raw_routine():
    return [
        [
            sym("routine"),
            "rt_w1d_sha256_from_mid_raw",
            [
                [sym("st_p"), sym("i64")],
                [sym("hdr_obj"), sym("i64")],
                [sym("mp_i64"), sym("i64")],
                [sym("mlen"), sym("i64")],
                [sym("pfx"), sym("i64")],
                [sym("out_obj"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("scratch"), sym("ptr"), [sym("alloca"), 160]],
                    [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32]],
                    [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("st_p")]],
                    [sym("hp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("hdr_obj"), 16]]],
                    [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hdr_obj")], 8]],
                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("mp_i64")]],
                    [sym("olen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("out_obj")], 8]],
                    [sym("tot_tail"), sym("i64"), [sym("+"), sym("hlen"), sym("mlen")]],
                    [
                        sym("tot_bits_be"),
                        sym("i64"),
                        [sym("bswap64"), [sym("shl"), [sym("+"), sym("pfx"), sym("tot_tail")], 3]]
                    ],
                    [
                        sym("shani"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ],
                    [sym("wipe_n"), sym("i64"), 96]
                ],
                [sym("store"), sym("i64"), sym("scratch"), 0, [sym("load"), sym("i64"), sym("sptr"), 0]],
                [sym("store"), sym("i64"), sym("scratch"), 8, [sym("load"), sym("i64"), sym("sptr"), 8]],
                [sym("store"), sym("i64"), sym("scratch"), 16, [sym("load"), sym("i64"), sym("sptr"), 16]],
                [sym("store"), sym("i64"), sym("scratch"), 24, [sym("load"), sym("i64"), sym("sptr"), 24]],
                [
                    sym("if"),
                    [sym("<"), sym("tot_tail"), 56],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("mblk"), 0, 0],
                        [sym("store"), sym("i64"), sym("mblk"), 8, 0],
                        [sym("store"), sym("i64"), sym("mblk"), 16, 0],
                        [sym("store"), sym("i64"), sym("mblk"), 24, 0],
                        [sym("store"), sym("i64"), sym("mblk"), 32, 0],
                        [sym("store"), sym("i64"), sym("mblk"), 40, 0],
                        [sym("store"), sym("i64"), sym("mblk"), 48, 0],
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<="), [sym("+"), sym("i"), 8], sym("hlen")],
                                [sym("store"), sym("i64"), sym("mblk"), sym("i"), [sym("load"), sym("i64"), sym("hp"), sym("i")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("hlen")],
                                [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("hp"), sym("i")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("j"), sym("i64"), 0], [sym("dst"), sym("ptr"), [sym("ptr+"), sym("mblk"), sym("hlen")]]],
                            [
                                sym("while"),
                                [sym("<="), [sym("+"), sym("j"), 8], sym("mlen")],
                                [sym("store"), sym("i64"), sym("dst"), sym("j"), [sym("load"), sym("i64"), sym("mp"), sym("j")]],
                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 8]]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("j"), sym("mlen")],
                                [sym("store"), sym("i8"), sym("dst"), sym("j"), [sym("load"), sym("i8"), sym("mp"), sym("j")]],
                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                            ]
                        ],
                        [sym("store"), sym("i8"), sym("mblk"), sym("tot_tail"), [sym("trunc"), sym("i8"), 128]],
                        [sym("store"), sym("i64"), sym("mblk"), 56, sym("tot_bits_be")],
                        [
                            sym("if"),
                            [sym("!="), sym("shani"), 0],
                            [
                                sym("call-void"),
                                "rt_sha256_blocks_shani",
                                sym("scratch"),
                                [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                1
                            ],
                            [
                                sym("call-void"),
                                "rt_w1d_sha256_blocks_scalar",
                                sym("scratch"),
                                [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                1
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("fill"), sym("i64"), 0], [sym("hpos"), sym("i64"), 0], [sym("mpos"), sym("i64"), 0]],
                        [sym("set!"), sym("wipe_n"), 160],
                        [
                            sym("if"),
                            [sym(">="), sym("hlen"), 64],
                            [
                                sym("let"),
                                [[sym("nb"), sym("i64"), [sym("shr"), sym("hlen"), 6]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("shani"), 0],
                                    [
                                        sym("call-void"),
                                        "rt_sha256_blocks_shani",
                                        sym("scratch"),
                                        [sym("+"), sym("hdr_obj"), 16],
                                        sym("nb")
                                    ],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_sha256_blocks_scalar",
                                        sym("scratch"),
                                        [sym("+"), sym("hdr_obj"), 16],
                                        sym("nb")
                                    ]
                                ],
                                [sym("set!"), sym("hpos"), [sym("shl"), sym("nb"), 6]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("hrem"), sym("i64"), [sym("-"), sym("hlen"), sym("hpos")]],
                                [sym("hsrc"), sym("ptr"), [sym("ptr+"), sym("hp"), sym("hpos")]],
                                [sym("hi"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("hi"), sym("hrem")],
                                [sym("store"), sym("i8"), sym("mblk"), sym("hi"), [sym("load"), sym("i8"), sym("hsrc"), sym("hi")]],
                                [sym("set!"), sym("hi"), [sym("+"), sym("hi"), 1]]
                            ],
                            [sym("set!"), sym("fill"), sym("hrem")]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("fill"), 0],
                            [
                                sym("let"),
                                [[sym("need"), sym("i64"), [sym("-"), 64, sym("fill")]]],
                                [
                                    sym("if"),
                                    [sym(">="), sym("mlen"), sym("need")],
                                    [
                                        sym("let"),
                                        [[sym("k"), sym("i64"), 0], [sym("dst"), sym("ptr"), [sym("ptr+"), sym("mblk"), sym("fill")]]],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("need")],
                                            [sym("store"), sym("i8"), sym("dst"), sym("k"), [sym("load"), sym("i8"), sym("mp"), sym("k")]],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("shani"), 0],
                                            [
                                                sym("call-void"),
                                                "rt_sha256_blocks_shani",
                                                sym("scratch"),
                                                [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                                1
                                            ],
                                            [
                                                sym("call-void"),
                                                "rt_w1d_sha256_blocks_scalar",
                                                sym("scratch"),
                                                [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                                1
                                            ]
                                        ],
                                        [sym("set!"), sym("fill"), 0],
                                        [sym("set!"), sym("mpos"), sym("need")]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("k"), sym("i64"), 0], [sym("dst"), sym("ptr"), [sym("ptr+"), sym("mblk"), sym("fill")]]],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("mlen")],
                                            [sym("store"), sym("i8"), sym("dst"), sym("k"), [sym("load"), sym("i8"), sym("mp"), sym("k")]],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                        ],
                                        [sym("set!"), sym("fill"), [sym("+"), sym("fill"), sym("mlen")]],
                                        [sym("set!"), sym("mpos"), sym("mlen")]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), [sym("-"), sym("mlen"), sym("mpos")], 64],
                            [
                                sym("let"),
                                [[sym("nb"), sym("i64"), [sym("shr"), [sym("-"), sym("mlen"), sym("mpos")], 6]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("shani"), 0],
                                    [
                                        sym("call-void"),
                                        "rt_sha256_blocks_shani",
                                        sym("scratch"),
                                        [sym("+"), sym("mp_i64"), sym("mpos")],
                                        sym("nb")
                                    ],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_sha256_blocks_scalar",
                                        sym("scratch"),
                                        [sym("+"), sym("mp_i64"), sym("mpos")],
                                        sym("nb")
                                    ]
                                ],
                                [sym("set!"), sym("mpos"), [sym("+"), sym("mpos"), [sym("shl"), sym("nb"), 6]]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("mrem"), sym("i64"), [sym("-"), sym("mlen"), sym("mpos")]],
                                [sym("msrc"), sym("ptr"), [sym("ptr+"), sym("mp"), sym("mpos")]],
                                [sym("mi"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("mi"), sym("mrem")],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    sym("mblk"),
                                    [sym("+"), sym("fill"), sym("mi")],
                                    [sym("load"), sym("i8"), sym("msrc"), sym("mi")]
                                ],
                                [sym("set!"), sym("mi"), [sym("+"), sym("mi"), 1]]
                            ],
                            [sym("set!"), sym("fill"), [sym("+"), sym("fill"), sym("mrem")]]
                        ],
                        [sym("store"), sym("i8"), sym("mblk"), sym("fill"), [sym("trunc"), sym("i8"), 128]],
                        [
                            sym("let"),
                            [[sym("zi"), sym("i64"), [sym("+"), sym("fill"), 1]]],
                            [
                                sym("if"),
                                [sym(">="), sym("fill"), 56],
                                [
                                    sym("progn"),
                                    [
                                        sym("while"),
                                        [sym("<"), sym("zi"), 120],
                                        [sym("store"), sym("i8"), sym("mblk"), sym("zi"), [sym("trunc"), sym("i8"), 0]],
                                        [sym("set!"), sym("zi"), [sym("+"), sym("zi"), 1]]
                                    ],
                                    [sym("store"), sym("i64"), sym("mblk"), 120, sym("tot_bits_be")],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("shani"), 0],
                                        [
                                            sym("call-void"),
                                            "rt_sha256_blocks_shani",
                                            sym("scratch"),
                                            [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                            2
                                        ],
                                        [
                                            sym("call-void"),
                                            "rt_w1d_sha256_blocks_scalar",
                                            sym("scratch"),
                                            [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                            2
                                        ]
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("while"),
                                        [sym("<"), sym("zi"), 56],
                                        [sym("store"), sym("i8"), sym("mblk"), sym("zi"), [sym("trunc"), sym("i8"), 0]],
                                        [sym("set!"), sym("zi"), [sym("+"), sym("zi"), 1]]
                                    ],
                                    [sym("store"), sym("i64"), sym("mblk"), 56, sym("tot_bits_be")],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("shani"), 0],
                                        [
                                            sym("call-void"),
                                            "rt_sha256_blocks_shani",
                                            sym("scratch"),
                                            [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                            1
                                        ],
                                        [
                                            sym("call-void"),
                                            "rt_w1d_sha256_blocks_scalar",
                                            sym("scratch"),
                                            [sym("+"), [sym("ptr->i64"), sym("scratch")], 32],
                                            1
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
                        [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16]]],
                        [sym("wi"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("wi"), 4], sym("olen")],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("op"),
                            sym("wi"),
                            [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), sym("wi")]]
                        ],
                        [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 4]]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("wi"), sym("olen")],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i32"),
                                sym("mblk"),
                                0,
                                [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), sym("wi")]]
                            ],
                            [
                                sym("let"),
                                [[sym("bi"), sym("i64"), 0], [sym("rem"), sym("i64"), [sym("-"), sym("olen"), sym("wi")]]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("bi"), sym("rem")],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        sym("op"),
                                        [sym("+"), sym("wi"), sym("bi")],
                                        [sym("load"), sym("i8"), sym("mblk"), sym("bi")]
                                    ],
                                    [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("base"), sym("i64"), [sym("ptr->i64"), sym("scratch")]], [sym("zi"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("zi"), sym("wipe_n")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("zi")]], 0, 0],
                        [sym("set!"), sym("zi"), [sym("+"), sym("zi"), 8]]
                    ]
                ],
                [sym("fence")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2]]]
            ]
        ]
    ]

# Frameless tailcall entrypoint `bytes-sha256-from-midstate(st32, hdr, msg, prefix_bytes, out_len)` plus slow/error helpers.
# local
def xa_air_rt_w1d_sha256_from_mid_builtin():
    return [
        [
            sym("routine"),
            "rt_w1d_sha256_mid_bad_arg",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sha256_mid_bad_arg"]],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_w1d_sha256_from_mid_slow",
            [
                [sym("st32"), sym("val")],
                [sym("hdr"), sym("val")],
                [sym("msg"), sym("val")],
                [sym("pfx_v"), sym("val")],
                [sym("olen_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("pfx"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("pfx_v")], 3]],
                    [sym("olen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("olen_v")], 3]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("let"),
                        [
                            [
                                sym("hl"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hdr")], 2]], 8]
                            ],
                            [
                                sym("ml"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("msg")], 2]], 8]
                            ]
                        ],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("+"), [sym("+"), sym("hl"), sym("ml")], 8], 6]]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("olen")]],
                        [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("st32")], 2]],
                        [sym("oh"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hdr")], 2]],
                        [sym("om"), sym("i64"), [sym("-"), [sym("val->i64"), sym("msg")], 2]],
                        [sym("ml"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om")], 8]],
                        [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_sha256_from_mid_raw",
                        [sym("+"), sym("os"), 16],
                        sym("oh"),
                        [sym("+"), sym("om"), 16],
                        sym("ml"),
                        sym("pfx"),
                        sym("oo")
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_sha256_from_midstate",
            [
                [sym("st32"), sym("val")],
                [sym("hdr"), sym("val")],
                [sym("msg"), sym("val")],
                [sym("pfx_v"), sym("val")],
                [sym("olen_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("st32")]],
                    [sym("wh"), sym("i64"), [sym("val->i64"), sym("hdr")]],
                    [sym("wm"), sym("i64"), [sym("val->i64"), sym("msg")]],
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pfx_v")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("olen_v")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("ws"), 7], 2],
                        [sym("!="), [sym("and"), sym("wh"), 7], 2],
                        [sym("!="), [sym("and"), sym("wm"), 7], 2]
                    ],
                    [sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wp"), 7], 0], [sym("!="), [sym("and"), sym("wo"), 7], 0]],
                    [sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                [
                    sym("let*"),
                    [
                        [sym("os0"), sym("i64"), [sym("-"), sym("ws"), 2]],
                        [sym("oh0"), sym("i64"), [sym("-"), sym("wh"), 2]],
                        [sym("om0"), sym("i64"), [sym("-"), sym("wm"), 2]],
                        [sym("pfx"), sym("i64"), [sym("sar"), sym("wp"), 3]],
                        [sym("olen"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oh0")], 8]],
                        [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om0")], 8]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8], 32],
                            [sym("<"), sym("pfx"), 0],
                            [sym("!="), [sym("and"), sym("pfx"), 63], 0],
                            [sym(">"), sym("pfx"), 72057594037927936],
                            [sym("<"), sym("olen"), 1],
                            [sym(">"), sym("olen"), 32],
                            [sym(">"), [sym("+"), sym("hlen"), sym("mlen")], 536870912]
                        ],
                        [sym("tailcall"), "rt_w1d_sha256_mid_bad_arg"]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("olen"), 24], -8]],
                            [sym("hp0"), sym("i64"), [sym("hp-get")]],
                            [sym("lim"), sym("i64"), [sym("hl-get")]],
                            [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), sym("totb")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("u<"), sym("nxt"), sym("hp0")],
                                [sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            [
                                sym("tailcall"),
                                "rt_w1d_sha256_from_mid_slow",
                                sym("st32"),
                                sym("hdr"),
                                sym("msg"),
                                sym("pfx_v"),
                                sym("olen_v")
                            ]
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
                            [sym("store"), sym("i64"), sym("op"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16]],
                            [sym("store"), sym("i64"), sym("op"), 8, sym("olen")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                            [
                                sym("tailcall"),
                                "rt_w1d_sha256_from_mid_raw",
                                [sym("+"), sym("os0"), 16],
                                sym("oh0"),
                                [sym("+"), sym("om0"), 16],
                                sym("mlen"),
                                sym("pfx"),
                                sym("hp0")
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Frameless tailcall entrypoint `bytes-sha256-slice(hdr, data, off, slen) -> str(32)` computing zero-copy
# SHA-256(hdr || data[off..off+slen)) via the shared SHA-NI / scalar streaming core.
# local
def xa_air_rt_w1d_sha256_slice_builtin():
    return [
        [
            sym("routine"),
            "rt_w1d_sha256_slice_bad_arg",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sha256_slice_bad_arg"]],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_w1d_sha256_slice_slow",
            [
                [sym("hdr"), sym("val")],
                [sym("data"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("slen_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]],
                    [sym("slen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("slen_v")], 3]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("let"),
                        [
                            [
                                sym("hl"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hdr")], 2]], 8]
                            ]
                        ],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("+"), [sym("+"), sym("hl"), sym("slen")], 8], 6]]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32]],
                        [sym("oh"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hdr")], 2]],
                        [sym("od"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data")], 2]],
                        [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_sha256_from_mid_raw",
                        [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]],
                        sym("oh"),
                        [sym("+"), [sym("+"), sym("od"), 16], sym("off")],
                        sym("slen"),
                        0,
                        sym("oo")
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_sha256_slice",
            [
                [sym("hdr"), sym("val")],
                [sym("data"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("slen_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wh"), sym("i64"), [sym("val->i64"), sym("hdr")]],
                    [sym("wd"), sym("i64"), [sym("val->i64"), sym("data")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("off_v")]],
                    [sym("wl"), sym("i64"), [sym("val->i64"), sym("slen_v")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wh"), 7], 2], [sym("!="), [sym("and"), sym("wd"), 7], 2]],
                    [sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("!="), [sym("and"), sym("wl"), 7], 0]],
                    [sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                [
                    sym("let*"),
                    [
                        [sym("oh0"), sym("i64"), [sym("-"), sym("wh"), 2]],
                        [sym("od0"), sym("i64"), [sym("-"), sym("wd"), 2]],
                        [sym("off"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("slen"), sym("i64"), [sym("sar"), sym("wl"), 3]],
                        [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oh0")], 8]],
                        [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("od0")], 8]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("off"), 0],
                            [sym("<"), sym("slen"), 0],
                            [sym(">"), sym("off"), sym("dlen")],
                            [sym(">"), sym("slen"), [sym("-"), sym("dlen"), sym("off")]],
                            [sym(">"), [sym("+"), sym("hlen"), sym("slen")], 536870912]
                        ],
                        [sym("tailcall"), "rt_w1d_sha256_slice_bad_arg"]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("hp0"), sym("i64"), [sym("hp-get")]],
                            [sym("lim"), sym("i64"), [sym("hl-get")]],
                            [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 56]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("u<"), sym("nxt"), sym("hp0")],
                                [sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            [sym("tailcall"), "rt_w1d_sha256_slice_slow", sym("hdr"), sym("data"), sym("off_v"), sym("slen_v")]
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
                            [sym("store"), sym("i64"), sym("op"), 0, 14352],
                            [sym("store"), sym("i64"), sym("op"), 8, 32],
                            [sym("store"), sym("i64"), sym("op"), 48, 0],
                            [
                                sym("tailcall"),
                                "rt_w1d_sha256_from_mid_raw",
                                [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]],
                                sym("oh0"),
                                [sym("+"), [sym("+"), sym("od0"), 16], sym("off")],
                                sym("slen"),
                                0,
                                sym("hp0")
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Complete keyed HMAC-SHA256 & SHA-256 midstate routine list merged into `xa-air-rt-w1d-routines`.
def xa_air_rt_w1d_hmac_routines():
    return xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_hmac_init_raw_routine(),
            xa_air_rt_w1d_hmac_init_builtin(),
            xa_air_rt_w1d_hmac_mac_raw_routine(),
            xa_air_rt_w1d_hmac_mac_builtin(),
            xa_air_rt_w1d_sha256_midstate_routines(),
            xa_air_rt_w1d_sha256_from_mid_raw_routine(),
            xa_air_rt_w1d_sha256_from_mid_builtin(),
            xa_air_rt_w1d_sha256_slice_builtin()
        ]
    )

