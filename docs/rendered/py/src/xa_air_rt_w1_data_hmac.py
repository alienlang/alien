# [Alien pure view (python) | 25 fns, 0 structs | 0 effectful]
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
            "rt_d_hmac_sha384_bad_st",
            "string",
            "bytes-hmac-sha384-mac: state must be 128 bytes\n"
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
        ],
        [sym("data"), "rt_d_cc_bad_key", "string", "bytes-chacha20: key must be 32 bytes\n"],
        [sym("data"), "rt_d_cc_bad_nonce", "string", "bytes-chacha20: nonce must be 12 bytes\n"],
        [sym("data"), "rt_d_cc_bad_ctr", "string", "bytes-chacha20: counter out of u32 range\n"],
        [sym("data"), "rt_d_cc_ctr_ovf", "string", "bytes-chacha20: counter overflow\n"],
        [
            sym("data"),
            "rt_d_hkdf_bad_arg",
            "string",
            "bytes-hkdf-sha256: invalid label, context, or output length\n"
        ]
    ]

# Precompute 64-byte opaque HMAC-SHA256 midstate `ipad_st[32] || opad_st[32]` into `out_obj + 16`, wiping scratch.
# local
def xa_air_rt_w1d_hmac_init_raw_routine():
    return [
        [
            sym("routine"),
            "rt_w1d_hmac_sha256_init_raw",
            [[sym("$x7"), sym("kp"), sym("klen"), sym("out_obj")]],
            sym("val"),
            [
                sym("call-void"),
                "rt_w1d_hmac_sha256_midstate_raw",
                sym("kp"),
                sym("klen"),
                [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16]]
            ],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_w1d_sha256_hw_flag"], 0],
                [sym("call-void"), "rt_w1d_aes_scrub_stack"]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2]]]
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
            sym("val"),
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("$x8"),
                    [
                        sym("klen0"),
                        [sym("$x6"), [sym("-"), [sym("val->i64"), sym("key")], 2], 8],
                        sym("kcost"),
                        [sym("select"), [sym(">"), sym("klen0"), 64], sym("klen0"), 0]
                    ],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 2, [sym("shr"), sym("kcost"), 6]]]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 64]],
                    [
                        sym("$x2"),
                        sym("ok"),
                        [sym("-"), [sym("val->i64"), sym("key")], 2],
                        sym("klen"),
                        [sym("$x6"), sym("ok"), 8],
                        sym("oo"),
                        [sym("-"), [sym("val->i64"), sym("out")], 2]
                    ]
                ],
                [sym("tailcall"), "rt_w1d_hmac_sha256_init_raw", [sym("+"), sym("ok"), 16], sym("klen"), sym("oo")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_hmac_sha256_init",
            [[sym("key"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("wk"), [sym("val->i64"), sym("key")]],
                [sym("$x16"), [sym("!="), [sym("and"), sym("wk"), 7], 2], "rt_w1d_err_not_str_val"],
                [
                    sym("$x8"),
                    [sym("hp0"), [sym("hp-get")], sym("lim"), [sym("hl-get")], sym("nxt"), [sym("+"), sym("hp0"), 88]],
                    [
                        sym("$x16"),
                        [
                            sym("or"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                            [sym("u<"), sym("nxt"), sym("hp0")],
                            [sym("u>"), sym("nxt"), sym("lim")]
                        ],
                        "rt_w1d_hmac_sha256_init_slow",
                        sym("key")
                    ],
                    [sym("hp-set"), sym("nxt")],
                    [
                        sym("let*"),
                        [
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                            [sym("$x2"), sym("ok"), [sym("-"), sym("wk"), 2], sym("klen"), [sym("$x6"), sym("ok"), 8]]
                        ],
                        [sym("$x3"), sym("op"), 0, 22544, 8, 64, 80, 0],
                        [sym("tailcall"), "rt_w1d_hmac_sha256_init_raw", [sym("+"), sym("ok"), 16], sym("klen"), sym("hp0")]
                    ]
                ]
            ]
        ]
    ]

# Compute 32-byte HMAC-SHA256 tag from precomputed 64-byte midstate `stp` into `out_obj + 16`, wiping scratch.
# local
def xa_air_rt_w1d_hmac_mac_raw_routine():
    return [[sym("routine"), "rt_w1d_hmac_sha256_mac_raw", [[sym("$x7"), sym("stp"), sym("mp"), sym("mlen"), sym("out_obj")]], sym("val"), [
        sym("let*"),
        [
            [sym("scratch"), sym("ptr"), [sym("alloca"), 160]],
            [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32]],
            [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("stp")]],
            [sym("$x2"), sym("shani"), [sym("call"), "rt_w1d_sha256_hw_flag"], sym("pos"), 0]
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
                sym("$x9"),
                [sym("nblks"), [sym("shr"), sym("mlen"), 6]],
                [
                    sym("$x12"),
                    sym("shani"),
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
                    [
                        sym("$x3"),
                        sym("mblk"),
                        0,
                        [sym("load"), sym("i64"), sym("mptr"), 0],
                        8,
                        [sym("load"), sym("i64"), sym("mptr"), 8],
                        16,
                        [sym("load"), sym("i64"), sym("mptr"), 16],
                        24,
                        [sym("load"), sym("i64"), sym("mptr"), 24],
                        32,
                        [sym("load"), sym("i64"), sym("mptr"), 32],
                        40,
                        [sym("load"), sym("i64"), sym("mptr"), 40],
                        48,
                        [sym("load"), sym("i64"), sym("mptr"), 48],
                        56,
                        0
                    ],
                    [
                        sym("$x9"),
                        [sym("i"), 56],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("rem")],
                            [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                            [sym("$x23"), sym("i"), 1]
                        ]
                    ],
                    [sym("$x4"), sym("mblk"), sym("rem"), 128],
                    [
                        sym("$x3"),
                        sym("mblk"),
                        64,
                        0,
                        72,
                        0,
                        80,
                        0,
                        88,
                        0,
                        96,
                        0,
                        104,
                        0,
                        112,
                        0,
                        120,
                        [sym("bswap64"), [sym("shl"), [sym("+"), 64, sym("mlen")], 3]]
                    ],
                    [
                        sym("$x12"),
                        sym("shani"),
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
                    sym("$x9"),
                    [sym("i"), 0],
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("i"), 8], sym("rem")],
                        [sym("store"), sym("i64"), sym("mblk"), sym("i"), [sym("load"), sym("i64"), sym("mptr"), sym("i")]],
                        [sym("$x23"), sym("i"), 8]
                    ],
                    [
                        sym("$x9"),
                        [sym("z"), sym("i")],
                        [
                            sym("while"),
                            [sym("<"), sym("z"), 56],
                            [sym("store"), sym("i64"), sym("mblk"), sym("z"), 0],
                            [sym("$x23"), sym("z"), 8]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("rem")],
                        [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                        [sym("$x23"), sym("i"), 1]
                    ],
                    [sym("$x4"), sym("mblk"), sym("rem"), 128],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("mblk"),
                        56,
                        [sym("bswap64"), [sym("shl"), [sym("+"), 64, sym("mlen")], 3]]
                    ],
                    [
                        sym("$x12"),
                        sym("shani"),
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
            sym("$x12"),
            sym("shani"),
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
            sym("$x9"),
            [sym("base"), [sym("ptr->i64"), sym("scratch")], sym("wi"), 0],
            [
                sym("while"),
                [sym("<"), sym("wi"), 160],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("wi")]], 0, 0],
                [sym("$x23"), sym("wi"), 8]
            ]
        ],
        [sym("fence")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2]]]
    ]]]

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
            sym("val"),
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    [sym("+"), 2, [sym("shr"), [sym("$x6"), [sym("-"), [sym("val->i64"), sym("msg")], 2], 8], 6]]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32]],
                    [
                        sym("$x2"),
                        sym("os"),
                        [sym("-"), [sym("val->i64"), sym("state64")], 2],
                        sym("om"),
                        [sym("-"), [sym("val->i64"), sym("msg")], 2],
                        sym("mlen"),
                        [sym("$x6"), sym("om"), 8],
                        sym("oo"),
                        [sym("-"), [sym("val->i64"), sym("out")], 2]
                    ]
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
            sym("val"),
            [
                sym("$x9"),
                [sym("ws"), [sym("val->i64"), sym("state64")], sym("wm"), [sym("val->i64"), sym("msg")]],
                [
                    sym("$x16"),
                    [sym("or"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("!="), [sym("and"), sym("wm"), 7], 2]],
                    "rt_w1d_err_not_str_val"
                ],
                [
                    sym("$x9"),
                    [sym("os0"), [sym("-"), sym("ws"), 2], sym("om0"), [sym("-"), sym("wm"), 2]],
                    [sym("$x16"), [sym("!="), [sym("$x6"), sym("os0"), 8], 64], "rt_w1d_hmac_sha256_bad_st"],
                    [
                        sym("$x8"),
                        [sym("hp0"), [sym("hp-get")], sym("lim"), [sym("hl-get")], sym("nxt"), [sym("+"), sym("hp0"), 56]],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("u<"), sym("nxt"), sym("hp0")],
                                [sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            "rt_w1d_hmac_sha256_mac_slow",
                            sym("state64"),
                            sym("msg")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [
                                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                                [sym("mlen0"), sym("i64"), [sym("$x6"), sym("om0"), 8]]
                            ],
                            [sym("$x3"), sym("op"), 0, 14352, 8, 32, 48, 0],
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
            [[sym("$x7"), sym("bp"), sym("nblks"), sym("out_obj")]],
            sym("val"),
            [
                sym("let*"),
                [
                    [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
                    [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16]]],
                    [sym("shani"), sym("i64"), [sym("call"), "rt_w1d_sha256_hw_flag"]]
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
                    sym("$x12"),
                    sym("shani"),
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
            sym("val"),
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    [sym("shr"), [sym("$x6"), [sym("-"), [sym("val->i64"), sym("blk")], 2], 8], 6]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32]],
                    [
                        sym("$x2"),
                        sym("ob"),
                        [sym("-"), [sym("val->i64"), sym("blk")], 2],
                        sym("nblks"),
                        [sym("shr"), [sym("$x6"), sym("ob"), 8], 6],
                        sym("oo"),
                        [sym("-"), [sym("val->i64"), sym("out")], 2]
                    ]
                ],
                [sym("tailcall"), "rt_w1d_sha256_midstate_raw", [sym("+"), sym("ob"), 16], sym("nblks"), sym("oo")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_sha256_midstate",
            [[sym("blk"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("wb"), [sym("val->i64"), sym("blk")]],
                [sym("$x16"), [sym("!="), [sym("and"), sym("wb"), 7], 2], "rt_w1d_err_not_str_val"],
                [
                    sym("$x8"),
                    [sym("ob"), [sym("-"), sym("wb"), 2], sym("blen"), [sym("$x6"), sym("ob"), 8]],
                    [
                        sym("$x16"),
                        [sym("or"), [sym("<="), sym("blen"), 0], [sym("!="), [sym("and"), sym("blen"), 63], 0]],
                        "rt_w1d_sha256_mid_bad_blk"
                    ],
                    [
                        sym("$x8"),
                        [sym("hp0"), [sym("hp-get")], sym("lim"), [sym("hl-get")], sym("nxt"), [sym("+"), sym("hp0"), 56]],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("u<"), sym("nxt"), sym("hp0")],
                                [sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            "rt_w1d_sha256_midstate_slow",
                            sym("blk")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
                            [sym("$x3"), sym("op"), 0, 14352, 8, 32, 48, 0],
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
    return [[sym("routine"), "rt_w1d_sha256_from_mid_raw", [[sym("$x7"), sym("st_p"), sym("hdr_obj"), sym("mp_i64"), sym("mlen"), sym("pfx"), sym("out_obj")]], sym("val"), [sym("let*"), [
        [sym("scratch"), sym("ptr"), [sym("alloca"), 160]],
        [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32]],
        [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("st_p")]],
        [sym("hp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("hdr_obj"), 16]]],
        [sym("hlen"), sym("i64"), [sym("$x6"), sym("hdr_obj"), 8]],
        [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("mp_i64")]],
        [
            sym("$x2"),
            sym("olen"),
            [sym("$x6"), sym("out_obj"), 8],
            sym("tot_tail"),
            [sym("+"), sym("hlen"), sym("mlen")],
            sym("tot_bits_be"),
            [sym("bswap64"), [sym("shl"), [sym("+"), sym("pfx"), sym("tot_tail")], 3]],
            sym("shani"),
            [sym("call"), "rt_w1d_sha256_hw_flag"],
            sym("wipe_n"),
            96
        ]
    ], [
        sym("$x3"),
        sym("scratch"),
        0,
        [sym("load"), sym("i64"), sym("sptr"), 0],
        8,
        [sym("load"), sym("i64"), sym("sptr"), 8],
        16,
        [sym("load"), sym("i64"), sym("sptr"), 16],
        24,
        [sym("load"), sym("i64"), sym("sptr"), 24]
    ], [
        sym("if"),
        [sym("<"), sym("tot_tail"), 56],
        [
            sym("progn"),
            [sym("$x3"), sym("mblk"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0],
            [
                sym("$x9"),
                [sym("i"), 0],
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("i"), 8], sym("hlen")],
                    [sym("store"), sym("i64"), sym("mblk"), sym("i"), [sym("load"), sym("i64"), sym("hp"), sym("i")]],
                    [sym("$x23"), sym("i"), 8]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("hlen")],
                    [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("hp"), sym("i")]],
                    [sym("$x23"), sym("i"), 1]
                ]
            ],
            [
                sym("let"),
                [[sym("j"), sym("i64"), 0], [sym("dst"), sym("ptr"), [sym("ptr+"), sym("mblk"), sym("hlen")]]],
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("j"), 8], sym("mlen")],
                    [sym("store"), sym("i64"), sym("dst"), sym("j"), [sym("load"), sym("i64"), sym("mp"), sym("j")]],
                    [sym("$x23"), sym("j"), 8]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("j"), sym("mlen")],
                    [sym("store"), sym("i8"), sym("dst"), sym("j"), [sym("load"), sym("i8"), sym("mp"), sym("j")]],
                    [sym("$x23"), sym("j"), 1]
                ]
            ],
            [sym("$x4"), sym("mblk"), sym("tot_tail"), 128],
            [sym("store"), sym("i64"), sym("mblk"), 56, sym("tot_bits_be")],
            [
                sym("$x12"),
                sym("shani"),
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
            sym("$x9"),
            [sym("fill"), 0, sym("hpos"), 0, sym("mpos"), 0],
            [sym("set!"), sym("wipe_n"), 160],
            [
                sym("if"),
                [sym(">="), sym("hlen"), 64],
                [
                    sym("$x9"),
                    [sym("nb"), [sym("shr"), sym("hlen"), 6]],
                    [
                        sym("$x12"),
                        sym("shani"),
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
                    [sym("$x23"), sym("hi"), 1]
                ],
                [sym("set!"), sym("fill"), sym("hrem")]
            ],
            [
                sym("if"),
                [sym(">"), sym("fill"), 0],
                [
                    sym("$x9"),
                    [sym("need"), [sym("-"), 64, sym("fill")]],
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
                                [sym("$x23"), sym("k"), 1]
                            ],
                            [
                                sym("$x12"),
                                sym("shani"),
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
                            [sym("$x10"), sym("fill"), 0, sym("mpos"), sym("need")]
                        ],
                        [
                            sym("let"),
                            [[sym("k"), sym("i64"), 0], [sym("dst"), sym("ptr"), [sym("ptr+"), sym("mblk"), sym("fill")]]],
                            [
                                sym("while"),
                                [sym("<"), sym("k"), sym("mlen")],
                                [sym("store"), sym("i8"), sym("dst"), sym("k"), [sym("load"), sym("i8"), sym("mp"), sym("k")]],
                                [sym("$x23"), sym("k"), 1]
                            ],
                            [sym("$x23"), sym("fill"), sym("mlen")],
                            [sym("set!"), sym("mpos"), sym("mlen")]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym(">="), [sym("-"), sym("mlen"), sym("mpos")], 64],
                [
                    sym("$x9"),
                    [sym("nb"), [sym("shr"), [sym("-"), sym("mlen"), sym("mpos")], 6]],
                    [
                        sym("$x12"),
                        sym("shani"),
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
                    [sym("$x23"), sym("mpos"), [sym("shl"), sym("nb"), 6]]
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
                    [sym("$x23"), sym("mi"), 1]
                ],
                [sym("$x23"), sym("fill"), sym("mrem")]
            ],
            [sym("$x4"), sym("mblk"), sym("fill"), 128],
            [
                sym("$x9"),
                [sym("zi"), [sym("+"), sym("fill"), 1]],
                [
                    sym("if"),
                    [sym(">="), sym("fill"), 56],
                    [
                        sym("progn"),
                        [
                            sym("while"),
                            [sym("<"), sym("zi"), 120],
                            [sym("$x4"), sym("mblk"), sym("zi"), 0],
                            [sym("$x23"), sym("zi"), 1]
                        ],
                        [sym("store"), sym("i64"), sym("mblk"), 120, sym("tot_bits_be")],
                        [
                            sym("$x12"),
                            sym("shani"),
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
                            [sym("$x4"), sym("mblk"), sym("zi"), 0],
                            [sym("$x23"), sym("zi"), 1]
                        ],
                        [sym("store"), sym("i64"), sym("mblk"), 56, sym("tot_bits_be")],
                        [
                            sym("$x12"),
                            sym("shani"),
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
    ], [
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
            [sym("$x23"), sym("wi"), 4]
        ],
        [
            sym("$x11"),
            [sym("<"), sym("wi"), sym("olen")],
            [
                sym("store"),
                sym("i32"),
                sym("mblk"),
                0,
                [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), sym("wi")]]
            ],
            [
                sym("$x9"),
                [sym("bi"), 0, sym("rem"), [sym("-"), sym("olen"), sym("wi")]],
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
                    [sym("$x23"), sym("bi"), 1]
                ]
            ]
        ]
    ], [
        sym("$x9"),
        [sym("base"), [sym("ptr->i64"), sym("scratch")], sym("zi"), 0],
        [
            sym("while"),
            [sym("<"), sym("zi"), sym("wipe_n")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("zi")]], 0, 0],
            [sym("$x23"), sym("zi"), 8]
        ]
    ], [sym("fence")], [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2]]]]]]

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
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("pfx"),
                    [sym("sar"), [sym("val->i64"), sym("pfx_v")], 3],
                    sym("olen"),
                    [sym("sar"), [sym("val->i64"), sym("olen_v")], 3]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("$x9"),
                        [
                            sym("hl"),
                            [sym("$x6"), [sym("-"), [sym("val->i64"), sym("hdr")], 2], 8],
                            sym("ml"),
                            [sym("$x6"), [sym("-"), [sym("val->i64"), sym("msg")], 2], 8]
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
                        [
                            sym("$x2"),
                            sym("os"),
                            [sym("-"), [sym("val->i64"), sym("st32")], 2],
                            sym("oh"),
                            [sym("-"), [sym("val->i64"), sym("hdr")], 2],
                            sym("om"),
                            [sym("-"), [sym("val->i64"), sym("msg")], 2],
                            sym("ml"),
                            [sym("$x6"), sym("om"), 8],
                            sym("oo"),
                            [sym("-"), [sym("val->i64"), sym("out")], 2]
                        ]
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
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("ws"),
                    [sym("val->i64"), sym("st32")],
                    sym("wh"),
                    [sym("val->i64"), sym("hdr")],
                    sym("wm"),
                    [sym("val->i64"), sym("msg")],
                    sym("wp"),
                    [sym("val->i64"), sym("pfx_v")],
                    sym("wo"),
                    [sym("val->i64"), sym("olen_v")]
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("ws"), 7], 2],
                        [sym("!="), [sym("and"), sym("wh"), 7], 2],
                        [sym("!="), [sym("and"), sym("wm"), 7], 2]
                    ],
                    "rt_w1d_err_not_str_val"
                ],
                [
                    sym("$x16"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wp"), 7], 0], [sym("!="), [sym("and"), sym("wo"), 7], 0]],
                    "rt_w1d_err_not_num_val"
                ],
                [
                    sym("$x8"),
                    [
                        sym("os0"),
                        [sym("-"), sym("ws"), 2],
                        sym("oh0"),
                        [sym("-"), sym("wh"), 2],
                        sym("om0"),
                        [sym("-"), sym("wm"), 2],
                        sym("pfx"),
                        [sym("sar"), sym("wp"), 3],
                        sym("olen"),
                        [sym("sar"), sym("wo"), 3],
                        sym("hlen"),
                        [sym("$x6"), sym("oh0"), 8],
                        sym("mlen"),
                        [sym("$x6"), sym("om0"), 8]
                    ],
                    [
                        sym("$x16"),
                        [
                            sym("or"),
                            [sym("!="), [sym("$x6"), sym("os0"), 8], 32],
                            [sym("<"), sym("pfx"), 0],
                            [sym("!="), [sym("and"), sym("pfx"), 63], 0],
                            [sym(">"), sym("pfx"), 72057594037927936],
                            [sym("<"), sym("olen"), 1],
                            [sym(">"), sym("olen"), 32],
                            [sym(">"), [sym("+"), sym("hlen"), sym("mlen")], 536870912]
                        ],
                        "rt_w1d_sha256_mid_bad_arg"
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("totb"),
                            [sym("and"), [sym("+"), sym("olen"), 24], -8],
                            sym("hp0"),
                            [sym("hp-get")],
                            sym("lim"),
                            [sym("hl-get")],
                            sym("nxt"),
                            [sym("+"), sym("hp0"), sym("totb")]
                        ],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("u<"), sym("nxt"), sym("hp0")],
                                [sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            "rt_w1d_sha256_from_mid_slow",
                            sym("st32"),
                            sym("hdr"),
                            sym("msg"),
                            sym("pfx_v"),
                            sym("olen_v")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
                            [sym("$x3"), sym("op"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16], 8, sym("olen")],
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
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("off"),
                    [sym("sar"), [sym("val->i64"), sym("off_v")], 3],
                    sym("slen"),
                    [sym("sar"), [sym("val->i64"), sym("slen_v")], 3]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("$x9"),
                        [sym("hl"), [sym("$x6"), [sym("-"), [sym("val->i64"), sym("hdr")], 2], 8]],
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
                        [
                            sym("$x2"),
                            sym("oh"),
                            [sym("-"), [sym("val->i64"), sym("hdr")], 2],
                            sym("od"),
                            [sym("-"), [sym("val->i64"), sym("data")], 2],
                            sym("oo"),
                            [sym("-"), [sym("val->i64"), sym("out")], 2]
                        ]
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
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("wh"),
                    [sym("val->i64"), sym("hdr")],
                    sym("wd"),
                    [sym("val->i64"), sym("data")],
                    sym("wo"),
                    [sym("val->i64"), sym("off_v")],
                    sym("wl"),
                    [sym("val->i64"), sym("slen_v")]
                ],
                [
                    sym("$x16"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wh"), 7], 2], [sym("!="), [sym("and"), sym("wd"), 7], 2]],
                    "rt_w1d_err_not_str_val"
                ],
                [
                    sym("$x16"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("!="), [sym("and"), sym("wl"), 7], 0]],
                    "rt_w1d_err_not_num_val"
                ],
                [
                    sym("$x8"),
                    [
                        sym("oh0"),
                        [sym("-"), sym("wh"), 2],
                        sym("od0"),
                        [sym("-"), sym("wd"), 2],
                        sym("off"),
                        [sym("sar"), sym("wo"), 3],
                        sym("slen"),
                        [sym("sar"), sym("wl"), 3],
                        sym("hlen"),
                        [sym("$x6"), sym("oh0"), 8],
                        sym("dlen"),
                        [sym("$x6"), sym("od0"), 8]
                    ],
                    [
                        sym("$x16"),
                        [
                            sym("or"),
                            [sym("<"), sym("off"), 0],
                            [sym("<"), sym("slen"), 0],
                            [sym(">"), sym("off"), sym("dlen")],
                            [sym(">"), sym("slen"), [sym("-"), sym("dlen"), sym("off")]],
                            [sym(">"), [sym("+"), sym("hlen"), sym("slen")], 536870912]
                        ],
                        "rt_w1d_sha256_slice_bad_arg"
                    ],
                    [
                        sym("$x8"),
                        [sym("hp0"), [sym("hp-get")], sym("lim"), [sym("hl-get")], sym("nxt"), [sym("+"), sym("hp0"), 56]],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("u<"), sym("nxt"), sym("hp0")],
                                [sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            "rt_w1d_sha256_slice_slow",
                            sym("hdr"),
                            sym("data"),
                            sym("off_v"),
                            sym("slen_v")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
                            [sym("$x3"), sym("op"), 0, 14352, 8, 32, 48, 0],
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

# Sharded MADV_DONTDUMP cache acquisition and rollback helpers for QUIC v1 packet protection SecretSlots.
# Bundle layout in SecretSlot `h`: `aead_key(16/32) || iv(12) || hp_key(16/32)` (44 B suite 1, 76 B suites 2..3).
# local
def xa_air_rt_w1d_sslot_quic_cache():
    return [[
        sym("routine"),
        "rt_w1d_sslot_gcm_abort",
        [[sym("ep"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [sym("$x13"), sym("ep"), [sym("ret")]],
        [
            sym("let"),
            [[sym("e"), sym("ptr"), [sym("i64->ptr"), sym("ep")]]],
            [sym("call-void"), "rt_w1d_sslot_ent_lock", sym("e")],
            [sym("store-rel"), sym("i64"), sym("e"), 0, 0],
            [sym("store-rel"), sym("i64"), sym("e"), 16, 0],
            [
                sym("$x9"),
                [sym("u"), [sym("-"), [sym("load"), sym("i64"), sym("e"), 32], 1]],
                [sym("store"), sym("i64"), sym("e"), 32, sym("u")],
                [sym("$x13"), sym("u"), [sym("call-void"), "rt_w1d_sslot_ent_zero", sym("e")]]
            ],
            [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")]
        ]
    ], [sym("routine"), "rt_w1d_sslot_quic_acquire", [
        [sym("$x7"), sym("h"), sym("suite"), sym("fl")],
        [sym("rawbuf"), sym("ptr")],
        [sym("info"), sym("ptr")]
    ], sym("i64"), [sym("$x3"), sym("info"), 0, 0, 8, 0, 16, 0], [sym("$x14"), [sym("<="), sym("h"), 0], -1], [sym("let*"), [
        [
            sym("$x2"),
            sym("kl"),
            [sym("if"), [sym("=="), sym("suite"), 1], 16, 32],
            sym("want"),
            [sym("+"), [sym("+"), sym("kl"), 12], sym("kl")],
            sym("calg"),
            [sym("+"), 30, sym("suite")],
            sym("idx"),
            [sym("and"), sym("h"), 4095],
            sym("gen"),
            [sym("shr"), sym("h"), 12]
        ],
        [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
        [
            sym("$x2"),
            sym("tbl"),
            [sym("load-acq"), sym("i64"), sym("hdr"), 8],
            sym("hasc"),
            0,
            sym("x64p"),
            0
        ]
    ], [
        sym("impl"),
        [sym("x86-64"), [sym("progn"), [sym("$x10"), sym("hasc"), 1, sym("x64p"), 1]]],
        [sym("aarch64"), [sym("set!"), sym("hasc"), 1]],
        [sym("portable"), [sym("set!"), sym("hasc"), 0]]
    ], [sym("$x14"), [sym("or"), [sym("<="), sym("gen"), 0], [sym("=="), sym("tbl"), 0]], -1], [sym("let"), [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 7]]]]], [sym("if"), [
        sym("and"),
        [sym("or"), [sym("=="), sym("suite"), 1], [sym("=="), sym("suite"), 2]],
        [sym("and"), [sym("!="), sym("hasc"), 0], [sym("!="), [sym("and"), sym("fl"), 2], 0]]
    ], [sym("$x8"), [
        sym("c0"),
        [sym("load-acq"), sym("i64"), sym("hdr"), 32],
        sym("ctbl"),
        [sym("$x12"), sym("c0"), sym("c0"), [sym("call"), "rt_w1d_sslot_gcm_table"]]
    ], [
        sym("$x12"),
        sym("ctbl"),
        [
            sym("$x9"),
            [sym("sh"), 0, sym("st_p"), 1, sym("k"), 0],
            [
                sym("impl"),
                [sym("wasm32"), [sym("progn")]],
                [
                    sym("portable"),
                    [
                        sym("$x9"),
                        [sym("b"), [sym("tc-load"), sym("base")]],
                        [
                            sym("set!"),
                            sym("sh"),
                            [sym("and"), [sym("+"), [sym("shr"), sym("b"), 14], [sym("shr"), sym("b"), 18]], 15]
                        ]
                    ],
                    [
                        sym("$x15"),
                        [sym("!="), [sym("$x6"), [sym("sym-addr"), "rt_multicore_active"], 0], 0],
                        sym("st_p"),
                        0
                    ]
                ]
            ],
            [
                sym("$x9"),
                [sym("sbase"), [sym("+"), sym("ctbl"), [sym("shl"), sym("sh"), 15]]],
                [
                    sym("while"),
                    [sym("<"), sym("k"), 4],
                    [
                        sym("let*"),
                        [
                            [
                                sym("ep"),
                                sym("i64"),
                                [
                                    sym("+"),
                                    sym("sbase"),
                                    [sym("shl"), [sym("and"), [sym("+"), [sym("+"), sym("h"), sym("calg")], sym("k")], 15], 11]
                                ]
                            ],
                            [sym("e"), sym("ptr"), [sym("i64->ptr"), sym("ep")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("load-acq"), sym("i64"), sym("e"), 0], sym("h")],
                                [
                                    sym("and"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("e"), 8], sym("calg")],
                                    [
                                        sym("and"),
                                        [sym("=="), [sym("load"), sym("i64"), sym("e"), 24], sym("fl")],
                                        [sym("=="), [sym("load-acq"), sym("i64"), sym("e"), 16], 2]
                                    ]
                                ]
                            ],
                            [
                                sym("$x12"),
                                sym("st_p"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0], sym("gen")],
                                    [sym("progn"), [sym("$x3"), sym("info"), 0, sym("ep"), 8, 2], [sym("ret"), 1]],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1d_sslot_ent_lock", sym("e")],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("=="), [sym("load"), sym("i64"), sym("e"), 0], sym("h")],
                                            [sym("and"), [sym("=="), [sym("load"), sym("i64"), sym("e"), 8], sym("calg")], [sym("and"), [sym("=="), [sym("load"), sym("i64"), sym("e"), 24], sym("fl")], [sym("=="), [sym("load-acq"), sym("i64"), sym("e"), 16], 2]]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0], sym("gen")],
                                            [sym("progn"), [sym("store"), sym("i64"), sym("e"), 32, [sym("+"), [sym("load"), sym("i64"), sym("e"), 32], 1]], [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")], [sym("$x3"), sym("info"), 0, sym("ep"), 8, 2], [sym("ret"), 1]],
                                            [sym("progn"), [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")], [sym("ret"), -1]]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")]
                                ]
                            ]
                        ]
                    ],
                    [sym("$x23"), sym("k"), 1]
                ],
                [sym("$x14"), [sym("!="), [sym("call"), "rt_w1d_sslot_meta_len", sym("h")], sym("want")], -1],
                [sym("call-void"), "rt_w1d_sslot_mark_shard", sym("sh")],
                [sym("set!"), sym("k"), 0],
                [
                    sym("while"),
                    [sym("<"), sym("k"), 4],
                    [
                        sym("let*"),
                        [
                            [
                                sym("ep"),
                                sym("i64"),
                                [
                                    sym("+"),
                                    sym("sbase"),
                                    [sym("shl"), [sym("and"), [sym("+"), [sym("+"), sym("h"), sym("calg")], sym("k")], 15], 11]
                                ]
                            ],
                            [sym("e"), sym("ptr"), [sym("i64->ptr"), sym("ep")]]
                        ],
                        [
                            sym("$x11"),
                            [sym("=="), [sym("load-acq"), sym("i64"), sym("e"), 32], 0],
                            [sym("call-void"), "rt_w1d_sslot_ent_lock", sym("e")],
                            [
                                sym("$x13"),
                                [sym("load"), sym("i64"), sym("e"), 32],
                                [
                                    sym("$x9"),
                                    [sym("got"), [sym("call"), "rt_w1d_sslot_read", sym("h"), sym("rawbuf")]],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("=="), sym("got"), sym("want")],
                                            [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0], sym("gen")]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("$x12"), [sym("load"), sym("i64"), sym("e"), 16], [sym("call-void"), "rt_w1d_sslot_ent_zero", sym("e")]],
                                            [sym("$x3"), sym("e"), 8, sym("calg"), 24, sym("fl"), 32, 1],
                                            [sym("memcpy"), [sym("ptr+"), sym("e"), 40], [sym("ptr+"), sym("rawbuf"), sym("kl")], 12],
                                            [sym("if"), [sym("or"), [sym("=="), sym("suite"), 2], [sym("=="), sym("x64p"), 0]], [sym("memcpy"), [sym("ptr+"), sym("e"), 1600], [sym("ptr+"), sym("rawbuf"), [sym("+"), sym("kl"), 12]], sym("kl")]],
                                            [sym("store-rel"), sym("i64"), sym("e"), 16, 1],
                                            [sym("store-rel"), sym("i64"), sym("e"), 0, sym("h")],
                                            [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")],
                                            [sym("$x3"), sym("info"), 0, sym("ep"), 8, 1, 16, [sym("ptr->i64"), sym("rawbuf")]],
                                            [sym("ret"), 1]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rawbuf"), 96],
                                            [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")],
                                            [sym("ret"), -1]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")]
                        ]
                    ],
                    [sym("$x23"), sym("k"), 1]
                ]
            ]
        ]
    ]]], [
        sym("$x9"),
        [sym("bp"), [sym("call"), "rt_w1d_sslot_borrow", sym("h"), sym("want"), sym("rawbuf")]],
        [sym("$x14"), [sym("=="), sym("bp"), 0], -1],
        [sym("store"), sym("i64"), sym("info"), 16, sym("bp")],
        [sym("ret"), 1]
    ]]]]]

# RFC 9001 Section 5 header protection (AES-128/256-ECB & ChaCha20), AEAD slow dispatch, and RFC 9000 App A.3 PN.
# local
def xa_air_rt_w1d_sslot_quic_ops():
    return [
        [
            sym("routine"),
            "rt_w1d_sslot_quic_decode_pn",
            [[sym("$x7"), sym("largest"), sym("trunc_pn"), sym("pn_len")]],
            sym("i64"),
            [
                sym("$x8"),
                [
                    sym("exp_pn"),
                    [sym("+"), sym("largest"), 1],
                    sym("pn_win"),
                    [sym("shl"), 1, [sym("shl"), sym("pn_len"), 3]],
                    sym("pn_hwin"),
                    [sym("shr"), sym("pn_win"), 1],
                    sym("pn_mask"),
                    [sym("-"), sym("pn_win"), 1],
                    sym("lim"),
                    [sym("shl"), 1, 62],
                    sym("cand"),
                    [
                        sym("or"),
                        [sym("and"), sym("exp_pn"), [sym("xor"), sym("pn_mask"), -1]],
                        [sym("and"), sym("trunc_pn"), sym("pn_mask")]
                    ]
                ],
                [
                    sym("$x14"),
                    [
                        sym("and"),
                        [sym("<="), sym("cand"), [sym("-"), sym("exp_pn"), sym("pn_hwin")]],
                        [sym("<"), sym("cand"), [sym("-"), sym("lim"), sym("pn_win")]]
                    ],
                    [sym("+"), sym("cand"), sym("pn_win")]
                ],
                [
                    sym("$x14"),
                    [
                        sym("and"),
                        [sym(">"), sym("cand"), [sym("+"), sym("exp_pn"), sym("pn_hwin")]],
                        [sym(">="), sym("cand"), sym("pn_win")]
                    ],
                    [sym("-"), sym("cand"), sym("pn_win")]
                ],
                [sym("ret"), sym("cand")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_sslot_quic_hp",
            [
                [
                    sym("$x7"),
                    sym("suite"),
                    sym("fl"),
                    sym("hpp"),
                    sym("cep"),
                    sym("cmode"),
                    sym("samplep"),
                    sym("maskp")
                ]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("suite"), 1], [sym("=="), sym("suite"), 2]],
                [
                    sym("$x9"),
                    [sym("c5"), 0],
                    [
                        sym("impl"),
                        [sym("x86-64"), [sym("set!"), sym("c5"), 1]],
                        [sym("aarch64"), [sym("set!"), sym("c5"), 1]],
                        [sym("portable"), [sym("set!"), sym("c5"), 0]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), [sym("and"), sym("fl"), 2], 0],
                            [sym("!="), sym("c5"), 0],
                            [sym("!="), sym("cep"), 0]
                        ],
                        [
                            sym("let"),
                            [[sym("ctx"), sym("ptr"), [sym("alloca"), 40]]],
                            [
                                sym("$x3"),
                                sym("ctx"),
                                0,
                                sym("hpp"),
                                8,
                                sym("samplep"),
                                16,
                                sym("maskp"),
                                24,
                                [sym("+"), sym("cep"), 1536],
                                32,
                                sym("cmode")
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("suite"), 1],
                                [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]],
                                [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
                            ],
                            [sym("ret")]
                        ]
                    ],
                    [
                        sym("$x9"),
                        [
                            sym("kp_use"),
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("cep"), 0], [sym("=="), sym("cmode"), 2]],
                                [sym("+"), sym("cep"), 1600],
                                sym("hpp")
                            ]
                        ],
                        [
                            sym("$x12"),
                            [sym("and"), sym("fl"), 2],
                            [
                                sym("let"),
                                [[sym("ctx"), sym("ptr"), [sym("alloca"), 40]]],
                                [sym("$x3"), sym("ctx"), 0, sym("kp_use"), 8, sym("samplep"), 16, sym("maskp"), 24, 0, 32, 0],
                                [
                                    sym("if"),
                                    [sym("=="), sym("suite"), 1],
                                    [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]],
                                    [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
                                ]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("call-void"),
                                    "rt_w1d_aes_ecb_enc_sw_run",
                                    sym("kp_use"),
                                    [sym("if"), [sym("=="), sym("suite"), 1], 10, 14],
                                    sym("samplep"),
                                    sym("maskp")
                                ],
                                [sym("call-void"), "rt_w1d_aes_scrub_stack"]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("ctr"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("samplep")], 0]]
                    ],
                    [sym("blk"), sym("ptr"), [sym("alloca"), 64]]
                ],
                [
                    sym("call-void"),
                    "rt_w1d_chacha20_block_hw",
                    sym("hpp"),
                    [sym("+"), sym("samplep"), 4],
                    sym("ctr"),
                    [sym("ptr->i64"), sym("blk")],
                    sym("fl")
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("maskp")],
                    0,
                    [sym("load"), sym("i64"), sym("blk"), 0]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("blk"), 64]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_sslot_quic_aead",
            [
                [
                    sym("$x7"),
                    sym("suite"),
                    sym("fl"),
                    sym("kp"),
                    sym("cep"),
                    sym("cmode"),
                    sym("np"),
                    sym("ap"),
                    sym("alen"),
                    sym("ip"),
                    sym("plen"),
                    sym("op"),
                    sym("tagp"),
                    sym("isdec")
                ]
            ],
            sym("i64"),
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("suite"), 1], [sym("=="), sym("suite"), 2]],
                [
                    sym("let"),
                    [[sym("ctx"), sym("ptr"), [sym("alloca"), 112]]],
                    [
                        sym("$x3"),
                        sym("ctx"),
                        0,
                        sym("kp"),
                        8,
                        sym("np"),
                        16,
                        sym("ap"),
                        24,
                        sym("alen"),
                        32,
                        sym("ip"),
                        40,
                        sym("plen"),
                        48,
                        sym("op"),
                        56,
                        sym("tagp"),
                        64,
                        sym("isdec"),
                        72,
                        sym("fl"),
                        80,
                        12,
                        88,
                        sym("cep"),
                        96,
                        sym("cmode"),
                        104,
                        0
                    ],
                    [
                        sym("$x12"),
                        [sym("and"), sym("fl"), 2],
                        [
                            sym("if"),
                            [sym("=="), sym("suite"), 1],
                            [sym("ret"), [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("ctx")]]],
                            [sym("ret"), [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("ctx")]]]
                        ],
                        [
                            sym("ret"),
                            [sym("call"), "rt_w1d_aes_gcm_sw", sym("ctx"), [sym("if"), [sym("=="), sym("suite"), 1], 10, 14]]
                        ]
                    ]
                ]
            ],
            [
                sym("$x12"),
                [sym("and"), sym("fl"), 68],
                [
                    sym("let"),
                    [[sym("ctx"), sym("ptr"), [sym("alloca"), 88]]],
                    [sym("call-void"), "rt_w1d_cc_ctx_init", sym("ctx"), sym("kp"), sym("np"), sym("ap"), sym("alen")],
                    [
                        sym("ret"),
                        [sym("call"), "rt_w1d_cc_aead_hw", sym("ctx"), sym("ip"), sym("plen"), sym("op"), sym("isdec")]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("otk"), sym("ptr"), [sym("alloca"), 64]], [sym("ok"), sym("i64"), 0]],
                [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                [
                    sym("$x13"),
                    sym("isdec"),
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
                                sym("ip"),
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
                            sym("tagp")
                        ],
                        [sym("set!"), sym("ok"), 1]
                    ],
                    [
                        sym("let"),
                        [[sym("tag"), sym("ptr"), [sym("alloca"), 16]]],
                        [
                            sym("call-void"),
                            "rt_w1d_poly1305_aead",
                            sym("otk"),
                            sym("ap"),
                            sym("alen"),
                            sym("ip"),
                            sym("plen"),
                            [sym("ptr->i64"), sym("tag")]
                        ],
                        [
                            sym("$x11"),
                            [sym("=="), [sym("call"), "rt_w1d_aead_tag_eq", [sym("ptr->i64"), sym("tag")], sym("tagp")], 1],
                            [
                                sym("if"),
                                [sym(">"), sym("plen"), 0],
                                [
                                    sym("call-void"),
                                    "rt_w1d_chacha20_xor_sw",
                                    sym("kp"),
                                    sym("np"),
                                    1,
                                    sym("ip"),
                                    sym("plen"),
                                    sym("op")
                                ]
                            ],
                            [sym("set!"), sym("ok"), 1]
                        ],
                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tag"), 16]
                    ]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64],
                [sym("ret"), sym("ok")]
            ]
        ]
    ]

# Raw-pointer QUIC v1 packet seal executor (`rt_w1d_sslot_quic_seal_exec`).
# local
def xa_air_rt_w1d_sslot_quic_seal_exec():
    return [[sym("routine"), "rt_w1d_sslot_quic_seal_exec", [
        [
            sym("$x7"),
            sym("suite"),
            sym("h"),
            sym("pn"),
            sym("pn_off"),
            sym("pn_len"),
            sym("ip"),
            sym("pt_len"),
            sym("op")
        ]
    ], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard"), sym("noinline")], [sym("let*"), [
        [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]],
        [sym("rawbuf"), sym("ptr"), [sym("alloca"), 96]],
        [sym("info"), sym("ptr"), [sym("alloca"), 24]],
        [
            sym("acq"),
            sym("i64"),
            [
                sym("call"),
                "rt_w1d_sslot_quic_acquire",
                sym("h"),
                sym("suite"),
                sym("fl"),
                sym("rawbuf"),
                sym("info")
            ]
        ]
    ], [sym("$x14"), [sym("<"), sym("acq"), 0], -1], [
        sym("let*"),
        [
            [
                sym("$x2"),
                sym("cep"),
                [sym("load"), sym("i64"), sym("info"), 0],
                sym("cmode"),
                [sym("load"), sym("i64"), sym("info"), 8],
                sym("basep"),
                [sym("load"), sym("i64"), sym("info"), 16],
                sym("kl"),
                [sym("if"), [sym("=="), sym("suite"), 1], 16, 32],
                sym("kp"),
                [sym("if"), [sym("=="), sym("cmode"), 2], 0, sym("basep")],
                sym("ivp"),
                [
                    sym("if"),
                    [sym("=="), sym("cmode"), 2],
                    [sym("+"), sym("cep"), 40],
                    [sym("+"), sym("basep"), sym("kl")]
                ],
                sym("hpp"),
                [
                    sym("if"),
                    [sym("=="), sym("cmode"), 2],
                    [sym("+"), sym("cep"), 1600],
                    [sym("+"), sym("basep"), [sym("+"), sym("kl"), 12]]
                ],
                sym("hdr_len"),
                [sym("+"), sym("pn_off"), sym("pn_len")]
            ],
            [sym("optr"), sym("ptr"), [sym("i64->ptr"), sym("op")]],
            [sym("iv"), sym("ptr"), [sym("i64->ptr"), sym("ivp")]],
            [
                sym("b0"),
                sym("i64"),
                [sym("or"), [sym("and"), [sym("$x5"), sym("optr"), 0], 252], [sym("-"), sym("pn_len"), 1]]
            ],
            [sym("nonce"), sym("ptr"), [sym("alloca"), 16]],
            [sym("mask"), sym("ptr"), [sym("alloca"), 16]],
            [sym("$x2"), sym("ok"), 0, sym("mc"), 0]
        ],
        [sym("$x4"), sym("optr"), 0, sym("b0")],
        [
            sym("if"),
            [sym("=="), sym("pn_len"), 4],
            [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), [sym("+"), sym("op"), sym("pn_off")]],
                0,
                [sym("bswap32"), [sym("trunc"), sym("i32"), sym("pn")]]
            ],
            [
                sym("$x9"),
                [sym("j"), 0],
                [
                    sym("while"),
                    [sym("<"), sym("j"), sym("pn_len")],
                    [
                        sym("$x4"),
                        [sym("i64->ptr"), [sym("+"), sym("op"), [sym("+"), sym("pn_off"), sym("j")]]],
                        0,
                        [
                            sym("and"),
                            [sym("shr"), sym("pn"), [sym("shl"), [sym("-"), [sym("-"), sym("pn_len"), 1], sym("j")], 3]],
                            255
                        ]
                    ],
                    [sym("$x23"), sym("j"), 1]
                ]
            ]
        ],
        [sym("store"), sym("i32"), sym("nonce"), 0, [sym("load"), sym("i32"), sym("iv"), 0]],
        [
            sym("store"),
            sym("i32"),
            sym("nonce"),
            4,
            [
                sym("trunc"),
                sym("i32"),
                [
                    sym("xor"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("iv"), 4]],
                    [sym("zext"), sym("i64"), [sym("bswap32"), [sym("trunc"), sym("i32"), [sym("shr"), sym("pn"), 32]]]]
                ]
            ]
        ],
        [
            sym("store"),
            sym("i32"),
            sym("nonce"),
            8,
            [
                sym("trunc"),
                sym("i32"),
                [
                    sym("xor"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("iv"), 8]],
                    [sym("zext"), sym("i64"), [sym("bswap32"), [sym("trunc"), sym("i32"), sym("pn")]]]
                ]
            ]
        ],
        [
            sym("if"),
            [
                sym("and"),
                [sym("or"), [sym("=="), sym("suite"), 1], [sym("=="), sym("suite"), 2]],
                [sym("!="), [sym("and"), sym("fl"), 2], 0]
            ],
            [
                sym("let"),
                [[sym("ctx"), sym("ptr"), [sym("alloca"), 112]]],
                [
                    sym("$x3"),
                    sym("ctx"),
                    0,
                    sym("kp"),
                    8,
                    [sym("ptr->i64"), sym("nonce")],
                    16,
                    sym("op"),
                    24,
                    sym("hdr_len"),
                    32,
                    sym("ip"),
                    40,
                    sym("pt_len"),
                    48,
                    [sym("+"), sym("op"), sym("hdr_len")],
                    56,
                    [sym("+"), sym("op"), [sym("+"), sym("hdr_len"), sym("pt_len")]],
                    64,
                    0,
                    72,
                    sym("fl"),
                    80,
                    12,
                    88,
                    sym("cep"),
                    96,
                    sym("cmode"),
                    104,
                    0
                ],
                [
                    sym("set!"),
                    sym("ok"),
                    [sym("call"), "rt_w1d_aes_gcm_hw_cached", sym("ctx"), sym("suite"), sym("cmode"), sym("pt_len")]
                ]
            ],
            [
                sym("set!"),
                sym("ok"),
                [
                    sym("call"),
                    "rt_w1d_sslot_quic_aead",
                    sym("suite"),
                    sym("fl"),
                    sym("kp"),
                    sym("cep"),
                    sym("cmode"),
                    [sym("ptr->i64"), sym("nonce")],
                    sym("op"),
                    sym("hdr_len"),
                    sym("ip"),
                    sym("pt_len"),
                    [sym("+"), sym("op"), sym("hdr_len")],
                    [sym("+"), sym("op"), [sym("+"), sym("hdr_len"), sym("pt_len")]],
                    0
                ]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("ok"), 1],
            [
                sym("$x9"),
                [sym("b0_mask"), [sym("-"), 31, [sym("and"), [sym("shr"), sym("b0"), 3], 16]], sym("c5"), 0],
                [
                    sym("impl"),
                    [sym("x86-64"), [sym("set!"), sym("c5"), 1]],
                    [sym("aarch64"), [sym("set!"), sym("c5"), 1]],
                    [sym("portable"), [sym("set!"), sym("c5"), 0]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("or"), [sym("=="), sym("suite"), 1], [sym("=="), sym("suite"), 2]],
                        [
                            sym("and"),
                            [sym("!="), [sym("and"), sym("fl"), 2], 0],
                            [sym("and"), [sym("!="), sym("c5"), 0], [sym("!="), sym("cep"), 0]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("ectx"), sym("ptr"), [sym("alloca"), 40]]],
                        [
                            sym("$x3"),
                            sym("ectx"),
                            0,
                            sym("hpp"),
                            8,
                            [sym("+"), sym("op"), [sym("+"), sym("pn_off"), 4]],
                            16,
                            [sym("ptr->i64"), sym("mask")],
                            24,
                            [sym("+"), sym("cep"), 1536],
                            32,
                            sym("cmode")
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("suite"), 1],
                            [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ectx")]],
                            [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ectx")]]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_sslot_quic_hp",
                        sym("suite"),
                        sym("fl"),
                        sym("hpp"),
                        sym("cep"),
                        sym("cmode"),
                        [sym("+"), sym("op"), [sym("+"), sym("pn_off"), 4]],
                        [sym("ptr->i64"), sym("mask")]
                    ]
                ],
                [
                    sym("$x4"),
                    sym("optr"),
                    0,
                    [sym("xor"), sym("b0"), [sym("and"), [sym("$x5"), sym("mask"), 0], sym("b0_mask")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("pn_len"), 4],
                    [
                        sym("let"),
                        [[sym("pptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("op"), sym("pn_off")]]]],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("pptr"),
                            0,
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("xor"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("pptr"), 0]],
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("mask"), 1]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("$x9"),
                        [sym("j"), 0],
                        [
                            sym("while"),
                            [sym("<"), sym("j"), sym("pn_len")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("pptr"),
                                        sym("ptr"),
                                        [sym("i64->ptr"), [sym("+"), sym("op"), [sym("+"), sym("pn_off"), sym("j")]]]
                                    ],
                                    [sym("cur"), sym("i64"), [sym("$x5"), sym("pptr"), 0]]
                                ],
                                [
                                    sym("$x4"),
                                    sym("pptr"),
                                    0,
                                    [sym("xor"), sym("cur"), [sym("$x5"), sym("mask"), [sym("+"), 1, sym("j")]]]
                                ]
                            ],
                            [sym("$x23"), sym("j"), 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("impl"),
            [sym("wasm32"), [sym("progn")]],
            [
                sym("portable"),
                [sym("set!"), sym("mc"), [sym("$x6"), [sym("sym-addr"), "rt_multicore_active"], 0]]
            ]
        ],
        [
            sym("if"),
            [
                sym("and"),
                [sym("!="), sym("cep"), 0],
                [sym("or"), [sym("!="), sym("cmode"), 2], [sym("!="), sym("mc"), 0]]
            ],
            [
                sym("if"),
                [sym("and"), [sym("=="), sym("cmode"), 1], [sym("!="), sym("ok"), 1]],
                [sym("call-void"), "rt_w1d_sslot_gcm_abort", sym("cep")],
                [sym("call-void"), "rt_w1d_sslot_gcm_release", sym("cep"), sym("cmode")]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("basep"), [sym("ptr->i64"), sym("rawbuf")]],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rawbuf"), 96]
        ],
        [sym("store-rel"), sym("i64"), sym("nonce"), 0, 0],
        [sym("store-rel"), sym("i64"), sym("nonce"), 8, 0],
        [sym("store-rel"), sym("i64"), sym("mask"), 0, 0],
        [sym("store-rel"), sym("i64"), sym("mask"), 8, 0],
        [sym("ret"), sym("ok")]
    ]]]]

# Zero-allocation QUIC v1 packet seal builtin entrypoints (`secret-slot-quic-1rtt-seal-into`).
# local
def xa_air_rt_w1d_sslot_quic_seal_into():
    return [[sym("routine"), "rt_w1d_sslot_quic_seal_into", [
        [sym("affine"), sym("i64")],
        [sym("pkt"), sym("val")],
        [sym("suitev"), sym("val")],
        [sym("hv"), sym("val")],
        [sym("pnv"), sym("val")],
        [sym("pnoffv"), sym("val")],
        [sym("pnlenv"), sym("val")],
        [sym("pt"), sym("val")],
        [sym("ptlenv"), sym("val")]
    ], sym("->"), [sym("val")], [
        sym("$x9"),
        [
            sym("dw"),
            [sym("val->i64"), sym("pkt")],
            sym("sw"),
            [sym("val->i64"), sym("pt")],
            sym("ws"),
            [sym("val->i64"), sym("suitev")],
            sym("wh"),
            [sym("val->i64"), sym("hv")],
            sym("wo"),
            [sym("val->i64"), sym("pnoffv")],
            sym("wl"),
            [sym("val->i64"), sym("pnlenv")],
            sym("wpl"),
            [sym("val->i64"), sym("ptlenv")]
        ],
        [sym("$x16"), [sym("!="), [sym("and"), sym("dw"), 7], 5], "rt_w1d_err_not_u8v_val", sym("dw")],
        [
            sym("$x16"),
            [sym("!="), [sym("and"), [sym("$x6"), sym("dw"), -5], 248], 248],
            "rt_w1d_err_not_u8v_val",
            sym("dw")
        ],
        [sym("$x16"), [sym("!="), [sym("and"), sym("sw"), 7], 5], "rt_w1d_err_not_u8v_val", sym("sw")],
        [
            sym("$x16"),
            [sym("!="), [sym("and"), [sym("$x6"), sym("sw"), -5], 248], 248],
            "rt_w1d_err_not_u8v_val",
            sym("sw")
        ],
        [
            sym("$x11"),
            [
                sym("!="),
                [
                    sym("and"),
                    [
                        sym("or"),
                        [sym("or"), sym("ws"), sym("wh")],
                        [sym("or"), [sym("or"), sym("wo"), sym("wl")], sym("wpl")]
                    ],
                    7
                ],
                0
            ],
            [sym("call-void"), "rt_err_not_num"],
            [sym("ret"), [None]]
        ],
        [
            sym("$x8"),
            [
                sym("pn"),
                [sym("call"), "rt_w1d_val_to_i64", sym("pnv")],
                sym("suite"),
                [sym("sar"), sym("ws"), 3],
                sym("h"),
                [sym("sar"), sym("wh"), 3],
                sym("pn_off"),
                [sym("sar"), sym("wo"), 3],
                sym("pn_len"),
                [sym("sar"), sym("wl"), 3],
                sym("pt_len"),
                [sym("sar"), sym("wpl"), 3],
                sym("dlen"),
                [sym("$x6"), sym("dw"), 3],
                sym("srclen"),
                [sym("$x6"), sym("sw"), 3],
                sym("same"),
                [sym("if"), [sym("=="), sym("dw"), sym("sw")], 1, 0],
                sym("u32lim"),
                [sym("shl"), 1, 32]
            ],
            [
                sym("$x11"),
                [
                    sym("or"),
                    [sym("<"), sym("suite"), 1],
                    [sym(">"), sym("suite"), 3],
                    [sym("<"), sym("pn"), 0],
                    [sym(">="), sym("pn"), [sym("shl"), 1, 62]]
                ],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [None]]
            ],
            [
                sym("$x16"),
                [
                    sym("or"),
                    [sym("<"), sym("pn_off"), 1],
                    [sym("<"), sym("pn_len"), 1],
                    [sym(">"), sym("pn_len"), 4],
                    [sym("<"), sym("pt_len"), 0],
                    [sym("<"), [sym("+"), sym("pn_len"), sym("pt_len")], 4]
                ],
                "rt_prim_oob_val"
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym(">="), sym("pt_len"), sym("u32lim")],
                    [sym(">"), sym("pn_off"), [sym("-"), sym("dlen"), sym("pn_len")]]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("pt_len"), sym("u32lim")],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
                        [sym("ret"), [None]]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ]
            ],
            [
                sym("$x9"),
                [sym("hdr_len"), [sym("+"), sym("pn_off"), sym("pn_len")]],
                [
                    sym("$x11"),
                    [sym(">="), sym("hdr_len"), sym("u32lim")],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("<"), [sym("-"), sym("dlen"), sym("hdr_len")], 16],
                        [sym(">"), sym("pt_len"), [sym("-"), [sym("-"), sym("dlen"), sym("hdr_len")], 16]]
                    ],
                    "rt_prim_oob_val"
                ],
                [
                    sym("$x13"),
                    sym("same"),
                    [sym("$x16"), [sym(">"), sym("pt_len"), sym("srclen")], "rt_prim_oob_val"],
                    [
                        sym("$x16"),
                        [sym(">"), sym("pt_len"), [sym("-"), sym("srclen"), sym("hdr_len")]],
                        "rt_prim_oob_val"
                    ]
                ],
                [
                    sym("$x9"),
                    [
                        sym("sb"),
                        [sym("tc-load"), sym("sandbox")],
                        sym("reuse"),
                        0,
                        sym("obj"),
                        0,
                        sym("dobj"),
                        [sym("-"), [sym("val->i64"), sym("pkt")], 5]
                    ],
                    [
                        sym("$x15"),
                        [
                            sym("and"),
                            [sym("!="), sym("affine"), 0],
                            [sym("!="), sym("sb"), 2],
                            [
                                sym("or"),
                                [
                                    sym("and"),
                                    [sym("=="), [sym("tc-load"), sym("arena-base")], 0],
                                    [
                                        sym("and"),
                                        [sym("u>="), sym("dobj"), [sym("tc-load"), sym("nursery-start")]],
                                        [sym("u<"), sym("dobj"), [sym("tc-load"), sym("nursery-end")]]
                                    ]
                                ],
                                [sym("=="), [sym("call"), "rt_w1d_vec_writable", sym("dobj")], 1]
                            ]
                        ],
                        sym("reuse"),
                        1
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sb"), 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [
                                sym("+"),
                                [sym("+"), 2, [sym("shr"), [sym("+"), sym("hdr_len"), sym("pt_len")], 4]],
                                [sym("$x13"), sym("reuse"), [sym("shr"), [sym("and"), [sym("+"), sym("dlen"), 23], -8], 6], 0]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("reuse"), 1],
                        [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("pkt")], 5]],
                        [
                            sym("$x9"),
                            [sym("total"), [sym("and"), [sym("+"), sym("dlen"), 23], -8]],
                            [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                            [
                                sym("$x9"),
                                [sym("dsrc"), [sym("-"), [sym("val->i64"), sym("pkt")], 5]],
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
                                    [sym("and"), [sym("$x6"), sym("dsrc"), 0], -5]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("obj"), 5]]],
                            [
                                sym("$x2"),
                                sym("ip"),
                                [
                                    sym("+"),
                                    [sym("+"), [sym("val->i64"), sym("pt")], 11],
                                    [sym("if"), [sym("=="), sym("same"), 1], sym("hdr_len"), 0]
                                ],
                                sym("op"),
                                [sym("+"), [sym("val->i64"), sym("res")], 11],
                                sym("rc"),
                                [
                                    sym("call"),
                                    "rt_w1d_sslot_quic_seal_exec",
                                    sym("suite"),
                                    sym("h"),
                                    sym("pn"),
                                    sym("pn_off"),
                                    sym("pn_len"),
                                    sym("ip"),
                                    sym("pt_len"),
                                    sym("op")
                                ]
                            ]
                        ],
                        [
                            sym("$x11"),
                            [sym("!="), sym("rc"), 1],
                            [
                                sym("$x13"),
                                sym("rc"),
                                [
                                    sym("call-void"),
                                    "rt_w1d_sslot_zero_bytes",
                                    [sym("i64->ptr"), sym("op")],
                                    [sym("+"), sym("hdr_len"), [sym("+"), sym("pt_len"), 16]]
                                ]
                            ],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                            [sym("ret"), [None]]
                        ],
                        [sym("ret"), sym("res")]
                    ]
                ]
            ]
        ]
    ]], [
        sym("routine"),
        "rt_b_secret_slot_quic_1rtt_seal_into",
        [
            [sym("pkt"), sym("val")],
            [sym("suite"), sym("val")],
            [sym("h"), sym("val")],
            [sym("pn"), sym("val")],
            [sym("pnoff"), sym("val")],
            [sym("pnlen"), sym("val")],
            [sym("pt"), sym("val")],
            [sym("ptlen"), sym("val")]
        ],
        sym("val"),
        [
            sym("tailcall"),
            "rt_w1d_sslot_quic_seal_into",
            0,
            sym("pkt"),
            sym("suite"),
            sym("h"),
            sym("pn"),
            sym("pnoff"),
            sym("pnlen"),
            sym("pt"),
            sym("ptlen")
        ]
    ], [
        sym("routine"),
        "rt_fbip_secret_slot_quic_1rtt_seal_into",
        [
            [sym("pkt"), sym("val")],
            [sym("suite"), sym("val")],
            [sym("h"), sym("val")],
            [sym("pn"), sym("val")],
            [sym("pnoff"), sym("val")],
            [sym("pnlen"), sym("val")],
            [sym("pt"), sym("val")],
            [sym("ptlen"), sym("val")]
        ],
        sym("val"),
        [
            sym("tailcall"),
            "rt_w1d_sslot_quic_seal_into",
            1,
            sym("pkt"),
            sym("suite"),
            sym("h"),
            sym("pn"),
            sym("pnoff"),
            sym("pnlen"),
            sym("pt"),
            sym("ptlen")
        ]
    ]]

# Raw-pointer QUIC v1 packet open executor (`rt_w1d_sslot_quic_open_exec`).
# local
def xa_air_rt_w1d_sslot_quic_open_exec():
    return [[sym("routine"), "rt_w1d_sslot_quic_open_exec", [
        [
            sym("$x7"),
            sym("suite"),
            sym("h"),
            sym("largest"),
            sym("pn_off"),
            sym("sp"),
            sym("op"),
            sym("pkt_len")
        ]
    ], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard"), sym("noinline")], [sym("let*"), [
        [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]],
        [sym("rawbuf"), sym("ptr"), [sym("alloca"), 96]],
        [sym("info"), sym("ptr"), [sym("alloca"), 24]],
        [
            sym("acq"),
            sym("i64"),
            [
                sym("call"),
                "rt_w1d_sslot_quic_acquire",
                sym("h"),
                sym("suite"),
                sym("fl"),
                sym("rawbuf"),
                sym("info")
            ]
        ]
    ], [sym("$x14"), [sym("<"), sym("acq"), 0], -1], [sym("let*"), [
        [
            sym("$x2"),
            sym("cep"),
            [sym("load"), sym("i64"), sym("info"), 0],
            sym("cmode"),
            [sym("load"), sym("i64"), sym("info"), 8],
            sym("basep"),
            [sym("load"), sym("i64"), sym("info"), 16],
            sym("kl"),
            [sym("if"), [sym("=="), sym("suite"), 1], 16, 32],
            sym("kp"),
            [sym("if"), [sym("=="), sym("cmode"), 2], 0, sym("basep")],
            sym("ivp"),
            [
                sym("if"),
                [sym("=="), sym("cmode"), 2],
                [sym("+"), sym("cep"), 40],
                [sym("+"), sym("basep"), sym("kl")]
            ],
            sym("hpp"),
            [
                sym("if"),
                [sym("=="), sym("cmode"), 2],
                [sym("+"), sym("cep"), 1600],
                [sym("+"), sym("basep"), [sym("+"), sym("kl"), 12]]
            ]
        ],
        [sym("nonce"), sym("ptr"), [sym("alloca"), 16]],
        [sym("mask"), sym("ptr"), [sym("alloca"), 16]],
        [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("sp")]],
        [sym("optr"), sym("ptr"), [sym("i64->ptr"), sym("op")]],
        [sym("iv"), sym("ptr"), [sym("i64->ptr"), sym("ivp")]],
        [sym("c5"), sym("i64"), 0]
    ], [
        sym("impl"),
        [sym("x86-64"), [sym("set!"), sym("c5"), 1]],
        [sym("aarch64"), [sym("set!"), sym("c5"), 1]],
        [sym("portable"), [sym("set!"), sym("c5"), 0]]
    ], [
        sym("if"),
        [
            sym("and"),
            [sym("or"), [sym("=="), sym("suite"), 1], [sym("=="), sym("suite"), 2]],
            [
                sym("and"),
                [sym("!="), [sym("and"), sym("fl"), 2], 0],
                [sym("and"), [sym("!="), sym("c5"), 0], [sym("!="), sym("cep"), 0]]
            ]
        ],
        [
            sym("let"),
            [[sym("ectx"), sym("ptr"), [sym("alloca"), 40]]],
            [
                sym("$x3"),
                sym("ectx"),
                0,
                sym("hpp"),
                8,
                [sym("+"), sym("sp"), [sym("+"), sym("pn_off"), 4]],
                16,
                [sym("ptr->i64"), sym("mask")],
                24,
                [sym("+"), sym("cep"), 1536],
                32,
                sym("cmode")
            ],
            [
                sym("if"),
                [sym("=="), sym("suite"), 1],
                [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ectx")]],
                [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ectx")]]
            ]
        ],
        [
            sym("call-void"),
            "rt_w1d_sslot_quic_hp",
            sym("suite"),
            sym("fl"),
            sym("hpp"),
            sym("cep"),
            sym("cmode"),
            [sym("+"), sym("sp"), [sym("+"), sym("pn_off"), 4]],
            [sym("ptr->i64"), sym("mask")]
        ]
    ], [
        sym("$x8"),
        [
            sym("prot_b0"),
            [sym("$x5"), sym("sptr"), 0],
            sym("b0_mask"),
            [sym("-"), 31, [sym("and"), [sym("shr"), sym("prot_b0"), 3], 16]],
            sym("b0"),
            [sym("xor"), sym("prot_b0"), [sym("and"), [sym("$x5"), sym("mask"), 0], sym("b0_mask")]],
            sym("pn_len"),
            [sym("+"), [sym("and"), sym("b0"), 3], 1],
            sym("hdr_len"),
            [sym("+"), sym("pn_off"), sym("pn_len")],
            sym("pt_len"),
            [sym("-"), [sym("-"), sym("pkt_len"), sym("hdr_len")], 16],
            sym("trunc_pn"),
            0
        ],
        [
            sym("if"),
            [sym("and"), [sym("!="), sym("op"), sym("sp")], [sym(">"), sym("pn_off"), 1]],
            [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("op"), 1]],
                [sym("i64->ptr"), [sym("+"), sym("sp"), 1]],
                [sym("-"), sym("pn_off"), 1]
            ]
        ],
        [sym("$x4"), sym("optr"), 0, sym("b0")],
        [
            sym("if"),
            [sym("=="), sym("pn_len"), 4],
            [
                sym("let"),
                [
                    [
                        sym("pnb32"),
                        sym("i32"),
                        [
                            sym("trunc"),
                            sym("i32"),
                            [
                                sym("xor"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("sp"), sym("pn_off")]], 0]
                                ],
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("mask"), 1]]
                            ]
                        ]
                    ]
                ],
                [sym("store"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("op"), sym("pn_off")]], 0, sym("pnb32")],
                [sym("set!"), sym("trunc_pn"), [sym("zext"), sym("i64"), [sym("bswap32"), sym("pnb32")]]]
            ],
            [
                sym("$x9"),
                [sym("j"), 0],
                [
                    sym("while"),
                    [sym("<"), sym("j"), sym("pn_len")],
                    [
                        sym("$x9"),
                        [
                            sym("pnb"),
                            [
                                sym("xor"),
                                [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("+"), sym("pn_off"), sym("j")]]], 0],
                                [sym("$x5"), sym("mask"), [sym("+"), 1, sym("j")]]
                            ]
                        ],
                        [sym("set!"), sym("trunc_pn"), [sym("or"), [sym("shl"), sym("trunc_pn"), 8], sym("pnb")]],
                        [
                            sym("$x4"),
                            [sym("i64->ptr"), [sym("+"), sym("op"), [sym("+"), sym("pn_off"), sym("j")]]],
                            0,
                            sym("pnb")
                        ]
                    ],
                    [sym("$x23"), sym("j"), 1]
                ]
            ]
        ],
        [
            sym("$x8"),
            [
                sym("full_pn"),
                [sym("call"), "rt_w1d_sslot_quic_decode_pn", sym("largest"), sym("trunc_pn"), sym("pn_len")],
                sym("ok"),
                0,
                sym("aead_ran"),
                0,
                sym("mc"),
                0
            ],
            [
                sym("$x11"),
                [sym("and"), [sym(">="), sym("full_pn"), 0], [sym("<"), sym("full_pn"), [sym("shl"), 1, 62]]],
                [sym("store"), sym("i32"), sym("nonce"), 0, [sym("load"), sym("i32"), sym("iv"), 0]],
                [
                    sym("store"),
                    sym("i32"),
                    sym("nonce"),
                    4,
                    [
                        sym("trunc"),
                        sym("i32"),
                        [
                            sym("xor"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("iv"), 4]],
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("bswap32"), [sym("trunc"), sym("i32"), [sym("shr"), sym("full_pn"), 32]]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("nonce"),
                    8,
                    [
                        sym("trunc"),
                        sym("i32"),
                        [
                            sym("xor"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("iv"), 8]],
                            [sym("zext"), sym("i64"), [sym("bswap32"), [sym("trunc"), sym("i32"), sym("full_pn")]]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("or"), [sym("=="), sym("suite"), 1], [sym("=="), sym("suite"), 2]],
                        [sym("!="), [sym("and"), sym("fl"), 2], 0]
                    ],
                    [
                        sym("let"),
                        [[sym("ctx"), sym("ptr"), [sym("alloca"), 112]]],
                        [
                            sym("$x3"),
                            sym("ctx"),
                            0,
                            sym("kp"),
                            8,
                            [sym("ptr->i64"), sym("nonce")],
                            16,
                            sym("op"),
                            24,
                            sym("hdr_len"),
                            32,
                            [sym("+"), sym("sp"), sym("hdr_len")],
                            40,
                            sym("pt_len"),
                            48,
                            [sym("+"), sym("op"), sym("hdr_len")],
                            56,
                            [sym("+"), sym("sp"), [sym("+"), sym("hdr_len"), sym("pt_len")]],
                            64,
                            1,
                            72,
                            sym("fl"),
                            80,
                            12,
                            88,
                            sym("cep"),
                            96,
                            sym("cmode"),
                            104,
                            0
                        ],
                        [
                            sym("set!"),
                            sym("ok"),
                            [sym("call"), "rt_w1d_aes_gcm_hw_cached", sym("ctx"), sym("suite"), sym("cmode"), sym("pt_len")]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("ok"),
                        [
                            sym("call"),
                            "rt_w1d_sslot_quic_aead",
                            sym("suite"),
                            sym("fl"),
                            sym("kp"),
                            sym("cep"),
                            sym("cmode"),
                            [sym("ptr->i64"), sym("nonce")],
                            sym("op"),
                            sym("hdr_len"),
                            [sym("+"), sym("sp"), sym("hdr_len")],
                            sym("pt_len"),
                            [sym("+"), sym("op"), sym("hdr_len")],
                            [sym("+"), sym("sp"), [sym("+"), sym("hdr_len"), sym("pt_len")]],
                            1
                        ]
                    ]
                ],
                [sym("set!"), sym("aead_ran"), 1]
            ],
            [
                sym("impl"),
                [sym("wasm32"), [sym("progn")]],
                [
                    sym("portable"),
                    [sym("set!"), sym("mc"), [sym("$x6"), [sym("sym-addr"), "rt_multicore_active"], 0]]
                ]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), sym("cep"), 0],
                    [sym("or"), [sym("!="), sym("cmode"), 2], [sym("!="), sym("mc"), 0]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("cmode"), 1], [sym("=="), sym("aead_ran"), 0]],
                    [sym("call-void"), "rt_w1d_sslot_gcm_abort", sym("cep")],
                    [sym("call-void"), "rt_w1d_sslot_gcm_release", sym("cep"), sym("cmode")]
                ]
            ],
            [
                sym("if"),
                [sym("=="), sym("basep"), [sym("ptr->i64"), sym("rawbuf")]],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rawbuf"), 96]
            ],
            [sym("store-rel"), sym("i64"), sym("nonce"), 0, 0],
            [sym("store-rel"), sym("i64"), sym("nonce"), 8, 0],
            [sym("store-rel"), sym("i64"), sym("mask"), 0, 0],
            [sym("store-rel"), sym("i64"), sym("mask"), 8, 0],
            [
                sym("$x11"),
                [sym("=="), sym("ok"), 1],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("op"), [sym("-"), sym("pkt_len"), 16]]],
                    0,
                    sym("full_pn")
                ],
                [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), sym("op"), [sym("-"), sym("pkt_len"), 8]]],
                    0,
                    [sym("trunc"), sym("i32"), sym("hdr_len")]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), sym("op"), [sym("-"), sym("pkt_len"), 4]]],
                    0,
                    [sym("trunc"), sym("i32"), sym("pt_len")]
                ],
                [sym("ret"), 1]
            ],
            [sym("call-void"), "rt_w1d_sslot_zero_bytes", sym("optr"), sym("pkt_len")],
            [sym("ret"), 0]
        ]
    ]]]]]

# Zero-allocation QUIC v1 packet open builtin entrypoints (`secret-slot-quic-1rtt-open-into`).
# local
def xa_air_rt_w1d_sslot_quic_open_into():
    return [[
        sym("routine"),
        "rt_w1d_sslot_quic_open_into",
        [
            [sym("affine"), sym("i64")],
            [sym("dst"), sym("val")],
            [sym("suitev"), sym("val")],
            [sym("hv"), sym("val")],
            [sym("largestv"), sym("val")],
            [sym("pnoffv"), sym("val")],
            [sym("pkt"), sym("val")],
            [sym("pktlenv"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("$x9"),
            [
                sym("dw"),
                [sym("val->i64"), sym("dst")],
                sym("sw"),
                [sym("val->i64"), sym("pkt")],
                sym("ws"),
                [sym("val->i64"), sym("suitev")],
                sym("wh"),
                [sym("val->i64"), sym("hv")],
                sym("wo"),
                [sym("val->i64"), sym("pnoffv")],
                sym("wl"),
                [sym("val->i64"), sym("pktlenv")]
            ],
            [sym("$x16"), [sym("!="), [sym("and"), sym("dw"), 7], 5], "rt_w1d_err_not_u8v_val", sym("dw")],
            [
                sym("$x16"),
                [sym("!="), [sym("and"), [sym("$x6"), sym("dw"), -5], 248], 248],
                "rt_w1d_err_not_u8v_val",
                sym("dw")
            ],
            [sym("$x16"), [sym("!="), [sym("and"), sym("sw"), 7], 5], "rt_w1d_err_not_u8v_val", sym("sw")],
            [
                sym("$x16"),
                [sym("!="), [sym("and"), [sym("$x6"), sym("sw"), -5], 248], 248],
                "rt_w1d_err_not_u8v_val",
                sym("sw")
            ],
            [
                sym("$x11"),
                [
                    sym("!="),
                    [sym("and"), [sym("or"), [sym("or"), sym("ws"), sym("wh")], [sym("or"), sym("wo"), sym("wl")]], 7],
                    0
                ],
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), [None]]
            ],
            [
                sym("$x8"),
                [
                    sym("largest"),
                    [sym("call"), "rt_w1d_val_to_i64", sym("largestv")],
                    sym("suite"),
                    [sym("sar"), sym("ws"), 3],
                    sym("h"),
                    [sym("sar"), sym("wh"), 3],
                    sym("pn_off"),
                    [sym("sar"), sym("wo"), 3],
                    sym("pkt_len"),
                    [sym("sar"), sym("wl"), 3],
                    sym("dlen"),
                    [sym("$x6"), sym("dw"), 3],
                    sym("srclen"),
                    [sym("$x6"), sym("sw"), 3],
                    sym("u32lim"),
                    [sym("shl"), 1, 32]
                ],
                [
                    sym("$x11"),
                    [
                        sym("or"),
                        [sym("<"), sym("suite"), 1],
                        [sym(">"), sym("suite"), 3],
                        [sym("<"), sym("largest"), -1],
                        [sym(">="), sym("largest"), [sym("shl"), 1, 62]]
                    ],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("<"), sym("pn_off"), 1],
                        [sym("<"), sym("pkt_len"), 0],
                        [sym(">"), sym("pkt_len"), sym("srclen")],
                        [sym(">"), sym("pkt_len"), sym("dlen")]
                    ],
                    "rt_prim_oob_val"
                ],
                [
                    sym("$x11"),
                    [
                        sym("or"),
                        [sym(">="), sym("pn_off"), [sym("-"), sym("u32lim"), 4]],
                        [sym(">="), sym("pkt_len"), sym("u32lim")]
                    ],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("sb"),
                        [sym("tc-load"), sym("sandbox")],
                        sym("reuse"),
                        0,
                        sym("obj"),
                        0,
                        sym("dobj"),
                        [sym("-"), [sym("val->i64"), sym("dst")], 5]
                    ],
                    [
                        sym("$x15"),
                        [
                            sym("and"),
                            [sym("!="), sym("affine"), 0],
                            [sym("!="), sym("sb"), 2],
                            [
                                sym("or"),
                                [
                                    sym("and"),
                                    [sym("=="), [sym("tc-load"), sym("arena-base")], 0],
                                    [
                                        sym("and"),
                                        [sym("u>="), sym("dobj"), [sym("tc-load"), sym("nursery-start")]],
                                        [sym("u<"), sym("dobj"), [sym("tc-load"), sym("nursery-end")]]
                                    ]
                                ],
                                [sym("=="), [sym("call"), "rt_w1d_vec_writable", sym("dobj")], 1]
                            ]
                        ],
                        sym("reuse"),
                        1
                    ],
                    [
                        sym("$x11"),
                        [
                            sym("or"),
                            [sym("<"), sym("pkt_len"), 21],
                            [sym(">"), sym("pn_off"), [sym("-"), sym("pkt_len"), 20]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("reuse"), 1], [sym(">"), sym("pkt_len"), 0]],
                            [
                                sym("call-void"),
                                "rt_w1d_sslot_zero_bytes",
                                [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("dst")], 11]],
                                sym("pkt_len")
                            ]
                        ],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sb"), 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [
                                sym("+"),
                                [sym("+"), 2, [sym("shr"), sym("pkt_len"), 4]],
                                [sym("$x13"), sym("reuse"), [sym("shr"), [sym("and"), [sym("+"), sym("dlen"), 23], -8], 6], 0]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("reuse"), 1],
                        [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("dst")], 5]],
                        [
                            sym("$x9"),
                            [sym("total"), [sym("and"), [sym("+"), sym("dlen"), 23], -8]],
                            [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                            [
                                sym("$x9"),
                                [sym("dsrc"), [sym("-"), [sym("val->i64"), sym("dst")], 5]],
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
                                    [sym("and"), [sym("$x6"), sym("dsrc"), 0], -5]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("obj"), 5]]],
                            [
                                sym("$x2"),
                                sym("sp"),
                                [sym("+"), [sym("val->i64"), sym("pkt")], 11],
                                sym("op"),
                                [sym("+"), [sym("val->i64"), sym("res")], 11],
                                sym("rc"),
                                [
                                    sym("call"),
                                    "rt_w1d_sslot_quic_open_exec",
                                    sym("suite"),
                                    sym("h"),
                                    sym("largest"),
                                    sym("pn_off"),
                                    sym("sp"),
                                    sym("op"),
                                    sym("pkt_len")
                                ]
                            ]
                        ],
                        [
                            sym("$x11"),
                            [sym("<"), sym("rc"), 0],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                            [sym("ret"), [None]]
                        ],
                        [sym("$x14"), [sym("=="), sym("rc"), 1], sym("res")],
                        [sym("ret"), [None]]
                    ]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_b_secret_slot_quic_1rtt_open_into",
        [
            [sym("dst"), sym("val")],
            [sym("suite"), sym("val")],
            [sym("h"), sym("val")],
            [sym("largest"), sym("val")],
            [sym("pnoff"), sym("val")],
            [sym("pkt"), sym("val")],
            [sym("pktlen"), sym("val")]
        ],
        sym("val"),
        [
            sym("tailcall"),
            "rt_w1d_sslot_quic_open_into",
            0,
            sym("dst"),
            sym("suite"),
            sym("h"),
            sym("largest"),
            sym("pnoff"),
            sym("pkt"),
            sym("pktlen")
        ]
    ], [
        sym("routine"),
        "rt_fbip_secret_slot_quic_1rtt_open_into",
        [
            [sym("dst"), sym("val")],
            [sym("suite"), sym("val")],
            [sym("h"), sym("val")],
            [sym("largest"), sym("val")],
            [sym("pnoff"), sym("val")],
            [sym("pkt"), sym("val")],
            [sym("pktlen"), sym("val")]
        ],
        sym("val"),
        [
            sym("tailcall"),
            "rt_w1d_sslot_quic_open_into",
            1,
            sym("dst"),
            sym("suite"),
            sym("h"),
            sym("largest"),
            sym("pnoff"),
            sym("pkt"),
            sym("pktlen")
        ]
    ]]

# Pre-expanded HW AES-GCM cache-HIT dispatcher + fast SecretSlot AES-128/256-ECB raw and string builtins.
# local
def xa_air_rt_w1d_sslot_ecb_routines():
    return [[
        sym("routine"),
        "rt_w1d_aes_gcm_hw_cached",
        [[sym("ctx"), sym("ptr")], [sym("$x7"), sym("alg"), sym("cmode"), sym("plen")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
            sym("impl"),
            [
                sym("x86-64"),
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("cmode"), 2], [sym("<"), sym("plen"), 256]],
                    [
                        sym("if"),
                        [sym("=="), sym("alg"), 1],
                        [sym("ret"), [sym("call"), "rt_aead_aes128_gcm_fast_hw", [sym("ptr->i64"), sym("ctx")]]],
                        [sym("ret"), [sym("call"), "rt_aead_aes256_gcm_fast_hw", [sym("ptr->i64"), sym("ctx")]]]
                    ]
                ]
            ],
            [sym("portable"), [sym("progn")]]
        ],
        [
            sym("if"),
            [sym("=="), sym("alg"), 1],
            [sym("ret"), [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("ctx")]]],
            [sym("ret"), [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("ctx")]]]
        ]
    ], [
        sym("routine"),
        "rt_w1d_sslot_ecb_exec_slow",
        [[sym("$x7"), sym("alg"), sym("h"), sym("fl"), sym("bp"), sym("op")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline")],
        [
            sym("let"),
            [
                [
                    sym("$x2"),
                    sym("wantk"),
                    [sym("if"), [sym("=="), sym("alg"), 5], 16, 32],
                    sym("nr"),
                    [sym("if"), [sym("=="), sym("alg"), 5], 10, 14]
                ],
                [sym("kbuf"), sym("ptr"), [sym("alloca"), 96]],
                [sym("info"), sym("ptr"), [sym("alloca"), 16]],
                [sym("c5"), sym("i64"), 0]
            ],
            [
                sym("impl"),
                [sym("x86-64"), [sym("set!"), sym("c5"), 1]],
                [sym("aarch64"), [sym("set!"), sym("c5"), 1]],
                [sym("portable"), [sym("set!"), sym("c5"), 0]]
            ],
            [
                sym("if"),
                [sym("and"), [sym("!="), [sym("and"), sym("fl"), 2], 0], [sym("!="), sym("c5"), 0]],
                [
                    sym("$x9"),
                    [
                        sym("klen"),
                        [sym("call"), "rt_w1d_sslot_gcm_acquire", sym("h"), sym("alg"), sym("fl"), sym("kbuf"), sym("info")]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), sym("klen"), sym("wantk")],
                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                        [sym("ret"), -1]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("$x2"),
                                sym("cep"),
                                [sym("load"), sym("i64"), sym("info"), 0],
                                sym("cmode"),
                                [sym("load"), sym("i64"), sym("info"), 8]
                            ],
                            [sym("ctx"), sym("ptr"), [sym("alloca"), 40]],
                            [sym("mc"), sym("i64"), 0]
                        ],
                        [
                            sym("$x3"),
                            sym("ctx"),
                            0,
                            [sym("ptr->i64"), sym("kbuf")],
                            8,
                            sym("bp"),
                            16,
                            sym("op"),
                            24,
                            sym("cep"),
                            32,
                            sym("cmode")
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("alg"), 5],
                            [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]],
                            [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
                        ],
                        [
                            sym("impl"),
                            [sym("wasm32"), [sym("progn")]],
                            [
                                sym("portable"),
                                [sym("set!"), sym("mc"), [sym("$x6"), [sym("sym-addr"), "rt_multicore_active"], 0]]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("cep"), 0],
                                [sym("or"), [sym("!="), sym("cmode"), 2], [sym("!="), sym("mc"), 0]]
                            ],
                            [sym("call-void"), "rt_w1d_sslot_gcm_release", sym("cep"), sym("cmode")]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("cmode"), 2],
                            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 32]
                        ],
                        [sym("ret"), 1]
                    ]
                ]
            ],
            [
                sym("$x9"),
                [sym("kp"), [sym("call"), "rt_w1d_sslot_borrow", sym("h"), sym("wantk"), sym("kbuf")]],
                [sym("$x14"), [sym("=="), sym("kp"), 0], -1],
                [
                    sym("$x12"),
                    [sym("and"), sym("fl"), 2],
                    [
                        sym("let"),
                        [[sym("ctx"), sym("ptr"), [sym("alloca"), 40]]],
                        [sym("$x3"), sym("ctx"), 0, sym("kp"), 8, sym("bp"), 16, sym("op"), 24, 0, 32, 0],
                        [
                            sym("if"),
                            [sym("=="), sym("alg"), 5],
                            [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]],
                            [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1d_aes_ecb_enc_sw_run", sym("kp"), sym("nr"), sym("bp"), sym("op")],
                        [sym("call-void"), "rt_w1d_aes_scrub_stack"]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("kp"), [sym("ptr->i64"), sym("kbuf")]],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 32]
                ],
                [sym("ret"), 1]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1d_sslot_ecb_exec",
        [[sym("$x7"), sym("alg"), sym("h"), sym("bp"), sym("op"), sym("olen")]],
        sym("i64"),
        [sym("$x14"), [sym("<="), sym("h"), 0], -1],
        [
            sym("$x8"),
            [
                sym("f0"),
                [
                    sym("load-acq"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aead_hw_flags"]]],
                    0
                ],
                sym("fl"),
                [sym("$x12"), sym("f0"), sym("f0"), [sym("call"), "rt_w1d_aead_hw_flags"]],
                sym("fast_arch"),
                0,
                sym("mc"),
                1
            ],
            [
                sym("impl"),
                [sym("x86-64"), [sym("set!"), sym("fast_arch"), 1]],
                [sym("aarch64"), [sym("set!"), sym("fast_arch"), 1]],
                [sym("portable"), [sym("set!"), sym("fast_arch"), 0]]
            ],
            [
                sym("impl"),
                [sym("wasm32"), [sym("progn")]],
                [
                    sym("portable"),
                    [sym("set!"), sym("mc"), [sym("$x6"), [sym("sym-addr"), "rt_multicore_active"], 0]]
                ]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), sym("fast_arch"), 0],
                    [sym("=="), sym("mc"), 0],
                    [sym("!="), [sym("and"), sym("fl"), 2], 0]
                ],
                [
                    sym("let*"),
                    [
                        [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
                        [
                            sym("$x2"),
                            sym("ctbl"),
                            [sym("load-acq"), sym("i64"), sym("hdr"), 32],
                            sym("tbl"),
                            [sym("load-acq"), sym("i64"), sym("hdr"), 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("ctbl"), 0], [sym("!="), sym("tbl"), 0]],
                        [
                            sym("$x9"),
                            [sym("sh"), 0],
                            [
                                sym("impl"),
                                [sym("wasm32"), [sym("progn")]],
                                [
                                    sym("portable"),
                                    [
                                        sym("$x9"),
                                        [sym("b"), [sym("tc-load"), sym("base")]],
                                        [
                                            sym("set!"),
                                            sym("sh"),
                                            [sym("and"), [sym("+"), [sym("shr"), sym("b"), 14], [sym("shr"), sym("b"), 18]], 15]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("ep"),
                                        sym("i64"),
                                        [
                                            sym("+"),
                                            [sym("+"), sym("ctbl"), [sym("shl"), sym("sh"), 15]],
                                            [sym("shl"), [sym("and"), [sym("+"), sym("h"), sym("alg")], 15], 11]
                                        ]
                                    ],
                                    [sym("e"), sym("ptr"), [sym("i64->ptr"), sym("ep")]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), [sym("load"), sym("i64"), sym("e"), 0], sym("h")],
                                        [sym("=="), [sym("load"), sym("i64"), sym("e"), 8], sym("alg")],
                                        [sym("=="), [sym("load"), sym("i64"), sym("e"), 24], sym("fl")],
                                        [sym("=="), [sym("load"), sym("i64"), sym("e"), 16], 2]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("sp"),
                                                sym("ptr"),
                                                [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 4095], 7]]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0], [sym("shr"), sym("h"), 12]],
                                            [
                                                sym("let"),
                                                [[sym("ctx"), sym("ptr"), [sym("alloca"), 40]]],
                                                [
                                                    sym("$x3"),
                                                    sym("ctx"),
                                                    0,
                                                    0,
                                                    8,
                                                    sym("bp"),
                                                    16,
                                                    sym("op"),
                                                    24,
                                                    sym("ep"),
                                                    32,
                                                    [sym("if"), [sym("=="), sym("olen"), 5], 6, 2]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("alg"), 5],
                                                    [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]],
                                                    [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
                                                ],
                                                [sym("ret"), 1]
                                            ],
                                            [sym("ret"), -1]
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
                [sym("=="), sym("olen"), 16],
                [
                    sym("tailcall"),
                    "rt_w1d_sslot_ecb_exec_slow",
                    sym("alg"),
                    sym("h"),
                    sym("fl"),
                    sym("bp"),
                    sym("op")
                ],
                [
                    sym("let*"),
                    [
                        [sym("tmp"), sym("ptr"), [sym("alloca"), 16]],
                        [
                            sym("rc"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_w1d_sslot_ecb_exec_slow",
                                sym("alg"),
                                sym("h"),
                                sym("fl"),
                                sym("bp"),
                                [sym("ptr->i64"), sym("tmp")]
                            ]
                        ]
                    ],
                    [
                        sym("$x11"),
                        [sym("<"), sym("rc"), 0],
                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 16],
                        [sym("ret"), -1]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("op")],
                        0,
                        [sym("load"), sym("i32"), sym("tmp"), 0]
                    ],
                    [sym("store"), sym("i8"), [sym("i64->ptr"), sym("op")], 4, [sym("load"), sym("i8"), sym("tmp"), 4]],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 16],
                    [sym("ret"), 1]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1d_sslot_ecb_str_slow",
        [[sym("$x7"), sym("alg"), sym("h")], [sym("blk"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard"), sym("noinline")],
        [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
            [sym("call-void"), "rt_w1d_sb_charge", 4]
        ],
        [
            sym("let*"),
            [
                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 16]],
                [
                    sym("rc"),
                    sym("i64"),
                    [
                        sym("call"),
                        "rt_w1d_sslot_ecb_exec",
                        sym("alg"),
                        sym("h"),
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("blk")], 2], 16],
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16],
                        16
                    ]
                ]
            ],
            [
                sym("$x11"),
                [sym("<"), sym("rc"), 0],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [None]]
            ],
            [sym("ret"), sym("out")]
        ]
    ], [
        sym("routine"),
        "rt_w1d_sslot_ecb_str",
        [[sym("alg"), sym("i64")], [sym("hv"), sym("val")], [sym("blk"), sym("val")]],
        sym("val"),
        [
            sym("$x9"),
            [sym("wh"), [sym("val->i64"), sym("hv")], sym("wb"), [sym("val->i64"), sym("blk")]],
            [
                sym("$x11"),
                [sym("!="), [sym("and"), sym("wh"), 7], 0],
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), [None]]
            ],
            [
                sym("$x11"),
                [sym("!="), [sym("and"), sym("wb"), 7], 2],
                [sym("call-void"), "rt_err_not_str"],
                [sym("ret"), [None]]
            ],
            [
                sym("$x11"),
                [sym("!="), [sym("$x6"), [sym("-"), sym("wb"), 2], 8], 16],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [None]]
            ],
            [
                sym("$x8"),
                [
                    sym("h"),
                    [sym("sar"), sym("wh"), 3],
                    sym("hp0"),
                    [sym("hp-get")],
                    sym("lim"),
                    [sym("hl-get")],
                    sym("nxt"),
                    [sym("+"), sym("hp0"), 40]
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                        [sym("u<"), sym("nxt"), sym("hp0")],
                        [sym("u>"), sym("nxt"), sym("lim")]
                    ],
                    "rt_w1d_sslot_ecb_str_slow",
                    sym("alg"),
                    sym("h"),
                    sym("blk")
                ],
                [sym("hp-set"), sym("nxt")],
                [
                    sym("let"),
                    [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
                    [sym("$x3"), sym("op"), 0, 10256, 8, 16, 32, 0],
                    [
                        sym("$x11"),
                        [
                            sym("<"),
                            [
                                sym("call"),
                                "rt_w1d_sslot_ecb_exec",
                                sym("alg"),
                                sym("h"),
                                [sym("+"), [sym("-"), sym("wb"), 2], 16],
                                [sym("+"), sym("hp0"), 16],
                                16
                            ],
                            0
                        ],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                        [sym("ret"), [None]]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 2]]]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_b_secret_slot_aes256_ecb",
        [[sym("hv"), sym("val")], [sym("blk"), sym("val")]],
        sym("val"),
        [sym("tailcall"), "rt_w1d_sslot_ecb_str", 6, sym("hv"), sym("blk")]
    ]]

# Zero-allocation FBIP `!u8-vec` SecretSlot ECB/HP & word builtins (`secret-slot-aes{128,256}-ecb-into`, `-ecb-u64`, `-hp-mask5`).
# local
def xa_air_rt_w1d_sslot_ecb_into_routines():
    return [
        [
            sym("routine"),
            "rt_w1d_sslot_ecb_into",
            [
                [sym("$x7"), sym("affine"), sym("alg")],
                [sym("dst"), sym("val")],
                [sym("hv"), sym("val")],
                [sym("src"), sym("val")],
                [sym("olenv"), sym("val")]
            ],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("dw"),
                    [sym("val->i64"), sym("dst")],
                    sym("sw"),
                    [sym("val->i64"), sym("src")],
                    sym("wh"),
                    [sym("val->i64"), sym("hv")],
                    sym("wo"),
                    [sym("val->i64"), sym("olenv")]
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("dw"), 7], 5],
                        [sym("!="), [sym("and"), [sym("$x6"), sym("dw"), -5], 248], 248]
                    ],
                    "rt_w1d_err_not_u8v_val",
                    sym("dw")
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("sw"), 7], 5],
                        [sym("!="), [sym("and"), [sym("$x6"), sym("sw"), -5], 248], 248]
                    ],
                    "rt_w1d_err_not_u8v_val",
                    sym("sw")
                ],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wh"), sym("wo")], 7], 0],
                    [sym("call-void"), "rt_err_not_num"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("h"),
                        [sym("sar"), sym("wh"), 3],
                        sym("olen"),
                        [sym("sar"), sym("wo"), 3],
                        sym("dlen"),
                        [sym("$x6"), sym("dw"), 3],
                        sym("slen"),
                        [sym("$x6"), sym("sw"), 3]
                    ],
                    [
                        sym("$x11"),
                        [sym("and"), [sym("!="), sym("olen"), 5], [sym("!="), sym("olen"), 16]],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("$x16"),
                        [sym("or"), [sym("<"), sym("slen"), 16], [sym("<"), sym("dlen"), sym("olen")]],
                        "rt_prim_oob_val"
                    ],
                    [
                        sym("$x9"),
                        [
                            sym("sb"),
                            [sym("tc-load"), sym("sandbox")],
                            sym("reuse"),
                            0,
                            sym("obj"),
                            0,
                            sym("dobj"),
                            [sym("-"), [sym("val->i64"), sym("dst")], 5]
                        ],
                        [
                            sym("$x15"),
                            [
                                sym("and"),
                                [sym("!="), sym("affine"), 0],
                                [sym("!="), sym("sb"), 2],
                                [
                                    sym("or"),
                                    [
                                        sym("and"),
                                        [sym("=="), [sym("tc-load"), sym("arena-base")], 0],
                                        [
                                            sym("and"),
                                            [sym("u>="), sym("dobj"), [sym("tc-load"), sym("nursery-start")]],
                                            [sym("u<"), sym("dobj"), [sym("tc-load"), sym("nursery-end")]]
                                        ]
                                    ],
                                    [sym("=="), [sym("call"), "rt_w1d_vec_writable", sym("dobj")], 1]
                                ]
                            ],
                            sym("reuse"),
                            1
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sb"), 2],
                            [
                                sym("call-void"),
                                "rt_w1d_sb_charge",
                                [
                                    sym("+"),
                                    4,
                                    [sym("$x13"), sym("reuse"), [sym("shr"), [sym("and"), [sym("+"), sym("dlen"), 23], -8], 6], 0]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("reuse"), 1],
                            [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("dst")], 5]],
                            [
                                sym("$x9"),
                                [sym("total"), [sym("and"), [sym("+"), sym("dlen"), 23], -8]],
                                [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                                [
                                    sym("$x9"),
                                    [sym("dsrc"), [sym("-"), [sym("val->i64"), sym("dst")], 5]],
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
                                        [sym("and"), [sym("$x6"), sym("dsrc"), 0], -5]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("obj"), 5]]]],
                            [
                                sym("$x11"),
                                [
                                    sym("<"),
                                    [
                                        sym("call"),
                                        "rt_w1d_sslot_ecb_exec",
                                        sym("alg"),
                                        sym("h"),
                                        [sym("+"), [sym("val->i64"), sym("src")], 11],
                                        [sym("+"), [sym("val->i64"), sym("res")], 11],
                                        sym("olen")
                                    ],
                                    0
                                ],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                [sym("ret"), [None]]
                            ],
                            [sym("ret"), sym("res")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_aes128_ecb_into",
            [
                [sym("dst"), sym("val")],
                [sym("h"), sym("val")],
                [sym("src"), sym("val")],
                [sym("olen"), sym("val")]
            ],
            sym("val"),
            [sym("tailcall"), "rt_w1d_sslot_ecb_into", 0, 5, sym("dst"), sym("h"), sym("src"), sym("olen")]
        ],
        [
            sym("routine"),
            "rt_fbip_secret_slot_aes128_ecb_into",
            [
                [sym("dst"), sym("val")],
                [sym("h"), sym("val")],
                [sym("src"), sym("val")],
                [sym("olen"), sym("val")]
            ],
            sym("val"),
            [sym("tailcall"), "rt_w1d_sslot_ecb_into", 1, 5, sym("dst"), sym("h"), sym("src"), sym("olen")]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_aes256_ecb_into",
            [
                [sym("dst"), sym("val")],
                [sym("h"), sym("val")],
                [sym("src"), sym("val")],
                [sym("olen"), sym("val")]
            ],
            sym("val"),
            [sym("tailcall"), "rt_w1d_sslot_ecb_into", 0, 6, sym("dst"), sym("h"), sym("src"), sym("olen")]
        ],
        [
            sym("routine"),
            "rt_fbip_secret_slot_aes256_ecb_into",
            [
                [sym("dst"), sym("val")],
                [sym("h"), sym("val")],
                [sym("src"), sym("val")],
                [sym("olen"), sym("val")]
            ],
            sym("val"),
            [sym("tailcall"), "rt_w1d_sslot_ecb_into", 1, 6, sym("dst"), sym("h"), sym("src"), sym("olen")]
        ],
        [
            sym("routine"),
            "rt_w1d_sslot_ecb_word",
            [
                [sym("mask5"), sym("i64")],
                [sym("hv"), sym("val")],
                [sym("src"), sym("val")],
                [sym("offv"), sym("val")]
            ],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("wh"),
                    [sym("val->i64"), sym("hv")],
                    sym("ws"),
                    [sym("val->i64"), sym("src")],
                    sym("wo"),
                    [sym("val->i64"), sym("offv")]
                ],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wh"), sym("wo")], 7], 0],
                    [sym("call-void"), "rt_err_not_num"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x9"),
                    [sym("tag"), [sym("and"), sym("ws"), 7], sym("slen"), 0, sym("sbase"), 0],
                    [
                        sym("if"),
                        [sym("=="), sym("tag"), 2],
                        [
                            sym("progn"),
                            [
                                sym("$x10"),
                                sym("slen"),
                                [sym("$x6"), [sym("-"), sym("ws"), 2], 8],
                                sym("sbase"),
                                [sym("+"), [sym("-"), sym("ws"), 2], 16]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("tag"), 5],
                                [sym("=="), [sym("and"), [sym("$x6"), sym("ws"), -5], 248], 248]
                            ],
                            [
                                sym("progn"),
                                [sym("$x10"), sym("slen"), [sym("$x6"), sym("ws"), 3], sym("sbase"), [sym("+"), sym("ws"), 11]]
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ],
                    [
                        sym("$x9"),
                        [sym("h"), [sym("sar"), sym("wh"), 3], sym("off"), [sym("sar"), sym("wo"), 3]],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym("<"), sym("off"), 0],
                                [sym("<"), sym("slen"), 16],
                                [sym(">"), sym("off"), [sym("-"), sym("slen"), 16]]
                            ],
                            "rt_prim_oob_val"
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym("call-void"), "rt_w1d_sb_charge", 4]
                        ],
                        [
                            sym("let"),
                            [[sym("out16"), sym("ptr"), [sym("alloca"), 16]]],
                            [sym("$x3"), sym("out16"), 0, 0, 8, 0],
                            [
                                sym("$x9"),
                                [
                                    sym("rc"),
                                    [
                                        sym("call"),
                                        "rt_w1d_sslot_ecb_exec",
                                        5,
                                        sym("h"),
                                        [sym("+"), sym("sbase"), sym("off")],
                                        [sym("ptr->i64"), sym("out16")],
                                        [sym("$x12"), sym("mask5"), 5, 16]
                                    ],
                                    sym("w"),
                                    [sym("load"), sym("i64"), sym("out16"), 0]
                                ],
                                [sym("store-rel"), sym("i64"), sym("out16"), 0, 0],
                                [sym("store-rel"), sym("i64"), sym("out16"), 8, 0],
                                [sym("fence")],
                                [
                                    sym("$x11"),
                                    [sym("<"), sym("rc"), 0],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                                    [sym("ret"), [None]]
                                ],
                                [
                                    sym("$x12"),
                                    sym("mask5"),
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("w"), 1099511627775], 3]]],
                                    [sym("tailcall"), "rt_w1d_u64_to_val", sym("w")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_aes128_ecb_u64",
            [[sym("hv"), sym("val")], [sym("src"), sym("val")], [sym("offv"), sym("val")]],
            sym("val"),
            [sym("tailcall"), "rt_w1d_sslot_ecb_word", 0, sym("hv"), sym("src"), sym("offv")]
        ],
        [
            sym("routine"),
            "rt_b_secret_slot_aes128_hp_mask5",
            [[sym("hv"), sym("val")], [sym("src"), sym("val")], [sym("offv"), sym("val")]],
            sym("val"),
            [sym("tailcall"), "rt_w1d_sslot_ecb_word", 1, sym("hv"), sym("src"), sym("offv")]
        ]
    ]

# Native fast stack-only HKDF-SHA256 expand and TLS 1.3 HKDF-Expand-Label string builtins.
# local
def xa_air_rt_w1d_hkdf_builtins():
    return [
        [
            sym("routine"),
            "rt_w1d_hkdf_expand_slow",
            [[sym("prk"), sym("val")], [sym("info"), sym("val")], [sym("olen"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noinline")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("$x8"),
                    [
                        sym("p0"),
                        [sym("$x6"), [sym("-"), [sym("val->i64"), sym("prk")], 2], 8],
                        sym("i0"),
                        [sym("$x6"), [sym("-"), [sym("val->i64"), sym("info")], 2], 8]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        [
                            sym("+"),
                            2,
                            [
                                sym("shr"),
                                [
                                    sym("+"),
                                    [sym("if"), [sym(">"), sym("p0"), 64], sym("p0"), 0],
                                    [sym("*"), [sym("shr"), [sym("+"), sym("olen"), 31], 5], [sym("+"), sym("i0"), 64]]
                                ],
                                6
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("olen")]],
                    [
                        sym("$x2"),
                        sym("pk"),
                        [sym("-"), [sym("val->i64"), sym("prk")], 2],
                        sym("ik"),
                        [sym("-"), [sym("val->i64"), sym("info")], 2]
                    ]
                ],
                [
                    sym("$x11"),
                    [
                        sym("<"),
                        [
                            sym("call"),
                            "rt_zc_hkdf_sha256_expand_raw",
                            [sym("+"), sym("pk"), 16],
                            [sym("$x6"), sym("pk"), 8],
                            [sym("+"), sym("ik"), 16],
                            [sym("$x6"), sym("ik"), 8],
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16],
                            sym("olen")
                        ],
                        0
                    ],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
                    [sym("ret"), [None]]
                ],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_hkdf_sha256_expand",
            [[sym("prk"), sym("val")], [sym("info"), sym("val")], [sym("olenv"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("wp"),
                    [sym("val->i64"), sym("prk")],
                    sym("wi"),
                    [sym("val->i64"), sym("info")],
                    sym("wo"),
                    [sym("val->i64"), sym("olenv")]
                ],
                [
                    sym("$x16"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wp"), 7], 2], [sym("!="), [sym("and"), sym("wi"), 7], 2]],
                    "rt_w1d_err_not_str_val"
                ],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), sym("wo"), 7], 0],
                    [sym("call-void"), "rt_err_not_num"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x9"),
                    [sym("olen"), [sym("sar"), sym("wo"), 3]],
                    [
                        sym("$x11"),
                        [sym("or"), [sym("<"), sym("olen"), 0], [sym(">"), sym("olen"), 8160]],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("total"),
                            [sym("and"), [sym("+"), sym("olen"), 24], -8],
                            sym("hp0"),
                            [sym("hp-get")],
                            sym("nxt"),
                            [sym("+"), sym("hp0"), sym("total")]
                        ],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym(">"), sym("olen"), 256],
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("u<"), sym("nxt"), sym("hp0")],
                                [sym("u>"), sym("nxt"), [sym("hl-get")]]
                            ],
                            "rt_w1d_hkdf_expand_slow",
                            sym("prk"),
                            sym("info"),
                            sym("olen")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [
                                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                                [sym("$x2"), sym("pk"), [sym("-"), sym("wp"), 2], sym("ik"), [sym("-"), sym("wi"), 2]]
                            ],
                            [
                                sym("$x3"),
                                sym("op"),
                                0,
                                [sym("or"), [sym("shl"), sym("total"), 8], 16],
                                8,
                                sym("olen"),
                                [sym("-"), sym("total"), 8],
                                0
                            ],
                            [
                                sym("$x11"),
                                [
                                    sym("<"),
                                    [
                                        sym("call"),
                                        "rt_zc_hkdf_sha256_expand_raw",
                                        [sym("+"), sym("pk"), 16],
                                        [sym("$x6"), sym("pk"), 8],
                                        [sym("+"), sym("ik"), 16],
                                        [sym("$x6"), sym("ik"), 8],
                                        [sym("+"), sym("hp0"), 16],
                                        sym("olen")
                                    ],
                                    0
                                ],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
                                [sym("ret"), [None]]
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 2]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_hkdf_expand_label_slow",
            [
                [sym("sec"), sym("val")],
                [sym("lbl"), sym("val")],
                [sym("ctx"), sym("val")],
                [sym("olen"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noinline")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("$x8"),
                    [
                        sym("s0"),
                        [sym("$x6"), [sym("-"), [sym("val->i64"), sym("sec")], 2], 8],
                        sym("l0"),
                        [sym("$x6"), [sym("-"), [sym("val->i64"), sym("lbl")], 2], 8],
                        sym("c0"),
                        [sym("$x6"), [sym("-"), [sym("val->i64"), sym("ctx")], 2], 8]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        [
                            sym("+"),
                            3,
                            [
                                sym("shr"),
                                [
                                    sym("+"),
                                    [sym("if"), [sym(">"), sym("s0"), 64], sym("s0"), 0],
                                    [
                                        sym("*"),
                                        [sym("shr"), [sym("+"), sym("olen"), 31], 5],
                                        [sym("+"), [sym("+"), sym("l0"), sym("c0")], 74]
                                    ]
                                ],
                                6
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("olen")]],
                    [sym("args"), sym("ptr"), [sym("alloca"), 64]],
                    [
                        sym("$x2"),
                        sym("sk"),
                        [sym("-"), [sym("val->i64"), sym("sec")], 2],
                        sym("lk"),
                        [sym("-"), [sym("val->i64"), sym("lbl")], 2],
                        sym("ck"),
                        [sym("-"), [sym("val->i64"), sym("ctx")], 2]
                    ]
                ],
                [
                    sym("$x3"),
                    sym("args"),
                    0,
                    [sym("+"), sym("sk"), 16],
                    8,
                    [sym("$x6"), sym("sk"), 8],
                    16,
                    [sym("+"), sym("lk"), 16],
                    24,
                    [sym("$x6"), sym("lk"), 8],
                    32,
                    [sym("+"), sym("ck"), 16],
                    40,
                    [sym("$x6"), sym("ck"), 8],
                    48,
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16],
                    56,
                    sym("olen")
                ],
                [
                    sym("$x11"),
                    [sym("<"), [sym("call"), "rt_zc_hkdf_sha256_expand_label_raw", sym("args")], 0],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
                    [sym("ret"), [None]]
                ],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_hkdf_sha256_expand_label",
            [
                [sym("sec"), sym("val")],
                [sym("lbl"), sym("val")],
                [sym("ctx"), sym("val")],
                [sym("olenv"), sym("val")]
            ],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("ws"),
                    [sym("val->i64"), sym("sec")],
                    sym("wl"),
                    [sym("val->i64"), sym("lbl")],
                    sym("wc"),
                    [sym("val->i64"), sym("ctx")],
                    sym("wo"),
                    [sym("val->i64"), sym("olenv")]
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("ws"), 7], 2],
                        [sym("or"), [sym("!="), [sym("and"), sym("wl"), 7], 2], [sym("!="), [sym("and"), sym("wc"), 7], 2]]
                    ],
                    "rt_w1d_err_not_str_val"
                ],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), sym("wo"), 7], 0],
                    [sym("call-void"), "rt_err_not_num"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("olen"),
                        [sym("sar"), sym("wo"), 3],
                        sym("sk"),
                        [sym("-"), sym("ws"), 2],
                        sym("lk"),
                        [sym("-"), sym("wl"), 2],
                        sym("ck"),
                        [sym("-"), sym("wc"), 2],
                        sym("llen"),
                        [sym("$x6"), sym("lk"), 8],
                        sym("clen"),
                        [sym("$x6"), sym("ck"), 8]
                    ],
                    [
                        sym("$x11"),
                        [
                            sym("or"),
                            [sym("<"), sym("olen"), 0],
                            [sym(">"), sym("olen"), 8160],
                            [sym("<"), sym("llen"), 1],
                            [sym(">"), sym("llen"), 249],
                            [sym(">"), sym("clen"), 255]
                        ],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("total"),
                            [sym("and"), [sym("+"), sym("olen"), 24], -8],
                            sym("hp0"),
                            [sym("hp-get")],
                            sym("nxt"),
                            [sym("+"), sym("hp0"), sym("total")]
                        ],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym(">"), sym("olen"), 256],
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("u<"), sym("nxt"), sym("hp0")],
                                [sym("u>"), sym("nxt"), [sym("hl-get")]]
                            ],
                            "rt_w1d_hkdf_expand_label_slow",
                            sym("sec"),
                            sym("lbl"),
                            sym("ctx"),
                            sym("olen")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [
                                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                                [sym("args"), sym("ptr"), [sym("alloca"), 64]]
                            ],
                            [
                                sym("$x3"),
                                sym("op"),
                                0,
                                [sym("or"), [sym("shl"), sym("total"), 8], 16],
                                8,
                                sym("olen"),
                                [sym("-"), sym("total"), 8],
                                0
                            ],
                            [
                                sym("$x3"),
                                sym("args"),
                                0,
                                [sym("+"), sym("sk"), 16],
                                8,
                                [sym("$x6"), sym("sk"), 8],
                                16,
                                [sym("+"), sym("lk"), 16],
                                24,
                                sym("llen"),
                                32,
                                [sym("+"), sym("ck"), 16],
                                40,
                                sym("clen"),
                                48,
                                [sym("+"), sym("hp0"), 16],
                                56,
                                sym("olen")
                            ],
                            [
                                sym("$x11"),
                                [sym("<"), [sym("call"), "rt_zc_hkdf_sha256_expand_label_raw", sym("args")], 0],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
                                [sym("ret"), [None]]
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 2]]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Eagerly parse a list of `(name params rets attrs src)` Alien-S v2 specs into AIR routine forms.
def xa_air_rt_w1d_parse_one_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_rt_w1d_parse_one_loop(tail(xs), cons(head(xa_std_parse_lisp(nth(4, head(xs)))), acc))

# Wrap `(name params rets attrs src)` Alien-S v2 specs as lazy `'parse-one` routine shells preserving ABI headers.
def xa_air_rt_w1d_parse_one_lazy_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        s = head(xs)
        at = nth(3, s)
        sh = (
            [
                sym("routine"),
                nth(0, s),
                nth(1, s),
                sym("->"),
                nth(2, s),
                [sym("xa-lazy-rt"), sym("parse-one"), nth(4, s)]
            ]
            if (at is None)
            else [
                sym("routine"),
                nth(0, s),
                nth(1, s),
                sym("->"),
                nth(2, s),
                at,
                [sym("xa-lazy-rt"), sym("parse-one"), nth(4, s)]
            ]
        )
        return xa_air_rt_w1d_parse_one_lazy_loop(tail(xs), cons(sh, acc))

# Readable lazy Alien-S v2 specs for keyed HMAC-SHA384 midstate builtins (`bytes-hmac-sha384-init`,
# `bytes-hmac-sha384-mac`). Dispatches short messages (< 112 B) to fused inner+outer AVX-512VL on x86-64
# (writing the 48-byte big-endian tag into the private stack `mblk` buffer) and otherwise uses AVX-512VL /
# BMI2 / ARMv8.2 SHA-512 leaves with constant-time SW fallback.
# local
def xa_air_rt_w1d_hmac384_specs():
    return [
        [
            "rt_w1d_sha512_blks_fl",
            [
                [sym("st"), sym("ptr")],
                [sym("blk"), sym("i64")],
                [sym("n"), sym("i64")],
                [sym("fl"), sym("i64")],
                [sym("kp"), sym("i64")]
            ],
            None,
            [sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_sha512_blks_fl\" ((st ptr) (blk i64) (n i64) (fl i64) (kp i64)) -> () (attrs noguard)\n        (if (!= (and fl 4) 0) (if (== (call \"rt_sha512_blocks_avx512\" (ptr->i64 st) blk n kp) 1) (ret)))\n        (if (!= (and fl 2) 0) (if (== (call \"rt_sha512_blocks_hw\" (ptr->i64 st) blk n kp) 1) (ret)))\n        (call-void \"rt_w1d_sha512_blocks\" st blk n))"
        ],
        [
            "rt_w1d_hmac_sha384_bad_st",
            None,
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            "(routine \"rt_w1d_hmac_sha384_bad_st\" () -> (val) (attrs noguard noreturn)\n        (call-void \"rt_fatal_str\" (data \"rt_d_hmac_sha384_bad_st\")) (ret (nil)))"
        ],
        [
            "rt_w1d_hmac_sha384_init_impl",
            [[sym("key"), sym("val")]],
            [sym("val")],
            None,
            "(routine \"rt_w1d_hmac_sha384_init_impl\" ((key val)) -> (val)\n        (let ((wk i64 (val->i64 key)))\n          (if (!= (and wk 7) 2) (tailcall \"rt_w1d_err_not_str_val\"))\n          (let* ((hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 152)))\n            (let ((out val (nil)))\n              (if (or (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0) (u< nxt hp0) (u> nxt lim))\n                (progn\n                  (if (== (tc-load sandbox) 2)\n                    (let* ((k0 i64 (load i64 (i64->ptr (- wk 2)) 8)))\n                      (call-void \"rt_w1d_sb_charge\" (+ 2 (shr (select (> k0 128) k0 0) 7)))))\n                  (set! out (call \"rt_str_alloc\" 128)))\n                (progn\n                  (hp-set nxt)\n                  (store i64 (i64->ptr hp0) 0 38928) (store i64 (i64->ptr hp0) 8 128) (store i64 (i64->ptr hp0) 144 0)\n                  (set! out (i64->val (or hp0 2)))))\n              (let* ((scr ptr (alloca 256))\n                     (iv ptr (i64->ptr (val->i64 (data \"rt_d_sha384_iv\"))))\n                     (hcp ptr (i64->ptr (val->i64 (data \"rt_d_hmac_consts\"))))\n                     (ok i64 (- (val->i64 key) 2)) (kp i64 (+ ok 16)) (klen i64 (load i64 (i64->ptr ok) 8))\n                     (oo i64 (- (val->i64 out) 2)) (ip_c i64 (load i64 hcp 0)) (op_c i64 (load i64 hcp 16)) (j i64 0)\n                     (outp ptr (i64->ptr (+ oo 16))))\n                (memset scr (trunc i8 0) 128)\n                (if (> klen 128)\n                  (call-void \"rt_w1d_sha512_raw\" kp klen (ptr->i64 scr) 48)\n                  (if (> klen 0) (memcpy scr (i64->ptr kp) klen)))\n                (while (< j 128)\n                  (let ((kw i64 (load i64 scr j)))\n                    (store i64 (ptr+ scr 128) j (xor kw op_c))\n                    (store i64 scr j (xor kw ip_c)))\n                  (set! j (+ j 8)))\n                (memcpy outp iv 64)\n                (memcpy (ptr+ outp 64) iv 64)\n                (call-void \"rt_w1d_sha512_blocks\" outp (ptr->i64 scr) 1)\n                (call-void \"rt_w1d_sha512_blocks\" (ptr+ outp 64) (+ (ptr->i64 scr) 128) 1)\n                (call-void \"rt_w1d_aead_zero_buf\" scr 256)\n                (ret out))))))"
        ],
        [
            "rt_w1d_hmac_sha384_mac_raw",
            [
                [sym("stp"), sym("i64")],
                [sym("mp"), sym("i64")],
                [sym("mlen"), sym("i64")],
                [sym("out_obj"), sym("i64")]
            ],
            [sym("val")],
            None,
            "(routine \"rt_w1d_hmac_sha384_mac_raw\" ((stp i64) (mp i64) (mlen i64) (out_obj i64)) -> (val)\n        (let* ((f0 i64 (load i64 (i64->ptr (val->i64 (data \"rt_d_sha512_hw_flags\"))) 0))\n               (fl i64 (if (!= f0 0) f0 (call \"rt_w1d_sha512_hw_flags\")))\n               (scr ptr (alloca 320)) (mblk ptr (ptr+ scr 64)) (sptr ptr (i64->ptr stp))\n               (kp i64 (val->i64 (data \"rt_d_sha512_k\"))) (pos i64 0) (wipe_n i64 192))\n          (impl\n            (x86-64\n              (if (and (< mlen 112) (!= (and fl 4) 0))\n                (let ((mptr ptr (i64->ptr mp)) (op ptr (i64->ptr (+ out_obj 16))))\n                  (if (== mlen 64)\n                    (progn\n                      (vstore (vec i8 16) mblk 0 (vload (vec i8 16) mptr 0))\n                      (vstore (vec i8 16) mblk 16 (vload (vec i8 16) mptr 16))\n                      (vstore (vec i8 16) mblk 32 (vload (vec i8 16) mptr 32))\n                      (vstore (vec i8 16) mblk 48 (vload (vec i8 16) mptr 48))\n                      (store i64 mblk 64 128) (store i64 mblk 72 0) (store i64 mblk 80 0) (store i64 mblk 88 0)\n                      (store i64 mblk 96 0) (store i64 mblk 104 0) (store i64 mblk 112 0) (store i64 mblk 120 (bswap64 1536)))\n                    (progn\n                      (if (> mlen 0) (memcpy mblk mptr mlen))\n                      (memset (ptr+ mblk mlen) (trunc i8 0) (- 112 mlen))\n                      (store i8 mblk mlen (trunc i8 128))\n                      (store i64 mblk 112 0)\n                      (store i64 mblk 120 (bswap64 (shl (+ mlen 128) 3)))))\n                  (call \"rt_sha512_blocks_avx512\" stp (ptr->i64 mblk) -1 kp)\n                  (store i64 op 0 (load i64 mblk 0)) (store i64 op 8 (load i64 mblk 8))\n                  (store i64 op 16 (load i64 mblk 16)) (store i64 op 24 (load i64 mblk 24))\n                  (store i64 op 32 (load i64 mblk 32)) (store i64 op 40 (load i64 mblk 40))\n                  (call-void \"rt_w1d_aead_zero_buf\" mblk 128)\n                  (ret (i64->val (or out_obj 2))))))\n            (portable (progn)))\n          (memcpy scr sptr 64)\n          (if (>= mlen 128)\n            (let ((nb i64 (shr mlen 7)))\n              (call-void \"rt_w1d_sha512_blks_fl\" scr mp nb fl kp)\n              (set! pos (shl nb 7))))\n          (let* ((rem i64 (- mlen pos)) (mptr ptr (i64->ptr (+ mp pos)))\n                 (tot i64 (+ mlen 128)) (hi_b i64 (bswap64 (shr tot 61))) (lo_b i64 (bswap64 (shl tot 3)))\n                 (nb i64 (if (< rem 112) 1 2)) (bo i64 (if (< rem 112) 112 240)))\n            (if (== nb 2) (set! wipe_n 320))\n            (memset mblk (trunc i8 0) (shl nb 7))\n            (if (> rem 0) (memcpy mblk mptr rem))\n            (store i8 mblk rem (trunc i8 128))\n            (store i64 mblk bo hi_b)\n            (store i64 mblk (+ bo 8) lo_b)\n            (call-void \"rt_w1d_sha512_blks_fl\" scr (ptr->i64 mblk) nb fl kp))\n          (memset mblk (trunc i8 0) 128)\n          (let ((i i64 0))\n            (while (< i 48)\n              (store i64 mblk i (bswap64 (load i64 scr i)))\n              (set! i (+ i 8))))\n          (store i8 mblk 48 (trunc i8 128))\n          (store i64 mblk 120 (bswap64 1408))\n          (memcpy scr (ptr+ sptr 64) 64)\n          (call-void \"rt_w1d_sha512_blks_fl\" scr (ptr->i64 mblk) 1 fl kp)\n          (let ((i i64 0))\n            (while (< i 48)\n              (store i64 (i64->ptr (+ out_obj 16)) i (bswap64 (load i64 scr i)))\n              (set! i (+ i 8))))\n          (call-void \"rt_w1d_aead_zero_buf\" scr wipe_n)\n          (ret (i64->val (or out_obj 2)))))"
        ],
        [
            "rt_w1d_hmac_sha384_mac_impl",
            [[sym("state128"), sym("val")], [sym("msg"), sym("val")]],
            [sym("val")],
            None,
            "(routine \"rt_w1d_hmac_sha384_mac_impl\" ((state128 val) (msg val)) -> (val)\n        (let ((ws i64 (val->i64 state128)) (wm i64 (val->i64 msg)))\n          (if (or (!= (and ws 7) 2) (!= (and wm 7) 2)) (tailcall \"rt_w1d_err_not_str_val\"))\n          (if (!= (load i64 (i64->ptr (- ws 2)) 8) 128) (tailcall \"rt_w1d_hmac_sha384_bad_st\"))\n          (let* ((hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 72)))\n            (let ((out val (nil)))\n              (if (or (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0) (u< nxt hp0) (u> nxt lim))\n                (progn\n                  (if (== (tc-load sandbox) 2)\n                    (call-void \"rt_w1d_sb_charge\" (+ 2 (shr (load i64 (i64->ptr (- wm 2)) 8) 7))))\n                  (set! out (call \"rt_str_alloc\" 48)))\n                (progn\n                  (hp-set nxt)\n                  (store i64 (i64->ptr hp0) 0 18448) (store i64 (i64->ptr hp0) 8 48) (store i64 (i64->ptr hp0) 64 0)\n                  (set! out (i64->val (or hp0 2)))))\n              (let* ((os i64 (- (val->i64 state128) 2)) (om i64 (- (val->i64 msg) 2)) (oo i64 (- (val->i64 out) 2)))\n                (tailcall \"rt_w1d_hmac_sha384_mac_raw\" (+ os 16) (+ om 16) (load i64 (i64->ptr om) 8) oo))))))"
        ]
    ]

# Thin builtin entry wrappers for `bytes-hmac-sha384-{init,mac}` forwarding to lazy `'parse-one` implementations.
# local
def xa_air_rt_w1d_hmac384_entries():
    return [
        [
            sym("routine"),
            "rt_b_bytes_hmac_sha384_init",
            [[sym("key"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w1d_hmac_sha384_init_impl", sym("key")]
        ],
        [
            sym("routine"),
            "rt_b_bytes_hmac_sha384_mac",
            [[sym("state128"), sym("val")], [sym("msg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w1d_hmac_sha384_mac_impl", sym("state128"), sym("msg")]
        ]
    ]

# Unexpanded compact keyed HMAC-SHA256, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list.
# local
def xa_air_rt_w1d_hmac_raw():
    return xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_hmac_init_raw_routine(),
            xa_air_rt_w1d_hmac_init_builtin(),
            xa_air_rt_w1d_hmac_mac_raw_routine(),
            xa_air_rt_w1d_hmac_mac_builtin(),
            xa_air_rt_w1d_hmac384_entries(),
            xa_air_rt_w1d_sha256_midstate_routines(),
            xa_air_rt_w1d_sha256_from_mid_raw_routine(),
            xa_air_rt_w1d_sha256_from_mid_builtin(),
            xa_air_rt_w1d_sha256_slice_builtin(),
            xa_air_rt_w1d_sslot_quic_cache(),
            xa_air_rt_w1d_sslot_quic_ops(),
            xa_air_rt_w1d_sslot_quic_seal_exec(),
            xa_air_rt_w1d_sslot_quic_seal_into(),
            xa_air_rt_w1d_sslot_quic_open_exec(),
            xa_air_rt_w1d_sslot_quic_open_into(),
            xa_air_rt_w1d_sslot_ecb_routines(),
            xa_air_rt_w1d_sslot_ecb_into_routines(),
            xa_air_rt_w1d_hkdf_builtins()
        ]
    )

# Complete keyed HMAC-SHA256, HMAC-SHA384, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list (eagerly expanded).
def xa_air_rt_w1d_hmac_routines():
    return xa_append_fast(
        xa_air_rt_w1n_expand_list(xa_air_rt_w1d_hmac_raw(), None, xa_air_rt_w1n_stmpl(), None),
        xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_hmac384_specs(), None)
    )

# Lazy keyed HMAC-SHA256, HMAC-SHA384, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list (expanded on demand).
def xa_air_rt_w1d_hmac_routines_lazy():
    return xa_append_fast(
        xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_hmac_raw(), sym("w2p"), None, None),
        xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_hmac384_specs(), None)
    )

