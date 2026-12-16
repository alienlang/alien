# [Alien pure view (python) | 17 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Wave 1 numeric routines rt_err_f64_int through rt_w1n_alloc_big_raw_slow (part 1 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_1():
    return [
        [
            sym("routine"),
            "rt_err_f64_int",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_f64_int"]]
        ],
        [
            sym("routine"),
            "rt_w1n_fatal_sb_mem",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 424]], 0, 1],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1n_sb_mem"]]
        ],
        [
            sym("routine"),
            "rt_w1n_ws_prefix",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("let"),
                        [
                            [
                                sym("c"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                            ]
                        ],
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
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), sym("i")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_s2n_ws_fuel",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("call-void"),
                "rt_w1n_sb_charge",
                [sym("+"), [sym("call"), "rt_w1n_ws_prefix", sym("buf"), sym("n")], 1]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_sb_charge",
            [[sym("cost"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 2],
                    [
                        sym("let"),
                        [
                            [
                                sym("cur"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("cur"), sym("cost")],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0, -1],
                                [sym("call-void"), "rt_sandbox_fuel_err"],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 328]],
                            0,
                            [sym("-"), sym("cur"), sym("cost")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_alloc_big",
            [[sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("u<="), sym("nlimbs"), 4],
                    [sym("u>="), sym("nlimbs"), 1],
                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                [
                    sym("let*"),
                    [
                        [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nlimbs"), 2], 31], -8]],
                        [sym("p"), sym("i64"), [sym("hp-get")]],
                        [sym("end"), sym("i64"), [sym("+"), sym("p"), sym("totb")]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("u>="), sym("end"), sym("p")], [sym("u<="), sym("end"), [sym("hl-get")]]],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                            [sym("hp-set"), sym("end")],
                            [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 48]],
                            [sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                            [sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                            [sym("store"), sym("i64"), sym("pp"), 24, 0],
                            [sym("if"), [sym("u>"), sym("nlimbs"), 2], [sym("store"), sym("i64"), sym("pp"), 32, 0]],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6]]]
                        ]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_w1n_alloc_big_slow", sym("nlimbs"), sym("sign")]
        ],
        [
            sym("routine"),
            "rt_w1n_alloc_big_slow",
            [[sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("nlimbs"), 0], [sym(">"), sym("nlimbs"), 134217720]],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("and"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], [sym(">"), sym("nlimbs"), 4096]],
                [sym("progn"), [sym("call-void"), "rt_w1n_fatal_sb_mem"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nlimbs"), 2], 31], -8]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 48]],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                [sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                [
                    sym("let"),
                    [[sym("off"), sym("i64"), 24]],
                    [
                        sym("while"),
                        [sym("u<"), sym("off"), sym("totb")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("off")]], 0, 0],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_alloc_big_raw",
            [[sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("u<="), sym("nlimbs"), 4],
                    [sym("u>"), sym("nlimbs"), 134217720],
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                [sym("tailcall"), "rt_alloc_big", sym("nlimbs"), sym("sign")]
            ],
            [
                sym("let*"),
                [
                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nlimbs"), 2], 31], -8]],
                    [sym("p"), sym("i64"), [sym("hp-get")]],
                    [sym("end"), sym("i64"), [sym("+"), sym("p"), sym("totb")]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("u>="), sym("end"), sym("p")], [sym("u<="), sym("end"), [sym("hl-get")]]],
                    [
                        sym("let"),
                        [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                        [sym("hp-set"), sym("end")],
                        [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 48]],
                        [sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                        [sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                        [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8], 0],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6]]]
                    ]
                ],
                [sym("tailcall"), "rt_w1n_alloc_big_raw_slow", sym("totb"), sym("nlimbs"), sym("sign")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_alloc_big_raw_slow",
            [[sym("totb"), sym("i64")], [sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 48]],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                [sym("store"), sym("i64"), sym("pp"), 16, sym("nlimbs")],
                [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8], 0],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6]]]
            ]
        ]
    ]

# Wave 1 numeric routines rt_big_norm through rt_val_to_i64_checked (part 2 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_2():
    return [
        [
            sym("routine"),
            "rt_big_norm",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [sym("if"), [sym("=="), [sym("and"), sym("w"), 7], 0], [sym("ret"), sym("x")]],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6]],
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]],
                        [sym("limbs_p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24]]]
                    ],
                    [
                        sym("while"),
                        [sym(">"), sym("n"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("top"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i32"), sym("limbs_p"), [sym("*"), [sym("-"), sym("n"), 1], 4]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("top"), 0],
                                [sym("break")],
                                [sym("set!"), sym("n"), [sym("-"), sym("n"), 1]]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("<="), sym("n"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16, sym("n")],
                    [sym("if"), [sym(">"), sym("n"), 2], [sym("ret"), sym("x")]],
                    [
                        sym("let"),
                        [[sym("u"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("limbs_p"), 0]]]],
                        [
                            sym("if"),
                            [sym("=="), sym("n"), 2],
                            [
                                sym("set!"),
                                sym("u"),
                                [
                                    sym("or"),
                                    sym("u"),
                                    [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("limbs_p"), 4]], 32]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]]],
                            [
                                sym("if"),
                                [sym(">="), sym("sign"), 0],
                                [
                                    sym("if"),
                                    [sym("u<="), sym("u"), 1152921504606846975],
                                    [sym("ret"), [sym("i64->val"), [sym("shl"), sym("u"), 3]]],
                                    [sym("ret"), sym("x")]
                                ],
                                [
                                    sym("if"),
                                    [sym("u<="), sym("u"), 1152921504606846976],
                                    [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("-"), 0, sym("u")], 3]]],
                                    [sym("ret"), sym("x")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_to_big",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [sym("if"), [sym("=="), sym("tg"), 6], [sym("ret"), sym("x")]],
                [
                    sym("if"),
                    [sym("!="), sym("tg"), 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("v"), sym("i64"), [sym("sar"), sym("w"), 3]],
                        [sym("sign"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0], -1, 1]],
                        [sym("u"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0], [sym("-"), 0, sym("v")], sym("v")]],
                        [sym("hi"), sym("i64"), [sym("shr"), sym("u"), 32]],
                        [sym("nl"), sym("i64"), [sym("if"), [sym("=="), sym("hi"), 0], 1, 2]],
                        [sym("b"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), sym("sign")]],
                        [sym("bo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 6]],
                        [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bo"), 24]]]
                    ],
                    [sym("store"), sym("i32"), sym("lp"), 0, [sym("trunc"), sym("i32"), sym("u")]],
                    [
                        sym("if"),
                        [sym("=="), sym("nl"), 2],
                        [sym("store"), sym("i32"), sym("lp"), 4, [sym("trunc"), sym("i32"), sym("hi")]]
                    ],
                    [sym("ret"), sym("b")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_u64_to_val",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u<="), sym("x"), 1152921504606846975],
                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("x"), 3]]]
            ],
            [
                sym("let*"),
                [
                    [sym("b"), sym("val"), [sym("call"), "rt_alloc_big", 2, 1]],
                    [sym("bo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 6]],
                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bo"), 24]]]
                ],
                [sym("store"), sym("i32"), sym("lp"), 0, [sym("trunc"), sym("i32"), sym("x")]],
                [sym("store"), sym("i32"), sym("lp"), 4, [sym("trunc"), sym("i32"), [sym("shr"), sym("x"), 32]]],
                [sym("ret"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_i64_to_val",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym(">="), sym("x"), -1152921504606846976],
                    [sym("<="), sym("x"), 1152921504606846975]
                ],
                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("x"), 3]]]
            ],
            [sym("if"), [sym(">"), sym("x"), 1152921504606846975], [sym("tailcall"), "rt_u64_to_val", sym("x")]],
            [
                sym("let*"),
                [
                    [sym("u"), sym("i64"), [sym("-"), 0, sym("x")]],
                    [sym("b"), sym("val"), [sym("call"), "rt_alloc_big", 2, -1]],
                    [sym("bo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 6]],
                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bo"), 24]]]
                ],
                [sym("store"), sym("i32"), sym("lp"), 0, [sym("trunc"), sym("i32"), sym("u")]],
                [sym("store"), sym("i32"), sym("lp"), 4, [sym("trunc"), sym("i32"), [sym("shr"), sym("u"), 32]]],
                [sym("ret"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_val_to_i64",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_val_to_i64_checked", sym("x"), 0]
        ],
        [
            sym("routine"),
            "rt_val_to_raw_i64",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_val_to_i64_checked", sym("x"), 1]
        ],
        [
            sym("routine"),
            "rt_val_to_i64_overflow",
            [[sym("raw"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("raw"), 0], [sym("tailcall"), "rt_prim_oob"]],
            [sym("tailcall"), "rt_err_i64raw_ovf"]
        ],
        [
            sym("routine"),
            "rt_val_to_i64_checked",
            [[sym("x"), sym("val")], [sym("raw"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [sym("if"), [sym("=="), sym("tg"), 0], [sym("ret"), [sym("sar"), sym("w"), 3]]],
                [
                    sym("if"),
                    [sym("!="), sym("tg"), 6],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6]],
                        [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("nl"), 2],
                        [sym("progn"), [sym("call-void"), "rt_val_to_i64_overflow", sym("raw")], [sym("ret"), 0]]
                    ],
                    [
                        sym("let"),
                        [[sym("u"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym(">"), sym("nl"), 0],
                            [
                                sym("let"),
                                [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24]]]],
                                [sym("set!"), sym("u"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 0]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("nl"), 2],
                                    [
                                        sym("set!"),
                                        sym("u"),
                                        [
                                            sym("or"),
                                            sym("u"),
                                            [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 4]], 32]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]]],
                            [
                                sym("if"),
                                [sym(">="), sym("sign"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("u>="), sym("u"), -9223372036854775808],
                                        [sym("progn"), [sym("call-void"), "rt_val_to_i64_overflow", sym("raw")], [sym("ret"), 0]]
                                    ],
                                    [sym("ret"), sym("u")]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("u>"), sym("u"), -9223372036854775808],
                                        [sym("progn"), [sym("call-void"), "rt_val_to_i64_overflow", sym("raw")], [sym("ret"), 0]]
                                    ],
                                    [sym("ret"), [sym("-"), 0, sym("u")]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Wave 1 numeric routines rt_big_cmp_abs through rt_big_sub_abs (part 3 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_3():
    return [
        [
            sym("routine"),
            "rt_big_cmp_abs",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]]],
                    [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]]],
                    [sym("na"), sym("i64"), [sym("load"), sym("i64"), sym("pa"), 16]],
                    [sym("nb"), sym("i64"), [sym("load"), sym("i64"), sym("pb"), 16]]
                ],
                [sym("if"), [sym("u<"), sym("na"), sym("nb")], [sym("ret"), -1]],
                [sym("if"), [sym("u>"), sym("na"), sym("nb")], [sym("ret"), 1]],
                [
                    sym("let"),
                    [[sym("i"), sym("i64"), sym("na")]],
                    [
                        sym("while"),
                        [sym(">="), sym("i"), 2],
                        [sym("set!"), sym("i"), [sym("-"), sym("i"), 2]],
                        [
                            sym("let"),
                            [
                                [sym("va"), sym("i64"), [sym("loadx"), sym("i64"), sym("pa"), sym("i"), 4, 24]],
                                [sym("vb"), sym("i64"), [sym("loadx"), sym("i64"), sym("pb"), sym("i"), 4, 24]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("va"), sym("vb")],
                                [sym("ret"), [sym("select"), [sym("u<"), sym("va"), sym("vb")], -1, 1]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("i"), 1],
                        [
                            sym("let"),
                            [
                                [sym("va"), sym("i32"), [sym("load"), sym("i32"), sym("pa"), 24]],
                                [sym("vb"), sym("i32"), [sym("load"), sym("i32"), sym("pb"), 24]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("va"), sym("vb")],
                                [sym("ret"), [sym("select"), [sym("u<"), sym("va"), sym("vb")], -1, 1]]
                            ]
                        ]
                    ],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_big_add_abs",
            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("sign"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [
                        sym("na"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 16]
                    ],
                    [
                        sym("nb"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]], 16]
                    ],
                    [sym("a_long"), sym("b1"), [sym("u>="), sym("na"), sym("nb")]],
                    [sym("n"), sym("i64"), [sym("select"), sym("a_long"), sym("na"), sym("nb")]],
                    [sym("k"), sym("i64"), [sym("select"), sym("a_long"), sym("nb"), sym("na")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), sym("n"), 2]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("out"),
                            sym("val"),
                            [sym("call"), "rt_w1n_alloc_big_raw", [sym("+"), sym("n"), 1], sym("sign")]
                        ],
                        [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                        [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18]]],
                        [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                        [sym("i"), sym("i64"), 0],
                        [sym("carry"), sym("i64"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("kp"), sym("i64"), [sym("shr"), sym("k"), 1]], [sym("j"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("u<"), sym("j"), sym("kp")],
                            [
                                sym("let*"),
                                [
                                    [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("la"), sym("j"), 8, 0]],
                                    [sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8, 0]],
                                    [True, sym("i64"), [sym("+"), [sym("+"), sym("x"), sym("y")], sym("carry")]]
                                ],
                                [sym("storex"), sym("i64"), sym("lo"), sym("j"), 8, 0, True],
                                [
                                    sym("set!"),
                                    sym("carry"),
                                    [
                                        sym("shr"),
                                        [
                                            sym("or"),
                                            [sym("and"), sym("x"), sym("y")],
                                            [sym("and"), [sym("or"), sym("x"), sym("y")], [sym("xor"), True, -1]]
                                        ],
                                        63
                                    ]
                                ],
                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("shl"), sym("kp"), 1]]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("i"), sym("k")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("s"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [
                                            sym("+"),
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("i"), 4, 0]],
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lb"), sym("i"), 4, 0]]
                                        ],
                                        sym("carry")
                                    ]
                                ]
                            ],
                            [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("s")]],
                            [sym("set!"), sym("carry"), [sym("shr"), sym("s"), 32]],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("rest"), sym("ptr"), [sym("if"), sym("a_long"), sym("la"), sym("lb")]]],
                        [
                            sym("let"),
                            [
                                [sym("rp"), sym("ptr"), [sym("ptr+"), sym("rest"), [sym("shl"), sym("i"), 2]]],
                                [sym("op"), sym("ptr"), [sym("ptr+"), sym("lo"), [sym("shl"), sym("i"), 2]]],
                                [sym("rn"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), sym("i")], 1]],
                                [sym("j"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("u<"), sym("j"), sym("rn")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("rp"), sym("j"), 8, 0]],
                                        [True, sym("i64"), [sym("+"), sym("x"), sym("carry")]]
                                    ],
                                    [sym("storex"), sym("i64"), sym("op"), sym("j"), 8, 0, True],
                                    [sym("set!"), sym("carry"), [sym("shr"), [sym("and"), sym("x"), [sym("xor"), True, -1]], 63]],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), [sym("shl"), sym("rn"), 1]]]
                        ],
                        [
                            sym("while"),
                            [sym("u<"), sym("i"), sym("n")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("s"),
                                        sym("i64"),
                                        [
                                            sym("+"),
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("rest"), sym("i"), 4, 0]],
                                            sym("carry")
                                        ]
                                    ]
                                ],
                                [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("s")]],
                                [sym("set!"), sym("carry"), [sym("shr"), sym("s"), 32]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ],
                    [sym("storex"), sym("i32"), sym("lo"), sym("n"), 4, 0, [sym("trunc"), sym("i32"), sym("carry")]],
                    [sym("tailcall"), "rt_big_norm", sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_big_sub_abs",
            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("sign"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [
                        sym("na"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 16]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), sym("na"), 1]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_w1n_alloc_big_raw", sym("na"), sym("sign")]],
                        [
                            sym("nb"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]], 16]
                        ],
                        [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                        [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18]]],
                        [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                        [sym("i"), sym("i64"), 0],
                        [sym("borrow"), sym("i64"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("kp"), sym("i64"), [sym("shr"), sym("nb"), 1]], [sym("j"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("u<"), sym("j"), sym("kp")],
                            [
                                sym("let*"),
                                [
                                    [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("la"), sym("j"), 8, 0]],
                                    [sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8, 0]],
                                    [True, sym("i64"), [sym("-"), [sym("-"), sym("x"), sym("y")], sym("borrow")]]
                                ],
                                [sym("storex"), sym("i64"), sym("lo"), sym("j"), 8, 0, True],
                                [
                                    sym("set!"),
                                    sym("borrow"),
                                    [
                                        sym("shr"),
                                        [
                                            sym("or"),
                                            [sym("and"), [sym("xor"), sym("x"), -1], sym("y")],
                                            [sym("and"), [sym("xor"), [sym("xor"), sym("x"), sym("y")], -1], True]
                                        ],
                                        63
                                    ]
                                ],
                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("shl"), sym("kp"), 1]]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("i"), sym("nb")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("d"),
                                    sym("i64"),
                                    [
                                        sym("-"),
                                        [
                                            sym("-"),
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("i"), 4, 0]],
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lb"), sym("i"), 4, 0]]
                                        ],
                                        sym("borrow")
                                    ]
                                ]
                            ],
                            [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("d")]],
                            [sym("set!"), sym("borrow"), [sym("shr"), sym("d"), 63]],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("rp"), sym("ptr"), [sym("ptr+"), sym("la"), [sym("shl"), sym("i"), 2]]],
                            [sym("op"), sym("ptr"), [sym("ptr+"), sym("lo"), [sym("shl"), sym("i"), 2]]],
                            [sym("rn"), sym("i64"), [sym("shr"), [sym("-"), sym("na"), sym("i")], 1]],
                            [sym("j"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("u<"), sym("j"), sym("rn")],
                            [
                                sym("let*"),
                                [
                                    [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("rp"), sym("j"), 8, 0]],
                                    [True, sym("i64"), [sym("-"), sym("x"), sym("borrow")]]
                                ],
                                [sym("storex"), sym("i64"), sym("op"), sym("j"), 8, 0, True],
                                [sym("set!"), sym("borrow"), [sym("shr"), [sym("and"), [sym("xor"), sym("x"), -1], True], 63]],
                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), [sym("shl"), sym("rn"), 1]]]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("i"), sym("na")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("d"),
                                    sym("i64"),
                                    [
                                        sym("-"),
                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("i"), 4, 0]],
                                        sym("borrow")
                                    ]
                                ]
                            ],
                            [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("d")]],
                            [sym("set!"), sym("borrow"), [sym("shr"), sym("d"), 63]],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("tailcall"), "rt_big_norm", sym("out")]
                ]
            ]
        ]
    ]

# Wave 1 numeric routines rt_neg through rt_mul2 (part 4 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_4():
    return [
        [
            sym("routine"),
            "rt_neg",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("w"), 7], 0],
                    [
                        sym("let-mv"),
                        [[sym("d"), sym("i64")], [sym("ov"), sym("b1")]],
                        [sym("sub-ovf"), 0, sym("w")],
                        [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("d")]]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("bx"), sym("val"), [sym("call"), "rt_to_big", sym("x")]],
                        [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bx")], 6]],
                        [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16]],
                        [sym("sg"), sym("i64"), [sym("-"), 0, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8]]],
                        [sym("out"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), sym("sg")]],
                        [
                            sym("lb"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bx")], 6], 24]]
                        ],
                        [
                            sym("lo"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 6], 24]]
                        ],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("i"), sym("nl")],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("lo"),
                            [sym("*"), sym("i"), 4],
                            [sym("load"), sym("i32"), sym("lb"), [sym("*"), sym("i"), 4]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("tailcall"), "rt_big_norm", sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_f64_both",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("wa"), 7], 5], [sym("ret"), 0]],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5]], 0], 248],
                        216
                    ],
                    [sym("ret"), 0]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("wb"), 7], 5], [sym("ret"), 0]],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5]], 0], 248],
                        216
                    ],
                    [sym("ret"), 0]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_add2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [
                        sym("let-mv"),
                        [[sym("s"), sym("i64")], [sym("ov"), sym("b1")]],
                        [sym("add-ovf"), sym("wa"), sym("wb")],
                        [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("s")]]]
                    ]
                ],
                [sym("tailcall"), "rt_w1n_add_slow", sym("a"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_add_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("and"),
                    [
                        sym("=="),
                        [sym("and"), [sym("or"), [sym("val->i64"), sym("a")], [sym("val->i64"), sym("b")]], 7],
                        0
                    ],
                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                [
                    sym("tailcall"),
                    "rt_i64_to_val",
                    [
                        sym("+"),
                        [sym("sar"), [sym("val->i64"), sym("a")], 3],
                        [sym("sar"), [sym("val->i64"), sym("b")], 3]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_w1n_add_gen", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_w1n_add_gen",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                [sym("tailcall"), "rt_b_f64_add", sym("a"), sym("b")]
            ],
            [
                sym("let*"),
                [
                    [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                    [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                    [
                        sym("sa"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ba")], 6]], 8]
                    ],
                    [
                        sym("sb"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6]], 8]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sa"), sym("sb")],
                    [sym("tailcall"), "rt_big_add_abs", sym("ba"), sym("bb"), sym("sa")]
                ],
                [
                    sym("if"),
                    [sym("<"), [sym("call"), "rt_big_cmp_abs", sym("ba"), sym("bb")], 0],
                    [sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("ba"), sym("sb")],
                    [sym("tailcall"), "rt_big_sub_abs", sym("ba"), sym("bb"), sym("sa")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_sub2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [
                        sym("let-mv"),
                        [[sym("d"), sym("i64")], [sym("ov"), sym("b1")]],
                        [sym("sub-ovf"), sym("wa"), sym("wb")],
                        [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("d")]]]
                    ]
                ],
                [sym("tailcall"), "rt_w1n_sub_slow", sym("a"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_sub_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("and"),
                    [
                        sym("=="),
                        [sym("and"), [sym("or"), [sym("val->i64"), sym("a")], [sym("val->i64"), sym("b")]], 7],
                        0
                    ],
                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                [
                    sym("tailcall"),
                    "rt_i64_to_val",
                    [
                        sym("-"),
                        [sym("sar"), [sym("val->i64"), sym("a")], 3],
                        [sym("sar"), [sym("val->i64"), sym("b")], 3]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_w1n_sub_gen", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_w1n_sub_sb",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("rhs"), sym("val"), [sym("call"), "rt_neg", sym("b")]],
                    [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                    [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("rhs")]],
                    [
                        sym("sb"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6]], 8]
                    ]
                ],
                [sym("tailcall"), "rt_w1n_add_big_signed", sym("ba"), sym("bb"), sym("sb")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_sub_gen",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                [sym("tailcall"), "rt_b_f64_sub", sym("a"), sym("b")]
            ],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_w1n_sub_sb", sym("a"), sym("b")]
            ],
            [
                sym("let*"),
                [
                    [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                    [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                    [
                        sym("bsign"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6]], 8]
                    ]
                ],
                [
                    sym("tailcall"),
                    "rt_w1n_add_big_signed",
                    sym("ba"),
                    sym("bb"),
                    [
                        sym("select"),
                        [sym("=="), [sym("val->i64"), sym("b")], 0],
                        sym("bsign"),
                        [sym("-"), 0, sym("bsign")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_add_big_signed",
            [[sym("ba"), sym("val")], [sym("bb"), sym("val")], [sym("sb"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("sa"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ba")], 6]], 8]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sa"), sym("sb")],
                    [sym("tailcall"), "rt_big_add_abs", sym("ba"), sym("bb"), sym("sa")]
                ],
                [
                    sym("if"),
                    [sym("<"), [sym("call"), "rt_big_cmp_abs", sym("ba"), sym("bb")], 0],
                    [sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("ba"), sym("sb")]
                ],
                [sym("tailcall"), "rt_big_sub_abs", sym("ba"), sym("bb"), sym("sa")]
            ]
        ],
        [
            sym("routine"),
            "rt_mul2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [
                        sym("let-mv"),
                        [[sym("p"), sym("i64")], [sym("ov"), sym("b1")]],
                        [sym("mul-ovf"), [sym("sar"), sym("wa"), 3], sym("wb")],
                        [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("p")]]]
                    ]
                ],
                [sym("tailcall"), "rt_w1n_mul_slow", sym("a"), sym("b")]
            ]
        ]
    ]

# Wave 1 numeric routines rt_w1n_mul_slow through rt_w1n_mul_big_fix (part 5 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_5():
    return [
        [
            sym("routine"),
            "rt_w1n_mul_cold",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                [sym("tailcall"), "rt_b_f64_mul", sym("a"), sym("b")]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("a")], 7], 6],
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("b")], 7], 6]
                ],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
            ],
            [sym("tailcall"), "rt_w1n_fmt_bad"]
        ],
        [
            sym("routine"),
            "rt_w1n_mul_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_w1n_mul_gen", sym("a"), sym("b")]
            ],
            [
                sym("let*"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]],
                    [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7]],
                    [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("or"), sym("ta"), sym("tb")], 0],
                    [sym("tailcall"), "rt_w1n_mul_fix", [sym("sar"), sym("wa"), 3], [sym("sar"), sym("wb"), 3]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("ta"), 6], [sym("=="), sym("tb"), 0]],
                    [sym("tailcall"), "rt_w1n_mul_big_fix", sym("a"), [sym("sar"), sym("wb"), 3]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("ta"), 0], [sym("=="), sym("tb"), 6]],
                    [sym("tailcall"), "rt_w1n_mul_big_fix", sym("b"), [sym("sar"), sym("wa"), 3]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("ta"), 6], [sym("=="), sym("tb"), 6]],
                    [
                        sym("let"),
                        [
                            [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6]], 16]],
                            [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6]], 16]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("u<="), sym("na"), 4], [sym("u<="), sym("nb"), 4]],
                            [sym("tailcall"), "rt_w1n_mul_big_small", sym("a"), sym("b"), sym("na"), sym("nb")]
                        ],
                        [
                            sym("if"),
                            [sym("u<="), [sym("+"), sym("na"), sym("nb")], 134217700],
                            [
                                sym("if"),
                                [sym("and"), [sym("u>="), sym("na"), 96], [sym("u>="), sym("nb"), 96]],
                                [sym("tailcall"), "rt_w1n_mul_kara_top", sym("a"), sym("b")],
                                [sym("tailcall"), "rt_w1n_mul_big64", sym("a"), sym("b")]
                            ]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_w1n_mul_cold", sym("a"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_mul_gen",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                [sym("tailcall"), "rt_b_f64_mul", sym("a"), sym("b")]
            ],
            [
                sym("let*"),
                [
                    [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                    [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                    [sym("oa0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ba")], 6]],
                    [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bb")], 6]],
                    [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 16]],
                    [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16]],
                    [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 8]],
                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), [sym("*"), sym("na"), sym("nb")], 1]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("out"),
                            sym("val"),
                            [sym("call"), "rt_alloc_big", [sym("+"), sym("na"), sym("nb")], [sym("*"), sym("sa"), sym("sb")]]
                        ],
                        [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ba")], 6]]],
                        [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6]]],
                        [sym("po"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6]]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("i"), sym("na")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("ai"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("pa"), sym("i"), 4, 24]]
                                ],
                                [sym("loi"), sym("ptr"), [sym("ptr+"), sym("po"), [sym("+"), [sym("shl"), sym("i"), 2], 24]]],
                                [sym("j"), sym("i64"), 0],
                                [sym("carry"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("u<"), sym("j"), sym("nb")],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("bj"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("pb"), sym("j"), 4, 24]]
                                        ],
                                        [
                                            sym("cur"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("loi"), sym("j"), 4, 0]]
                                        ],
                                        [
                                            sym("prod"),
                                            sym("i64"),
                                            [sym("+"), [sym("+"), [sym("*"), sym("ai"), sym("bj")], sym("cur")], sym("carry")]
                                        ]
                                    ],
                                    [sym("storex"), sym("i32"), sym("loi"), sym("j"), 4, 0, [sym("trunc"), sym("i32"), sym("prod")]],
                                    [sym("set!"), sym("carry"), [sym("shr"), sym("prod"), 32]],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                ]
                            ],
                            [sym("storex"), sym("i32"), sym("loi"), sym("j"), 4, 0, [sym("trunc"), sym("i32"), sym("carry")]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("tailcall"), "rt_big_norm", sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_mul_fix",
            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("sign"), sym("i64"), [sym("select"), [sym("<"), [sym("xor"), sym("x"), sym("y")], 0], -1, 1]],
                    [sym("ux"), sym("i64"), [sym("select"), [sym("<"), sym("x"), 0], [sym("-"), 0, sym("x")], sym("x")]],
                    [sym("uy"), sym("i64"), [sym("select"), [sym("<"), sym("y"), 0], [sym("-"), 0, sym("y")], sym("y")]],
                    [sym("lo"), sym("i64"), [sym("*"), sym("ux"), sym("uy")]],
                    [sym("hi"), sym("i64"), [sym("umulh"), sym("ux"), sym("uy")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("hi"), 0],
                    [sym("tailcall"), "rt_w1n_signed_u64", sym("lo"), sym("sign")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("nl"), sym("i64"), [sym("select"), [sym("u<"), sym("hi"), 4294967296], 3, 4]],
                        [sym("out"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), sym("sign")]],
                        [sym("po"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6]]]
                    ],
                    [sym("store"), sym("i64"), sym("po"), 24, sym("lo")],
                    [
                        sym("if"),
                        [sym("=="), sym("nl"), 3],
                        [sym("store"), sym("i32"), sym("po"), 32, [sym("trunc"), sym("i32"), sym("hi")]],
                        [sym("store"), sym("i64"), sym("po"), 32, sym("hi")]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_mul_big_fix",
            [[sym("a"), sym("val")], [sym("y"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("if"), [sym("=="), sym("y"), 0], [sym("ret"), [sym("i64->val"), 0]]],
            [
                sym("let*"),
                [
                    [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]]],
                    [sym("na"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 16]],
                    [sym("sa"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8]],
                    [sym("u"), sym("i64"), [sym("select"), [sym("<"), sym("y"), 0], [sym("-"), 0, sym("y")], sym("y")]],
                    [sym("np"), sym("i64"), [sym("shr"), sym("na"), 1]],
                    [
                        sym("out"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_w1n_alloc_big_raw",
                            [sym("+"), sym("na"), 3],
                            [sym("select"), [sym("<"), sym("y"), 0], [sym("-"), 0, sym("sa")], sym("sa")]
                        ]
                    ],
                    [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                    [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                    [sym("j"), sym("i64"), 0],
                    [sym("carry"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("u<"), sym("j"), sym("np")],
                    [
                        sym("let*"),
                        [
                            [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("la"), sym("j"), 8, 0]],
                            [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("u")]],
                            [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("u")]],
                            [True, sym("i64"), [sym("+"), sym("pl"), sym("carry")]]
                        ],
                        [sym("storex"), sym("i64"), sym("lo"), sym("j"), 8, 0, True],
                        [
                            sym("set!"),
                            sym("carry"),
                            [sym("+"), sym("ph"), [sym("select"), [sym("u<"), True, sym("pl")], 1, 0]]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("na"), 1], 0],
                    [
                        sym("progn"),
                        [sym("storex"), sym("i64"), sym("lo"), sym("np"), 8, 0, sym("carry")],
                        [
                            sym("storex"),
                            sym("i32"),
                            sym("lo"),
                            [sym("+"), sym("na"), 2],
                            4,
                            0,
                            [sym("trunc"), sym("i32"), 0]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("x"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), [sym("-"), sym("na"), 1], 4, 0]]
                            ],
                            [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("u")]],
                            [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("u")]],
                            [True, sym("i64"), [sym("+"), sym("pl"), sym("carry")]]
                        ],
                        [sym("storex"), sym("i64"), sym("lo"), sym("np"), 8, 0, True],
                        [
                            sym("storex"),
                            sym("i64"),
                            sym("lo"),
                            [sym("+"), sym("na"), 1],
                            4,
                            0,
                            [sym("+"), sym("ph"), [sym("select"), [sym("u<"), True, sym("pl")], 1, 0]]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_big_norm", sym("out")]
            ]
        ]
    ]

# Wave 1 numeric routines rt_w1n_mul_big_small through rt_w1n_signed_u64 (part 6 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_6():
    return [
        [
            sym("routine"),
            "rt_w1n_mul_big_small",
            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("na"), sym("i64")], [sym("nb"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("na"), 0], [sym("=="), sym("nb"), 0]],
                [sym("ret"), [sym("i64->val"), 0]]
            ],
            [
                sym("let*"),
                [
                    [sym("nw"), sym("i64"), [sym("shr"), [sym("+"), [sym("+"), sym("na"), sym("nb")], 1], 1]],
                    [
                        sym("out"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_w1n_alloc_big_raw",
                            [sym("shl"), sym("nw"), 1],
                            [
                                sym("*"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 8],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]], 8]
                            ]
                        ]
                    ],
                    [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                    [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18]]],
                    [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                    [sym("x0"), sym("i64"), 0],
                    [sym("x1"), sym("i64"), 0],
                    [sym("y0"), sym("i64"), 0],
                    [sym("y1"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("na"), 1],
                    [sym("set!"), sym("x0"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la"), 0]]],
                    [sym("set!"), sym("x0"), [sym("load"), sym("i64"), sym("la"), 0]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("na"), 3],
                    [sym("set!"), sym("x1"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la"), 8]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("na"), 4],
                    [sym("set!"), sym("x1"), [sym("load"), sym("i64"), sym("la"), 8]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("nb"), 1],
                    [sym("set!"), sym("y0"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb"), 0]]],
                    [sym("set!"), sym("y0"), [sym("load"), sym("i64"), sym("lb"), 0]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("nb"), 3],
                    [sym("set!"), sym("y1"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb"), 8]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("nb"), 4],
                    [sym("set!"), sym("y1"), [sym("load"), sym("i64"), sym("lb"), 8]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("p00l"), sym("i64"), [sym("*"), sym("x0"), sym("y0")]],
                        [sym("p00h"), sym("i64"), [sym("umulh"), sym("x0"), sym("y0")]],
                        [sym("p01l"), sym("i64"), [sym("*"), sym("x0"), sym("y1")]],
                        [sym("p01h"), sym("i64"), [sym("umulh"), sym("x0"), sym("y1")]],
                        [sym("p10l"), sym("i64"), [sym("*"), sym("x1"), sym("y0")]],
                        [sym("p10h"), sym("i64"), [sym("umulh"), sym("x1"), sym("y0")]],
                        [sym("p11l"), sym("i64"), [sym("*"), sym("x1"), sym("y1")]],
                        [sym("p11h"), sym("i64"), [sym("umulh"), sym("x1"), sym("y1")]],
                        [sym("t1"), sym("i64"), [sym("+"), sym("p00h"), sym("p01l")]],
                        [sym("r1"), sym("i64"), [sym("+"), sym("t1"), sym("p10l")]],
                        [
                            sym("c1"),
                            sym("i64"),
                            [
                                sym("+"),
                                [sym("select"), [sym("u<"), sym("t1"), sym("p00h")], 1, 0],
                                [sym("select"), [sym("u<"), sym("r1"), sym("t1")], 1, 0]
                            ]
                        ],
                        [sym("t2"), sym("i64"), [sym("+"), sym("p01h"), sym("p10h")]],
                        [sym("t3"), sym("i64"), [sym("+"), sym("t2"), sym("c1")]],
                        [sym("r2"), sym("i64"), [sym("+"), sym("t3"), sym("p11l")]],
                        [
                            sym("r3"),
                            sym("i64"),
                            [
                                sym("+"),
                                sym("p11h"),
                                [
                                    sym("+"),
                                    [sym("select"), [sym("u<"), sym("t2"), sym("p01h")], 1, 0],
                                    [
                                        sym("+"),
                                        [sym("select"), [sym("u<"), sym("t3"), sym("t2")], 1, 0],
                                        [sym("select"), [sym("u<"), sym("r2"), sym("t3")], 1, 0]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("lo"), 0, sym("p00l")],
                    [sym("if"), [sym("u>"), sym("nw"), 1], [sym("store"), sym("i64"), sym("lo"), 8, sym("r1")]],
                    [sym("if"), [sym("u>"), sym("nw"), 2], [sym("store"), sym("i64"), sym("lo"), 16, sym("r2")]],
                    [sym("if"), [sym("u>"), sym("nw"), 3], [sym("store"), sym("i64"), sym("lo"), 24, sym("r3")]],
                    [sym("tailcall"), "rt_big_norm", sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_mul_big64",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]]],
                    [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]]],
                    [sym("wa"), sym("i64"), [sym("shr"), [sym("+"), [sym("load"), sym("i64"), sym("oa"), 16], 1], 1]],
                    [sym("wb"), sym("i64"), [sym("shr"), [sym("+"), [sym("load"), sym("i64"), sym("ob"), 16], 1], 1]],
                    [
                        sym("out"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_w1n_alloc_big_raw",
                            [sym("shl"), [sym("+"), sym("wa"), sym("wb")], 1],
                            [sym("*"), [sym("load"), sym("i64"), sym("oa"), 8], [sym("load"), sym("i64"), sym("ob"), 8]]
                        ]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_w1n_u64_sb_mul",
                    [sym("+"), [sym("val->i64"), sym("out")], 18],
                    [sym("+"), [sym("val->i64"), sym("a")], 18],
                    sym("wa"),
                    [sym("+"), [sym("val->i64"), sym("b")], 18],
                    sym("wb")
                ],
                [sym("tailcall"), "rt_big_norm", sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_big_u64",
            [[sym("p"), sym("ptr")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("n"), 2], [sym("ret"), [sym("load"), sym("i64"), sym("p"), 24]]],
            [
                sym("if"),
                [sym("=="), sym("n"), 1],
                [sym("ret"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 24]]]
            ],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_w1n_signed_u64",
            [[sym("u"), sym("i64")], [sym("sign"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym(">="), sym("sign"), 0], [sym("tailcall"), "rt_u64_to_val", sym("u")]],
            [
                sym("if"),
                [sym("u<="), sym("u"), 1152921504606846976],
                [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("-"), 0, sym("u")], 3]]]
            ],
            [
                sym("let"),
                [[sym("out"), sym("val"), [sym("call"), "rt_alloc_big", 2, -1]]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6]],
                    24,
                    sym("u")
                ],
                [sym("ret"), sym("out")]
            ]
        ]
    ]

# Returns the multi-limb branch of rt_divmod_big, spliced into it: Knuth Algorithm D in base 2^32 on normalized
# scratch copies, writing the quotient and, for mod, the unnormalized remainder.
# local
def xa_air_rt_w1n_divmod_knuth_d():
    return [sym("let"), [
        [sym("u_buf"), sym("val"), [None]],
        [sym("v_buf"), sym("val"), [None]],
        [sym("lu_i"), sym("i64"), 0],
        [sym("lv_i"), sym("i64"), 0]
    ], [
        sym("if"),
        [sym("<="), sym("na"), 31],
        [
            sym("progn"),
            [sym("set!"), sym("lu_i"), [sym("ptr->i64"), [sym("alloca"), 128]]],
            [sym("set!"), sym("lv_i"), [sym("ptr->i64"), [sym("alloca"), 128]]]
        ],
        [
            sym("progn"),
            [
                sym("set!"),
                sym("u_buf"),
                [sym("call"), "rt_str_alloc", [sym("shl"), [sym("+"), sym("na"), 1], 2]]
            ],
            [sym("set!"), sym("v_buf"), [sym("call"), "rt_str_alloc", [sym("shl"), sym("nb"), 2]]],
            [sym("set!"), sym("lu_i"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u_buf")], 2], 16]],
            [sym("set!"), sym("lv_i"), [sym("+"), [sym("-"), [sym("val->i64"), sym("v_buf")], 2], 16]]
        ]
    ], [sym("let*"), [
        [
            sym("la2"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ba")], 6], 24]]
        ],
        [
            sym("lb2"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bb")], 6], 24]]
        ],
        [
            sym("lq2"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("q_big")], 6], 24]]
        ],
        [
            sym("lr2"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("r_big")], 6], 24]]
        ],
        [sym("lu"), sym("ptr"), [sym("i64->ptr"), sym("lu_i")]],
        [sym("lv"), sym("ptr"), [sym("i64->ptr"), sym("lv_i")]],
        [
            sym("top_b"),
            sym("i64"),
            [
                sym("zext"),
                sym("i64"),
                [sym("load"), sym("i32"), sym("lb2"), [sym("*"), [sym("-"), sym("nb"), 1], 4]]
            ]
        ],
        [sym("s"), sym("i64"), [sym("-"), [sym("clz"), sym("top_b")], 32]]
    ], [
        sym("let"),
        [
            [
                sym("_c"),
                sym("i64"),
                [sym("call"), "rt_w1n_u32_shl", sym("lv_i"), [sym("ptr->i64"), sym("lb2")], sym("nb"), sym("s")]
            ],
            [
                sym("c2"),
                sym("i64"),
                [sym("call"), "rt_w1n_u32_shl", sym("lu_i"), [sym("ptr->i64"), sym("la2")], sym("na"), sym("s")]
            ]
        ],
        [
            sym("store"),
            sym("i32"),
            sym("lu"),
            [sym("*"), sym("na"), 4],
            [sym("trunc"), sym("i32"), sym("c2")]
        ]
    ], [sym("let"), [
        [
            sym("vn1"),
            sym("i64"),
            [
                sym("zext"),
                sym("i64"),
                [sym("load"), sym("i32"), sym("lv"), [sym("*"), [sym("-"), sym("nb"), 1], 4]]
            ]
        ],
        [
            sym("vn2"),
            sym("i64"),
            [
                sym("zext"),
                sym("i64"),
                [sym("load"), sym("i32"), sym("lv"), [sym("*"), [sym("-"), sym("nb"), 2], 4]]
            ]
        ],
        [sym("j"), sym("i64"), [sym("-"), sym("na"), sym("nb")]]
    ], [sym("while"), [sym(">="), sym("j"), 0], [
        sym("let*"),
        [
            [sym("luj"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("lu_i"), [sym("shl"), sym("j"), 2]]]],
            [
                sym("u2"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("nb"), 4]]]
            ],
            [
                sym("u1"),
                sym("i64"),
                [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i32"), sym("luj"), [sym("*"), [sym("-"), sym("nb"), 1], 4]]
                ]
            ],
            [
                sym("u0"),
                sym("i64"),
                [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i32"), sym("luj"), [sym("*"), [sym("-"), sym("nb"), 2], 4]]
                ]
            ],
            [sym("num"), sym("i64"), [sym("or"), [sym("shl"), sym("u2"), 32], sym("u1")]],
            [sym("qhat"), sym("i64"), [sym("udiv"), sym("num"), sym("vn1")]],
            [sym("rhat"), sym("i64"), [sym("-"), sym("num"), [sym("*"), sym("qhat"), sym("vn1")]]]
        ],
        [
            sym("if"),
            [sym("u>="), sym("qhat"), 4294967296],
            [
                sym("progn"),
                [sym("set!"), sym("qhat"), 4294967295],
                [sym("set!"), sym("rhat"), [sym("-"), sym("num"), [sym("*"), sym("qhat"), sym("vn1")]]]
            ]
        ],
        [
            sym("while"),
            [
                sym("and"),
                [sym("u<"), sym("rhat"), 4294967296],
                [
                    sym("u>"),
                    [sym("*"), sym("qhat"), sym("vn2")],
                    [sym("or"), [sym("shl"), sym("rhat"), 32], sym("u0")]
                ]
            ],
            [sym("set!"), sym("qhat"), [sym("-"), sym("qhat"), 1]],
            [sym("set!"), sym("rhat"), [sym("+"), sym("rhat"), sym("vn1")]]
        ],
        [
            sym("let"),
            [[sym("mcarry"), sym("i64"), 0], [sym("sborrow"), sym("i64"), 0], [sym("mi"), sym("i64"), 0]],
            [
                sym("let"),
                [[sym("pn"), sym("i64"), [sym("shr"), sym("nb"), 1]], [sym("pj"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("u<"), sym("pj"), sym("pn")],
                    [
                        sym("let*"),
                        [
                            [sym("vw"), sym("i64"), [sym("loadx"), sym("i64"), sym("lv"), sym("pj"), 8, 0]],
                            [sym("pl"), sym("i64"), [sym("*"), sym("qhat"), sym("vw")]],
                            [sym("ph"), sym("i64"), [sym("umulh"), sym("qhat"), sym("vw")]],
                            [sym("plo"), sym("i64"), [sym("+"), sym("pl"), sym("mcarry")]],
                            [sym("uw"), sym("i64"), [sym("loadx"), sym("i64"), sym("luj"), sym("pj"), 8, 0]],
                            [sym("dw"), sym("i64"), [sym("-"), [sym("-"), sym("uw"), sym("plo")], sym("sborrow")]]
                        ],
                        [
                            sym("set!"),
                            sym("mcarry"),
                            [sym("+"), sym("ph"), [sym("select"), [sym("u<"), sym("plo"), sym("pl")], 1, 0]]
                        ],
                        [
                            sym("set!"),
                            sym("sborrow"),
                            [
                                sym("shr"),
                                [
                                    sym("or"),
                                    [sym("and"), [sym("xor"), sym("uw"), -1], sym("plo")],
                                    [sym("and"), [sym("xor"), [sym("xor"), sym("uw"), sym("plo")], -1], sym("dw")]
                                ],
                                63
                            ]
                        ],
                        [sym("storex"), sym("i64"), sym("luj"), sym("pj"), 8, 0, sym("dw")],
                        [sym("set!"), sym("pj"), [sym("+"), sym("pj"), 1]]
                    ]
                ],
                [sym("set!"), sym("mi"), [sym("shl"), sym("pn"), 1]]
            ],
            [
                sym("if"),
                [sym("u<"), sym("mi"), sym("nb")],
                [
                    sym("let*"),
                    [
                        [
                            sym("vi"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lv"), [sym("*"), sym("mi"), 4]]]
                        ],
                        [sym("p"), sym("i64"), [sym("+"), [sym("*"), sym("qhat"), sym("vi")], sym("mcarry")]],
                        [sym("plo"), sym("i64"), [sym("and"), sym("p"), 4294967295]],
                        [
                            sym("uji"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("mi"), 4]]]
                        ],
                        [sym("sub"), sym("i64"), [sym("-"), [sym("-"), sym("uji"), sym("plo")], sym("sborrow")]]
                    ],
                    [sym("set!"), sym("mcarry"), [sym("shr"), sym("p"), 32]],
                    [sym("set!"), sym("sborrow"), [sym("select"), [sym("<"), sym("sub"), 0], 1, 0]],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("luj"),
                        [sym("*"), sym("mi"), 4],
                        [sym("trunc"), sym("i32"), sym("sub")]
                    ]
                ]
            ],
            [
                sym("let"),
                [
                    [
                        sym("tsub"),
                        sym("i64"),
                        [
                            sym("-"),
                            [
                                sym("-"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("nb"), 4]]],
                                sym("mcarry")
                            ],
                            sym("sborrow")
                        ]
                    ]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("luj"),
                    [sym("*"), sym("nb"), 4],
                    [sym("trunc"), sym("i32"), sym("tsub")]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("tsub"), 0],
                    [
                        sym("let"),
                        [[sym("ac"), sym("i64"), 0], [sym("ai"), sym("i64"), 0]],
                        [sym("set!"), sym("qhat"), [sym("-"), sym("qhat"), 1]],
                        [
                            sym("while"),
                            [sym("u<"), sym("ai"), sym("nb")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("sm"),
                                        sym("i64"),
                                        [
                                            sym("+"),
                                            [
                                                sym("+"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("ai"), 4]]],
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lv"), [sym("*"), sym("ai"), 4]]]
                                            ],
                                            sym("ac")
                                        ]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    sym("luj"),
                                    [sym("*"), sym("ai"), 4],
                                    [sym("trunc"), sym("i32"), sym("sm")]
                                ],
                                [sym("set!"), sym("ac"), [sym("shr"), sym("sm"), 32]],
                                [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1]]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("luj"),
                            [sym("*"), sym("nb"), 4],
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("+"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("nb"), 4]]],
                                    sym("ac")
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("is_mod"), 0],
            [
                sym("store"),
                sym("i32"),
                sym("lq2"),
                [sym("*"), sym("j"), 4],
                [sym("trunc"), sym("i32"), sym("qhat")]
            ]
        ]
    ], [sym("set!"), sym("j"), [sym("-"), sym("j"), 1]]], [
        sym("if"),
        [sym("!="), sym("is_mod"), 0],
        [
            sym("if"),
            [sym("=="), sym("s"), 0],
            [
                sym("call-void"),
                "rt_w1n_copy8",
                [sym("ptr->i64"), sym("lr2")],
                sym("lu_i"),
                [sym("shl"), sym("nb"), 2]
            ],
            [
                sym("let"),
                [
                    [sym("ls"), sym("i64"), [sym("-"), 32, sym("s")]],
                    [sym("ri"), sym("i64"), 0],
                    [sym("nbm1"), sym("i64"), [sym("-"), sym("nb"), 1]]
                ],
                [
                    sym("while"),
                    [sym("u<"), sym("ri"), sym("nbm1")],
                    [
                        sym("let"),
                        [
                            [
                                sym("w0"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("ri"), 4]]]
                            ],
                            [
                                sym("w1"),
                                sym("i64"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i32"), sym("lu"), [sym("*"), [sym("+"), sym("ri"), 1], 4]]
                                ]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("lr2"),
                            [sym("*"), sym("ri"), 4],
                            [
                                sym("trunc"),
                                sym("i32"),
                                [sym("or"), [sym("shr"), sym("w0"), sym("s")], [sym("shl"), sym("w1"), sym("ls")]]
                            ]
                        ],
                        [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                    ]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    sym("lr2"),
                    [sym("*"), sym("nbm1"), 4],
                    [
                        sym("trunc"),
                        sym("i32"),
                        [
                            sym("shr"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("nbm1"), 4]]],
                            sym("s")
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("!="), sym("sa"), sym("sb")],
            [
                sym("let"),
                [[sym("ri"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("u<"), sym("ri"), sym("nb")],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("ri"), 4]]],
                            0
                        ],
                        [sym("progn"), [sym("set!"), sym("rem_nz"), 1], [sym("break")]]
                    ],
                    [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                ]
            ]
        ]
    ]]]]

# Wave 1 numeric routines rt_divmod_big (part 7 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_7():
    return [[sym("routine"), "rt_divmod_big", [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("is_mod"), sym("i64")]], sym("->"), [sym("val")], [sym("if"), [sym("and"), [sym("=="), sym("is_mod"), 0], [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1]], [sym("tailcall"), "rt_b_f64_div", sym("a"), sym("b")]], [sym("if"), [sym("=="), [sym("val->i64"), sym("b")], 0], [sym("let"), [[sym("ta"), sym("i64"), [sym("and"), [sym("val->i64"), sym("a")], 7]]], [sym("if"), [sym("and"), [sym("!="), sym("ta"), 0], [sym("!="), sym("ta"), 6]], [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]], [sym("call-void"), "rt_div_zero"], [sym("ret"), [None]]]], [sym("let*"), [[sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]], [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]], [sym("oa0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ba")], 6]], [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bb")], 6]], [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 8]], [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8]], [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 16]], [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16]]], [sym("while"), [sym("and"), [sym(">"), sym("na"), 1], [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("oa0"), 24]], [sym("*"), [sym("-"), sym("na"), 1], 4]]], 0]], [sym("set!"), sym("na"), [sym("-"), sym("na"), 1]]], [sym("while"), [sym("and"), [sym(">"), sym("nb"), 1], [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ob0"), 24]], [sym("*"), [sym("-"), sym("nb"), 1], 4]]], 0]], [sym("set!"), sym("nb"), [sym("-"), sym("nb"), 1]]], [sym("if"), [sym("or"), [sym("<="), sym("nb"), 0], [sym("and"), [sym("=="), sym("nb"), 1], [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ob0"), 24]], 0]], 0]]], [sym("progn"), [sym("call-void"), "rt_div_zero"], [sym("ret"), [None]]]], [sym("if"), [sym("and"), [sym("<="), sym("na"), 2], [sym("<="), sym("nb"), 2], [sym("!="), [sym("tc-load"), sym("sandbox")], 2]], [sym("let*"), [[sym("ua"), sym("i64"), [sym("call"), "rt_w1n_big_u64", [sym("i64->ptr"), sym("oa0")], sym("na")]], [sym("ub"), sym("i64"), [sym("call"), "rt_w1n_big_u64", [sym("i64->ptr"), sym("ob0")], sym("nb")]], [sym("q"), sym("i64"), [sym("udiv"), sym("ua"), sym("ub")]], [sym("r"), sym("i64"), [sym("-"), sym("ua"), [sym("*"), sym("q"), sym("ub")]]]], [sym("if"), [sym("=="), sym("is_mod"), 0], [sym("if"), [sym("=="), sym("sa"), sym("sb")], [sym("tailcall"), "rt_u64_to_val", sym("q")], [sym("tailcall"), "rt_w1n_signed_u64", [sym("+"), sym("q"), [sym("select"), [sym("!="), sym("r"), 0], 1, 0]], -1]]], [sym("if"), [sym("and"), [sym("!="), sym("r"), 0], [sym("!="), sym("sa"), sym("sb")]], [sym("set!"), sym("r"), [sym("-"), sym("ub"), sym("r")]]], [sym("tailcall"), "rt_w1n_signed_u64", sym("r"), sym("sb")]]], [sym("if"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], [sym("call-void"), "rt_w1n_sb_charge", [sym("if"), [sym("or"), [sym("=="), sym("nb"), 1], [sym("u<"), sym("na"), sym("nb")]], [sym("+"), sym("na"), 1], [sym("+"), [sym("*"), [sym("-"), [sym("+"), sym("na"), 1], sym("nb")], sym("nb")], [sym("+"), sym("na"), 1]]]]], [sym("let"), [[sym("q_big"), sym("val"), [sym("if"), [sym("=="), sym("is_mod"), 0], [sym("call"), "rt_alloc_big", sym("na"), 1], [sym("i64->val"), 0]]], [sym("r_big"), sym("val"), [sym("if"), [sym("!="), sym("is_mod"), 0], [sym("call"), "rt_alloc_big", [sym("+"), sym("nb"), 1], 1], [sym("i64->val"), 0]]], [sym("rem_nz"), sym("i64"), 0]], [sym("let*"), [[sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ba")], 6], 24]]], [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bb")], 6], 24]]], [sym("lq"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("q_big")], 6], 24]]], [sym("lr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("r_big")], 6], 24]]]], [sym("if"), [sym("=="), sym("nb"), 1], [sym("let"), [[sym("d0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb"), 0]]], [sym("rem"), sym("i64"), 0], [sym("k"), sym("i64"), sym("na")]], [sym("while"), [sym(">"), sym("k"), 0], [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]], [sym("let*"), [[sym("cur"), sym("i64"), [sym("or"), [sym("shl"), sym("rem"), 32], [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la"), [sym("*"), sym("k"), 4]]]]], [sym("qdigit"), sym("i64"), [sym("udiv"), sym("cur"), sym("d0")]]], [sym("set!"), sym("rem"), [sym("-"), sym("cur"), [sym("*"), sym("qdigit"), sym("d0")]]], [sym("if"), [sym("=="), sym("is_mod"), 0], [sym("store"), sym("i32"), sym("lq"), [sym("*"), sym("k"), 4], [sym("trunc"), sym("i32"), sym("qdigit")]]]]], [sym("if"), [sym("!="), sym("rem"), 0], [sym("set!"), sym("rem_nz"), 1]], [sym("if"), [sym("!="), sym("is_mod"), 0], [sym("store"), sym("i32"), sym("lr"), 0, [sym("trunc"), sym("i32"), sym("rem")]]]], [sym("if"), [sym("u<"), sym("na"), sym("nb")], [sym("progn"), [sym("if"), [sym("or"), [sym(">"), sym("na"), 1], [sym("!="), [sym("load"), sym("i32"), sym("la"), 0], 0]], [sym("set!"), sym("rem_nz"), 1]], [sym("if"), [sym("!="), sym("is_mod"), 0], [sym("call-void"), "rt_w1n_copy8", [sym("ptr->i64"), sym("lr")], [sym("ptr->i64"), sym("la")], [sym("shl"), sym("na"), 2]]]], xa_air_rt_w1n_divmod_knuth_d()]], [sym("if"), [sym("=="), sym("is_mod"), 0], [sym("let"), [[sym("qv"), sym("val"), [sym("call"), "rt_big_norm", sym("q_big")]]], [sym("if"), [sym("=="), sym("sa"), sym("sb")], [sym("ret"), sym("qv")]], [sym("if"), [sym("!="), sym("rem_nz"), 0], [sym("set!"), sym("qv"), [sym("call"), "rt_add2", sym("qv"), [sym("i64->val"), 8]]]], [sym("tailcall"), "rt_neg", sym("qv")]], [sym("let"), [[sym("rv"), sym("val"), [sym("call"), "rt_big_norm", sym("r_big")]]], [sym("if"), [sym("=="), [sym("val->i64"), sym("rv")], 0], [sym("ret"), [sym("i64->val"), 0]]], [sym("if"), [sym("=="), sym("sa"), sym("sb")], [sym("if"), [sym(">="), sym("sb"), 0], [sym("ret"), sym("rv")], [sym("tailcall"), "rt_neg", sym("rv")]], [sym("let"), [[sym("br"), sym("val"), [sym("call"), "rt_to_big", sym("rv")]]], [sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("br"), sym("sb")]]]]]]]]]]

# Wave 1 numeric routines rt_div2 through rt_cmp (part 8 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_8():
    return [
        [
            sym("routine"),
            "rt_div2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                        [sym("!="), sym("wb"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("not"), [sym("and"), [sym("=="), sym("wa"), -9223372036854775808], [sym("=="), sym("wb"), -8]]],
                        [
                            sym("let"),
                            [[sym("q"), sym("i64"), [sym("sdiv"), sym("wa"), sym("wb")]]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("<"), [sym("xor"), sym("wa"), sym("wb")], 0],
                                    [sym("!="), sym("wa"), [sym("*"), sym("q"), sym("wb")]]
                                ],
                                [sym("set!"), sym("q"), [sym("-"), sym("q"), 1]]
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("shl"), sym("q"), 3]]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), sym("wa"), 7], 6],
                        [sym("=="), [sym("and"), sym("wb"), 7], 0],
                        [sym("!="), sym("wb"), 0],
                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    [sym("tailcall"), "rt_w1n_div_big_fixnum", sym("a"), sym("b")]
                ]
            ],
            [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 0]
        ],
        [
            sym("routine"),
            "rt_w1n_div_big_fixnum",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("divisor"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("b")], 3]],
                    [
                        sym("d"),
                        sym("i64"),
                        [sym("select"), [sym("<"), sym("divisor"), 0], [sym("-"), 0, sym("divisor")], sym("divisor")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("d"), 4294967295],
                    [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 0]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("na"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 16]
                        ],
                        [
                            sym("neg"),
                            sym("i64"),
                            [
                                sym("select"),
                                [
                                    sym("<"),
                                    [
                                        sym("xor"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 8],
                                        sym("divisor")
                                    ],
                                    0
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            sym("out"),
                            sym("val"),
                            [sym("call"), "rt_w1n_alloc_big_raw", sym("na"), [sym("select"), [sym("!="), sym("neg"), 0], -1, 1]]
                        ],
                        [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18]]],
                        [sym("lq"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                        [sym("rem"), sym("i64"), 0],
                        [sym("k"), sym("i64"), sym("na")]
                    ],
                    [
                        sym("while"),
                        [sym(">"), sym("k"), 0],
                        [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("cur"),
                                    sym("i64"),
                                    [
                                        sym("or"),
                                        [sym("shl"), sym("rem"), 32],
                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("k"), 4, 0]]
                                    ]
                                ],
                                [sym("q"), sym("i64"), [sym("udiv"), sym("cur"), sym("d")]]
                            ],
                            [sym("set!"), sym("rem"), [sym("-"), sym("cur"), [sym("*"), sym("q"), sym("d")]]],
                            [sym("storex"), sym("i32"), sym("lq"), sym("k"), 4, 0, [sym("trunc"), sym("i32"), sym("q")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("neg"), 0], [sym("!="), sym("rem"), 0]],
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("u<"), sym("i"), sym("na")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("v"),
                                            sym("i64"),
                                            [sym("+"), [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lq"), sym("i"), 4, 0]], 1]
                                        ]
                                    ],
                                    [sym("storex"), sym("i32"), sym("lq"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("v")]],
                                    [sym("if"), [sym("u<"), sym("v"), 4294967296], [sym("break")]],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ]
                    ],
                    [sym("tailcall"), "rt_big_norm", sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_mod2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                        [sym("!="), sym("wb"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("not"), [sym("and"), [sym("=="), sym("wa"), -9223372036854775808], [sym("=="), sym("wb"), -8]]],
                        [
                            sym("let"),
                            [[sym("r"), sym("i64"), [sym("srem"), sym("wa"), sym("wb")]]],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("r"), 0], [sym("<"), [sym("xor"), sym("r"), sym("wb")], 0]],
                                [sym("set!"), sym("r"), [sym("+"), sym("r"), sym("wb")]]
                            ],
                            [sym("ret"), [sym("i64->val"), sym("r")]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), sym("wa"), 7], 6],
                        [sym("=="), [sym("and"), sym("wb"), 7], 0],
                        [sym("!="), sym("wb"), 0],
                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    [sym("tailcall"), "rt_w1n_mod_big_fixnum", sym("a"), sym("b")]
                ]
            ],
            [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 1]
        ],
        [
            sym("routine"),
            "rt_w1n_mod_big_fixnum",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]]],
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 16]],
                    [sym("divisor"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("b")], 3]],
                    [
                        sym("d"),
                        sym("i64"),
                        [sym("select"), [sym("<"), sym("divisor"), 0], [sym("-"), 0, sym("divisor")], sym("divisor")]
                    ],
                    [sym("r"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("u<="), sym("d"), 4294967295],
                    [
                        sym("let"),
                        [[sym("k"), sym("i64"), sym("n")]],
                        [
                            sym("while"),
                            [sym(">"), sym("k"), 0],
                            [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]],
                            [
                                sym("set!"),
                                sym("r"),
                                [
                                    sym("urem"),
                                    [
                                        sym("or"),
                                        [sym("shl"), sym("r"), 32],
                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("p"), sym("k"), 4, 24]]
                                    ],
                                    sym("d")
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("n"), 2],
                        [sym("set!"), sym("r"), [sym("urem"), [sym("load"), sym("i64"), sym("p"), 24], sym("d")]],
                        [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 1]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("r"), 0],
                    [
                        sym("let"),
                        [[sym("sa"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 8]]],
                        [
                            sym("if"),
                            [sym("<"), [sym("xor"), sym("sa"), sym("divisor")], 0],
                            [sym("set!"), sym("r"), [sym("-"), sym("d"), sym("r")]]
                        ],
                        [sym("if"), [sym("<"), sym("divisor"), 0], [sym("set!"), sym("r"), [sym("-"), 0, sym("r")]]]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("r"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_cmp",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [
                        sym("progn"),
                        [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("ret"), -1]],
                        [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("ret"), 1]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("tailcall"), "rt_w1n_cmp_slow", sym("a"), sym("b")]
            ]
        ]
    ]

# Wave 1 numeric routines rt_w1n_cmp_slow through rt_b_fx_sub (part 9 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_9():
    return [
        [
            sym("routine"),
            "rt_w1n_cmp_sb",
            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("sa"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("call-void"),
                "rt_w1n_sb_charge",
                [
                    sym("+"),
                    [
                        sym("shr"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]], 16],
                        6
                    ],
                    1
                ]
            ],
            [
                sym("if"),
                [sym(">="), sym("sa"), 0],
                [sym("tailcall"), "rt_big_cmp_abs", sym("a"), sym("b")],
                [sym("tailcall"), "rt_big_cmp_abs", sym("b"), sym("a")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_cmp_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]],
                    [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7]],
                    [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("ta"), 5],
                        [sym("=="), sym("tb"), 5],
                        [
                            sym("=="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5]], 0], 248],
                            216
                        ],
                        [
                            sym("=="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5]], 0], 248],
                            216
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("fa"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5]], 8]],
                            [sym("fb"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5]], 8]]
                        ],
                        [sym("if"), [sym("not"), [sym("f-ord"), sym("fa"), sym("fb")]], [sym("ret"), 2]],
                        [sym("if"), [sym("f<"), sym("fa"), sym("fb")], [sym("ret"), -1]],
                        [sym("if"), [sym("f>"), sym("fa"), sym("fb")], [sym("ret"), 1]],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("ta"), 6], [sym("=="), sym("tb"), 6]],
                    [
                        sym("let"),
                        [
                            [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6]], 8]],
                            [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6]], 8]]
                        ],
                        [sym("if"), [sym("!="), sym("sa"), sym("sb")], [sym("ret"), sym("sa")]],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym("tailcall"), "rt_w1n_cmp_sb", sym("a"), sym("b"), sym("sa")]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("sa"), 0],
                            [sym("tailcall"), "rt_big_cmp_abs", sym("a"), sym("b")],
                            [sym("tailcall"), "rt_big_cmp_abs", sym("b"), sym("a")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("ta"), 0], [sym("=="), sym("tb"), 6]],
                    [
                        sym("ret"),
                        [sym("-"), 0, [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6]], 8]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("ta"), 6], [sym("=="), sym("tb"), 0]],
                    [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6]], 8]]
                ],
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_cmp_i",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0]]
            ],
            [sym("tailcall"), "rt_cmp", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_w1n_lt_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                [sym("ret"), [sym("if"), [sym("=="), sym("c"), -1], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_lt",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("ret"), [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("true")], [None]]]
                ],
                [sym("tailcall"), "rt_w1n_lt_slow", sym("a"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_gt_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                [sym("ret"), [sym("if"), [sym("=="), sym("c"), 1], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_gt",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("ret"), [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("true")], [None]]]
                ],
                [sym("tailcall"), "rt_w1n_gt_slow", sym("a"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_le_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp_i", sym("a"), sym("b")]]],
                [
                    sym("ret"),
                    [sym("if"), [sym("or"), [sym("=="), sym("c"), -1], [sym("=="), sym("c"), 0]], [sym("true")], [None]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_le",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("ret"), [sym("if"), [sym("<="), sym("wa"), sym("wb")], [sym("true")], [None]]]
                ],
                [sym("tailcall"), "rt_w1n_le_slow", sym("a"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_ge_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp_i", sym("a"), sym("b")]]],
                [
                    sym("ret"),
                    [sym("if"), [sym("or"), [sym("=="), sym("c"), 1], [sym("=="), sym("c"), 0]], [sym("true")], [None]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_ge",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("ret"), [sym("if"), [sym(">="), sym("wa"), sym("wb")], [sym("true")], [None]]]
                ],
                [sym("tailcall"), "rt_w1n_ge_slow", sym("a"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_num_eq_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                [sym("ret"), [sym("if"), [sym("=="), sym("c"), 0], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_num_eq",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("ret"), [sym("if"), [sym("=="), sym("wa"), sym("wb")], [sym("true")], [None]]]
                ],
                [sym("tailcall"), "rt_w1n_num_eq_slow", sym("a"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_div_zero_val",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_div_zero"],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_b_fx_add",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                ],
                [sym("ret"), [sym("i64->val"), [sym("+"), sym("wa"), sym("wb")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fx_sub",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                ],
                [sym("ret"), [sym("i64->val"), [sym("-"), sym("wa"), sym("wb")]]]
            ]
        ]
    ]

# Wave 1 numeric routines rt_b_fx_mul through rt_w1n_fmt_bad (part 10 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_10():
    return [
        [
            sym("routine"),
            "rt_b_fx_mul",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                ],
                [sym("ret"), [sym("i64->val"), [sym("*"), [sym("sar"), sym("wa"), 3], sym("wb")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fx_div",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                ],
                [sym("if"), [sym("=="), sym("wb"), 0], [sym("tailcall"), "rt_w1n_div_zero_val"]],
                [
                    sym("let*"),
                    [
                        [sym("ax"), sym("i64"), [sym("sar"), sym("wa"), 3]],
                        [sym("bx"), sym("i64"), [sym("sar"), sym("wb"), 3]],
                        [sym("q"), sym("i64"), [sym("sdiv"), sym("ax"), sym("bx")]],
                        [sym("r"), sym("i64"), [sym("srem"), sym("ax"), sym("bx")]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("r"), 0], [sym("<"), [sym("xor"), sym("r"), sym("bx")], 0]],
                        [sym("set!"), sym("q"), [sym("-"), sym("q"), 1]]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("shl"), sym("q"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fx_mod",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                ],
                [sym("if"), [sym("=="), sym("wb"), 0], [sym("tailcall"), "rt_w1n_div_zero_val"]],
                [
                    sym("let*"),
                    [
                        [sym("ax"), sym("i64"), [sym("sar"), sym("wa"), 3]],
                        [sym("bx"), sym("i64"), [sym("sar"), sym("wb"), 3]],
                        [sym("r"), sym("i64"), [sym("srem"), sym("ax"), sym("bx")]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("r"), 0], [sym("<"), [sym("xor"), sym("r"), sym("bx")], 0]],
                        [sym("set!"), sym("r"), [sym("+"), sym("r"), sym("bx")]]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("shl"), sym("r"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fx_lt",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                ],
                [sym("ret"), [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fx_gt",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                ],
                [sym("ret"), [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fx_le",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                ],
                [sym("ret"), [sym("if"), [sym("<="), sym("wa"), sym("wb")], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fx_ge",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                ],
                [sym("ret"), [sym("if"), [sym(">="), sym("wa"), sym("wb")], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fx_eq",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                ],
                [sym("ret"), [sym("if"), [sym("=="), sym("wa"), sym("wb")], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fx_sub_v",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]]],
                [
                    sym("if"),
                    [sym("=="), sym("argc"), 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("w0"),
                                sym("i64"),
                                [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0, 8, 0]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("w0"), 7], 0],
                            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("-"), 0, sym("w0")]]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("argc"), 2],
                    [
                        sym("let"),
                        [
                            [
                                sym("w0"),
                                sym("i64"),
                                [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0, 8, 0]]
                            ],
                            [
                                sym("w1"),
                                sym("i64"),
                                [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 1, 8, 0]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), [sym("or"), sym("w0"), sym("w1")], 7], 0],
                            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("-"), sym("w0"), sym("w1")]]]
                    ]
                ],
                [sym("call-void"), "rt_err_arity"],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_i100_str_init_get",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("wasm32"),
                    [
                        sym("ret"),
                        [
                            sym("i64->val"),
                            [
                                sym("or"),
                                [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1n_i100_strs"]], [sym("*"), sym("w"), 3]],
                                2
                            ]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("tbl"), sym("i64"), [sym("call"), "rt_str_cache_ensure"]]],
                        [
                            sym("if"),
                            [sym("=="), sym("tbl"), 0],
                            [sym("tailcall"), "rt_w1n_fmt_u64", [sym("shr"), sym("w"), 3], 0]
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("w"), 3]], 2]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_number_to_string",
            [[sym("n"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("n")]]],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("w"), 7], 0],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("u<="), sym("w"), 792],
                            [
                                sym("impl"),
                                [
                                    sym("wasm32"),
                                    [
                                        sym("let"),
                                        [[sym("tbl"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1n_i100_strs"]]]],
                                        [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("w"), 3]], 2]]]
                                    ]
                                ],
                                [
                                    sym("portable"),
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("tbl"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_bss_str_cache"]], 0]
                                            ]
                                        ],
                                        [sym("if"), [sym("=="), sym("tbl"), 0], [sym("tailcall"), "rt_w1n_i100_str_init_get", sym("w")]],
                                        [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("w"), 3]], 2]]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("mask"), sym("i64"), [sym("sar"), sym("w"), 63]],
                                [sym("x"), sym("i64"), [sym("sar"), sym("w"), 3]]
                            ],
                            [
                                sym("tailcall"),
                                "rt_w1n_fmt_u64",
                                [sym("-"), [sym("xor"), sym("x"), sym("mask")], sym("mask")],
                                [sym("and"), sym("mask"), 1]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("w"), 7], 6],
                    [sym("tailcall"), "rt_w1n_fmt_big", sym("n")]
                ],
                [sym("tailcall"), "rt_w1n_fmt_bad"]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_bad",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_err_not_num"],
            [sym("ret"), [None]]
        ]
    ]

# Wave 1 numeric routines rt_w1n_fmt_u64 through rt_w1n_fmt_big_stack (part 11 of 14 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_11():
    return [
        [
            sym("routine"),
            "rt_w1n_fmt_u64",
            [[sym("u"), sym("i64")], [sym("neg"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>="), sym("u"), 10000],
                [
                    sym("if"),
                    [sym("u<"), sym("u"), 100000000],
                    [sym("tailcall"), "rt_w1n_fmt_u64_d8", sym("u"), sym("neg")],
                    [sym("tailcall"), "rt_w1n_fmt_u64_long", sym("u"), sym("neg")]
                ]
            ],
            [
                sym("if"),
                [sym("u<"), sym("u"), 10],
                [
                    sym("let*"),
                    [
                        [sym("d1"), sym("i64"), [sym("+"), sym("u"), 48]],
                        [
                            sym("d_out"),
                            sym("i64"),
                            [sym("select"), [sym("!="), sym("neg"), 0], [sym("or"), [sym("shl"), sym("d1"), 8], 45], sym("d1")]
                        ],
                        [sym("l_out"), sym("i64"), [sym("+"), 1, sym("neg")]],
                        [sym("hp"), sym("i64"), [sym("hp-get")]],
                        [sym("end"), sym("i64"), [sym("+"), sym("hp"), 24]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                        [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("d_out"), sym("l_out")]
                    ],
                    [sym("hp-set"), sym("end")],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                        [sym("store"), sym("i64"), sym("p"), 0, 6160],
                        [sym("store"), sym("i64"), sym("p"), 8, sym("l_out")],
                        [sym("store"), sym("i64"), sym("p"), 16, sym("d_out")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                    ]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14]],
                    [sym("digits"), sym("i64"), 0],
                    [sym("len"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("u<"), sym("u"), 100],
                    [
                        sym("progn"),
                        [
                            sym("set!"),
                            sym("digits"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("u"), 1]]], 0]
                            ]
                        ],
                        [sym("set!"), sym("len"), 2]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("q"), sym("i64"), [sym("shr"), [sym("*"), sym("u"), 5243], 19]],
                            [sym("r"), sym("i64"), [sym("-"), sym("u"), [sym("*"), sym("q"), 100]]],
                            [
                                sym("lo"),
                                sym("i64"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("r"), 1]]], 0]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("q"), 10],
                            [
                                sym("progn"),
                                [sym("set!"), sym("digits"), [sym("or"), [sym("+"), sym("q"), 48], [sym("shl"), sym("lo"), 8]]],
                                [sym("set!"), sym("len"), 3]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("set!"),
                                    sym("digits"),
                                    [
                                        sym("or"),
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("q"), 1]]], 0]
                                        ],
                                        [sym("shl"), sym("lo"), 16]
                                    ]
                                ],
                                [sym("set!"), sym("len"), 4]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("d_out"),
                            sym("i64"),
                            [
                                sym("select"),
                                [sym("!="), sym("neg"), 0],
                                [sym("or"), [sym("shl"), sym("digits"), 8], 45],
                                sym("digits")
                            ]
                        ],
                        [sym("l_out"), sym("i64"), [sym("+"), sym("len"), sym("neg")]],
                        [sym("hp"), sym("i64"), [sym("hp-get")]],
                        [sym("end"), sym("i64"), [sym("+"), sym("hp"), 24]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                        [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("d_out"), sym("l_out")]
                    ],
                    [sym("hp-set"), sym("end")],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                        [sym("store"), sym("i64"), sym("p"), 0, 6160],
                        [sym("store"), sym("i64"), sym("p"), 8, sym("l_out")],
                        [sym("store"), sym("i64"), sym("p"), 16, sym("d_out")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_short_slow",
            [[sym("digits"), sym("i64")], [sym("len"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("len")]]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                    16,
                    sym("digits")
                ],
                [sym("ret"), sym("s")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_neg8_slow",
            [[sym("digits"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", 9]],
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2]]]
                ],
                [sym("store"), sym("i8"), sym("p"), 16, [sym("trunc"), sym("i8"), 45]],
                [sym("store"), sym("i64"), sym("p"), 17, sym("digits")],
                [sym("ret"), sym("s")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_big_sb",
            [[sym("n"), sym("val")], [sym("nl"), sym("i64")], [sym("sign"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("call-void"),
                "rt_w1n_sb_charge",
                [sym("+"), [sym("*"), sym("nl"), sym("nl")], [sym("+"), sym("nl"), 1]]
            ],
            [
                sym("if"),
                [sym("<="), sym("nl"), 32],
                [sym("tailcall"), "rt_w1n_fmt_big_stack", sym("n"), sym("nl"), sym("sign")],
                [sym("tailcall"), "rt_w1n_fmt_big_quad", sym("n"), sym("nl"), sym("sign")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_big",
            [[sym("n"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("obj"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("n")], 6]]],
                    [sym("sign"), sym("i64"), [sym("load"), sym("i64"), sym("obj"), 8]],
                    [sym("nl"), sym("i64"), [sym("load"), sym("i64"), sym("obj"), 16]]
                ],
                [sym("if"), [sym("<="), sym("nl"), 0], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("tailcall"), "rt_w1n_fmt_big_sb", sym("n"), sym("nl"), sym("sign")]
                ],
                [
                    sym("if"),
                    [sym("<="), sym("nl"), 2],
                    [
                        sym("let"),
                        [
                            [
                                sym("u"),
                                sym("i64"),
                                [
                                    sym("or"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("obj"), 24]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("nl"), 2],
                                        [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("obj"), 28]], 32],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("u"), 0], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                        [sym("tailcall"), "rt_w1n_fmt_u64", sym("u"), [sym("select"), [sym("<"), sym("sign"), 0], 1, 0]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("nl"), 256],
                    [sym("tailcall"), "rt_w1n_fmt_big_dc", sym("n"), sym("nl"), sym("sign")]
                ],
                [
                    sym("if"),
                    [sym("<="), sym("nl"), 32],
                    [sym("tailcall"), "rt_w1n_fmt_big_stack", sym("n"), sym("nl"), sym("sign")]
                ],
                [
                    sym("let"),
                    [
                        [sym("floor"), sym("i64"), [sym("tc-load"), sym("stack-limit")]],
                        [sym("fp"), sym("i64"), [sym("fp-get")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("floor"), 0],
                            [sym("u>"), sym("fp"), sym("floor")],
                            [sym("u>"), [sym("-"), sym("fp"), sym("floor")], 8192]
                        ],
                        [sym("tailcall"), "rt_w1n_fmt_big_stack", sym("n"), sym("nl"), sym("sign")]
                    ]
                ],
                [sym("tailcall"), "rt_w1n_fmt_big_quad", sym("n"), sym("nl"), sym("sign")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_big_quad",
            [[sym("n"), sym("val")], [sym("nl"), sym("i64")], [sym("sign"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("wb"), sym("i64"), [sym("shl"), sym("nl"), 2]],
                    [sym("maxd"), sym("i64"), [sym("+"), [sym("*"), sym("nl"), 10], 16]],
                    [sym("ws"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("wb"), sym("maxd")]]],
                    [sym("wsp"), sym("i64"), [sym("+"), [sym("val->i64"), sym("ws")], 14]]
                ],
                [
                    sym("call-void"),
                    "rt_w1n_copy8",
                    sym("wsp"),
                    [sym("+"), [sym("val->i64"), sym("n")], 18],
                    sym("wb")
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("wp"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_w1n_fmt_big_digits",
                                sym("nl"),
                                sym("sign"),
                                [sym("i64->ptr"), sym("wsp")],
                                [sym("i64->ptr"), [sym("+"), sym("wsp"), sym("wb")]],
                                sym("maxd")
                            ]
                        ]
                    ],
                    [sym("if"), [sym("<"), sym("wp"), 0], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                    [
                        sym("let*"),
                        [
                            [sym("out_len"), sym("i64"), [sym("-"), sym("maxd"), sym("wp")]],
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("out_len")]]
                        ],
                        [
                            sym("call-void"),
                            "rt_w1n_copy8",
                            [sym("+"), [sym("val->i64"), sym("out")], 14],
                            [sym("+"), [sym("+"), [sym("val->i64"), sym("ws")], 14], [sym("+"), sym("wb"), sym("wp")]],
                            sym("out_len")
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_fmt_big_stack",
            [[sym("n"), sym("val")], [sym("nl"), sym("i64")], [sym("sign"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("work"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024]]],
                    [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2576]]],
                    [sym("cap"), sym("i64"), [sym("+"), [sym("*"), sym("nl"), 10], 16]]
                ],
                [
                    sym("call-void"),
                    "rt_w1n_copy8",
                    sym("work"),
                    [sym("+"), [sym("val->i64"), sym("n")], 18],
                    [sym("shl"), sym("nl"), 2]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("wp"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_w1n_fmt_big_digits",
                                sym("nl"),
                                sym("sign"),
                                [sym("i64->ptr"), sym("work")],
                                [sym("i64->ptr"), sym("buf")],
                                sym("cap")
                            ]
                        ]
                    ],
                    [sym("if"), [sym("<"), sym("wp"), 0], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                    [
                        sym("let*"),
                        [
                            [sym("len"), sym("i64"), [sym("-"), sym("cap"), sym("wp")]],
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("len")]]
                        ],
                        [
                            sym("call-void"),
                            "rt_w1n_copy8",
                            [sym("+"), [sym("val->i64"), sym("out")], 14],
                            [sym("+"), sym("buf"), sym("wp")],
                            sym("len")
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ]
    ]

# Wave 1 numeric routines rt_w1n_fmt_big_digits through rt_b_int (part 12 of 15 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_12():
    return [
        [
            sym("routine"),
            "rt_w1n_fmt_big_digits",
            [
                [sym("nl"), sym("i64")],
                [sym("sign"), sym("i64")],
                [sym("work"), sym("ptr")],
                [sym("digits"), sym("ptr")],
                [sym("maxd"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cur_n"), sym("i64"), sym("nl")],
                    [sym("wp"), sym("i64"), sym("maxd")],
                    [sym("m1e9"), sym("i64"), 4835703278458517],
                    [sym("m25"), sym("i64"), 2951479051793528259]
                ],
                [
                    sym("while"),
                    [
                        sym("and"),
                        [sym(">"), sym("cur_n"), 0],
                        [sym("=="), [sym("loadx"), sym("i32"), sym("work"), [sym("-"), sym("cur_n"), 1], 4, 0], 0]
                    ],
                    [sym("set!"), sym("cur_n"), [sym("-"), sym("cur_n"), 1]]
                ],
                [sym("if"), [sym("<="), sym("cur_n"), 0], [sym("ret"), -1]],
                [
                    sym("while"),
                    [sym(">"), sym("cur_n"), 0],
                    [
                        sym("if"),
                        [sym("<"), sym("wp"), 10],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1]]
                    ],
                    [
                        sym("let"),
                        [[sym("rem"), sym("i64"), 0], [sym("di"), sym("i64"), sym("cur_n")]],
                        [
                            sym("while"),
                            [sym(">"), sym("di"), 0],
                            [sym("set!"), sym("di"), [sym("-"), sym("di"), 1]],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("cur"),
                                        sym("i64"),
                                        [
                                            sym("or"),
                                            [sym("shl"), sym("rem"), 32],
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("work"), sym("di"), 4, 0]]
                                        ]
                                    ],
                                    [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), [sym("shr"), sym("cur"), 9], sym("m1e9")], 9]]
                                ],
                                [sym("set!"), sym("rem"), [sym("-"), sym("cur"), [sym("*"), sym("q"), 1000000000]]],
                                [sym("storex"), sym("i32"), sym("work"), sym("di"), 4, 0, [sym("trunc"), sym("i32"), sym("q")]]
                            ]
                        ],
                        [
                            sym("while"),
                            [
                                sym("and"),
                                [sym(">"), sym("cur_n"), 0],
                                [sym("=="), [sym("loadx"), sym("i32"), sym("work"), [sym("-"), sym("cur_n"), 1], 4, 0], 0]
                            ],
                            [sym("set!"), sym("cur_n"), [sym("-"), sym("cur_n"), 1]]
                        ],
                        [
                            sym("let"),
                            [[sym("k"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [
                                    sym("or"),
                                    [sym("and"), [sym(">"), sym("cur_n"), 0], [sym("<"), sym("k"), 4]],
                                    [sym("u>="), sym("rem"), 10]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), [sym("shr"), sym("rem"), 2], sym("m25")], 2]],
                                        [sym("r"), sym("i64"), [sym("-"), sym("rem"), [sym("*"), sym("q"), 100]]],
                                        [sym("d0"), sym("i64"), [sym("shr"), [sym("*"), sym("r"), 205], 11]]
                                    ],
                                    [sym("set!"), sym("rem"), sym("q")],
                                    [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2]],
                                    [
                                        sym("store"),
                                        sym("i16"),
                                        sym("digits"),
                                        sym("wp"),
                                        [
                                            sym("trunc"),
                                            sym("i16"),
                                            [
                                                sym("or"),
                                                [sym("+"), sym("d0"), 48],
                                                [sym("shl"), [sym("+"), [sym("-"), sym("r"), [sym("*"), sym("d0"), 10]], 48], 8]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym(">"), sym("cur_n"), 0], [sym(">"), sym("rem"), 0]],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1]],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        sym("digits"),
                                        sym("wp"),
                                        [sym("trunc"), sym("i8"), [sym("+"), sym("rem"), 48]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("sign"), 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1]],
                        [sym("store"), sym("i8"), sym("digits"), sym("wp"), [sym("trunc"), sym("i8"), 45]]
                    ]
                ],
                [sym("ret"), sym("wp")]
            ]
        ],
        [
            sym("routine"),
            "rt_cstr_to_num",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("call-void"), "rt_w1n_s2n_ws_fuel", sym("buf"), sym("n")]
            ],
            [
                sym("let"),
                [[sym("fast"), sym("i64"), [sym("call"), "rt_w1n_parse_fixnum_fast", sym("buf"), sym("n")]]],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("fast"), 7], 0],
                    [sym("ret"), [sym("i64->val"), sym("fast")]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("n"), 67108864],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("i"), sym("i64"), [sym("shr"), sym("fast"), 2]],
                        [sym("neg"), sym("i64"), [sym("and"), [sym("shr"), sym("fast"), 1], 1]],
                        [sym("sublen"), sym("i64"), [sym("-"), sym("n"), sym("i")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                            [
                                sym("u>"),
                                [
                                    sym("-"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]],
                                    48
                                ],
                                9
                            ]
                        ],
                        [sym("ret"), [sym("i64->val"), 0]]
                    ],
                    [
                        sym("let"),
                        [[sym("tmp"), sym("val"), [sym("call"), "rt_str_alloc", sym("sublen")]]],
                        [
                            sym("call-void"),
                            "rt_w1n_copy8",
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("tmp")], 2], 16],
                            [sym("+"), sym("buf"), sym("i")],
                            sym("sublen")
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym("tailcall"), "rt_w1n_s2n_sb", sym("tmp"), 0, sym("sublen"), sym("neg")]
                        ],
                        [sym("tailcall"), "rt_w1n_s2n_big", sym("tmp"), 0, sym("sublen"), sym("neg")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_to_number",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("os0"), sym("i64"), [sym("-"), sym("ws"), 2]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1n_s2n_ws_fuel", [sym("+"), sym("os0"), 16], sym("slen")]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("fast"),
                                sym("i64"),
                                [sym("call"), "rt_w1n_parse_fixnum_fast", [sym("+"), sym("os0"), 16], sym("slen")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("fast"), 7], 0],
                            [sym("ret"), [sym("i64->val"), sym("fast")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("i"), sym("i64"), [sym("shr"), sym("fast"), 2]],
                                [sym("neg"), sym("i64"), [sym("and"), [sym("shr"), sym("fast"), 1], 1]]
                            ],
                            [
                                sym("if"),
                                [sym(">"), [sym("-"), sym("slen"), sym("i")], 67108864],
                                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("tailcall"), "rt_w1n_s2n_sb", sym("s"), sym("i"), sym("slen"), sym("neg")]
                            ],
                            [sym("tailcall"), "rt_w1n_s2n_big", sym("s"), sym("i"), sym("slen"), sym("neg")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_s2n_sb",
            [
                [sym("s"), sym("val")],
                [sym("i_in"), sym("i64")],
                [sym("slen"), sym("i64")],
                [sym("neg"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), sym("i_in")], [sym("acc"), sym("val"), [sym("i64->val"), 0]]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("slen")],
                    [sym("call-void"), "rt_w1n_sb_charge", 2],
                    [
                        sym("let*"),
                        [
                            [
                                sym("sp"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                            ],
                            [sym("start"), sym("i64"), sym("i")],
                            [
                                sym("end"),
                                sym("i64"),
                                [
                                    sym("select"),
                                    [sym("<"), [sym("-"), sym("slen"), sym("i")], 18],
                                    sym("slen"),
                                    [sym("+"), sym("i"), 18]
                                ]
                            ],
                            [sym("chunk"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("end")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("d"),
                                        sym("i64"),
                                        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                    ]
                                ],
                                [sym("if"), [sym("u>"), sym("d"), 9], [sym("break")]],
                                [sym("set!"), sym("chunk"), [sym("+"), [sym("*"), sym("chunk"), 10], sym("d")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("i"), sym("start")], [sym("break")]],
                        [
                            sym("if"),
                            [sym("=="), [sym("val->i64"), sym("acc")], 0],
                            [sym("set!"), sym("acc"), [sym("i64->val"), [sym("shl"), sym("chunk"), 3]]],
                            [
                                sym("let"),
                                [
                                    [sym("k"), sym("i64"), [sym("-"), sym("i"), sym("start")]],
                                    [sym("power"), sym("i64"), 1],
                                    [True, sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), True, sym("k")],
                                    [sym("set!"), sym("power"), [sym("*"), sym("power"), 10]],
                                    [sym("set!"), True, [sym("+"), True, 1]]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("scaled"),
                                            sym("val"),
                                            [sym("call"), "rt_mul2", sym("acc"), [sym("i64->val"), [sym("shl"), sym("power"), 3]]]
                                        ]
                                    ],
                                    [
                                        sym("set!"),
                                        sym("acc"),
                                        [
                                            sym("if"),
                                            [sym("!="), sym("chunk"), 0],
                                            [sym("call"), "rt_add2", sym("scaled"), [sym("i64->val"), [sym("shl"), sym("chunk"), 3]]],
                                            sym("scaled")
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("i"), sym("end")], [sym("break")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("neg"), 0], [sym("!="), [sym("val->i64"), sym("acc")], 0]],
                    [sym("tailcall"), "rt_neg", sym("acc")],
                    [sym("ret"), sym("acc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_s2n_big",
            [
                [sym("s"), sym("val")],
                [sym("i0_in"), sym("i64")],
                [sym("slen"), sym("i64")],
                [sym("neg"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("sp0"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                    ],
                    [sym("i0"), sym("i64"), sym("i0_in")],
                    [sym("e"), sym("i64"), sym("i0_in")]
                ],
                [
                    sym("while"),
                    [
                        sym("and"),
                        [sym("<"), sym("e"), sym("slen")],
                        [
                            sym("u<="),
                            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("e")]], 48],
                            9
                        ]
                    ],
                    [sym("set!"), sym("e"), [sym("+"), sym("e"), 1]]
                ],
                [
                    sym("while"),
                    [
                        sym("and"),
                        [sym("<"), sym("i0"), sym("e")],
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("i0")]], 48]
                    ],
                    [sym("set!"), sym("i0"), [sym("+"), sym("i0"), 1]]
                ],
                [sym("if"), [sym(">="), sym("i0"), sym("e")], [sym("ret"), [sym("i64->val"), 0]]],
                [
                    sym("let"),
                    [[sym("d"), sym("i64"), [sym("-"), sym("e"), sym("i0")]]],
                    [
                        sym("if"),
                        [sym("u<="), sym("d"), 20],
                        [
                            sym("let"),
                            [
                                [
                                    sym("lim"),
                                    sym("i64"),
                                    [sym("select"), [sym("=="), sym("d"), 20], [sym("-"), sym("e"), 1], sym("e")]
                                ],
                                [sym("p"), sym("i64"), sym("i0")],
                                [sym("u"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("p"), sym("lim")],
                                [
                                    sym("set!"),
                                    sym("u"),
                                    [
                                        sym("+"),
                                        [sym("*"), sym("u"), 10],
                                        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48]
                                    ]
                                ],
                                [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("u<="), sym("d"), 18],
                                [
                                    sym("ret"),
                                    [
                                        sym("i64->val"),
                                        [sym("shl"), [sym("select"), [sym("!="), sym("neg"), 0], [sym("-"), 0, sym("u")], sym("u")], 3]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("sign"), sym("i64"), [sym("select"), [sym("!="), sym("neg"), 0], -1, 1]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("d"), 19],
                                    [sym("tailcall"), "rt_w1n_signed_u64", sym("u"), sym("sign")]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("d19"),
                                            sym("i64"),
                                            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("u<"), sym("u"), 1844674407370955161],
                                            [sym("and"), [sym("=="), sym("u"), 1844674407370955161], [sym("u<="), sym("d19"), 5]]
                                        ],
                                        [
                                            sym("tailcall"),
                                            "rt_w1n_signed_u64",
                                            [sym("+"), [sym("*"), sym("u"), 10], sym("d19")],
                                            sym("sign")
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("u>="), sym("d"), 4000], [sym("!="), [sym("tc-load"), sym("sandbox")], 2]],
                        [sym("tailcall"), "rt_w1n_s2n_dc", sym("s"), sym("i0"), sym("e"), sym("neg")]
                    ],
                    [sym("tailcall"), "rt_w1n_s2n_big_loop", sym("s"), sym("i0"), sym("e"), sym("neg")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_s2n_big_loop",
            [[sym("s"), sym("val")], [sym("i0"), sym("i64")], [sym("e"), sym("i64")], [sym("neg"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [
                        sym("np"),
                        sym("i64"),
                        [sym("+"), [sym("shr"), [sym("*"), [sym("-"), sym("e"), sym("i0")], 1701], 15], 3]
                    ],
                    [
                        sym("out"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_alloc_big",
                            [sym("shl"), sym("np"), 1],
                            [sym("select"), [sym("!="), sym("neg"), 0], -1, 1]
                        ]
                    ],
                    [
                        sym("_w"),
                        sym("i64"),
                        [
                            sym("call"),
                            "rt_w1n_s2n_chunk",
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16],
                            sym("i0"),
                            sym("e"),
                            [sym("+"), [sym("val->i64"), sym("out")], 18]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_big_norm", sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_int",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("tg"), 6]],
                    [sym("ret"), sym("x")]
                ],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_b_string_to_number", sym("x")]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("tg"), 5],
                        [
                            sym("=="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                            216
                        ]
                    ],
                    [sym("tailcall"), "rt_b_f64_to_int", sym("x")]
                ],
                [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_int"], sym("w")],
                [sym("ret"), [None]]
            ]
        ]
    ]

# Wave 1 numeric routines rt_w1n_copy8 through rt_w1n_mul_kara_top (part 13 of 15 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_13():
    return [[
        sym("routine"),
        "rt_w1n_copy8",
        [[sym("dst"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                [sym("i"), sym("i64"), 0],
                [sym("n8"), sym("i64"), [sym("and"), sym("n"), -8]]
            ],
            [
                sym("while"),
                [sym("u<"), sym("i"), sym("n8")],
                [sym("store"), sym("i64"), sym("dp"), sym("i"), [sym("load"), sym("i64"), sym("sp"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
            ],
            [
                sym("while"),
                [sym("u<"), sym("i"), sym("n")],
                [sym("store"), sym("i8"), sym("dp"), sym("i"), [sym("load"), sym("i8"), sym("sp"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1n_u32_shl",
        [[sym("dst"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")], [sym("s"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("=="), sym("s"), 0],
            [
                sym("progn"),
                [sym("call-void"), "rt_w1n_copy8", sym("dst"), sym("src"), [sym("shl"), sym("n"), 2]],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("let"),
            [
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                [sym("rs"), sym("i64"), [sym("-"), 32, sym("s")]],
                [sym("i"), sym("i64"), 0],
                [sym("carry"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("u<"), sym("i"), sym("n")],
                [
                    sym("let"),
                    [
                        [
                            sym("w"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("sp"), sym("i"), 4, 0]]
                        ]
                    ],
                    [
                        sym("storex"),
                        sym("i32"),
                        sym("dp"),
                        sym("i"),
                        4,
                        0,
                        [sym("trunc"), sym("i32"), [sym("or"), [sym("shl"), sym("w"), sym("s")], sym("carry")]]
                    ],
                    [sym("set!"), sym("carry"), [sym("shr"), sym("w"), sym("rs")]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ],
            [sym("ret"), sym("carry")]
        ]
    ], [
        sym("routine"),
        "rt_w1n_u64_addsub",
        [
            [sym("dst"), sym("i64")],
            [sym("a"), sym("i64")],
            [sym("na_in"), sym("i64")],
            [sym("b"), sym("i64")],
            [sym("nb"), sym("i64")],
            [sym("op"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("a")]],
                [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("b")]],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                [sym("na"), sym("i64"), sym("na_in")],
                [sym("sm"), sym("i64"), [sym("sar"), sym("op"), 63]],
                [sym("carry"), sym("i64"), [sym("and"), sym("op"), 1]],
                [
                    sym("k"),
                    sym("i64"),
                    [sym("select"), [sym("u<"), sym("nb"), sym("na_in")], sym("nb"), sym("na_in")]
                ],
                [sym("i"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("u<"), sym("i"), sym("k")],
                [
                    sym("let*"),
                    [
                        [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("ap"), sym("i"), 8, 0]],
                        [
                            sym("y"),
                            sym("i64"),
                            [sym("xor"), [sym("loadx"), sym("i64"), sym("bp"), sym("i"), 8, 0], sym("sm")]
                        ],
                        [sym("s1"), sym("i64"), [sym("+"), sym("x"), sym("y")]]
                    ],
                    [sym("storex"), sym("i64"), sym("dp"), sym("i"), 8, 0, [sym("+"), sym("s1"), sym("carry")]],
                    [
                        sym("set!"),
                        sym("carry"),
                        [
                            sym("or"),
                            [sym("select"), [sym("u<"), sym("s1"), sym("x")], 1, 0],
                            [sym("and"), [sym("select"), [sym("=="), sym("s1"), -1], 1, 0], sym("carry")]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ],
            [
                sym("while"),
                [sym("u<"), sym("i"), sym("na")],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("dst"), sym("a")],
                        [sym("=="), sym("carry"), [sym("and"), sym("sm"), 1]]
                    ],
                    [sym("break")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("ap"), sym("i"), 8, 0]],
                        [sym("s1"), sym("i64"), [sym("+"), sym("x"), sym("sm")]]
                    ],
                    [sym("storex"), sym("i64"), sym("dp"), sym("i"), 8, 0, [sym("+"), sym("s1"), sym("carry")]],
                    [
                        sym("set!"),
                        sym("carry"),
                        [
                            sym("or"),
                            [sym("select"), [sym("u<"), sym("s1"), sym("x")], 1, 0],
                            [sym("and"), [sym("select"), [sym("=="), sym("s1"), -1], 1, 0], sym("carry")]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ],
            [
                sym("if"),
                [sym("and"), [sym("=="), sym("sm"), 0], [sym("!="), sym("carry"), 0]],
                [
                    sym("progn"),
                    [sym("storex"), sym("i64"), sym("dp"), sym("na"), 8, 0, sym("carry")],
                    [sym("ret"), [sym("+"), sym("na"), 1]]
                ]
            ],
            [
                sym("while"),
                [
                    sym("and"),
                    [sym(">"), sym("na"), 0],
                    [sym("=="), [sym("loadx"), sym("i64"), sym("dp"), [sym("-"), sym("na"), 1], 8, 0], 0]
                ],
                [sym("set!"), sym("na"), [sym("-"), sym("na"), 1]]
            ],
            [sym("ret"), sym("na")]
        ]
    ], [
        sym("routine"),
        "rt_w1n_u64_cmp",
        [
            [sym("a"), sym("i64")],
            [sym("na_in"), sym("i64")],
            [sym("b"), sym("i64")],
            [sym("nb_in"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("a")]],
                [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("b")]],
                [sym("na"), sym("i64"), sym("na_in")]
            ],
            [sym("if"), [sym("u<"), sym("na"), sym("nb_in")], [sym("ret"), -1]],
            [sym("if"), [sym("u>"), sym("na"), sym("nb_in")], [sym("ret"), 1]],
            [
                sym("while"),
                [sym(">"), sym("na"), 0],
                [sym("set!"), sym("na"), [sym("-"), sym("na"), 1]],
                [
                    sym("let"),
                    [
                        [sym("va"), sym("i64"), [sym("loadx"), sym("i64"), sym("ap"), sym("na"), 8, 0]],
                        [sym("vb"), sym("i64"), [sym("loadx"), sym("i64"), sym("bp"), sym("na"), 8, 0]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("va"), sym("vb")],
                        [sym("ret"), [sym("select"), [sym("u<"), sym("va"), sym("vb")], -1, 1]]
                    ]
                ]
            ],
            [sym("ret"), 0]
        ]
    ], [
        sym("routine"),
        "rt_w1n_u64_shl",
        [[sym("dst"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")], [sym("s"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("=="), sym("s"), 0],
            [
                sym("progn"),
                [sym("call-void"), "rt_w1n_copy8", sym("dst"), sym("src"), [sym("shl"), sym("n"), 3]],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("let"),
            [
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                [sym("rs"), sym("i64"), [sym("-"), 64, sym("s")]],
                [sym("i"), sym("i64"), 0],
                [sym("carry"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("u<"), sym("i"), sym("n")],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("loadx"), sym("i64"), sym("sp"), sym("i"), 8, 0]]],
                    [
                        sym("storex"),
                        sym("i64"),
                        sym("dp"),
                        sym("i"),
                        8,
                        0,
                        [sym("or"), [sym("shl"), sym("w"), sym("s")], sym("carry")]
                    ],
                    [sym("set!"), sym("carry"), [sym("shr"), sym("w"), sym("rs")]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ],
            [
                sym("if"),
                [sym("!="), sym("carry"), 0],
                [
                    sym("progn"),
                    [sym("storex"), sym("i64"), sym("dp"), sym("n"), 8, 0, sym("carry")],
                    [sym("ret"), [sym("+"), sym("n"), 1]]
                ]
            ],
            [sym("ret"), sym("n")]
        ]
    ], [
        sym("routine"),
        "rt_w1n_u64_sb_mul",
        [
            [sym("out"), sym("i64")],
            [sym("a"), sym("i64")],
            [sym("na"), sym("i64")],
            [sym("b"), sym("i64")],
            [sym("nb"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out")]],
                [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("a")]],
                [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("b")]],
                [sym("tot"), sym("i64"), [sym("+"), sym("na"), sym("nb")]],
                [sym("z"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("u<"), sym("z"), sym("tot")],
                [sym("storex"), sym("i64"), sym("op"), sym("z"), 8, 0, 0],
                [sym("set!"), sym("z"), [sym("+"), sym("z"), 1]]
            ],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("u<"), sym("i"), sym("na")],
                    [
                        sym("let"),
                        [
                            [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("ap"), sym("i"), 8, 0]],
                            [sym("row"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out"), [sym("shl"), sym("i"), 3]]]],
                            [sym("j"), sym("i64"), 0],
                            [sym("carry"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("u<"), sym("j"), sym("nb")],
                            [
                                sym("let*"),
                                [
                                    [sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("bp"), sym("j"), 8, 0]],
                                    [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("y")]],
                                    [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("y")]],
                                    [sym("cur"), sym("i64"), [sym("loadx"), sym("i64"), sym("row"), sym("j"), 8, 0]],
                                    [sym("s1"), sym("i64"), [sym("+"), sym("cur"), sym("carry")]],
                                    [sym("s2"), sym("i64"), [sym("+"), sym("s1"), sym("pl")]]
                                ],
                                [sym("storex"), sym("i64"), sym("row"), sym("j"), 8, 0, sym("s2")],
                                [
                                    sym("set!"),
                                    sym("carry"),
                                    [
                                        sym("+"),
                                        sym("ph"),
                                        [
                                            sym("+"),
                                            [sym("select"), [sym("u<"), sym("s1"), sym("cur")], 1, 0],
                                            [sym("select"), [sym("u<"), sym("s2"), sym("s1")], 1, 0]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                            ]
                        ],
                        [sym("storex"), sym("i64"), sym("row"), sym("nb"), 8, 0, sym("carry")],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ]
    ], [sym("routine"), "rt_w1n_kara_raw", [
        [sym("out"), sym("i64")],
        [sym("a_in"), sym("i64")],
        [sym("na_in"), sym("i64")],
        [sym("b_in"), sym("i64")],
        [sym("nb_in"), sym("i64")],
        [sym("scr"), sym("i64")]
    ], sym("->"), None, [sym("attrs"), sym("noguard")], [
        sym("let"),
        [
            [sym("a"), sym("i64"), sym("a_in")],
            [sym("na"), sym("i64"), sym("na_in")],
            [sym("b"), sym("i64"), sym("b_in")],
            [sym("nb"), sym("i64"), sym("nb_in")],
            [sym("tot"), sym("i64"), [sym("+"), sym("na_in"), sym("nb_in")]]
        ],
        [
            sym("while"),
            [
                sym("and"),
                [sym(">"), sym("na"), 0],
                [
                    sym("=="),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("a")], [sym("-"), sym("na"), 1], 8, 0],
                    0
                ]
            ],
            [sym("set!"), sym("na"), [sym("-"), sym("na"), 1]]
        ],
        [
            sym("while"),
            [
                sym("and"),
                [sym(">"), sym("nb"), 0],
                [
                    sym("=="),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("b")], [sym("-"), sym("nb"), 1], 8, 0],
                    0
                ]
            ],
            [sym("set!"), sym("nb"), [sym("-"), sym("nb"), 1]]
        ],
        [
            sym("if"),
            [sym("u>"), sym("na"), sym("nb")],
            [
                sym("let"),
                [[sym("tp"), sym("i64"), sym("a")], [sym("tn"), sym("i64"), sym("na")]],
                [sym("set!"), sym("a"), sym("b")],
                [sym("set!"), sym("na"), sym("nb")],
                [sym("set!"), sym("b"), sym("tp")],
                [sym("set!"), sym("nb"), sym("tn")]
            ]
        ],
        [
            sym("let*"),
            [
                [
                    sym("used"),
                    sym("i64"),
                    [sym("if"), [sym("<="), sym("na"), 0], 0, [sym("+"), sym("na"), sym("nb")]]
                ],
                [
                    sym("unbal"),
                    sym("i64"),
                    [
                        sym("select"),
                        [
                            sym("and"),
                            [sym("u>="), sym("na"), 16],
                            [sym("u>="), sym("nb"), [sym("-"), [sym("shl"), sym("na"), 1], 1]]
                        ],
                        1,
                        0
                    ]
                ],
                [sym("z"), sym("i64"), [sym("select"), [sym("!="), sym("unbal"), 0], 0, sym("used")]]
            ],
            [
                sym("while"),
                [sym("u<"), sym("z"), sym("tot")],
                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("out")], sym("z"), 8, 0, 0],
                [sym("set!"), sym("z"), [sym("+"), sym("z"), 1]]
            ],
            [sym("if"), [sym("<="), sym("used"), 0], [sym("ret")]],
            [
                sym("if"),
                [sym("u<"), sym("na"), 16],
                [sym("tailcall"), "rt_w1n_u64_sb_mul", sym("out"), sym("a"), sym("na"), sym("b"), sym("nb")]
            ],
            [
                sym("if"),
                [sym("!="), sym("unbal"), 0],
                [
                    sym("let"),
                    [[sym("pos"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("u<"), sym("pos"), sym("nb")],
                        [
                            sym("let*"),
                            [
                                [sym("rem"), sym("i64"), [sym("-"), sym("nb"), sym("pos")]],
                                [sym("cl"), sym("i64"), [sym("select"), [sym("u<"), sym("na"), sym("rem")], sym("na"), sym("rem")]],
                                [sym("pn"), sym("i64"), [sym("+"), sym("na"), sym("cl")]]
                            ],
                            [
                                sym("call-void"),
                                "rt_w1n_kara_raw",
                                sym("scr"),
                                sym("a"),
                                sym("na"),
                                [sym("+"), sym("b"), [sym("shl"), sym("pos"), 3]],
                                sym("cl"),
                                [sym("+"), sym("scr"), [sym("shl"), sym("pn"), 3]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("_u"),
                                        sym("i64"),
                                        [
                                            sym("call"),
                                            "rt_w1n_u64_addsub",
                                            [sym("+"), sym("out"), [sym("shl"), sym("pos"), 3]],
                                            [sym("+"), sym("out"), [sym("shl"), sym("pos"), 3]],
                                            sym("pn"),
                                            sym("scr"),
                                            sym("pn"),
                                            0
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), sym("na")]]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("m"), sym("i64"), [sym("shr"), [sym("+"), sym("nb"), 1], 1]],
                    [sym("mb"), sym("i64"), [sym("shl"), sym("m"), 3]],
                    [sym("sb"), sym("i64"), [sym("+"), sym("scr"), [sym("+"), sym("mb"), 8]]],
                    [sym("p1"), sym("i64"), [sym("+"), sym("sb"), [sym("+"), sym("mb"), 8]]]
                ],
                [
                    sym("call-void"),
                    "rt_w1n_kara_raw",
                    sym("out"),
                    sym("a"),
                    sym("m"),
                    sym("b"),
                    sym("m"),
                    sym("scr")
                ],
                [
                    sym("call-void"),
                    "rt_w1n_kara_raw",
                    [sym("+"), sym("out"), [sym("shl"), sym("mb"), 1]],
                    [sym("+"), sym("a"), sym("mb")],
                    [sym("-"), sym("na"), sym("m")],
                    [sym("+"), sym("b"), sym("mb")],
                    [sym("-"), sym("nb"), sym("m")],
                    sym("scr")
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("san"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_w1n_u64_addsub",
                                sym("scr"),
                                sym("a"),
                                sym("m"),
                                [sym("+"), sym("a"), sym("mb")],
                                [sym("-"), sym("na"), sym("m")],
                                0
                            ]
                        ],
                        [
                            sym("sbn"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_w1n_u64_addsub",
                                sym("sb"),
                                sym("b"),
                                sym("m"),
                                [sym("+"), sym("b"), sym("mb")],
                                [sym("-"), sym("nb"), sym("m")],
                                0
                            ]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1n_kara_raw",
                        sym("p1"),
                        sym("scr"),
                        sym("san"),
                        sym("sb"),
                        sym("sbn"),
                        [sym("+"), sym("p1"), [sym("shl"), [sym("+"), sym("m"), 1], 4]]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("p1a"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_w1n_u64_addsub",
                                    sym("p1"),
                                    sym("p1"),
                                    [sym("+"), sym("san"), sym("sbn")],
                                    sym("out"),
                                    [sym("shl"), sym("m"), 1],
                                    -1
                                ]
                            ],
                            [
                                sym("p1b"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_w1n_u64_addsub",
                                    sym("p1"),
                                    sym("p1"),
                                    sym("p1a"),
                                    [sym("+"), sym("out"), [sym("shl"), sym("mb"), 1]],
                                    [sym("-"), sym("used"), [sym("shl"), sym("m"), 1]],
                                    -1
                                ]
                            ],
                            [
                                sym("_u"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_w1n_u64_addsub",
                                    [sym("+"), sym("out"), sym("mb")],
                                    [sym("+"), sym("out"), sym("mb")],
                                    [sym("-"), sym("used"), sym("m")],
                                    sym("p1"),
                                    sym("p1b"),
                                    0
                                ]
                            ]
                        ],
                        [sym("ret")]
                    ]
                ]
            ]
        ]
    ]], [
        sym("routine"),
        "rt_w1n_mul_kara_top",
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
            sym("let*"),
            [
                [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6]]],
                [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6]]],
                [sym("wa"), sym("i64"), [sym("shr"), [sym("+"), [sym("load"), sym("i64"), sym("oa"), 16], 1], 1]],
                [sym("wb"), sym("i64"), [sym("shr"), [sym("+"), [sym("load"), sym("i64"), sym("ob"), 16], 1], 1]],
                [sym("mn"), sym("i64"), [sym("select"), [sym("u<"), sym("wa"), sym("wb")], sym("wa"), sym("wb")]],
                [sym("mx"), sym("i64"), [sym("-"), [sym("+"), sym("wa"), sym("wb")], sym("mn")]],
                [
                    sym("scr_w"),
                    sym("i64"),
                    [
                        sym("if"),
                        [sym("u>="), sym("mx"), [sym("-"), [sym("shl"), sym("mn"), 1], 1]],
                        [sym("+"), [sym("*"), sym("mn"), 7], 256],
                        [sym("+"), [sym("*"), sym("mx"), 5], 256]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("u>"), sym("scr_w"), 67108860],
                [sym("tailcall"), "rt_w1n_mul_big64", sym("a"), sym("b")]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("out"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_w1n_alloc_big_raw",
                            [sym("shl"), [sym("+"), sym("wa"), sym("wb")], 1],
                            [sym("*"), [sym("load"), sym("i64"), sym("oa"), 8], [sym("load"), sym("i64"), sym("ob"), 8]]
                        ]
                    ],
                    [sym("scr_v"), sym("val"), [sym("call"), "rt_w1n_alloc_big_raw", [sym("shl"), sym("scr_w"), 1], 1]]
                ],
                [
                    sym("call-void"),
                    "rt_w1n_kara_raw",
                    [sym("+"), [sym("val->i64"), sym("out")], 18],
                    [sym("+"), [sym("val->i64"), sym("a")], 18],
                    sym("wa"),
                    [sym("+"), [sym("val->i64"), sym("b")], 18],
                    sym("wb"),
                    [sym("+"), [sym("val->i64"), sym("scr_v")], 18]
                ],
                [sym("tailcall"), "rt_big_norm", sym("out")]
            ]
        ]
    ]]

# Wave 1 numeric routines rt_w1n_s2n_chunk through rt_w1n_fmt_big_dc (part 14 of 15 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_14():
    return [
        [
            sym("routine"),
            "rt_w1n_s2n_chunk",
            [
                [sym("sp_i"), sym("i64")],
                [sym("i0"), sym("i64")],
                [sym("e"), sym("i64")],
                [sym("dst_i"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sp_i")]],
                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("dst_i")]],
                    [sym("d"), sym("i64"), [sym("-"), sym("e"), sym("i0")]],
                    [sym("cur_p"), sym("i64"), 0],
                    [sym("i"), sym("i64"), sym("i0")],
                    [sym("r"), sym("i64"), [sym("urem"), sym("d"), 18]],
                    [sym("k"), sym("i64"), [sym("select"), [sym("=="), sym("r"), 0], 18, sym("r")]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("e")],
                    [
                        sym("let"),
                        [[sym("cend"), sym("i64"), [sym("+"), sym("i"), sym("k")]], [sym("chunk"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("cend")],
                            [
                                sym("set!"),
                                sym("chunk"),
                                [
                                    sym("+"),
                                    [sym("*"), sym("chunk"), 10],
                                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [
                            sym("let"),
                            [[sym("j"), sym("i64"), 0], [sym("carry"), sym("i64"), sym("chunk")]],
                            [
                                sym("while"),
                                [sym("u<"), sym("j"), sym("cur_p")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("lp"), sym("j"), 8, 0]],
                                        [sym("pl"), sym("i64"), [sym("*"), sym("x"), 1000000000000000000]],
                                        [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), 1000000000000000000]],
                                        [True, sym("i64"), [sym("+"), sym("pl"), sym("carry")]]
                                    ],
                                    [sym("storex"), sym("i64"), sym("lp"), sym("j"), 8, 0, True],
                                    [
                                        sym("set!"),
                                        sym("carry"),
                                        [sym("+"), sym("ph"), [sym("select"), [sym("u<"), True, sym("pl")], 1, 0]]
                                    ],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("carry"), 0],
                                [
                                    sym("progn"),
                                    [sym("storex"), sym("i64"), sym("lp"), sym("cur_p"), 8, 0, sym("carry")],
                                    [sym("set!"), sym("cur_p"), [sym("+"), sym("cur_p"), 1]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("k"), 18]
                    ]
                ],
                [sym("ret"), sym("cur_p")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_pow10_tbl",
            [
                [sym("meta"), sym("i64")],
                [sym("p_in"), sym("i64")],
                [sym("scr_hi"), sym("i64")],
                [sym("lim"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("pcur"), sym("i64"), sym("p_in")],
                    [sym("plen"), sym("i64"), 1],
                    [sym("span"), sym("i64"), 18],
                    [sym("top"), sym("i64"), -1]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pcur")], 0, 1000000000000000000],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym(">="), sym("span"), 1152],
                        [
                            sym("let"),
                            [
                                [
                                    sym("mp"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), sym("meta"), [sym("shl"), [sym("+"), sym("top"), 1], 5]]]
                                ]
                            ],
                            [sym("set!"), sym("top"), [sym("+"), sym("top"), 1]],
                            [sym("store"), sym("i64"), sym("mp"), 0, sym("pcur")],
                            [sym("store"), sym("i64"), sym("mp"), 8, sym("plen")],
                            [sym("store"), sym("i64"), sym("mp"), 24, sym("span")],
                            [
                                sym("if"),
                                [sym(">"), sym("lim"), 0],
                                [sym("if"), [sym("u>="), [sym("shl"), sym("span"), 1], sym("lim")], [sym("break")]],
                                [
                                    sym("if"),
                                    [sym(">"), [sym("-"), [sym("shl"), sym("plen"), 1], 1], [sym("-"), 0, sym("lim")]],
                                    [sym("break")]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("cp"), sym("i64"), [sym("+"), sym("pcur"), [sym("shl"), sym("plen"), 3]]],
                            [sym("sqn"), sym("i64"), [sym("shl"), sym("plen"), 1]]
                        ],
                        [
                            sym("call-void"),
                            "rt_w1n_kara_raw",
                            sym("cp"),
                            sym("pcur"),
                            sym("plen"),
                            sym("pcur"),
                            sym("plen"),
                            sym("scr_hi")
                        ],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("cp")], [sym("-"), sym("sqn"), 1], 8, 0],
                                0
                            ],
                            [sym("set!"), sym("sqn"), [sym("-"), sym("sqn"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("<"), sym("lim"), 0], [sym(">"), sym("sqn"), [sym("-"), 0, sym("lim")]]],
                            [sym("break")]
                        ],
                        [sym("set!"), sym("pcur"), sym("cp")],
                        [sym("set!"), sym("plen"), sym("sqn")],
                        [sym("set!"), sym("span"), [sym("shl"), sym("span"), 1]]
                    ]
                ],
                [sym("ret"), sym("top")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_s2n_rec",
            [
                [sym("lo"), sym("i64")],
                [sym("hi"), sym("i64")],
                [sym("lvl"), sym("i64")],
                [sym("ctx"), sym("i64")],
                [sym("out"), sym("i64")],
                [sym("scr"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("<="), [sym("-"), sym("hi"), sym("lo")], 1152],
                [
                    sym("tailcall"),
                    "rt_w1n_s2n_chunk",
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0],
                    sym("lo"),
                    sym("hi"),
                    sym("out")
                ]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("mp"),
                        sym("ptr"),
                        [
                            sym("i64->ptr"),
                            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8], [sym("shl"), sym("lvl"), 5]]
                        ]
                    ],
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 0]],
                    [sym("pl"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 8]],
                    [sym("span"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 24]]
                ],
                [
                    sym("if"),
                    [sym("<="), [sym("-"), sym("hi"), sym("lo")], sym("span")],
                    [
                        sym("tailcall"),
                        "rt_w1n_s2n_rec",
                        sym("lo"),
                        sym("hi"),
                        [sym("-"), sym("lvl"), 1],
                        sym("ctx"),
                        sym("out"),
                        sym("scr")
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("mid"), sym("i64"), [sym("-"), sym("hi"), sym("span")]],
                        [sym("sb"), sym("i64"), [sym("shl"), [sym("+"), sym("pl"), 4], 3]],
                        [sym("lb"), sym("i64"), [sym("+"), sym("scr"), sym("sb")]],
                        [sym("ns"), sym("i64"), [sym("+"), sym("lb"), sym("sb")]],
                        [
                            sym("hn"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_w1n_s2n_rec",
                                sym("lo"),
                                sym("mid"),
                                [sym("-"), sym("lvl"), 1],
                                sym("ctx"),
                                sym("scr"),
                                sym("ns")
                            ]
                        ],
                        [
                            sym("ln"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_w1n_s2n_rec",
                                sym("mid"),
                                sym("hi"),
                                [sym("-"), sym("lvl"), 1],
                                sym("ctx"),
                                sym("lb"),
                                sym("ns")
                            ]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1n_kara_raw",
                        sym("out"),
                        sym("scr"),
                        sym("hn"),
                        sym("p"),
                        sym("pl"),
                        sym("ns")
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1n_u64_addsub",
                        sym("out"),
                        sym("out"),
                        [sym("+"), sym("hn"), sym("pl")],
                        sym("lb"),
                        sym("ln"),
                        0
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_s2n_dc",
            [[sym("s"), sym("val")], [sym("i0"), sym("i64")], [sym("e"), sym("i64")], [sym("neg"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("d"), sym("i64"), [sym("-"), sym("e"), sym("i0")]],
                    [sym("nw"), sym("i64"), [sym("+"), [sym("shr"), [sym("*"), sym("d"), 1701], 15], 4]]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("nw"), 4473700],
                    [sym("tailcall"), "rt_w1n_s2n_big_loop", sym("s"), sym("i0"), sym("e"), sym("neg")]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("out"),
                            sym("val"),
                            [
                                sym("call"),
                                "rt_w1n_alloc_big_raw",
                                [sym("shl"), sym("nw"), 1],
                                [sym("select"), [sym("!="), sym("neg"), 0], -1, 1]
                            ]
                        ],
                        [
                            sym("ws"),
                            sym("val"),
                            [
                                sym("call"),
                                "rt_w1n_alloc_big_raw",
                                [sym("shl"), [sym("+"), [sym("*"), sym("nw"), 15], 2048], 1],
                                1
                            ]
                        ],
                        [sym("meta"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 768]]],
                        [sym("ctx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                        [sym("ws_p"), sym("i64"), [sym("+"), [sym("val->i64"), sym("ws")], 18]],
                        [
                            sym("scr_hi"),
                            sym("i64"),
                            [sym("+"), sym("ws_p"), [sym("shl"), [sym("+"), [sym("shl"), sym("nw"), 1], 128], 3]]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("ctx")],
                        0,
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8, sym("meta")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("top"),
                                sym("i64"),
                                [sym("call"), "rt_w1n_pow10_tbl", sym("meta"), sym("ws_p"), sym("scr_hi"), sym("d")]
                            ],
                            [
                                sym("w"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_w1n_s2n_rec",
                                    sym("i0"),
                                    sym("e"),
                                    sym("top"),
                                    sym("ctx"),
                                    [sym("+"), [sym("val->i64"), sym("out")], 18],
                                    sym("scr_hi")
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<="), sym("w"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                        [
                            sym("let"),
                            [
                                [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18]]],
                                [sym("z"), sym("i64"), sym("w")]
                            ],
                            [
                                sym("while"),
                                [sym("u<"), sym("z"), sym("nw")],
                                [sym("storex"), sym("i64"), sym("op"), sym("z"), 8, 0, 0],
                                [sym("set!"), sym("z"), [sym("+"), sym("z"), 1]]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6]],
                            16,
                            [sym("shl"), sym("w"), 1]
                        ],
                        [sym("tailcall"), "rt_big_norm", sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1n_u64_inv_norm",
            [
                [sym("out"), sym("i64")],
                [sym("dn_end"), sym("i64")],
                [sym("k"), sym("i64")],
                [sym("scr"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("k"), 1],
                [
                    sym("let*"),
                    [
                        [
                            sym("d0"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("dn_end"), 8]], 0]
                        ],
                        [sym("rem"), sym("i64"), [sym("xor"), sym("d0"), -1]],
                        [sym("q"), sym("i64"), 0],
                        [sym("st"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("st"), 64],
                        [
                            sym("let"),
                            [[sym("hi"), sym("i64"), [sym("shr"), sym("rem"), 63]]],
                            [sym("set!"), sym("rem"), [sym("or"), [sym("shl"), sym("rem"), 1], 1]],
                            [sym("set!"), sym("q"), [sym("shl"), sym("q"), 1]],
                            [
                                sym("if"),
                                [sym("or"), [sym("!="), sym("hi"), 0], [sym("u>="), sym("rem"), sym("d0")]],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("d0")]],
                                    [sym("set!"), sym("q"), [sym("or"), sym("q"), 1]]
                                ]
                            ],
                            [sym("set!"), sym("st"), [sym("+"), sym("st"), 1]]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 0, sym("q")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 8, 1],
                    [sym("ret")]
                ]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("h"),
                        sym("i64"),
                        [sym("select"), [sym("=="), sym("k"), 2], 1, [sym("+"), [sym("shr"), sym("k"), 1], 1]]
                    ],
                    [sym("p"), sym("i64"), [sym("+"), sym("scr"), [sym("shl"), [sym("+"), sym("h"), 1], 3]]],
                    [
                        sym("pr"),
                        sym("i64"),
                        [sym("+"), sym("p"), [sym("shl"), [sym("+"), [sym("+"), sym("k"), sym("h")], 1], 3]]
                    ],
                    [
                        sym("nscr"),
                        sym("i64"),
                        [sym("+"), sym("pr"), [sym("shl"), [sym("+"), [sym("+"), sym("k"), sym("h")], 2], 3]]
                    ]
                ],
                [sym("call-void"), "rt_w1n_u64_inv_norm", sym("scr"), sym("dn_end"), sym("h"), sym("nscr")],
                [
                    sym("call-void"),
                    "rt_w1n_kara_raw",
                    sym("p"),
                    [sym("-"), sym("dn_end"), [sym("shl"), sym("k"), 3]],
                    sym("k"),
                    sym("scr"),
                    [sym("+"), sym("h"), 1],
                    sym("nscr")
                ],
                [
                    sym("let"),
                    [
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                        [sym("kh"), sym("i64"), [sym("+"), sym("k"), sym("h")]],
                        [sym("i"), sym("i64"), 0],
                        [sym("borrow"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("i"), sym("kh")],
                        [
                            sym("let"),
                            [[sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("pp"), sym("i"), 8, 0]]],
                            [
                                sym("storex"),
                                sym("i64"),
                                sym("pp"),
                                sym("i"),
                                8,
                                0,
                                [sym("-"), [sym("-"), 0, sym("y")], sym("borrow")]
                            ],
                            [
                                sym("set!"),
                                sym("borrow"),
                                [sym("select"), [sym("!="), [sym("or"), sym("y"), sym("borrow")], 0], 1, 0]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [
                        sym("storex"),
                        sym("i64"),
                        sym("pp"),
                        sym("kh"),
                        8,
                        0,
                        [sym("-"), [sym("-"), 2, [sym("loadx"), sym("i64"), sym("pp"), sym("kh"), 8, 0]], sym("borrow")]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_w1n_kara_raw",
                    sym("pr"),
                    sym("scr"),
                    [sym("+"), sym("h"), 1],
                    [sym("+"), sym("p"), [sym("shl"), sym("h"), 3]],
                    [sym("+"), sym("k"), 1],
                    sym("nscr")
                ],
                [
                    sym("call-void"),
                    "rt_w1n_copy8",
                    sym("out"),
                    [sym("+"), sym("pr"), [sym("shl"), sym("h"), 3]],
                    [sym("shl"), [sym("+"), sym("k"), 1], 3]
                ]
            ]
        ]
    ]

# Wave 1 numeric routines rt_w1n_emit_z through rt_w1n_fmt_big_dc (part 15 of 15 of xa-air-rt-w1n-big-routines).
# local
def xa_air_rt_w1n_big_part_15():
    return [[
        sym("routine"),
        "rt_w1n_emit_z",
        [[sym("ctx"), sym("i64")], [sym("cnt"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("ctx")]],
                [sym("wp"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 16]],
                [
                    sym("dp"),
                    sym("ptr"),
                    [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), sym("cp"), 8], sym("wp")]]
                ],
                [sym("i"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("u<"), sym("i"), sym("cnt")],
                [sym("store"), sym("i8"), sym("dp"), sym("i"), [sym("trunc"), sym("i8"), 48]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ],
            [sym("store"), sym("i64"), sym("cp"), 16, [sym("+"), sym("wp"), sym("cnt")]]
        ]
    ], [
        sym("routine"),
        "rt_w1n_fmt_dc_rec",
        [
            [sym("x"), sym("i64")],
            [sym("nx"), sym("i64")],
            [sym("lvl"), sym("i64")],
            [sym("pad"), sym("i64")],
            [sym("ctx"), sym("i64")],
            [sym("scr"), sym("i64")]
        ],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("<="), sym("nx"), 0],
            [
                sym("tailcall"),
                "rt_w1n_emit_z",
                sym("ctx"),
                [
                    sym("if"),
                    [sym("=="), sym("pad"), 0],
                    0,
                    [
                        sym("if"),
                        [sym("<"), sym("lvl"), 0],
                        1152,
                        [
                            sym("shl"),
                            [
                                sym("load"),
                                sym("i64"),
                                [
                                    sym("i64->ptr"),
                                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0], [sym("shl"), sym("lvl"), 5]]
                                ],
                                24
                            ],
                            1
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("<"), sym("lvl"), 0],
            [
                sym("progn"),
                [sym("call-void"), "rt_w1n_copy8", sym("scr"), sym("x"), [sym("shl"), sym("nx"), 3]],
                [
                    sym("let*"),
                    [
                        [
                            sym("start"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_w1n_fmt_big_digits",
                                [sym("shl"), sym("nx"), 1],
                                1,
                                [sym("i64->ptr"), sym("scr")],
                                [sym("i64->ptr"), [sym("+"), sym("scr"), 512]],
                                1184
                            ]
                        ],
                        [
                            sym("dlen"),
                            sym("i64"),
                            [sym("select"), [sym("<"), sym("start"), 0], 0, [sym("-"), 1184, sym("start")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("pad"), 0], [sym("<"), sym("dlen"), 1152]],
                        [sym("call-void"), "rt_w1n_emit_z", sym("ctx"), [sym("-"), 1152, sym("dlen")]]
                    ],
                    [
                        sym("let"),
                        [[sym("wp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 16]]],
                        [
                            sym("call-void"),
                            "rt_w1n_copy8",
                            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8], sym("wp")],
                            [sym("+"), [sym("+"), sym("scr"), 512], sym("start")],
                            sym("dlen")
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 16, [sym("+"), sym("wp"), sym("dlen")]],
                        [sym("ret")]
                    ]
                ]
            ]
        ],
        [
            sym("let*"),
            [
                [
                    sym("mp_i"),
                    sym("i64"),
                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0], [sym("shl"), sym("lvl"), 5]]
                ],
                [sym("d"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 0]],
                [sym("k"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 8]]
            ],
            [
                sym("if"),
                [sym("<"), [sym("call"), "rt_w1n_u64_cmp", sym("x"), sym("nx"), sym("d"), sym("k")], 0],
                [
                    sym("progn"),
                    [
                        sym("if"),
                        [sym("!="), sym("pad"), 0],
                        [
                            sym("call-void"),
                            "rt_w1n_emit_z",
                            sym("ctx"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 24]
                        ]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1n_fmt_dc_rec",
                        sym("x"),
                        sym("nx"),
                        [sym("-"), sym("lvl"), 1],
                        sym("pad"),
                        sym("ctx"),
                        sym("scr")
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("r_buf"), sym("i64"), [sym("+"), sym("scr"), [sym("shl"), [sym("+"), sym("k"), 2], 3]]],
                    [sym("tmp"), sym("i64"), [sym("+"), sym("r_buf"), [sym("shl"), [sym("+"), sym("k"), 2], 3]]],
                    [
                        sym("kscr"),
                        sym("i64"),
                        [sym("+"), sym("tmp"), [sym("shl"), [sym("+"), [sym("shl"), sym("k"), 1], 4], 3]]
                    ],
                    [
                        sym("xnn"),
                        sym("i64"),
                        [
                            sym("call"),
                            "rt_w1n_u64_shl",
                            sym("tmp"),
                            sym("x"),
                            sym("nx"),
                            [sym("clz"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("d")], [sym("-"), sym("k"), 1], 8, 0]]
                        ]
                    ],
                    [sym("qn"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("xnn"), sym("k")],
                    [
                        sym("let"),
                        [[sym("xhin"), sym("i64"), [sym("-"), sym("xnn"), sym("k")]]],
                        [
                            sym("call-void"),
                            "rt_w1n_kara_raw",
                            sym("kscr"),
                            [sym("+"), sym("tmp"), [sym("shl"), sym("k"), 3]],
                            sym("xhin"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 16],
                            [sym("+"), sym("k"), 1],
                            [sym("+"), sym("kscr"), [sym("shl"), [sym("+"), sym("xhin"), [sym("+"), sym("k"), 1]], 3]]
                        ],
                        [sym("set!"), sym("qn"), [sym("+"), sym("xhin"), 1]],
                        [
                            sym("call-void"),
                            "rt_w1n_copy8",
                            sym("scr"),
                            [sym("+"), sym("kscr"), [sym("shl"), sym("k"), 3]],
                            [sym("shl"), sym("qn"), 3]
                        ],
                        [
                            sym("while"),
                            [
                                sym("and"),
                                [sym(">"), sym("qn"), 0],
                                [
                                    sym("=="),
                                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("scr")], [sym("-"), sym("qn"), 1], 8, 0],
                                    0
                                ]
                            ],
                            [sym("set!"), sym("qn"), [sym("-"), sym("qn"), 1]]
                        ]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_w1n_kara_raw",
                    sym("tmp"),
                    sym("scr"),
                    sym("qn"),
                    sym("d"),
                    sym("k"),
                    sym("kscr")
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("rn"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_w1n_u64_addsub",
                                sym("r_buf"),
                                sym("x"),
                                sym("nx"),
                                sym("tmp"),
                                [sym("+"), sym("qn"), sym("k")],
                                -1
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym(">="), [sym("call"), "rt_w1n_u64_cmp", sym("r_buf"), sym("rn"), sym("d"), sym("k")], 0],
                        [
                            sym("set!"),
                            sym("rn"),
                            [sym("call"), "rt_w1n_u64_addsub", sym("r_buf"), sym("r_buf"), sym("rn"), sym("d"), sym("k"), -1]
                        ],
                        [
                            sym("set!"),
                            sym("qn"),
                            [sym("call"), "rt_w1n_u64_addsub", sym("scr"), sym("scr"), sym("qn"), sym("scr"), 0, 1]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1n_fmt_dc_rec",
                        sym("scr"),
                        sym("qn"),
                        [sym("-"), sym("lvl"), 1],
                        sym("pad"),
                        sym("ctx"),
                        sym("tmp")
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1n_fmt_dc_rec",
                        sym("r_buf"),
                        sym("rn"),
                        [sym("-"), sym("lvl"), 1],
                        1,
                        sym("ctx"),
                        sym("tmp")
                    ]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1n_fmt_big_dc",
        [[sym("n"), sym("val")], [sym("nl"), sym("i64")], [sym("sign"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [[sym("nw"), sym("i64"), [sym("shr"), [sym("+"), sym("nl"), 1], 1]]],
            [
                sym("if"),
                [sym("u>"), sym("nw"), 3195500],
                [sym("tailcall"), "rt_w1n_fmt_big_quad", sym("n"), sym("nl"), sym("sign")]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("ws"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_w1n_alloc_big_raw",
                            [sym("shl"), [sym("+"), [sym("*"), sym("nw"), 21], 2048], 1],
                            1
                        ]
                    ],
                    [sym("meta"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 768]]],
                    [sym("ctx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24]]],
                    [sym("xp"), sym("i64"), [sym("+"), [sym("val->i64"), sym("n")], 18]],
                    [sym("ws_p"), sym("i64"), [sym("+"), [sym("val->i64"), sym("ws")], 18]],
                    [sym("out_off"), sym("i64"), [sym("shl"), [sym("+"), [sym("*"), sym("nw"), 18], 1024], 3]],
                    [
                        sym("scr_hi"),
                        sym("i64"),
                        [sym("+"), sym("ws_p"), [sym("shl"), [sym("+"), [sym("*"), sym("nw"), 5], 512], 3]]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0, sym("meta")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("ctx")],
                    8,
                    [sym("+"), sym("ws_p"), sym("out_off")]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("ctx")],
                    16,
                    [sym("select"), [sym("<"), sym("sign"), 0], 1, 0]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("sign"), 0],
                    [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), [sym("+"), sym("ws_p"), sym("out_off")]],
                        0,
                        [sym("trunc"), sym("i8"), 45]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("top"),
                            sym("i64"),
                            [sym("call"), "rt_w1n_pow10_tbl", sym("meta"), sym("ws_p"), sym("scr_hi"), [sym("-"), 0, sym("nw")]]
                        ],
                        [
                            sym("inv_p"),
                            sym("i64"),
                            [sym("+"), sym("ws_p"), [sym("shl"), [sym("+"), [sym("*"), sym("nw"), 3], 128], 3]]
                        ],
                        [sym("j"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<="), sym("j"), sym("top")],
                        [
                            sym("let*"),
                            [
                                [sym("mp_i"), sym("i64"), [sym("+"), sym("meta"), [sym("shl"), sym("j"), 5]]],
                                [sym("pcur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 0]],
                                [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 8]],
                                [
                                    sym("_dn"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_w1n_u64_shl",
                                        sym("scr_hi"),
                                        sym("pcur"),
                                        sym("plen"),
                                        [
                                            sym("clz"),
                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("pcur")], [sym("-"), sym("plen"), 1], 8, 0]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("call-void"),
                                "rt_w1n_u64_inv_norm",
                                sym("inv_p"),
                                [sym("+"), sym("scr_hi"), [sym("shl"), sym("plen"), 3]],
                                sym("plen"),
                                [sym("+"), sym("scr_hi"), [sym("shl"), [sym("+"), sym("plen"), 2], 3]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 16, sym("inv_p")],
                            [sym("set!"), sym("inv_p"), [sym("+"), sym("inv_p"), [sym("shl"), [sym("+"), sym("plen"), 1], 3]]],
                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1n_fmt_dc_rec",
                        sym("xp"),
                        sym("nw"),
                        sym("top"),
                        0,
                        sym("ctx"),
                        sym("scr_hi")
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("flen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 16]],
                        [sym("res"), sym("val"), [sym("call"), "rt_str_alloc", sym("flen")]]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1n_copy8",
                        [sym("+"), [sym("val->i64"), sym("res")], 14],
                        [sym("+"), [sym("+"), [sym("val->i64"), sym("ws")], 18], sym("out_off")],
                        sym("flen")
                    ],
                    [sym("ret"), sym("res")]
                ]
            ]
        ]
    ]]

# Exported shard aggregator for the BigInt half of xa-air-rt-w1n-routines: error/allocation helpers, generic arithmetic,
# comparisons, unchecked fixnum primitives and number/string conversions, in their canonical runtime order.
def xa_air_rt_w1n_big_routines():
    __th_1 = xa_air_rt_w1n_big_part_15()
    __th_2 = xa_append_fast(xa_air_rt_w1n_big_part_14(), __th_1)
    __th_3 = xa_append_fast(xa_air_rt_w1n_big_part_13(), __th_2)
    __th_4 = xa_append_fast(xa_air_rt_w1n_big_part_12(), __th_3)
    __th_5 = xa_append_fast(xa_air_rt_w1n_big_part_11(), __th_4)
    __th_6 = xa_append_fast(xa_air_rt_w1n_big_part_10(), __th_5)
    __th_7 = xa_append_fast(xa_air_rt_w1n_big_part_9(), __th_6)
    __th_8 = xa_append_fast(xa_air_rt_w1n_big_part_8(), __th_7)
    __th_9 = xa_append_fast(xa_air_rt_w1n_big_part_7(), __th_8)
    __th_10 = xa_append_fast(xa_air_rt_w1n_big_part_6(), __th_9)
    __th_11 = xa_append_fast(xa_air_rt_w1n_big_part_5(), __th_10)
    __th_12 = xa_append_fast(xa_air_rt_w1n_big_part_4(), __th_11)
    __th_13 = xa_append_fast(xa_air_rt_w1n_big_part_3(), __th_12)
    __th_14 = xa_append_fast(xa_air_rt_w1n_big_part_2(), __th_13)
    return xa_append_fast(xa_air_rt_w1n_big_part_1(), __th_14)

