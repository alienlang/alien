# [Alien pure view (python) | 16 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Part 1 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_w1d_bytes_byte_slow` .. `rt_b_bytes_u32_at` (9 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_01():
    return [
        [
            sym("routine"),
            "rt_w1d_bytes_byte_slow",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [
                        sym("n"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("w"), 7], 0],
                            [sym("sar"), sym("w"), 3],
                            [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
                        ]
                    ],
                    [sym("b"), sym("i64"), [sym("and"), sym("n"), 255]],
                    [sym("tbl"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("b"), 24]], 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_byte",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 0],
                    [sym("tailcall"), "rt_w1d_bytes_byte_slow", sym("x")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("b"), sym("i64"), [sym("and"), [sym("sar"), sym("w"), 3], 255]],
                        [sym("tbl"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]]]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("b"), 24]], 2]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_u32_slow",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [
                        sym("v"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("w"), 7], 0],
                            [sym("sar"), sym("w"), 3],
                            [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
                        ]
                    ],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 24]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, 6160],
                [sym("store"), sym("i64"), sym("pp"), 8, 4],
                [sym("store"), sym("i64"), sym("pp"), 16, [sym("and"), sym("v"), 4294967295]],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_u32",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 0],
                    [sym("tailcall"), "rt_w1d_bytes_u32_slow", sym("x")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("cur"), sym("i64"), [sym("hp-get")]],
                        [sym("lim"), sym("i64"), [sym("hl-get")]],
                        [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 24]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), sym("lim")]],
                        [sym("tailcall"), "rt_w1d_bytes_u32_slow", sym("x")]
                    ],
                    [sym("hp-set"), sym("nxt")],
                    [
                        sym("let"),
                        [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                        [sym("store"), sym("i64"), sym("pp"), 0, 6160],
                        [sym("store"), sym("i64"), sym("pp"), 8, 4],
                        [sym("store"), sym("i64"), sym("pp"), 16, [sym("and"), [sym("sar"), sym("w"), 3], 4294967295]],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_u64_slow",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [
                        sym("v"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("w"), 7], 0],
                            [sym("sar"), sym("w"), 3],
                            [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
                        ]
                    ],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, 8208],
                [sym("store"), sym("i64"), sym("pp"), 8, 8],
                [sym("store"), sym("i64"), sym("pp"), 16, sym("v")],
                [sym("store"), sym("i64"), sym("pp"), 24, 0],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_u64",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 0],
                    [sym("tailcall"), "rt_w1d_bytes_u64_slow", sym("x")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("cur"), sym("i64"), [sym("hp-get")]],
                        [sym("lim"), sym("i64"), [sym("hl-get")]],
                        [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 32]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), sym("lim")]],
                        [sym("tailcall"), "rt_w1d_bytes_u64_slow", sym("x")]
                    ],
                    [sym("hp-set"), sym("nxt")],
                    [
                        sym("let"),
                        [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                        [sym("store"), sym("i64"), sym("pp"), 0, 8208],
                        [sym("store"), sym("i64"), sym("pp"), 8, 8],
                        [sym("store"), sym("i64"), sym("pp"), 16, [sym("sar"), sym("w"), 3]],
                        [sym("store"), sym("i64"), sym("pp"), 24, 0],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_concat",
            [[sym("lst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_w1d_string_join_sb", sym("lst"), [sym("data"), "rt_d_empty"]]
            ],
            [sym("tailcall"), "rt_w1d_join_nosep", sym("lst")]
        ],
        [
            sym("routine"),
            "rt_b_bytes_find_non_ascii",
            [[sym("s"), sym("val")], [sym("start"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("start")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [sym("if"), [sym("!="), [sym("and"), sym("wi"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let*"),
                    [
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]],
                        [sym("pos"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                        [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                        [sym("mask"), sym("i64"), -9187201950435737472]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("pos"), 0], [sym(">"), sym("pos"), sym("n")]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("n")],
                        [
                            sym("let"),
                            [[sym("end"), sym("i64"), sym("n")]],
                            [
                                sym("if"),
                                [sym("=="), sym("sb"), 2],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1d_sb_charge", 1],
                                    [
                                        sym("if"),
                                        [sym("u>"), [sym("-"), sym("n"), sym("pos")], 64],
                                        [sym("set!"), sym("end"), [sym("+"), sym("pos"), 64]]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14]]]],
                                [
                                    sym("while"),
                                    [sym("u>="), [sym("-"), sym("end"), sym("pos")], 32],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("q"), sym("ptr"), [sym("ptr+"), sym("p"), sym("pos")]],
                                            [
                                                sym("a"),
                                                sym("i64"),
                                                [sym("or"), [sym("load"), sym("i64"), sym("q"), 0], [sym("load"), sym("i64"), sym("q"), 8]]
                                            ],
                                            [
                                                sym("b"),
                                                sym("i64"),
                                                [sym("or"), [sym("load"), sym("i64"), sym("q"), 16], [sym("load"), sym("i64"), sym("q"), 24]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), [sym("or"), sym("a"), sym("b")], sym("mask")], 0],
                                            [sym("break")]
                                        ]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32]]
                                ],
                                [
                                    sym("while"),
                                    [sym("u>="), [sym("-"), sym("end"), sym("pos")], 8],
                                    [
                                        sym("if"),
                                        [
                                            sym("!="),
                                            [sym("and"), [sym("load"), sym("i64"), [sym("ptr+"), sym("p"), sym("pos")], 0], sym("mask")],
                                            0
                                        ],
                                        [sym("break")]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("pos"), sym("end")],
                                    [
                                        sym("if"),
                                        [sym("u>="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("pos")]], 128],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_u32_at",
            [[sym("s"), sym("val")], [sym("off"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("o"), 0], [sym(">"), sym("o"), [sym("-"), sym("slen"), 4]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [
                                sym("shl"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Part 2 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_b_bytes_u64_at` .. `rt_b_bytes_patch_u32` (6 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_02():
    return [
        [
            sym("routine"),
            "rt_b_bytes_u64_at",
            [[sym("s"), sym("val")], [sym("off"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("o"), 0], [sym(">"), sym("o"), [sym("-"), sym("slen"), 8]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("u"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("shr"), sym("u"), 60], 0],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("u"), 3]]]
                        ],
                        [sym("tailcall"), "rt_w1d_alloc_big2", 1, sym("u")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_i64_at",
            [[sym("s"), sym("val")], [sym("off"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("o"), 0], [sym(">"), sym("o"), [sym("-"), sym("slen"), 8]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("v"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]
                            ],
                            [sym("sv"), sym("i64"), [sym("shl"), sym("v"), 3]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("sar"), sym("sv"), 3], sym("v")],
                            [sym("ret"), [sym("fix-word"), sym("sv")]]
                        ],
                        [sym("tailcall"), "rt_w1d_i64_to_val", sym("v")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_patch_u32_slow",
            [[sym("s"), sym("val")], [sym("o"), sym("i64")], [sym("val_v"), sym("val")]],
            sym("->"),
            [sym("val")],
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
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("slen"), 6]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("wv"), sym("i64"), [sym("val->i64"), sym("val_v")]],
                        [
                            sym("uv"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("wv"), 7], 0],
                                [sym("sar"), sym("wv"), 3],
                                [sym("call"), "rt_w1d_val_to_low_u64", sym("val_v")]
                            ]
                        ],
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("slen")]],
                        [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]],
                        [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]]
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                        [sym("i64->ptr"), [sym("+"), sym("os"), 16]],
                        sym("slen")
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("o")]],
                        0,
                        [sym("trunc"), sym("i32"), sym("uv")]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_patch_copy_long",
            [
                [sym("cur"), sym("i64")],
                [sym("ws"), sym("i64")],
                [sym("slen"), sym("i64")],
                [sym("o"), sym("i64")],
                [sym("uv"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("cur"), 16]],
                [sym("i64->ptr"), [sym("+"), sym("ws"), 14]],
                sym("slen")
            ],
            [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("cur"), 16], sym("o")]],
                0,
                [sym("trunc"), sym("i32"), sym("uv")]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_patch_fill",
            [
                [sym("cur"), sym("i64")],
                [sym("ws"), sym("i64")],
                [sym("slen"), sym("i64")],
                [sym("o"), sym("i64")],
                [sym("uv"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16]]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]],
                    [sym("rem"), sym("i64"), sym("slen")]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("rem"), 8],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            sym("dp"),
                            [sym("-"), sym("rem"), 8],
                            [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("rem"), 8]]
                        ],
                        [
                            sym("while"),
                            [sym(">"), sym("rem"), 8],
                            [sym("store"), sym("i64"), sym("dp"), 0, [sym("load"), sym("i64"), sym("sp"), 0]],
                            [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 8]],
                            [sym("set!"), sym("sp"), [sym("ptr+"), sym("sp"), 8]],
                            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 8]]
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("store"), sym("i32"), sym("dp"), 0, [sym("load"), sym("i32"), sym("sp"), 0]],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("dp"),
                            [sym("-"), sym("rem"), 4],
                            [sym("load"), sym("i32"), sym("sp"), [sym("-"), sym("rem"), 4]]
                        ]
                    ]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("cur"), 16], sym("o")]],
                    0,
                    [sym("trunc"), sym("i32"), sym("uv")]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_patch_u32",
            [[sym("s"), sym("val")], [sym("off"), sym("val")], [sym("val_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]],
                    [sym("wv"), sym("i64"), [sym("val->i64"), sym("val_v")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("o"), 0], [sym(">"), sym("o"), [sym("-"), sym("slen"), 4]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("wv"), 7], 0],
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1d_bytes_patch_u32_slow",
                            [sym("i64->val"), sym("ws")],
                            sym("o"),
                            [sym("i64->val"), sym("wv")]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("slen"), 24], -8]],
                            [sym("cur"), sym("i64"), [sym("hp-get")]],
                            [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), sym("totb")]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                            [
                                sym("tailcall"),
                                "rt_w1d_bytes_patch_u32_slow",
                                [sym("i64->val"), sym("ws")],
                                sym("o"),
                                [sym("i64->val"), sym("wv")]
                            ]
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                            [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16]],
                            [sym("store"), sym("i64"), sym("pp"), 8, sym("slen")],
                            [sym("store"), sym("i8"), sym("pp"), [sym("+"), 16, sym("slen")], [sym("trunc"), sym("i8"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), sym("slen"), 64],
                            [
                                sym("tailcall"),
                                "rt_w1d_bytes_patch_copy_long",
                                sym("cur"),
                                sym("ws"),
                                sym("slen"),
                                sym("o"),
                                [sym("sar"), sym("wv"), 3]
                            ]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1d_bytes_patch_fill",
                            sym("cur"),
                            sym("ws"),
                            sym("slen"),
                            sym("o"),
                            [sym("sar"), sym("wv"), 3]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Fixnum word loads and integer appends: little-endian u16/u56 and big-endian u16/u32 string loads, and the
# low 2, 4, 7 or 8 bytes of an exact integer appended to a strbuf with strbuf-push-byte! ownership semantics.
# local
def xa_air_rt_w1d_bytes_word():
    return [
        [
            sym("routine"),
            "rt_b_bytes_u16_at",
            [[sym("s"), sym("val")], [sym("off"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("o"), 0], [sym(">"), sym("o"), [sym("-"), sym("slen"), 2]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [
                                sym("shl"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_u56_at",
            [[sym("s"), sym("val")], [sym("off"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("o"), 0], [sym(">"), sym("o"), [sym("-"), sym("slen"), 7]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [
                                sym("shl"),
                                [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 13], 8],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_u16be_at",
            [[sym("s"), sym("val")], [sym("off"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("o"), 0], [sym(">"), sym("o"), [sym("-"), sym("slen"), 2]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [
                                sym("shl"),
                                [
                                    sym("and"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("bswap32"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 12]]
                                    ],
                                    65535
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_u32be_at",
            [[sym("s"), sym("val")], [sym("off"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("o"), 0], [sym(">"), sym("o"), [sym("-"), sym("slen"), 4]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [
                                sym("shl"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("bswap32"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]]
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_word_commit",
            [[sym("out"), sym("val")], [sym("v"), sym("i64")], [sym("k"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
                [
                    sym("if"),
                    [sym("=="), sym("k"), 8],
                    [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("n"), 19], sym("v")],
                    [
                        sym("if"),
                        [sym("=="), sym("k"), 7],
                        [
                            sym("progn"),
                            [sym("store"), sym("i32"), sym("p"), [sym("+"), sym("n"), 19], [sym("trunc"), sym("i32"), sym("v")]],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("p"),
                                [sym("+"), sym("n"), 22],
                                [sym("trunc"), sym("i32"), [sym("shr"), sym("v"), 24]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("k"), 4],
                            [sym("store"), sym("i32"), sym("p"), [sym("+"), sym("n"), 19], [sym("trunc"), sym("i32"), sym("v")]],
                            [sym("store"), sym("i16"), sym("p"), [sym("+"), sym("n"), 19], [sym("trunc"), sym("i16"), sym("v")]]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("k")]],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_word",
            [
                [sym("sb"), sym("val")],
                [sym("x"), sym("val")],
                [sym("k"), sym("i64")],
                [sym("unique"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("v"), sym("i64"), [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]]],
                [
                    sym("let-mv"),
                    [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                    [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("k"), sym("unique")],
                    [sym("tailcall"), "rt_w1d_strbuf_word_commit", sym("out"), sym("v"), sym("k"), sym("n")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_word_fbip",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")], [sym("k"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wx"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("sb")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wx"), 7], 0],
                        [sym("!="), [sym("and"), sym("ws"), 7], 5],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("k"), 1]
                ],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("ws")]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("k"), 1]
                    ],
                    [
                        sym("let"),
                        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u>"), [sym("+"), sym("n"), sym("k")], [sym("load"), sym("i64"), sym("p"), 11]],
                                [sym("=="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                            ],
                            [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("k"), 1]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1d_strbuf_word_commit",
                            sym("sb"),
                            [sym("sar"), sym("wx"), 3],
                            sym("k"),
                            sym("n")
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_u16",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 2, 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_u16",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 2]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_u32",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 4, 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_u32",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 4]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_u56",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 7, 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_u56",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 7]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_u64",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 8, 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_u64",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 8]
        ]
    ]

# Part 3 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_w1d_find_byte_words` .. `rt_w1d_find_byte_short` (2 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_03():
    return [
        [
            sym("routine"),
            "rt_w1d_find_byte_words",
            [
                [sym("sp"), sym("ptr")],
                [sym("start"), sym("i64")],
                [sym("slen"), sym("i64")],
                [sym("target"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym(">="), [sym("-"), sym("slen"), sym("start")], 64],
                            [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ]
                        ],
                        [sym("tailcall"), "rt_w1x_find_byte_avx", sym("sp"), sym("start"), sym("slen"), sym("target")]
                    ],
                    [sym("tailcall"), "rt_w1x_find_byte_sse", sym("sp"), sym("start"), sym("slen"), sym("target")]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("if"),
                        [sym(">="), [sym("-"), sym("slen"), sym("start")], 16],
                        [sym("tailcall"), "rt_w1x_find_byte_sse", sym("sp"), sym("start"), sym("slen"), sym("target")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("pos"), sym("i64"), sym("start")],
                            [sym("lim"), sym("i64"), [sym("-"), sym("slen"), 8]],
                            [sym("ones"), sym("i64"), 72340172838076673],
                            [sym("highs"), sym("i64"), -9187201950435737472],
                            [sym("pat"), sym("i64"), [sym("*"), sym("target"), sym("ones")]]
                        ],
                        [
                            sym("while"),
                            [sym("<="), sym("pos"), sym("lim")],
                            [
                                sym("let*"),
                                [
                                    [sym("x"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")]],
                                    [
                                        sym("hz"),
                                        sym("i64"),
                                        [
                                            sym("and"),
                                            [sym("and"), [sym("-"), sym("x"), sym("ones")], [sym("xor"), sym("x"), -1]],
                                            sym("highs")
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("hz"), 0],
                                    [
                                        sym("ret"),
                                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hz")], 3]], 3]]
                                    ]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("pos"), sym("slen")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                        ],
                        [sym("ret"), [sym("i64->val"), -8]]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let*"),
                        [
                            [sym("pos"), sym("i64"), sym("start")],
                            [sym("lim"), sym("i64"), [sym("-"), sym("slen"), 8]],
                            [sym("ones"), sym("i64"), 72340172838076673],
                            [sym("highs"), sym("i64"), -9187201950435737472],
                            [sym("pat"), sym("i64"), [sym("*"), sym("target"), sym("ones")]]
                        ],
                        [
                            sym("while"),
                            [sym("<="), sym("pos"), sym("lim")],
                            [
                                sym("let*"),
                                [
                                    [sym("x"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")]],
                                    [
                                        sym("hz"),
                                        sym("i64"),
                                        [
                                            sym("and"),
                                            [sym("and"), [sym("-"), sym("x"), sym("ones")], [sym("xor"), sym("x"), -1]],
                                            sym("highs")
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("hz"), 0],
                                    [
                                        sym("ret"),
                                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hz")], 3]], 3]]
                                    ]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("pos"), sym("slen")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                        ],
                        [sym("ret"), [sym("i64->val"), -8]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_find_byte_short",
            [
                [sym("sp"), sym("ptr")],
                [sym("p1"), sym("i64")],
                [sym("slen"), sym("i64")],
                [sym("target"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("p1"), 16], sym("slen")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("vt"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vbcast"), [sym("vec"), sym("i8"), 16], sym("target")]
                                ],
                                [
                                    sym("m0"),
                                    sym("i64"),
                                    [
                                        sym("vmask"),
                                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("p1")], sym("vt")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("m0"), 0],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), [sym("ctz"), sym("m0")]], 3]]]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("pos"), sym("i64"), [sym("+"), sym("p1"), 16]],
                                    [sym("cap"), sym("i64"), [sym("+"), sym("p1"), 144]]
                                ],
                                [sym("if"), [sym(">"), sym("cap"), sym("slen")], [sym("set!"), sym("cap"), sym("slen")]],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("pos"), 32], sym("cap")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("v0"),
                                                [sym("vec"), sym("i8"), 16],
                                                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")], sym("vt")]
                                            ],
                                            [
                                                sym("v1"),
                                                [sym("vec"), sym("i8"), 16],
                                                [
                                                    sym("veq"),
                                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), [sym("+"), sym("pos"), 16]],
                                                    sym("vt")
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("vmask"), [sym("vor"), sym("v0"), sym("v1")]], 0],
                                            [
                                                sym("let"),
                                                [[sym("ma"), sym("i64"), [sym("vmask"), sym("v0")]]],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("ma"), 0],
                                                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("ma")]], 3]]],
                                                    [
                                                        sym("ret"),
                                                        [
                                                            sym("fix-word"),
                                                            [sym("shl"), [sym("+"), [sym("+"), sym("pos"), 16], [sym("ctz"), [sym("vmask"), sym("v1")]]], 3]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<="), [sym("+"), sym("pos"), 16], sym("cap")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("m1"),
                                                sym("i64"),
                                                [
                                                    sym("vmask"),
                                                    [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")], sym("vt")]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("m1"), 0],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m1")]], 3]]]
                                        ],
                                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                                    ]
                                ],
                                [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                            ]
                        ]
                    ],
                    [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("p1"), 16], sym("slen")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("vt"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vbcast"), [sym("vec"), sym("i8"), 16], sym("target")]
                                ],
                                [
                                    sym("e0"),
                                    [sym("vec"), sym("i8"), 16],
                                    [
                                        sym("veq"),
                                        [sym("vload"), [sym("vec"), sym("i8"), 16], [sym("ptr+"), sym("sp"), sym("p1")], 0],
                                        sym("vt")
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("vred"), sym("min"), sym("e0")], 0],
                                [
                                    sym("ret"),
                                    [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), [sym("ctz"), [sym("vmask"), sym("e0")]]], 3]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("p2"), sym("i64"), [sym("+"), sym("p1"), 16]]],
                                [
                                    sym("if"),
                                    [sym("<="), [sym("+"), sym("p2"), 16], sym("slen")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("e1"),
                                                [sym("vec"), sym("i8"), 16],
                                                [
                                                    sym("veq"),
                                                    [sym("vload"), [sym("vec"), sym("i8"), 16], [sym("ptr+"), sym("sp"), sym("p2")], 0],
                                                    sym("vt")
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("vred"), sym("min"), sym("e1")], 0],
                                            [
                                                sym("ret"),
                                                [sym("fix-word"), [sym("shl"), [sym("+"), sym("p2"), [sym("ctz"), [sym("vmask"), sym("e1")]]], 3]]
                                            ]
                                        ],
                                        [
                                            sym("tailcall"),
                                            "rt_w1d_find_byte_words",
                                            sym("sp"),
                                            [sym("+"), sym("p2"), 16],
                                            sym("slen"),
                                            sym("target")
                                        ]
                                    ]
                                ],
                                [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p2"), sym("slen"), sym("target")]
                            ]
                        ]
                    ],
                    [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
                ],
                [
                    sym("portable"),
                    [
                        sym("if"),
                        [sym(">"), [sym("+"), sym("p1"), 8], sym("slen")],
                        [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("ones"), sym("i64"), 72340172838076673],
                            [sym("pat"), sym("i64"), [sym("*"), sym("target"), sym("ones")]],
                            [sym("x0"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("p1")], sym("pat")]],
                            [
                                sym("hz0"),
                                sym("i64"),
                                [
                                    sym("and"),
                                    [sym("and"), [sym("-"), sym("x0"), sym("ones")], [sym("xor"), sym("x0"), -1]],
                                    -9187201950435737472
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("hz0"), 0],
                            [
                                sym("ret"),
                                [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), [sym("shr"), [sym("ctz"), sym("hz0")], 3]], 3]]
                            ]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1d_find_byte_words",
                            sym("sp"),
                            [sym("+"), sym("p1"), 8],
                            sym("slen"),
                            sym("target")
                        ]
                    ]
                ]
            ]
        ]
    ]

# Part 4 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_b_bytes_find_byte` .. `rt_b_bytes_skip_ws` (2 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_04():
    return [
        [
            sym("routine"),
            "rt_b_bytes_find_byte",
            [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("byte_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("byte_v")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [
                            sym("!="),
                            [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6], [sym("or"), sym("wstart"), sym("wb")]], 7],
                            0
                        ],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_bytes_find_byte_full",
                        [sym("i64->val"), sym("ws")],
                        [sym("i64->val"), sym("wstart")],
                        [sym("i64->val"), sym("wb")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("u>="), sym("pos"), sym("slen")],
                        [
                            sym("if"),
                            [sym("<"), sym("pos"), 0],
                            [
                                sym("tailcall"),
                                "rt_w1d_bytes_find_byte_full",
                                [sym("i64->val"), sym("ws")],
                                [sym("i64->val"), sym("wstart")],
                                [sym("i64->val"), sym("wb")]
                            ],
                            [sym("ret"), [sym("i64->val"), -8]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]],
                            [sym("target"), sym("i64"), [sym("and"), [sym("sar"), sym("wb"), 3], 255]]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("x86-64"),
                                [
                                    sym("if"),
                                    [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("vt"),
                                                [sym("vec"), sym("i8"), 16],
                                                [sym("vbcast"), [sym("vec"), sym("i8"), 16], sym("target")]
                                            ],
                                            [
                                                sym("m0"),
                                                sym("i64"),
                                                [
                                                    sym("vmask"),
                                                    [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")], sym("vt")]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("m0"), 0],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]], 3]]]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("p"), sym("i64"), [sym("+"), sym("pos"), 16]],
                                                [sym("cap"), sym("i64"), [sym("+"), sym("pos"), 144]]
                                            ],
                                            [sym("if"), [sym(">"), sym("cap"), sym("slen")], [sym("set!"), sym("cap"), sym("slen")]],
                                            [
                                                sym("while"),
                                                [sym("<="), [sym("+"), sym("p"), 32], sym("cap")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("v0"),
                                                            [sym("vec"), sym("i8"), 16],
                                                            [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("p")], sym("vt")]
                                                        ],
                                                        [
                                                            sym("v1"),
                                                            [sym("vec"), sym("i8"), 16],
                                                            [
                                                                sym("veq"),
                                                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), [sym("+"), sym("p"), 16]],
                                                                sym("vt")
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), [sym("vmask"), [sym("vor"), sym("v0"), sym("v1")]], 0],
                                                        [
                                                            sym("let"),
                                                            [[sym("ma"), sym("i64"), [sym("vmask"), sym("v0")]]],
                                                            [
                                                                sym("if"),
                                                                [sym("!="), sym("ma"), 0],
                                                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("p"), [sym("ctz"), sym("ma")]], 3]]],
                                                                [
                                                                    sym("ret"),
                                                                    [
                                                                        sym("fix-word"),
                                                                        [sym("shl"), [sym("+"), [sym("+"), sym("p"), 16], [sym("ctz"), [sym("vmask"), sym("v1")]]], 3]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [sym("set!"), sym("p"), [sym("+"), sym("p"), 32]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("<="), [sym("+"), sym("p"), 16], sym("cap")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("m1"),
                                                            sym("i64"),
                                                            [
                                                                sym("vmask"),
                                                                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("p")], sym("vt")]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("m1"), 0],
                                                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("p"), [sym("ctz"), sym("m1")]], 3]]]
                                                    ],
                                                    [sym("set!"), sym("p"), [sym("+"), sym("p"), 16]]
                                                ]
                                            ],
                                            [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p"), sym("slen"), sym("target")]
                                        ]
                                    ]
                                ],
                                [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                            ],
                            [
                                sym("portable"),
                                [sym("tailcall"), "rt_w1d_find_byte_short", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_skip_ws",
            [[sym("s"), sym("val")], [sym("start"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6], sym("wstart")], 7], 0],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_bytes_skip_ws_full",
                        [sym("i64->val"), sym("ws")],
                        [sym("i64->val"), sym("wstart")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("u>="), sym("pos"), sym("slen")],
                        [
                            sym("if"),
                            [sym("<"), sym("pos"), 0],
                            [
                                sym("tailcall"),
                                "rt_w1d_bytes_skip_ws_full",
                                [sym("i64->val"), sym("ws")],
                                [sym("i64->val"), sym("wstart")]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("b0"),
                                sym("i64"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("pos"), 14]]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("u>"), sym("b0"), 32], [sym("ret"), [sym("i64->val"), sym("wstart")]]],
                        [
                            sym("if"),
                            [sym("!="), sym("b0"), 32],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("b0"), 10],
                                    [sym("and"), [sym("!="), sym("b0"), 9], [sym("!="), sym("b0"), 13]]
                                ],
                                [sym("ret"), [sym("i64->val"), sym("wstart")]]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("pos1"), sym("i64"), [sym("+"), sym("pos"), 1]]],
                        [
                            sym("if"),
                            [sym(">="), sym("pos1"), sym("slen")],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("b1"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("pos"), 15]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("u>"), sym("b1"), 32],
                                [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 8]]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("b1"), 32],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("b1"), 10],
                                        [sym("and"), [sym("!="), sym("b1"), 9], [sym("!="), sym("b1"), 13]]
                                    ],
                                    [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 8]]]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("pos2"), sym("i64"), [sym("+"), sym("pos"), 2]]],
                            [
                                sym("if"),
                                [sym(">="), sym("pos2"), sym("slen")],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                            ],
                            [
                                sym("impl"),
                                [
                                    sym("x86-64"),
                                    [
                                        sym("let"),
                                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]]],
                                        [
                                            sym("if"),
                                            [sym("<="), [sym("+"), sym("pos2"), 16], sym("slen")],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("vsp"),
                                                        [sym("vec"), sym("i8"), 16],
                                                        [
                                                            sym("vload"),
                                                            [sym("vec"), sym("i8"), 16],
                                                            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_ws"]]],
                                                            96
                                                        ]
                                                    ],
                                                    [
                                                        sym("m"),
                                                        sym("i64"),
                                                        [
                                                            sym("xor"),
                                                            [
                                                                sym("vmask"),
                                                                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos2")], sym("vsp")]
                                                            ],
                                                            65535
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("m"), 0],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [sym("p0"), sym("i64"), [sym("+"), sym("pos2"), [sym("ctz"), sym("m")]]],
                                                            [sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("p0")]]]
                                                        ],
                                                        [sym("if"), [sym("u>"), sym("b"), 32], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p0"), 3]]]],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [sym("!="), sym("b"), 10],
                                                                [sym("and"), [sym("!="), sym("b"), 9], [sym("!="), sym("b"), 13]]
                                                            ],
                                                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p0"), 3]]]
                                                        ],
                                                        [
                                                            sym("tailcall"),
                                                            "rt_w1d_skip_ws_rest",
                                                            [sym("+"), sym("ws"), 14],
                                                            [sym("+"), sym("p0"), 1],
                                                            sym("slen")
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("tailcall"),
                                                    "rt_w1d_skip_ws_rest",
                                                    [sym("+"), sym("ws"), 14],
                                                    [sym("+"), sym("pos2"), 16],
                                                    sym("slen")
                                                ]
                                            ]
                                        ],
                                        [sym("tailcall"), "rt_w1d_skip_ws_rest", [sym("+"), sym("ws"), 14], sym("pos2"), sym("slen")]
                                    ]
                                ],
                                [
                                    sym("portable"),
                                    [sym("tailcall"), "rt_w1d_skip_ws_rest", [sym("+"), sym("ws"), 14], sym("pos2"), sym("slen")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Part 5 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_w1d_skip_ws_rest` .. `rt_b_bytes_scan_atom` (2 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_05():
    return [
        [
            sym("routine"),
            "rt_w1d_skip_ws_rest",
            [[sym("sp_i"), sym("i64")], [sym("pos"), sym("i64")], [sym("slen"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sp_i")]]],
                [
                    sym("impl"),
                    [
                        sym("x86-64"),
                        [
                            sym("if"),
                            [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("vsp"),
                                        [sym("vec"), sym("i8"), 16],
                                        [
                                            sym("vload"),
                                            [sym("vec"), sym("i8"), 16],
                                            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_ws"]]],
                                            96
                                        ]
                                    ],
                                    [
                                        sym("m0"),
                                        sym("i64"),
                                        [
                                            sym("xor"),
                                            [
                                                sym("vmask"),
                                                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")], sym("vsp")]
                                            ],
                                            65535
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("m0"), 0],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("p0"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]]],
                                            [sym("b0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("p0")]]]
                                        ],
                                        [sym("if"), [sym("u>"), sym("b0"), 32], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p0"), 3]]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("b0"), 10],
                                                [sym("and"), [sym("!="), sym("b0"), 9], [sym("!="), sym("b0"), 13]]
                                            ],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p0"), 3]]]
                                        ],
                                        [sym("set!"), sym("pos"), [sym("+"), sym("p0"), 1]]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                                    [
                                        sym("let"),
                                        [[sym("nonsp"), sym("i64"), 0]],
                                        [
                                            sym("while"),
                                            [sym("=="), 1, 1],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("m"),
                                                        sym("i64"),
                                                        [
                                                            sym("xor"),
                                                            [
                                                                sym("vmask"),
                                                                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")], sym("vsp")]
                                                            ],
                                                            65535
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("m"), 0],
                                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]],
                                                    [
                                                        sym("progn"),
                                                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]]],
                                                        [
                                                            sym("let"),
                                                            [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                                                            [sym("if"), [sym("u>"), sym("b"), 32], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("and"),
                                                                    [sym("!="), sym("b"), 10],
                                                                    [sym("and"), [sym("!="), sym("b"), 9], [sym("!="), sym("b"), 13]]
                                                                ],
                                                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                                            ],
                                                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                                                            [sym("set!"), sym("nonsp"), [sym("+"), sym("nonsp"), 1]],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("and"),
                                                                    [sym(">="), sym("nonsp"), 2],
                                                                    [sym(">="), [sym("-"), sym("slen"), sym("pos")], 32],
                                                                    [
                                                                        sym("!="),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                                                        0
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_w1x_skip_ws_avx", sym("sp"), sym("pos"), sym("slen")]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [sym("if"), [sym(">"), [sym("+"), sym("pos"), 16], sym("slen")], [sym("break")]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("pos"), sym("slen")],
                            [
                                sym("let"),
                                [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                                [sym("if"), [sym("u>"), sym("b"), 32], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("b"), 32],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("b"), 10],
                                            [sym("and"), [sym("!="), sym("b"), 9], [sym("!="), sym("b"), 13]]
                                        ],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                    ],
                    [
                        sym("aarch64"),
                        [
                            sym("if"),
                            [sym(">="), [sym("-"), sym("slen"), sym("pos")], 16],
                            [sym("tailcall"), "rt_w1x_skip_ws_avx", sym("sp"), sym("pos"), sym("slen")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_ws"]]]],
                        [sym("lim8"), sym("i64"), [sym("-"), sym("slen"), 7]],
                        [sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3]]
                    ],
                    [
                        sym("while"),
                        [
                            sym("and"),
                            [sym("<"), sym("pos"), sym("lim8")],
                            [sym("=="), [sym("load"), sym("i64"), sym("sp"), sym("pos")], 2314885530818453536]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("lim4")],
                        [
                            sym("let"),
                            [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c0")]], 0],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("c1"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 1]]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c1")]], 0],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 1], 3]]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("c2"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 2]]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c2")]], 0],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 2], 3]]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("c3"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 3]]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c3")]], 0],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 3], 3]]]
                            ]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("slen")],
                        [
                            sym("let"),
                            [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                            ]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_scan_atom",
            [[sym("s"), sym("val")], [sym("start"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6], sym("wstart")], 7], 0],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_bytes_scan_atom_full",
                        [sym("i64->val"), sym("ws")],
                        [sym("i64->val"), sym("wstart")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [
                        sym("if"),
                        [sym("u>="), sym("pos"), sym("slen")],
                        [
                            sym("if"),
                            [sym("<"), sym("pos"), 0],
                            [
                                sym("tailcall"),
                                "rt_w1d_bytes_scan_atom_full",
                                [sym("i64->val"), sym("ws")],
                                [sym("i64->val"), sym("wstart")]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("ws")]],
                            [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 14]]]
                                    ]
                                ],
                                0
                            ],
                            [sym("ret"), [sym("i64->val"), sym("wstart")]]
                        ],
                        [
                            sym("if"),
                            [sym(">"), [sym("+"), sym("pos"), 8], sym("slen")],
                            [
                                sym("progn"),
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("pos"), sym("slen")],
                                    [
                                        sym("if"),
                                        [
                                            sym("!="),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [
                                                    sym("load"),
                                                    sym("i8"),
                                                    sym("lut"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 14]]]
                                                ]
                                            ],
                                            0
                                        ],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 15]]]
                                    ]
                                ],
                                0
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 8]]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 16]]]
                                    ]
                                ],
                                0
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 16]]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 17]]]
                                    ]
                                ],
                                0
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 24]]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 18]]]
                                    ]
                                ],
                                0
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 32]]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 19]]]
                                    ]
                                ],
                                0
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 40]]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 20]]]
                                    ]
                                ],
                                0
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 48]]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 21]]]
                                    ]
                                ],
                                0
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 56]]]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1d_scan_atom_rest",
                            [sym("ptr+"), sym("sp"), 14],
                            [sym("+"), sym("pos"), 8],
                            sym("slen")
                        ]
                    ]
                ]
            ]
        ]
    ]

# Part 6 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_w1d_scan_atom_rest` .. `rt_w1d_json_special` (2 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_06():
    return [
        [
            sym("routine"),
            "rt_w1d_scan_atom_rest",
            [[sym("sp"), sym("ptr")], [sym("pos"), sym("i64")], [sym("slen"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                        [
                            sym("let*"),
                            [
                                [sym("ak"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_atom_k"]]]],
                                [
                                    sym("k211"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("ak"), 0]
                                ],
                                [
                                    sym("k59"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("ak"), 32]
                                ],
                                [
                                    sym("k96"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("ak"), 64]
                                ],
                                [
                                    sym("v0"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                ],
                                [
                                    sym("m0"),
                                    sym("i64"),
                                    [
                                        sym("vmask"),
                                        [
                                            sym("vor"),
                                            [sym("vor"), [sym("vadd"), sym("v0"), sym("k211")], sym("v0")],
                                            [sym("vor"), [sym("veq"), sym("v0"), sym("k59")], [sym("veq"), sym("v0"), sym("k96")]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("m0"), 0],
                                [
                                    sym("let*"),
                                    [
                                        [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]],
                                        [sym("idx0"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]]]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("!="),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [
                                                    sym("load"),
                                                    sym("i8"),
                                                    sym("lut"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx0")]]
                                                ]
                                            ],
                                            0
                                        ],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx0"), 3]]]
                                    ],
                                    [sym("set!"), sym("m0"), [sym("and"), sym("m0"), [sym("-"), sym("m0"), 1]]],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("m0"), 0],
                                        [
                                            sym("let"),
                                            [[sym("idx"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]]]],
                                            [
                                                sym("if"),
                                                [
                                                    sym("!="),
                                                    [
                                                        sym("zext"),
                                                        sym("i64"),
                                                        [
                                                            sym("load"),
                                                            sym("i8"),
                                                            sym("lut"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                                        ]
                                                    ],
                                                    0
                                                ],
                                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3]]]
                                            ],
                                            [sym("set!"), sym("m0"), [sym("and"), sym("m0"), [sym("-"), sym("m0"), 1]]]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]],
                            [
                                sym("if"),
                                [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("v1"),
                                            [sym("vec"), sym("i8"), 16],
                                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                        ],
                                        [
                                            sym("m1"),
                                            sym("i64"),
                                            [
                                                sym("vmask"),
                                                [
                                                    sym("vor"),
                                                    [sym("vor"), [sym("vadd"), sym("v1"), sym("k211")], sym("v1")],
                                                    [sym("vor"), [sym("veq"), sym("v1"), sym("k59")], [sym("veq"), sym("v1"), sym("k96")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("m1"), 0],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]],
                                                [sym("idx1"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m1")]]]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("!="),
                                                    [
                                                        sym("zext"),
                                                        sym("i64"),
                                                        [
                                                            sym("load"),
                                                            sym("i8"),
                                                            sym("lut"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx1")]]
                                                        ]
                                                    ],
                                                    0
                                                ],
                                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx1"), 3]]]
                                            ],
                                            [sym("set!"), sym("m1"), [sym("and"), sym("m1"), [sym("-"), sym("m1"), 1]]],
                                            [
                                                sym("while"),
                                                [sym("!="), sym("m1"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("idx"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m1")]]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("!="),
                                                            [
                                                                sym("zext"),
                                                                sym("i64"),
                                                                [
                                                                    sym("load"),
                                                                    sym("i8"),
                                                                    sym("lut"),
                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                                                ]
                                                            ],
                                                            0
                                                        ],
                                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3]]]
                                                    ],
                                                    [sym("set!"), sym("m1"), [sym("and"), sym("m1"), [sym("-"), sym("m1"), 1]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym(">="), [sym("-"), sym("slen"), sym("pos")], 32],
                                    [
                                        sym("!="),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                        0
                                    ]
                                ],
                                [sym("tailcall"), "rt_w1x_scan_atom_avx", sym("sp"), sym("pos"), sym("slen")]
                            ],
                            [
                                sym("while"),
                                [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("v"),
                                            [sym("vec"), sym("i8"), 16],
                                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                        ],
                                        [
                                            sym("m"),
                                            sym("i64"),
                                            [
                                                sym("vmask"),
                                                [
                                                    sym("vor"),
                                                    [sym("vor"), [sym("vadd"), sym("v"), sym("k211")], sym("v")],
                                                    [sym("vor"), [sym("veq"), sym("v"), sym("k59")], [sym("veq"), sym("v"), sym("k96")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("m"), 0],
                                        [
                                            sym("let"),
                                            [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
                                            [
                                                sym("while"),
                                                [sym("!="), sym("m"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("idx"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("!="),
                                                            [
                                                                sym("zext"),
                                                                sym("i64"),
                                                                [
                                                                    sym("load"),
                                                                    sym("i8"),
                                                                    sym("lut"),
                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                                                ]
                                                            ],
                                                            0
                                                        ],
                                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3]]]
                                                    ],
                                                    [sym("set!"), sym("m"), [sym("and"), sym("m"), [sym("-"), sym("m"), 1]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                        [sym("tailcall"), "rt_w1x_scan_atom_avx", sym("sp"), sym("pos"), sym("slen")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [sym("c01"), sym("i64"), 72340172838076673],
                            [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
                        ],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("pos"), 8], sym("slen")],
                            [
                                sym("let*"),
                                [
                                    [sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), sym("pos")]],
                                    [sym("m"), sym("i64"), [sym("or"), sym("w"), [sym("-"), sym("w"), 3255307777713450285]]],
                                    [sym("x"), sym("i64"), [sym("xor"), sym("w"), 4268070197446523707]]
                                ],
                                [
                                    sym("set!"),
                                    sym("m"),
                                    [sym("or"), sym("m"), [sym("and"), [sym("-"), sym("x"), sym("c01")], [sym("xor"), sym("x"), -1]]]
                                ],
                                [sym("set!"), sym("x"), [sym("xor"), sym("w"), 6944656592455360608]],
                                [
                                    sym("set!"),
                                    sym("m"),
                                    [
                                        sym("and"),
                                        [sym("or"), sym("m"), [sym("and"), [sym("-"), sym("x"), sym("c01")], [sym("xor"), sym("x"), -1]]],
                                        -9187201950435737472
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("m"), 0],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]],
                                    [
                                        sym("let"),
                                        [[sym("idx"), sym("i64"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("m")], 3]]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("!="),
                                                [
                                                    sym("zext"),
                                                    sym("i64"),
                                                    [
                                                        sym("load"),
                                                        sym("i8"),
                                                        sym("lut"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                                    ]
                                                ],
                                                0
                                            ],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3]]]
                                        ],
                                        [sym("set!"), sym("pos"), [sym("+"), sym("idx"), 1]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
                [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("slen")],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i8"),
                                    sym("lut"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                ]
                            ],
                            0
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_json_special",
            [[sym("sp_i"), sym("i64")], [sym("pos"), sym("i64")], [sym("lim"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sp_i")]]],
                [
                    sym("impl"),
                    [
                        sym("x86-64"),
                        [
                            sym("if"),
                            [sym("<="), [sym("+"), sym("pos"), 16], sym("lim")],
                            [
                                sym("let"),
                                [
                                    [sym("v32"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 32]],
                                    [sym("quote_v"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 34]],
                                    [sym("slash_v"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 92]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("pos"), 16], sym("lim")],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("w"),
                                                [sym("vec"), sym("i8"), 16],
                                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                            ],
                                            [
                                                sym("hit"),
                                                sym("i64"),
                                                [
                                                    sym("vmask"),
                                                    [
                                                        sym("vor"),
                                                        [sym("vgt"), sym("v32"), sym("w")],
                                                        [sym("vor"), [sym("veq"), sym("w"), sym("quote_v")], [sym("veq"), sym("w"), sym("slash_v")]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("hit"), 0],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("hit")]], 3]]]
                                        ]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("pos"), 8], sym("lim")],
                            [
                                sym("let*"),
                                [
                                    [sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), sym("pos")]],
                                    [sym("q"), sym("i64"), [sym("xor"), sym("w"), 2459565876494606882]],
                                    [sym("b"), sym("i64"), [sym("xor"), sym("w"), 6655295901103053916]],
                                    [sym("low"), sym("i64"), [sym("or"), sym("w"), [sym("-"), sym("w"), 2314885530818453536]]],
                                    [
                                        sym("m"),
                                        sym("i64"),
                                        [
                                            sym("or"),
                                            sym("low"),
                                            [
                                                sym("or"),
                                                [sym("and"), [sym("-"), sym("q"), 72340172838076673], [sym("xor"), sym("q"), -1]],
                                                [sym("and"), [sym("-"), sym("b"), 72340172838076673], [sym("xor"), sym("b"), -1]]
                                            ]
                                        ]
                                    ],
                                    [sym("hit"), sym("i64"), [sym("and"), sym("m"), -9187201950435737472]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("hit"), 0],
                                    [
                                        sym("ret"),
                                        [
                                            sym("fix-word"),
                                            [sym("shl"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hit")], 3]], 3]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("lim")],
                    [
                        sym("let"),
                        [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("<"), sym("b"), 32],
                                [sym(">="), sym("b"), 128],
                                [sym("=="), sym("b"), 34],
                                [sym("=="), sym("b"), 92]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                        ]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lim"), 3]]]
            ]
        ]
    ]

# Part 7 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_w1d_bounded_scan` .. `rt_w1d_strbuf_err` (7 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_07():
    return [
        [
            sym("routine"),
            "rt_w1d_bounded_scan",
            [
                [sym("s"), sym("val")],
                [sym("start"), sym("val")],
                [sym("end"), sym("val")],
                [sym("mode"), sym("i64")],
                [sym("target"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("a"), sym("i64"), [sym("val->i64"), sym("start")]],
                    [sym("b"), sym("i64"), [sym("val->i64"), sym("end")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("a"), sym("b")], 7], 0],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("let*"),
                    [
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]],
                        [sym("lo"), sym("i64"), [sym("sar"), sym("a"), 3]],
                        [sym("hi"), sym("i64"), [sym("sar"), sym("b"), 3]]
                    ],
                    [sym("if"), [sym("<"), sym("hi"), 0], [sym("set!"), sym("hi"), 0]],
                    [sym("if"), [sym(">"), sym("hi"), sym("n")], [sym("set!"), sym("hi"), sym("n")]],
                    [sym("if"), [sym("<"), sym("lo"), 0], [sym("set!"), sym("lo"), 0]],
                    [sym("if"), [sym(">"), sym("lo"), sym("hi")], [sym("set!"), sym("lo"), sym("hi")]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("-"), sym("hi"), sym("lo")], 6]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]]],
                        [
                            sym("if"),
                            [sym("=="), sym("mode"), 0],
                            [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("lo"), sym("hi"), sym("target")]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("mode"), 1],
                            [sym("tailcall"), "rt_w1d_json_special", [sym("+"), sym("ws"), 14], sym("lo"), sym("hi")]
                        ],
                        [sym("tailcall"), "rt_w1d_skip_ws_rest", [sym("+"), sym("ws"), 14], sym("lo"), sym("hi")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_find_byte_in",
            [
                [sym("s"), sym("val")],
                [sym("start"), sym("val")],
                [sym("end"), sym("val")],
                [sym("ch"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("a"), sym("i64"), [sym("val->i64"), sym("start")]],
                    [sym("b"), sym("i64"), [sym("val->i64"), sym("end")]],
                    [sym("wch"), sym("i64"), [sym("val->i64"), sym("ch")]]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [
                            sym("and"),
                            [sym("or"), [sym("or"), [sym("xor"), sym("ws"), 2], sym("a")], [sym("or"), sym("b"), sym("wch")]],
                            7
                        ],
                        0
                    ],
                    [
                        sym("progn"),
                        [sym("if"), [sym("!="), [sym("and"), sym("wch"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                        [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]],
                        [sym("lo"), sym("i64"), [sym("sar"), sym("a"), 3]],
                        [sym("hi"), sym("i64"), [sym("sar"), sym("b"), 3]],
                        [sym("target"), sym("i64"), [sym("and"), [sym("sar"), sym("wch"), 3], 255]]
                    ],
                    [sym("if"), [sym("<"), sym("hi"), 0], [sym("set!"), sym("hi"), 0]],
                    [sym("if"), [sym(">"), sym("hi"), sym("n")], [sym("set!"), sym("hi"), sym("n")]],
                    [sym("if"), [sym("<"), sym("lo"), 0], [sym("set!"), sym("lo"), 0]],
                    [sym("if"), [sym(">"), sym("lo"), sym("hi")], [sym("set!"), sym("lo"), sym("hi")]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("-"), sym("hi"), sym("lo")], 6]]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("lo"), sym("hi")], [sym("ret"), [sym("i64->val"), -8]]],
                    [
                        sym("let"),
                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]]],
                        [
                            sym("if"),
                            [sym("<"), [sym("-"), sym("hi"), sym("lo")], 16],
                            [
                                sym("progn"),
                                [
                                    sym("while"),
                                    [sym("<"), sym("lo"), sym("hi")],
                                    [
                                        sym("if"),
                                        [
                                            sym("=="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("lo")]],
                                            sym("target")
                                        ],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lo"), 3]]]
                                    ],
                                    [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 1]]
                                ],
                                [sym("ret"), [sym("i64->val"), -8]]
                            ]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("x86-64"),
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("vt"),
                                            [sym("vec"), sym("i8"), 16],
                                            [sym("vbcast"), [sym("vec"), sym("i8"), 16], sym("target")]
                                        ],
                                        [
                                            sym("m0"),
                                            sym("i64"),
                                            [
                                                sym("vmask"),
                                                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("lo")], sym("vt")]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("m0"), 0],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("m0")]], 3]]]
                                    ],
                                    [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 16]],
                                    [sym("if"), [sym("=="), sym("lo"), sym("hi")], [sym("ret"), [sym("i64->val"), -8]]],
                                    [
                                        sym("if"),
                                        [sym("<"), [sym("-"), sym("hi"), sym("lo")], 16],
                                        [
                                            sym("progn"),
                                            [
                                                sym("while"),
                                                [sym("<"), sym("lo"), sym("hi")],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("=="),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("lo")]],
                                                        sym("target")
                                                    ],
                                                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lo"), 3]]]
                                                ],
                                                [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 1]]
                                            ],
                                            [sym("ret"), [sym("i64->val"), -8]]
                                        ]
                                    ],
                                    [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("lo"), sym("hi"), sym("target")]
                                ]
                            ],
                            [
                                sym("portable"),
                                [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("lo"), sym("hi"), sym("target")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_find_json_special",
            [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("a"), sym("i64"), [sym("val->i64"), sym("start")]],
                    [sym("b"), sym("i64"), [sym("val->i64"), sym("end")]]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("and"), [sym("or"), [sym("xor"), sym("ws"), 2], [sym("or"), sym("a"), sym("b")]], 7],
                        0
                    ],
                    [
                        sym("progn"),
                        [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]],
                        [sym("lo"), sym("i64"), [sym("sar"), sym("a"), 3]],
                        [sym("hi"), sym("i64"), [sym("sar"), sym("b"), 3]]
                    ],
                    [sym("if"), [sym("<"), sym("hi"), 0], [sym("set!"), sym("hi"), 0]],
                    [sym("if"), [sym(">"), sym("hi"), sym("n")], [sym("set!"), sym("hi"), sym("n")]],
                    [sym("if"), [sym("<"), sym("lo"), 0], [sym("set!"), sym("lo"), 0]],
                    [sym("if"), [sym(">"), sym("lo"), sym("hi")], [sym("set!"), sym("lo"), sym("hi")]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("-"), sym("hi"), sym("lo")], 6]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("lo"), sym("hi")],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
                    ],
                    [
                        sym("let"),
                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]]],
                        [
                            sym("if"),
                            [sym("<"), [sym("-"), sym("hi"), sym("lo")], 16],
                            [
                                sym("progn"),
                                [
                                    sym("while"),
                                    [sym("<"), sym("lo"), sym("hi")],
                                    [
                                        sym("let"),
                                        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("lo")]]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("or"),
                                                [sym("<"), sym("c"), 32],
                                                [sym(">="), sym("c"), 128],
                                                [sym("=="), sym("c"), 34],
                                                [sym("=="), sym("c"), 92]
                                            ],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lo"), 3]]]
                                        ]
                                    ],
                                    [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 1]]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
                            ]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("x86-64"),
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("w"),
                                            [sym("vec"), sym("i8"), 16],
                                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("lo")]
                                        ],
                                        [sym("v32"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 32]],
                                        [sym("qv"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 34]],
                                        [sym("sv"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 92]],
                                        [
                                            sym("hit"),
                                            sym("i64"),
                                            [
                                                sym("vmask"),
                                                [
                                                    sym("vor"),
                                                    [sym("vgt"), sym("v32"), sym("w")],
                                                    [sym("vor"), [sym("veq"), sym("w"), sym("qv")], [sym("veq"), sym("w"), sym("sv")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("hit"), 0],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("hit")]], 3]]]
                                    ],
                                    [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 16]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("lo"), sym("hi")],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), [sym("-"), sym("hi"), sym("lo")], 16],
                                        [
                                            sym("progn"),
                                            [
                                                sym("while"),
                                                [sym("<"), sym("lo"), sym("hi")],
                                                [
                                                    sym("let"),
                                                    [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("lo")]]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("<"), sym("c"), 32],
                                                            [sym(">="), sym("c"), 128],
                                                            [sym("=="), sym("c"), 34],
                                                            [sym("=="), sym("c"), 92]
                                                        ],
                                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lo"), 3]]]
                                                    ]
                                                ],
                                                [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 1]]
                                            ],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
                                        ]
                                    ],
                                    [sym("tailcall"), "rt_w1d_json_special", [sym("+"), sym("ws"), 14], sym("lo"), sym("hi")]
                                ]
                            ],
                            [
                                sym("portable"),
                                [sym("tailcall"), "rt_w1d_json_special", [sym("+"), sym("ws"), 14], sym("lo"), sym("hi")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_skip_json_ws",
            [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_bounded_scan", sym("s"), sym("start"), sym("end"), 2, 0]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_alloc",
            [[sym("cap"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("size"), sym("i64"), [sym("and"), [sym("+"), sym("cap"), 31], -8]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("size")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("size"), 8], 208]],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                [sym("store"), sym("i64"), sym("pp"), 16, sym("cap")],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("memset"),
                        [sym("ptr+"), sym("pp"), 24],
                        [sym("trunc"), sym("i8"), 0],
                        [sym("-"), sym("size"), 24]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbufp",
            [[sym("sb"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 5], [sym("ret"), [None]]],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 208],
                        [sym("true")],
                        [None]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_err",
            [[sym("sb"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("tailcall"),
                "rt_w1d_err_expects_val",
                [sym("data"), "rt_d_ef_strbuf"],
                [sym("val->i64"), sym("sb")]
            ]
        ]
    ]

# Part 8 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_b_strbuf_new` .. `rt_w1d_strbuf_copy_commit` (9 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_08():
    return [
        [
            sym("routine"),
            "rt_b_strbuf_new",
            [[sym("cap"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("cap")]],
                    [sym("n"), sym("i64"), [sym("sar"), sym("w"), 3]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("w"), 7], 0], [sym("u>"), sym("n"), 268435456]],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("let"),
                    [[sym("size"), sym("i64"), [sym("if"), [sym("<"), sym("n"), 32], 32, sym("n")]]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("size"), 6]]]
                    ],
                    [sym("tailcall"), "rt_w1d_strbuf_alloc", sym("size"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_len",
            [[sym("sb"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 208],
                    [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                [
                    sym("ret"),
                    [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3], 3]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_writable",
            [[sym("sb"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("sb")], 5]],
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("u>="), sym("obj"), sym("ns")],
                        [sym("u>="), sym("obj"), sym("ab")],
                        [sym("u<"), sym("obj"), sym("ne")]
                    ],
                    [sym("ret"), 1]
                ],
                [
                    sym("let"),
                    [[sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                    [
                        sym("ret"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("ab"), 0],
                                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("or"), [sym("=="), sym("mode"), 0], [sym("=="), sym("mode"), 3]],
                                [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                                [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                            ],
                            1,
                            0
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_room",
            [[sym("sb"), sym("val")], [sym("extra"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]],
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("w"), 7], 5],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    [sym("ret"), -1]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                    [sym("ret"), -1]
                ],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), [sym("+"), sym("n"), sym("extra")], [sym("load"), sym("i64"), sym("p"), 11]],
                            [sym("=="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                        ],
                        [sym("ret"), -1]
                    ],
                    [sym("ret"), sym("n")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_reserve",
            [[sym("sb"), sym("val")], [sym("extra"), sym("i64")], [sym("unique"), sym("i64")]],
            sym("->"),
            [sym("val"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("val->i64"), [sym("call"), "rt_b_strbufp", sym("sb")]], [sym("val->i64"), [None]]],
                [sym("progn"), [sym("call"), "rt_w1d_strbuf_err", sym("sb")], [sym("ret"), [None], 0]]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("sb")]]],
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]],
                    [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11]],
                    [sym("need"), sym("i64"), [sym("+"), sym("n"), sym("extra")]]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("need"), 268435456],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None], 0]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("extra"), 6]]]
                ],
                [sym("if"), [sym("=="), sym("extra"), 0], [sym("ret"), sym("sb"), sym("n")]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("unique"), 0],
                        [sym("<="), sym("need"), sym("cap")],
                        [sym("!="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                    ],
                    [sym("ret"), sym("sb"), sym("n")]
                ],
                [
                    sym("let"),
                    [[sym("next"), sym("i64"), sym("cap")]],
                    [
                        sym("while"),
                        [sym("<"), sym("next"), sym("need")],
                        [
                            sym("set!"),
                            sym("next"),
                            [sym("if"), [sym(">"), sym("next"), 134217728], 268435456, [sym("shl"), sym("next"), 1]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("+"), sym("next"), sym("n")], 6]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("out"), sym("val"), [sym("call"), "rt_w1d_strbuf_alloc", sym("next"), sym("n")]]],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 19]],
                            [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sb")], 19]],
                            sym("n")
                        ],
                        [sym("ret"), sym("out"), sym("n")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_byte",
            [[sym("sb"), sym("val")], [sym("b"), sym("val")], [sym("unique"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("b")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 0], [sym("tailcall"), "rt_w1d_err_not_num_val"]],
                [
                    sym("let-mv"),
                    [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                    [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), 1, sym("unique")],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("p"),
                            [sym("+"), sym("n"), 19],
                            [sym("trunc"), sym("i8"), [sym("sar"), sym("w"), 3]]
                        ],
                        [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), 1]],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_byte",
            [[sym("sb"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_byte",
            [[sym("sb"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("wb"), 7], 0], [sym("tailcall"), "rt_w1d_err_not_num_val"]],
                [
                    sym("let*"),
                    [
                        [sym("ws"), sym("i64"), [sym("val->i64"), sym("sb")]],
                        [sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("!="), [sym("and"), sym("ws"), 7], 5], [sym("=="), sym("mode"), 2]],
                        [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1]
                    ],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("ws")]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                            [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]],
                                [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11]]
                            ],
                            [
                                sym("if"),
                                [sym("u>="), sym("n"), sym("cap")],
                                [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("obj"), sym("i64"), [sym("-"), sym("ws"), 5]],
                                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                                    [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [
                                            sym("and"),
                                            [sym("u>="), sym("obj"), sym("ns")],
                                            [sym("u>="), sym("obj"), sym("ab")],
                                            [sym("u<"), sym("obj"), sym("ne")]
                                        ],
                                        [
                                            sym("and"),
                                            [sym("=="), sym("ab"), 0],
                                            [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                            [sym("or"), [sym("=="), sym("mode"), 0], [sym("=="), sym("mode"), 3]],
                                            [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                                            [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            sym("p"),
                                            [sym("+"), sym("n"), 19],
                                            [sym("trunc"), sym("i8"), [sym("sar"), sym("wb"), 3]]
                                        ],
                                        [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), 1]],
                                        [sym("ret"), sym("sb")]
                                    ]
                                ]
                            ],
                            [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_copy_commit",
            [
                [sym("out"), sym("val")],
                [sym("s"), sym("val")],
                [sym("lo"), sym("i64")],
                [sym("count"), sym("i64")],
                [sym("n"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("count"), 0], [sym("ret"), sym("out")]],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
                    [
                        sym("src"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("+"), [sym("val->i64"), sym("s")], 14], sym("lo")]]
                    ],
                    [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("count"), 16],
                    [sym("memcpy"), sym("dst"), sym("src"), sym("count")],
                    [
                        sym("if"),
                        [sym(">="), sym("count"), 8],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("dst"), 0, [sym("load"), sym("i64"), sym("src"), 0]],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("dst"),
                                [sym("-"), sym("count"), 8],
                                [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("count"), 8]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("count"), 4],
                            [
                                sym("progn"),
                                [sym("store"), sym("i32"), sym("dst"), 0, [sym("load"), sym("i32"), sym("src"), 0]],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    sym("dst"),
                                    [sym("-"), sym("count"), 4],
                                    [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("count"), 4]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("count"), 2],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i16"), sym("dst"), 0, [sym("load"), sym("i16"), sym("src"), 0]],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        sym("dst"),
                                        [sym("-"), sym("count"), 1],
                                        [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("count"), 1]]
                                    ]
                                ],
                                [sym("store"), sym("i8"), sym("dst"), 0, [sym("load"), sym("i8"), sym("src"), 0]]
                            ]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                [sym("ret"), sym("out")]
            ]
        ]
    ]

# Part 9 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_w1d_strbuf_copy_span` .. `rt_fbip_strbuf_push_slice` (7 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_09():
    return [
        [
            sym("routine"),
            "rt_w1d_strbuf_copy_span",
            [
                [sym("sb"), sym("val")],
                [sym("s"), sym("val")],
                [sym("lo"), sym("i64")],
                [sym("count"), sym("i64")],
                [sym("unique"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), sym("unique"), 0],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("call"), "rt_w1d_strbuf_room", sym("sb"), sym("count")]]],
                    [
                        sym("if"),
                        [sym(">="), sym("n"), 0],
                        [
                            sym("tailcall"),
                            "rt_w1d_strbuf_copy_commit",
                            sym("sb"),
                            sym("s"),
                            sym("lo"),
                            sym("count"),
                            sym("n")
                        ]
                    ]
                ]
            ],
            [
                sym("let-mv"),
                [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                [
                    sym("tailcall"),
                    "rt_w1d_strbuf_copy_commit",
                    sym("out"),
                    sym("s"),
                    sym("lo"),
                    sym("count"),
                    sym("n")
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_str",
            [[sym("sb"), sym("val")], [sym("s"), sym("val")], [sym("unique"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("tailcall"),
                    "rt_w1d_strbuf_copy_span",
                    sym("sb"),
                    sym("s"),
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6],
                    sym("unique")
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_str",
            [[sym("sb"), sym("val")], [sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_str", sym("sb"), sym("s"), 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_str",
            [[sym("sb"), sym("val")], [sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("let*"),
                    [
                        [sym("count"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]],
                        [sym("wb"), sym("i64"), [sym("val->i64"), sym("sb")]],
                        [sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("!="), [sym("and"), sym("wb"), 7], 5], [sym("=="), sym("mode"), 2]],
                        [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0, sym("count"), 1]
                    ],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("wb")]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                            [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0, sym("count"), 1]
                        ],
                        [sym("if"), [sym("=="), sym("count"), 0], [sym("ret"), sym("sb")]],
                        [
                            sym("let"),
                            [
                                [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]],
                                [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11]]
                            ],
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                                [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0, sym("count"), 1]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("obj"), sym("i64"), [sym("-"), sym("wb"), 5]],
                                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                                    [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [
                                            sym("and"),
                                            [sym("u>="), sym("obj"), sym("ns")],
                                            [sym("u>="), sym("obj"), sym("ab")],
                                            [sym("u<"), sym("obj"), sym("ne")]
                                        ],
                                        [
                                            sym("and"),
                                            [sym("=="), sym("ab"), 0],
                                            [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                            [sym("or"), [sym("=="), sym("mode"), 0], [sym("=="), sym("mode"), 3]],
                                            [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                                            [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]],
                                            [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym(">="), sym("count"), 16],
                                            [sym("memcpy"), sym("dst"), sym("src"), sym("count")],
                                            [
                                                sym("if"),
                                                [sym(">="), sym("count"), 8],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), sym("dst"), 0, [sym("load"), sym("i64"), sym("src"), 0]],
                                                    [
                                                        sym("store"),
                                                        sym("i64"),
                                                        sym("dst"),
                                                        [sym("-"), sym("count"), 8],
                                                        [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("count"), 8]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym(">="), sym("count"), 4],
                                                    [
                                                        sym("progn"),
                                                        [sym("store"), sym("i32"), sym("dst"), 0, [sym("load"), sym("i32"), sym("src"), 0]],
                                                        [
                                                            sym("store"),
                                                            sym("i32"),
                                                            sym("dst"),
                                                            [sym("-"), sym("count"), 4],
                                                            [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("count"), 4]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), sym("count"), 2],
                                                        [
                                                            sym("progn"),
                                                            [sym("store"), sym("i16"), sym("dst"), 0, [sym("load"), sym("i16"), sym("src"), 0]],
                                                            [
                                                                sym("store"),
                                                                sym("i8"),
                                                                sym("dst"),
                                                                [sym("-"), sym("count"), 1],
                                                                [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("count"), 1]]
                                                            ]
                                                        ],
                                                        [sym("store"), sym("i8"), sym("dst"), 0, [sym("load"), sym("i8"), sym("src"), 0]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                                        [sym("ret"), sym("sb")]
                                    ]
                                ]
                            ],
                            [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0, sym("count"), 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_slice",
            [
                [sym("sb"), sym("val")],
                [sym("s"), sym("val")],
                [sym("start"), sym("val")],
                [sym("end"), sym("val")],
                [sym("unique"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("a"), sym("i64"), [sym("val->i64"), sym("start")]],
                    [sym("b"), sym("i64"), [sym("val->i64"), sym("end")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("a"), sym("b")], 7], 0],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("let"),
                    [
                        [sym("lo"), sym("i64"), [sym("sar"), sym("a"), 3]],
                        [sym("hi"), sym("i64"), [sym("sar"), sym("b"), 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("lo"), sym("hi")],
                            [sym("u>"), sym("hi"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_strbuf_copy_span",
                        sym("sb"),
                        sym("s"),
                        sym("lo"),
                        [sym("-"), sym("hi"), sym("lo")],
                        sym("unique")
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_slice",
            [
                [sym("sb"), sym("val")],
                [sym("s"), sym("val")],
                [sym("start"), sym("val")],
                [sym("end"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_slice", sym("sb"), sym("s"), sym("start"), sym("end"), 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_slice",
            [
                [sym("sb"), sym("val")],
                [sym("s"), sym("val")],
                [sym("start"), sym("val")],
                [sym("end"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("a"), sym("i64"), [sym("val->i64"), sym("start")]],
                    [sym("b"), sym("i64"), [sym("val->i64"), sym("end")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("a"), sym("b")], 7], 0],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("let"),
                    [
                        [sym("lo"), sym("i64"), [sym("sar"), sym("a"), 3]],
                        [sym("hi"), sym("i64"), [sym("sar"), sym("b"), 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("lo"), sym("hi")],
                            [sym("u>"), sym("hi"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("count"), sym("i64"), [sym("-"), sym("hi"), sym("lo")]],
                            [sym("wb"), sym("i64"), [sym("val->i64"), sym("sb")]],
                            [sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("!="), [sym("and"), sym("wb"), 7], 5], [sym("=="), sym("mode"), 2]],
                            [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1]
                        ],
                        [
                            sym("let"),
                            [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("wb")]]],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                                [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1]
                            ],
                            [sym("if"), [sym("=="), sym("count"), 0], [sym("ret"), sym("sb")]],
                            [
                                sym("let"),
                                [
                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]],
                                    [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11]]
                                ],
                                [
                                    sym("if"),
                                    [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                                    [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("obj"), sym("i64"), [sym("-"), sym("wb"), 5]],
                                        [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                                        [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                                        [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [
                                                sym("and"),
                                                [sym("u>="), sym("obj"), sym("ns")],
                                                [sym("u>="), sym("obj"), sym("ab")],
                                                [sym("u<"), sym("obj"), sym("ne")]
                                            ],
                                            [
                                                sym("and"),
                                                [sym("=="), sym("ab"), 0],
                                                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                                [sym("or"), [sym("=="), sym("mode"), 0], [sym("=="), sym("mode"), 3]],
                                                [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                                                [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("ws"), 14], sym("lo")]]],
                                                [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym(">="), sym("count"), 16],
                                                [sym("memcpy"), sym("dst"), sym("src"), sym("count")],
                                                [
                                                    sym("if"),
                                                    [sym(">="), sym("count"), 8],
                                                    [
                                                        sym("progn"),
                                                        [sym("store"), sym("i64"), sym("dst"), 0, [sym("load"), sym("i64"), sym("src"), 0]],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            sym("dst"),
                                                            [sym("-"), sym("count"), 8],
                                                            [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("count"), 8]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), sym("count"), 4],
                                                        [
                                                            sym("progn"),
                                                            [sym("store"), sym("i32"), sym("dst"), 0, [sym("load"), sym("i32"), sym("src"), 0]],
                                                            [
                                                                sym("store"),
                                                                sym("i32"),
                                                                sym("dst"),
                                                                [sym("-"), sym("count"), 4],
                                                                [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("count"), 4]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym(">="), sym("count"), 2],
                                                            [
                                                                sym("progn"),
                                                                [sym("store"), sym("i16"), sym("dst"), 0, [sym("load"), sym("i16"), sym("src"), 0]],
                                                                [
                                                                    sym("store"),
                                                                    sym("i8"),
                                                                    sym("dst"),
                                                                    [sym("-"), sym("count"), 1],
                                                                    [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("count"), 1]]
                                                                ]
                                                            ],
                                                            [sym("store"), sym("i8"), sym("dst"), 0, [sym("load"), sym("i8"), sym("src"), 0]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                                            [sym("ret"), sym("sb")]
                                        ]
                                    ]
                                ],
                                [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Part 10 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_w1d_strbuf_push_i64` .. `rt_b_strbuf_to_str` (4 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_10():
    return [
        [
            sym("routine"),
            "rt_w1d_strbuf_push_i64",
            [[sym("sb"), sym("val")], [sym("value"), sym("val")], [sym("unique"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("x"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("value")]],
                    [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0], 1, 0]],
                    [sym("m"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0], [sym("-"), 0, sym("x")], sym("x")]],
                    [
                        sym("digits"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("u<"), sym("m"), 10],
                            1,
                            [
                                sym("if"),
                                [sym("u<"), sym("m"), 100],
                                2,
                                [
                                    sym("if"),
                                    [sym("u<"), sym("m"), 1000],
                                    3,
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("m"), 10000],
                                        4,
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("m"), 100000],
                                            5,
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("m"), 1000000],
                                                6,
                                                [
                                                    sym("if"),
                                                    [sym("u<"), sym("m"), 10000000],
                                                    7,
                                                    [
                                                        sym("if"),
                                                        [sym("u<"), sym("m"), 100000000],
                                                        8,
                                                        [sym("if"), [sym("u<"), sym("m"), 1000000000], 9, 10]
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
                    sym("if"),
                    [sym("=="), sym("digits"), 10],
                    [
                        sym("let"),
                        [[sym("u"), sym("i64"), [sym("udiv"), sym("m"), 1000000000]]],
                        [
                            sym("while"),
                            [sym("u>="), sym("u"), 10],
                            [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]],
                            [sym("set!"), sym("digits"), [sym("+"), sym("digits"), 1]]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("count"), sym("i64"), [sym("+"), sym("digits"), sym("neg")]]],
                    [
                        sym("let-mv"),
                        [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                        [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                        [
                            sym("let"),
                            [
                                [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
                                [sym("i"), sym("i64"), [sym("+"), sym("n"), sym("count"), 18]]
                            ],
                            [
                                sym("while"),
                                [sym("u>="), sym("m"), 10],
                                [
                                    sym("let"),
                                    [[sym("q"), sym("i64"), [sym("udiv"), sym("m"), 10]]],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        sym("p"),
                                        sym("i"),
                                        [sym("trunc"), sym("i8"), [sym("+"), [sym("-"), sym("m"), [sym("*"), sym("q"), 10]], 48]]
                                    ],
                                    [sym("set!"), sym("m"), sym("q")],
                                    [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                                ]
                            ],
                            [sym("store"), sym("i8"), sym("p"), sym("i"), [sym("trunc"), sym("i8"), [sym("+"), sym("m"), 48]]],
                            [
                                sym("if"),
                                [sym("!="), sym("neg"), 0],
                                [sym("store"), sym("i8"), sym("p"), [sym("+"), sym("n"), 19], [sym("trunc"), sym("i8"), 45]]
                            ],
                            [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_i64",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_i64",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("wx"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("sb")]],
                    [sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wx"), 7], 0],
                        [sym("!="), [sym("and"), sym("wb"), 7], 5],
                        [sym("=="), sym("mode"), 2]
                    ],
                    [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                ],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("wb")]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("v"), sym("i64"), [sym("sar"), sym("wx"), 3]],
                            [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0], 1, 0]],
                            [sym("m"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0], [sym("-"), 0, sym("v")], sym("v")]],
                            [
                                sym("digits"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("u<"), sym("m"), 10],
                                    1,
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("m"), 100],
                                        2,
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("m"), 1000],
                                            3,
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("m"), 10000],
                                                4,
                                                [
                                                    sym("if"),
                                                    [sym("u<"), sym("m"), 100000],
                                                    5,
                                                    [
                                                        sym("if"),
                                                        [sym("u<"), sym("m"), 1000000],
                                                        6,
                                                        [
                                                            sym("if"),
                                                            [sym("u<"), sym("m"), 10000000],
                                                            7,
                                                            [
                                                                sym("if"),
                                                                [sym("u<"), sym("m"), 100000000],
                                                                8,
                                                                [sym("if"), [sym("u<"), sym("m"), 1000000000], 9, 10]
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
                            sym("if"),
                            [sym("=="), sym("digits"), 10],
                            [
                                sym("let"),
                                [[sym("u"), sym("i64"), [sym("udiv"), sym("m"), 1000000000]]],
                                [
                                    sym("while"),
                                    [sym("u>="), sym("u"), 10],
                                    [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]],
                                    [sym("set!"), sym("digits"), [sym("+"), sym("digits"), 1]]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("count"), sym("i64"), [sym("+"), sym("digits"), sym("neg")]],
                                [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]],
                                [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11]]
                            ],
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                                [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("obj"), sym("i64"), [sym("-"), sym("wb"), 5]],
                                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                                    [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [
                                            sym("and"),
                                            [sym("u>="), sym("obj"), sym("ns")],
                                            [sym("u>="), sym("obj"), sym("ab")],
                                            [sym("u<"), sym("obj"), sym("ne")]
                                        ],
                                        [
                                            sym("and"),
                                            [sym("=="), sym("ab"), 0],
                                            [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                            [sym("or"), [sym("=="), sym("mode"), 0], [sym("=="), sym("mode"), 3]],
                                            [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                                            [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("i"), sym("i64"), [sym("+"), sym("n"), sym("count"), 18]]],
                                        [
                                            sym("while"),
                                            [sym("u>="), sym("m"), 10],
                                            [
                                                sym("let"),
                                                [[sym("q"), sym("i64"), [sym("udiv"), sym("m"), 10]]],
                                                [
                                                    sym("store"),
                                                    sym("i8"),
                                                    sym("p"),
                                                    sym("i"),
                                                    [sym("trunc"), sym("i8"), [sym("+"), [sym("-"), sym("m"), [sym("*"), sym("q"), 10]], 48]]
                                                ],
                                                [sym("set!"), sym("m"), sym("q")],
                                                [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                                            ]
                                        ],
                                        [sym("store"), sym("i8"), sym("p"), sym("i"), [sym("trunc"), sym("i8"), [sym("+"), sym("m"), 48]]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("neg"), 0],
                                            [sym("store"), sym("i8"), sym("p"), [sym("+"), sym("n"), 19], [sym("trunc"), sym("i8"), 45]]
                                        ],
                                        [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                                        [sym("ret"), sym("sb")]
                                    ]
                                ]
                            ],
                            [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_to_str",
            [[sym("sb"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 208],
                    [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3]]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("n"), 6]]]
                    ],
                    [sym("if"), [sym("=="), sym("n"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("n")]],
                            [sym("dst"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14]]],
                            [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sb")], 19]]]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("n"), 64],
                            [sym("memcpy"), sym("dst"), sym("src"), sym("n")],
                            [
                                sym("if"),
                                [sym(">="), sym("n"), 16],
                                [
                                    sym("let"),
                                    [[sym("i"), sym("i64"), 0], [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8]]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("i"), sym("lim")],
                                        [sym("store"), sym("i64"), sym("dst"), sym("i"), [sym("load"), sym("i64"), sym("src"), sym("i")]],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        sym("dst"),
                                        sym("lim"),
                                        [sym("load"), sym("i64"), sym("src"), sym("lim")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym(">="), sym("n"), 8],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), sym("dst"), 0, [sym("load"), sym("i64"), sym("src"), 0]],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            sym("dst"),
                                            [sym("-"), sym("n"), 8],
                                            [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("n"), 8]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">="), sym("n"), 4],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i32"), sym("dst"), 0, [sym("load"), sym("i32"), sym("src"), 0]],
                                            [
                                                sym("store"),
                                                sym("i32"),
                                                sym("dst"),
                                                [sym("-"), sym("n"), 4],
                                                [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("n"), 4]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym(">="), sym("n"), 2],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i16"), sym("dst"), 0, [sym("load"), sym("i16"), sym("src"), 0]],
                                                [
                                                    sym("store"),
                                                    sym("i8"),
                                                    sym("dst"),
                                                    [sym("-"), sym("n"), 1],
                                                    [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("n"), 1]]
                                                ]
                                            ],
                                            [sym("store"), sym("i8"), sym("dst"), 0, [sym("load"), sym("i8"), sym("src"), 0]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ]
    ]

# Part 11 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_b_strbuf_clear` .. `rt_w1d_bytes_find_byte_full` (3 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_11():
    return [
        [
            sym("routine"),
            "rt_b_strbuf_clear",
            [[sym("sb"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 208],
                    [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                [
                    sym("let"),
                    [[sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 11]]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("cap"), 6]]]
                    ],
                    [sym("tailcall"), "rt_w1d_strbuf_alloc", sym("cap"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_clear",
            [[sym("sb"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("obj"), sym("i64"), [sym("-"), sym("w"), 5]],
                            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                            [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                            [sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [
                                    sym("and"),
                                    [sym("u>="), sym("obj"), sym("ns")],
                                    [sym("u>="), sym("obj"), sym("ab")],
                                    [sym("u<"), sym("obj"), sym("ne")]
                                ],
                                [
                                    sym("and"),
                                    [sym("=="), sym("ab"), 0],
                                    [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                    [sym("or"), [sym("=="), sym("mode"), 0], [sym("=="), sym("mode"), 3]],
                                    [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                                    [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                                ]
                            ],
                            [sym("progn"), [sym("store"), sym("i64"), sym("p"), 3, 0], [sym("ret"), sym("sb")]]
                        ],
                        [sym("tailcall"), "rt_b_strbuf_clear", sym("sb")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_find_byte_full",
            [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("byte_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("byte_v")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wstart"), 7], 0],
                        [sym("!="), [sym("and"), sym("wb"), 7], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]],
                        [sym("target"), sym("i64"), [sym("and"), [sym("sar"), sym("wb"), 3], 255]]
                    ],
                    [sym("if"), [sym("<"), sym("pos"), 0], [sym("set!"), sym("pos"), 0]],
                    [
                        sym("if"),
                        [sym(">="), sym("pos"), sym("slen")],
                        [sym("progn"), [sym("call-void"), "rt_w1d_sb_charge", 1], [sym("ret"), [sym("i64->val"), -8]]]
                    ],
                    [
                        sym("let"),
                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2], 16]]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [
                                sym("let*"),
                                [
                                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                    [sym("f"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0]],
                                    [sym("start_pos"), sym("i64"), sym("pos")],
                                    [sym("lim"), sym("i64"), sym("slen")]
                                ],
                                [
                                    sym("if"),
                                    [sym("<="), sym("f"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_w1d_sb_charge", 1], [sym("ret"), [sym("i64->val"), -8]]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("<="), sym("f"), 1048576],
                                        [sym("<"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6]], sym("slen")]
                                    ],
                                    [sym("set!"), sym("lim"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6]]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("pos"), sym("lim")],
                                    [
                                        sym("if"),
                                        [
                                            sym("=="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                            sym("target")
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("call-void"),
                                                "rt_w1d_sb_charge",
                                                [sym("+"), 1, [sym("shr"), [sym("-"), sym("pos"), sym("start_pos")], 6]]
                                            ],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                        ]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), sym("lim"), sym("slen")],
                                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("f"), 1]],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_sb_charge",
                                        [sym("+"), 1, [sym("shr"), [sym("-"), sym("slen"), sym("start_pos")], 6]]
                                    ]
                                ],
                                [sym("ret"), [sym("i64->val"), -8]]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                sym("target")
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                        [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("ret"), [sym("i64->val"), -8]]],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                sym("target")
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                        [
                            sym("if"),
                            [sym("<="), sym("pos"), [sym("-"), sym("slen"), 16]],
                            [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("pos"), sym("slen")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                        ],
                        [sym("ret"), [sym("i64->val"), -8]]
                    ]
                ]
            ]
        ]
    ]

# Part 12 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_w1d_bytes_skip_ws_full` .. `rt_w1d_bytes_scan_atom_full` (2 routines), verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_12():
    return [
        [
            sym("routine"),
            "rt_w1d_bytes_skip_ws_full",
            [[sym("s"), sym("val")], [sym("start"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wstart"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]]
                    ],
                    [sym("if"), [sym("<"), sym("pos"), 0], [sym("set!"), sym("pos"), 0]],
                    [
                        sym("if"),
                        [sym(">="), sym("pos"), sym("slen")],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("call-void"), "rt_w1d_sb_charge", 1]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2], 16]]],
                            [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_ws"]]]],
                            [sym("lim8"), sym("i64"), [sym("-"), sym("slen"), 7]],
                            [sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [
                                sym("let*"),
                                [
                                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                    [sym("f"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0]],
                                    [sym("start_pos"), sym("i64"), sym("pos")],
                                    [sym("lim"), sym("i64"), sym("slen")]
                                ],
                                [
                                    sym("if"),
                                    [sym("<="), sym("f"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w1d_sb_charge", 1],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("<="), sym("f"), 1048576],
                                        [sym("<"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6]], sym("slen")]
                                    ],
                                    [sym("set!"), sym("lim"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6]]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("pos"), sym("lim")],
                                    [
                                        sym("let"),
                                        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("call-void"),
                                                    "rt_w1d_sb_charge",
                                                    [sym("+"), 1, [sym("shr"), [sym("-"), sym("pos"), sym("start_pos")], 6]]
                                                ],
                                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), sym("lim"), sym("slen")],
                                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("f"), 1]],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_sb_charge",
                                        [sym("+"), 1, [sym("shr"), [sym("-"), sym("slen"), sym("start_pos")], 6]]
                                    ]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                    ]
                                ],
                                0
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                        [
                            sym("while"),
                            [
                                sym("and"),
                                [sym("<"), sym("pos"), sym("lim8")],
                                [
                                    sym("=="),
                                    [
                                        sym("load"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2], [sym("+"), 16, sym("pos")]]],
                                        0
                                    ],
                                    2314885530818453536
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("pos"), sym("lim4")],
                            [
                                sym("let"),
                                [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c0")]], 0],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("c1"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 1]]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c1")]], 0],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 1], 3]]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("c2"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 2]]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c2")]], 0],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 2], 3]]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("c3"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 3]]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c3")]], 0],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 3], 3]]]
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("pos"), sym("slen")],
                            [
                                sym("let"),
                                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_scan_atom_full",
            [[sym("s"), sym("val")], [sym("start"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wstart"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]]
                    ],
                    [sym("if"), [sym("<"), sym("pos"), 0], [sym("set!"), sym("pos"), 0]],
                    [
                        sym("if"),
                        [sym(">="), sym("pos"), sym("slen")],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1d_sb_charge", 1],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2], 16]]],
                            [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [
                                sym("let*"),
                                [
                                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                    [sym("f"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0]],
                                    [sym("start_pos"), sym("i64"), sym("pos")],
                                    [sym("lim"), sym("i64"), sym("slen")]
                                ],
                                [
                                    sym("if"),
                                    [sym("<="), sym("f"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w1d_sb_charge", 1],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("<="), sym("f"), 1048576],
                                        [sym("<"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6]], sym("slen")]
                                    ],
                                    [sym("set!"), sym("lim"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6]]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("pos"), sym("lim")],
                                    [
                                        sym("let"),
                                        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("call-void"),
                                                    "rt_w1d_sb_charge",
                                                    [sym("+"), 1, [sym("shr"), [sym("-"), sym("pos"), sym("start_pos")], 6]]
                                                ],
                                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), sym("lim"), sym("slen")],
                                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("f"), 1]],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_sb_charge",
                                        [sym("+"), 1, [sym("shr"), [sym("-"), sym("slen"), sym("start_pos")], 6]]
                                    ]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3]]],
                            [
                                sym("while"),
                                [sym("<"), sym("pos"), sym("lim4")],
                                [
                                    sym("let"),
                                    [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c0")]], 0],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("c1"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 1]]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c1")]], 0],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 1], 3]]]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("c2"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 2]]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c2")]], 0],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 2], 3]]]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("c3"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 3]]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c3")]], 0],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 3], 3]]]
                                    ]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4]]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("pos"), sym("slen")],
                                [
                                    sym("let"),
                                    [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                    ]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Part 13 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
# `rt_b_bytes_write_file`, verbatim in template order.
# local
def xa_air_rt_w1d_bytes_part_13():
    return [
        [
            sym("routine"),
            "rt_b_bytes_write_file",
            [[sym("data_v"), sym("val")], [sym("path"), sym("val")], [sym("mode"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_sb_chk_cap", 4],
            [
                sym("let"),
                [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                [
                    sym("let"),
                    [
                        [sym("wp"), sym("i64"), [sym("val->i64"), sym("path")]],
                        [sym("wd"), sym("i64"), [sym("val->i64"), sym("data_v")]],
                        [sym("wm"), sym("i64"), [sym("val->i64"), sym("mode")]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("!="), [sym("and"), sym("wp"), 7], 2], [sym("!="), [sym("and"), sym("wd"), 7], 2]],
                        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("wm"), 7], 0],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 2]], 8]],
                            [sym("pbuf"), sym("i64"), [sym("+"), [sym("-"), sym("wp"), 2], 16]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("plen")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pbuf")], sym("i")]],
                                    0
                                ],
                                [sym("progn"), [sym("call-void"), "rt_err_nul"], [sym("ret"), [None]]]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("m"), sym("i64"), [sym("and"), [sym("sar"), sym("wm"), 3], 4095]],
                                [sym("oflags"), sym("i64"), [sym("if"), [sym("=="), sym("sb"), 2], 526913, 524865]],
                                [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100, sym("pbuf"), sym("oflags"), sym("m")]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("fd"), 0],
                                [sym("progn"), [sym("call-void"), "rt_err_io"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let"),
                                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]],
                                    0,
                                    [sym("+"), sym("fd"), 1]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sb"), 2],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                                            [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                                            [
                                                sym("st_mode"),
                                                sym("i64"),
                                                [sym("if"), [sym("<"), sym("src"), 0], 0, [sym("load"), sym("i64"), sym("st"), 0]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("<"), sym("src"), 0], [sym("!="), [sym("and"), sym("st_mode"), 61440], 32768]],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                                [sym("sys-void"), sym("close"), sym("fd")],
                                                [sym("call-void"), "rt_err_io"],
                                                [sym("ret"), [None]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 2]], 8]],
                                        [sym("dbuf"), sym("i64"), [sym("+"), [sym("-"), sym("wd"), 2], 16]],
                                        [sym("off"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("off"), sym("dlen")],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("rc"),
                                                    sym("i64"),
                                                    [
                                                        sym("sys"),
                                                        sym("write"),
                                                        sym("fd"),
                                                        [sym("+"), sym("dbuf"), sym("off")],
                                                        [sym("-"), sym("dlen"), sym("off")]
                                                    ]
                                                ]
                                            ],
                                            [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                            [
                                                sym("if"),
                                                [sym("<="), sym("rc"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [sym("call-void"), "rt_err_io"],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                                        ]
                                    ],
                                    [sym("sys-void"), sym("fchmod"), sym("fd"), sym("m")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("ret"), [sym("true")]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Checked overlapping byte-buffer append. Geometric copies always use disjoint initialized ranges.
# local
def xa_air_rt_w1d_bytes_backref():
    return [
        [
            sym("routine"),
            "rt_w1d_strbuf_backref_commit",
            [
                [sym("out"), sym("val")],
                [sym("dist"), sym("i64")],
                [sym("count"), sym("i64")],
                [sym("n"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
                    [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]],
                    [sym("src"), sym("ptr"), [sym("ptr+"), sym("dst"), [sym("-"), 0, sym("dist")]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("dist"), 1],
                    [sym("memset"), sym("dst"), [sym("load"), sym("i8"), sym("src"), 0], sym("count")],
                    [
                        sym("let"),
                        [
                            [
                                sym("made"),
                                sym("i64"),
                                [sym("if"), [sym("<"), sym("count"), sym("dist")], sym("count"), sym("dist")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("made"), 16],
                            [sym("memcpy"), sym("dst"), sym("src"), sym("made")],
                            [
                                sym("if"),
                                [sym(">="), sym("made"), 8],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), sym("dst"), 0, [sym("load"), sym("i64"), sym("src"), 0]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        sym("dst"),
                                        [sym("-"), sym("made"), 8],
                                        [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("made"), 8]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym(">="), sym("made"), 4],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i32"), sym("dst"), 0, [sym("load"), sym("i32"), sym("src"), 0]],
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            sym("dst"),
                                            [sym("-"), sym("made"), 4],
                                            [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("made"), 4]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">="), sym("made"), 2],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i16"), sym("dst"), 0, [sym("load"), sym("i16"), sym("src"), 0]],
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                sym("dst"),
                                                [sym("-"), sym("made"), 1],
                                                [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("made"), 1]]
                                            ]
                                        ],
                                        [sym("store"), sym("i8"), sym("dst"), 0, [sym("load"), sym("i8"), sym("src"), 0]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("made"), sym("count")],
                            [
                                sym("let*"),
                                [
                                    [sym("left"), sym("i64"), [sym("-"), sym("count"), sym("made")]],
                                    [
                                        sym("take"),
                                        sym("i64"),
                                        [sym("if"), [sym("<"), sym("left"), sym("made")], sym("left"), sym("made")]
                                    ]
                                ],
                                [sym("memcpy"), [sym("ptr+"), sym("dst"), sym("made")], sym("dst"), sym("take")],
                                [sym("set!"), sym("made"), [sym("+"), sym("made"), sym("take")]]
                            ]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_backref",
            [
                [sym("sb"), sym("val")],
                [sym("distance"), sym("val")],
                [sym("length"), sym("val")],
                [sym("unique"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]],
                    [sym("d"), sym("i64"), [sym("val->i64"), sym("distance")]],
                    [sym("k"), sym("i64"), [sym("val->i64"), sym("length")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("dist"), sym("i64"), [sym("sar"), sym("d"), 3]],
                            [sym("count"), sym("i64"), [sym("sar"), sym("k"), 3]],
                            [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("and"), [sym("or"), sym("d"), sym("k")], 7], 0],
                                [sym("<="), sym("dist"), 0],
                                [sym("u>"), sym("dist"), sym("n")],
                                [sym("<"), sym("count"), 0]
                            ],
                            [sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        [sym("if"), [sym("=="), sym("count"), 0], [sym("ret"), sym("sb")]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("unique"), 0],
                                [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("u<="), [sym("+"), sym("n"), sym("count")], [sym("load"), sym("i64"), sym("p"), 11]],
                                [sym("!="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                            ],
                            [sym("tailcall"), "rt_w1d_strbuf_backref_commit", sym("sb"), sym("dist"), sym("count"), sym("n")]
                        ],
                        [
                            sym("let-mv"),
                            [[sym("out"), sym("val")], [sym("used"), sym("i64")]],
                            [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                            [
                                sym("tailcall"),
                                "rt_w1d_strbuf_backref_commit",
                                sym("out"),
                                sym("dist"),
                                sym("count"),
                                sym("used")
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_backref",
            [[sym("sb"), sym("val")], [sym("distance"), sym("val")], [sym("length"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_backref", sym("sb"), sym("distance"), sym("length"), 0]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_backref_short",
            [
                [sym("p"), sym("ptr")],
                [sym("dist"), sym("i64")],
                [sym("count"), sym("i64")],
                [sym("n"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]],
                    [sym("src"), sym("ptr"), [sym("ptr+"), sym("dst"), [sym("-"), 0, sym("dist")]]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("dist"), 8], [sym(">="), sym("count"), 8]],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("dst"), 0, [sym("load"), sym("i64"), sym("src"), 0]],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("dst"),
                            [sym("-"), sym("count"), 8],
                            [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("count"), 8]]
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("store"), sym("i32"), sym("dst"), 0, [sym("load"), sym("i32"), sym("src"), 0]],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("dst"),
                            [sym("-"), sym("count"), 4],
                            [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("count"), 4]]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_backref_wide",
            [
                [sym("p"), sym("ptr")],
                [sym("dist"), sym("i64")],
                [sym("count"), sym("i64")],
                [sym("n"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]],
                    [sym("src"), sym("ptr"), [sym("ptr+"), sym("dst"), [sym("-"), 0, sym("dist")]]]
                ],
                [sym("store"), sym("i64"), sym("dst"), 0, [sym("load"), sym("i64"), sym("src"), 0]],
                [sym("store"), sym("i64"), sym("dst"), 8, [sym("load"), sym("i64"), sym("src"), 8]],
                [
                    sym("if"),
                    [sym(">"), sym("count"), 16],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("dst"), 16, [sym("load"), sym("i64"), sym("src"), 16]],
                        [sym("store"), sym("i64"), sym("dst"), 24, [sym("load"), sym("i64"), sym("src"), 24]]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_backref",
            [[sym("sb"), sym("val")], [sym("distance"), sym("val")], [sym("length"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]],
                    [sym("d"), sym("i64"), [sym("val->i64"), sym("distance")]],
                    [sym("k"), sym("i64"), [sym("val->i64"), sym("length")]],
                    [sym("dist"), sym("i64"), [sym("sar"), sym("d"), 3]],
                    [sym("count"), sym("i64"), [sym("sar"), sym("k"), 3]],
                    [sym("obj"), sym("i64"), [sym("-"), sym("w"), 5]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("u<="), [sym("-"), sym("count"), 4], 28],
                        [sym(">="), sym("dist"), 4],
                        [sym("=="), [sym("and"), sym("w"), 7], 5],
                        [sym("=="), [sym("and"), [sym("or"), sym("d"), sym("k")], 7], 0],
                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("or"),
                            [
                                sym("and"),
                                [sym("u>="), sym("obj"), [sym("tc-load"), sym("nursery-start")]],
                                [sym("u>="), sym("obj"), [sym("tc-load"), sym("arena-base")]],
                                [sym("u<"), sym("obj"), [sym("tc-load"), sym("nursery-end")]]
                            ],
                            [
                                sym("and"),
                                [sym("=="), [sym("tc-load"), sym("arena-base")], 0],
                                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                [
                                    sym("or"),
                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 0],
                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 3]
                                ],
                                [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                                [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                            [
                                sym("let*"),
                                [
                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]],
                                    [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11]],
                                    [sym("wide"), sym("i64"), [sym("if"), [sym("<="), sym("count"), 16], 16, 32]]
                                ],
                                [
                                    sym("if"),
                                    [sym("u<="), sym("dist"), sym("n")],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym(">="), sym("dist"), 16],
                                                [sym("u<="), [sym("+"), sym("n"), sym("wide")], sym("cap")]
                                            ],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_w1d_strbuf_backref_wide", sym("p"), sym("dist"), sym("count"), sym("n")],
                                                [sym("ret"), sym("sb")]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("<="), sym("count"), 16],
                                                [sym("or"), [sym(">="), sym("dist"), 8], [sym("<="), sym("count"), 8]],
                                                [sym("u<="), [sym("+"), sym("n"), sym("count")], sym("cap")]
                                            ],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_w1d_strbuf_backref_short", sym("p"), sym("dist"), sym("count"), sym("n")],
                                                [sym("ret"), sym("sb")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_w1d_strbuf_push_backref", sym("sb"), sym("distance"), sym("length"), 1]
            ]
        ]
    ]

# Returns Wave 1 Data raw byte-buffer routines for little-endian integer packing/patching,
# word-at-a-time byte scanning, whitespace/atom skipping, and binary file output.
def xa_air_rt_w1d_bytes_routines():
    return xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_bytes_part_01(),
            xa_air_rt_w1d_bytes_part_02(),
            xa_air_rt_w1d_bytes_word(),
            xa_air_rt_w1d_bytes_part_03(),
            xa_air_rt_w1d_bytes_part_04(),
            xa_air_rt_w1d_bytes_part_05(),
            xa_air_rt_w1d_bytes_part_06(),
            xa_air_rt_w1d_bytes_part_07(),
            xa_air_rt_w1d_bytes_part_08(),
            xa_air_rt_w1d_bytes_part_09(),
            xa_air_rt_w1d_bytes_part_10(),
            xa_air_rt_w1d_bytes_part_11(),
            xa_air_rt_w1d_bytes_part_12(),
            xa_air_rt_w1d_bytes_part_13(),
            xa_air_rt_w1d_bytes_backref()
        ]
    )

