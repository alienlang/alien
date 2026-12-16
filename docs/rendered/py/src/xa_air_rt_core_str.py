# [Alien pure view (python) | 20 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Core string and symbol routines rt_str_alloc_slow through rt_b_char_code_at (part 1 of 9 of xa-air-rt-core-str-routines).
# local
def xa_air_rt_core_str_part_1():
    return [
        [
            sym("routine"),
            "rt_str_alloc_slow",
            [[sym("$x7"), sym("nbytes"), sym("totb")]],
            sym("val"),
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [
                    sym("$x3"),
                    sym("pp"),
                    0,
                    [sym("or"), [sym("shl"), sym("totb"), 8], 16],
                    8,
                    sym("nbytes"),
                    [sym("-"), sym("totb"), 8],
                    0
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_str_alloc",
            [[sym("nbytes"), sym("i64")]],
            sym("val"),
            [
                sym("if"),
                [sym("u>"), [sym("-"), sym("nbytes"), 1], 67108863],
                [
                    sym("if"),
                    [sym("=="), sym("nbytes"), 0],
                    [sym("ret"), [sym("data"), "rt_d_empty"]],
                    [
                        sym("if"),
                        [sym("<"), sym("nbytes"), 0],
                        [sym("tailcall"), "rt_prim_oob_val"],
                        [sym("tailcall"), "rt_err_str_big_val"]
                    ]
                ]
            ],
            [
                sym("$x8"),
                [
                    sym("totb"),
                    [sym("and"), [sym("+"), sym("nbytes"), 24], -8],
                    sym("cur"),
                    [sym("hp-get")],
                    sym("nxt"),
                    [sym("+"), sym("cur"), sym("totb")]
                ],
                [
                    sym("$x16"),
                    [sym("u>"), sym("nxt"), [sym("hl-get")]],
                    "rt_str_alloc_slow",
                    sym("nbytes"),
                    sym("totb")
                ],
                [sym("hp-set"), sym("nxt")],
                [
                    sym("let"),
                    [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                    [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16], 8, sym("nbytes")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_alloc_any",
            [[sym("nbytes"), sym("i64")]],
            sym("val"),
            [sym("$x16"), [sym("u<="), sym("nbytes"), 67108864], "rt_str_alloc", sym("nbytes")],
            [sym("if"), [sym("u>"), sym("nbytes"), 536870888], [sym("tailcall"), "rt_prim_oob_val"]],
            [
                sym("tailcall"),
                "rt_str_alloc_slow",
                sym("nbytes"),
                [sym("and"), [sym("+"), sym("nbytes"), 24], -8]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_length",
            [[sym("s"), sym("val")]],
            sym("val"),
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 2], [sym("tailcall"), "rt_err_not_str_val"]],
                [
                    sym("ret"),
                    [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6], 3]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_char_code_at",
            [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("ws"), [sym("val->i64"), sym("s")], sym("wi"), [sym("val->i64"), sym("idx")]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("call-void"), "rt_err_not_num"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("slen"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8],
                        sym("i"),
                        [sym("sar"), sym("wi"), 3]
                    ],
                    [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("slen")]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("slen")]],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("b"),
                                sym("i8"),
                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], [sym("+"), 16, sym("i")]]
                            ]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3]]]
                    ]
                ]
            ]
        ]
    ]

# Core string and symbol routines rt_str_append2 through rt_str_fill2 (part 2 of 9 of xa-air-rt-core-str-routines).
# local
def xa_air_rt_core_str_part_2():
    return [[sym("routine"), "rt_str_append2", [[sym("a"), sym("val")], [sym("b"), sym("val")]], sym("val"), [
        sym("$x16"),
        [
            sym("or"),
            [
                sym("!="),
                [
                    sym("and"),
                    [
                        sym("or"),
                        [sym("xor"), [sym("val->i64"), sym("a")], 2],
                        [sym("xor"), [sym("val->i64"), sym("b")], 2]
                    ],
                    7
                ],
                0
            ],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
        ],
        "rt_str_append2_slow",
        sym("a"),
        sym("b")
    ], [sym("$x9"), [
        sym("la"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 6],
        sym("lb"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 6]
    ], [sym("if"), [sym("=="), sym("la"), 0], [sym("ret"), sym("b")]], [sym("if"), [sym("=="), sym("lb"), 0], [sym("ret"), sym("a")]], [
        sym("$x8"),
        [
            sym("n"),
            [sym("+"), sym("la"), sym("lb")],
            sym("cur"),
            [sym("hp-get")],
            sym("nxt"),
            [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("n"), 24], -8]]
        ],
        [
            sym("$x16"),
            [sym("or"), [sym("u>"), sym("n"), 67108864], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
            "rt_str_append2_slow",
            sym("a"),
            sym("b")
        ],
        [sym("hp-set"), sym("nxt")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
        [
            sym("$x3"),
            [sym("i64->ptr"), sym("cur")],
            0,
            [sym("$x28"), [sym("-"), sym("nxt"), sym("cur")], 8, 16],
            8,
            sym("n")
        ],
        [
            sym("$x11"),
            [sym("u<="), sym("la"), 16],
            [
                sym("if"),
                [sym("u<"), sym("la"), 8],
                [
                    sym("if"),
                    [sym("u<"), sym("la"), 4],
                    [
                        sym("if"),
                        [sym("u<"), sym("la"), 2],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("cur")],
                            16,
                            [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i16"),
                                [sym("i64->ptr"), sym("cur")],
                                16,
                                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14]
                            ],
                            [
                                sym("store"),
                                sym("i16"),
                                [sym("i64->ptr"), [sym("+"), sym("cur"), sym("la")]],
                                14,
                                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], sym("la")]], 12]
                            ]
                        ]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i32"),
                            [sym("i64->ptr"), sym("cur")],
                            16,
                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14]
                        ],
                        [
                            sym("store"),
                            sym("i32"),
                            [sym("i64->ptr"), [sym("+"), sym("cur"), sym("la")]],
                            12,
                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], sym("la")]], 10]
                        ]
                    ]
                ],
                [
                    sym("progn"),
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("cur")],
                        16,
                        [sym("$x6"), [sym("val->i64"), sym("a")], 14]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("cur"), sym("la")]],
                        8,
                        [sym("$x6"), [sym("+"), [sym("val->i64"), sym("a")], sym("la")], 6]
                    ]
                ]
            ],
            [
                sym("$x9"),
                [sym("db"), [sym("+"), sym("cur"), sym("la")]],
                [
                    sym("$x11"),
                    [sym("u<="), sym("lb"), 16],
                    [
                        sym("if"),
                        [sym("u<"), sym("lb"), 8],
                        [
                            sym("if"),
                            [sym("u<"), sym("lb"), 4],
                            [
                                sym("if"),
                                [sym("u<"), sym("lb"), 2],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("db")],
                                    16,
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i16"),
                                        [sym("i64->ptr"), sym("db")],
                                        16,
                                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i16"),
                                        [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                        14,
                                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 12]
                                    ]
                                ]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("db")],
                                    16,
                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                    12,
                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 10]
                                ]
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("db")],
                                16,
                                [sym("$x6"), [sym("val->i64"), sym("b")], 14]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                8,
                                [sym("$x6"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")], 6]
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                ],
                [sym("tailcall"), "rt_str_fill_at", sym("cur"), sym("db"), [sym("val->i64"), sym("b")], sym("lb")]
            ]
        ],
        [
            sym("if"),
            [sym("u<="), sym("lb"), 16],
            [
                sym("$x9"),
                [sym("db"), [sym("+"), sym("cur"), sym("la")]],
                [
                    sym("if"),
                    [sym("u<"), sym("lb"), 8],
                    [
                        sym("if"),
                        [sym("u<"), sym("lb"), 4],
                        [
                            sym("if"),
                            [sym("u<"), sym("lb"), 2],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("db")],
                                16,
                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i16"),
                                    [sym("i64->ptr"), sym("db")],
                                    16,
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                ],
                                [
                                    sym("store"),
                                    sym("i16"),
                                    [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                    14,
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 12]
                                ]
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("db")],
                                16,
                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                12,
                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 10]
                            ]
                        ]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("db")],
                            16,
                            [sym("$x6"), [sym("val->i64"), sym("b")], 14]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                            8,
                            [sym("$x6"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")], 6]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_str_fill_at", sym("cur"), sym("cur"), [sym("val->i64"), sym("a")], sym("la")]
            ]
        ],
        [
            sym("tailcall"),
            "rt_str_fill2",
            sym("cur"),
            [sym("val->i64"), sym("a")],
            sym("la"),
            [sym("val->i64"), sym("b")],
            sym("lb")
        ]
    ]]], [
        sym("routine"),
        "rt_str_fill2",
        [[sym("$x7"), sym("dst"), sym("wa"), sym("la"), sym("wb"), sym("lb")]],
        sym("val"),
        [
            sym("if"),
            [sym("u>="), sym("la"), 64],
            [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("dst"), 16]],
                [sym("i64->ptr"), [sym("+"), sym("wa"), 14]],
                sym("la")
            ],
            [
                sym("$x9"),
                [sym("off"), 8, sym("lim"), [sym("-"), sym("la"), 8]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("dst")],
                    16,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 14]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("dst"), sym("la")]],
                    8,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("la")]], 6]
                ],
                [
                    sym("while"),
                    [sym("u<"), sym("off"), sym("lim")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]],
                        16,
                        [sym("$x6"), [sym("+"), sym("wa"), sym("off")], 14]
                    ],
                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                ]
            ]
        ],
        [
            sym("tailcall"),
            "rt_str_fill_at",
            sym("dst"),
            [sym("+"), sym("dst"), sym("la")],
            sym("wb"),
            sym("lb")
        ]
    ]]

# Core string and symbol routines rt_str_append2_slow through rt_str_append_fill (part 3 of 9 of xa-air-rt-core-str-routines).
# local
def xa_air_rt_core_str_part_3():
    return [
        [
            sym("routine"),
            "rt_str_append2_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x9"),
                [sym("wa"), [sym("val->i64"), sym("a")], sym("wb"), [sym("val->i64"), sym("b")]],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wa"), 7], 2], [sym("!="), [sym("and"), sym("wb"), 7], 2]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("la"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2]], 8],
                        sym("lb"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2]], 8]
                    ],
                    [
                        sym("$x11"),
                        [sym("=="), sym("la"), 0],
                        [sym("call-void"), "rt_sb_charge", 1],
                        [sym("ret"), sym("b")]
                    ],
                    [
                        sym("$x11"),
                        [sym("=="), sym("lb"), 0],
                        [sym("call-void"), "rt_sb_charge", 1],
                        [sym("ret"), sym("a")]
                    ],
                    [sym("call-void"), "rt_sb_charge", [sym("+"), 1, [sym("shr"), [sym("+"), sym("la"), sym("lb")], 6]]],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("la"), sym("lb")]]],
                            [
                                sym("$x2"),
                                sym("oo"),
                                [sym("-"), [sym("val->i64"), sym("out")], 2],
                                sym("oa"),
                                [sym("-"), [sym("val->i64"), sym("a")], 2],
                                sym("ob"),
                                [sym("-"), [sym("val->i64"), sym("b")], 2]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("la"), 64],
                            [
                                sym("let"),
                                [
                                    [sym("da"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("oo"), 16]]],
                                    [sym("sa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("oa"), 16]]],
                                    [sym("k"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("k"), 8], sym("la")],
                                    [sym("store"), sym("i64"), sym("da"), sym("k"), [sym("load"), sym("i64"), sym("sa"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("la")],
                                    [sym("store"), sym("i8"), sym("da"), sym("k"), [sym("load"), sym("i8"), sym("sa"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                [sym("i64->ptr"), [sym("+"), sym("oa"), 16]],
                                sym("la")
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("lb"), 64],
                            [
                                sym("let"),
                                [
                                    [sym("db"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("la")]]],
                                    [sym("sb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ob"), 16]]],
                                    [sym("k"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("k"), 8], sym("lb")],
                                    [sym("store"), sym("i64"), sym("db"), sym("k"), [sym("load"), sym("i64"), sym("sb"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("lb")],
                                    [sym("store"), sym("i8"), sym("db"), sym("k"), [sym("load"), sym("i8"), sym("sb"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("la")]],
                                [sym("i64->ptr"), [sym("+"), sym("ob"), 16]],
                                sym("lb")
                            ]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_append",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("val"),
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_variadic_string_append", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
            ],
            [
                sym("$x9"),
                [sym("tot"), 0, sym("i"), 0],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("let"),
                        [[sym("ws"), sym("i64"), [sym("val->i64"), [sym("loadx"), sym("val"), sym("argv"), sym("i"), 8, 0]]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("ws"), 7], 2],
                            [sym("tailcall"), "rt_variadic_string_append", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
                        ],
                        [sym("$x23"), sym("tot"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tot"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("$x8"),
                    [
                        sym("cur"),
                        [sym("hp-get")],
                        sym("nxt"),
                        [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("tot"), 24], -8]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u>"), sym("tot"), 67108864], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                        [sym("tailcall"), "rt_variadic_string_append", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
                    ],
                    [sym("hp-set"), sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                    [
                        sym("$x3"),
                        [sym("i64->ptr"), sym("cur")],
                        0,
                        [sym("$x28"), [sym("-"), sym("nxt"), sym("cur")], 8, 16],
                        8,
                        sym("tot")
                    ],
                    [sym("tailcall"), "rt_str_append_fill", sym("cur"), sym("argc"), [sym("ptr->i64"), sym("argv")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_append_fill",
            [[sym("$x7"), sym("dst"), sym("argc"), sym("argv")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("dw"), sym("dst"), sym("i"), 0],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("$x8"),
                        [
                            sym("ws"),
                            [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]],
                            sym("n"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]
                        ],
                        [
                            sym("$x12"),
                            sym("n"),
                            [
                                sym("if"),
                                [sym("u<="), sym("n"), 16],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("n"), 8],
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("n"), 4],
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("n"), 2],
                                                [
                                                    sym("store"),
                                                    sym("i8"),
                                                    [sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ws")], 14]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("store"),
                                                        sym("i16"),
                                                        [sym("i64->ptr"), sym("dw")],
                                                        16,
                                                        [sym("load"), sym("i16"), [sym("i64->ptr"), sym("ws")], 14]
                                                    ],
                                                    [
                                                        sym("store"),
                                                        sym("i16"),
                                                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                                        14,
                                                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("n")]], 12]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("store"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ws")], 14]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                                    12,
                                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("n")]], 10]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("dw")],
                                                16,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 14]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                                8,
                                                [sym("$x6"), [sym("+"), sym("ws"), sym("n")], 6]
                                            ]
                                        ]
                                    ],
                                    [sym("$x23"), sym("dw"), sym("n")]
                                ],
                                [
                                    sym("$x9"),
                                    [sym("off"), 8, sym("lim"), [sym("-"), sym("n"), 8]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("dw")],
                                        16,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 14]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                        8,
                                        [sym("$x6"), [sym("+"), sym("ws"), sym("n")], 6]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("u<"), sym("off"), sym("lim")],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("dw"), sym("off")]],
                                            16,
                                            [sym("$x6"), [sym("+"), sym("ws"), sym("off")], 14]
                                        ],
                                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                                    ],
                                    [sym("$x23"), sym("dw"), [sym("+"), sym("lim"), 8]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2]]]
            ]
        ]
    ]

# Core string and symbol routines rt_variadic_string_append through rt_str_join_fill0 (part 4 of 9 of xa-air-rt-core-str-routines).
# local
def xa_air_rt_core_str_part_4():
    return [
        [
            sym("routine"),
            "rt_variadic_string_append",
            [[sym("args"), sym("val")], [sym("$x7"), sym("argc"), sym("argv")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_sb_charge", [sym("+"), 1, sym("argc")]],
            [
                sym("$x9"),
                [sym("av"), sym("argv"), sym("tot"), 0, sym("i"), 0],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("let*"),
                        [
                            [sym("s"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]],
                            [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]
                        ],
                        [
                            sym("$x11"),
                            [sym("!="), [sym("and"), sym("ws"), 7], 2],
                            [
                                sym("if"),
                                [sym(">"), sym("argc"), 1030],
                                [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_efs_sapp"], sym("ws")],
                                [sym("call-void"), "rt_err_not_str"]
                            ],
                            [sym("ret"), [None]]
                        ],
                        [sym("$x23"), sym("tot"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tot"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("call-void"),
                    "rt_sb_charge",
                    [sym("shr"), [sym("if"), [sym("u>"), sym("tot"), 67108864], 67108864, sym("tot")], 6]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
                        [sym("$x2"), sym("dst_off"), 0, sym("j"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("argc")],
                        [
                            sym("let*"),
                            [
                                [sym("s"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]],
                                [
                                    sym("$x2"),
                                    sym("os"),
                                    [sym("-"), [sym("val->i64"), sym("s")], 2],
                                    sym("slen"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8],
                                    sym("oo"),
                                    [sym("-"), [sym("val->i64"), sym("out")], 2]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("slen"), 0],
                                [
                                    sym("if"),
                                    [sym("<"), sym("slen"), 64],
                                    [
                                        sym("let"),
                                        [
                                            [sym("da"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("dst_off")]]],
                                            [sym("sa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]]],
                                            [sym("k"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<="), [sym("+"), sym("k"), 8], sym("slen")],
                                            [sym("store"), sym("i64"), sym("da"), sym("k"), [sym("load"), sym("i64"), sym("sa"), sym("k")]],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("slen")],
                                            [sym("store"), sym("i8"), sym("da"), sym("k"), [sym("load"), sym("i8"), sym("sa"), sym("k")]],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                        ]
                                    ],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("dst_off")]],
                                        [sym("i64->ptr"), [sym("+"), sym("os"), 16]],
                                        sym("slen")
                                    ]
                                ]
                            ],
                            [sym("$x23"), sym("dst_off"), sym("slen")],
                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                        ]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_join",
            [[sym("lst"), sym("val")], [sym("sep"), sym("val")]],
            sym("val"),
            [
                sym("$x16"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("sep")], 7], 2],
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                "rt_string_join_slow",
                sym("lst"),
                sym("sep")
            ],
            [
                sym("$x9"),
                [sym("c"), [sym("val->i64"), sym("lst")], sym("cnt"), 0, sym("sum"), 0],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), sym("c"), 7], 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("we"),
                                sym("i64"),
                                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 7]]
                            ]
                        ],
                        [
                            sym("$x16"),
                            [sym("!="), [sym("and"), sym("we"), 7], 2],
                            "rt_string_join_slow",
                            sym("lst"),
                            sym("sep")
                        ],
                        [sym("$x23"), sym("sum"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("we")], 6]],
                        [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                        [
                            sym("set!"),
                            sym("c"),
                            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 15]]
                        ]
                    ]
                ],
                [sym("$x16"), [sym("!="), sym("c"), 7], "rt_string_join_slow", sym("lst"), sym("sep")],
                [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("$x14"),
                    [sym("=="), sym("cnt"), 1],
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("lst")]], 7]
                ],
                [
                    sym("$x9"),
                    [
                        sym("tot"),
                        [
                            sym("+"),
                            sym("sum"),
                            [
                                sym("*"),
                                [sym("-"), sym("cnt"), 1],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("sep")]], 6]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("tot"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                    [
                        sym("$x8"),
                        [
                            sym("cur"),
                            [sym("hp-get")],
                            sym("nxt"),
                            [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("tot"), 24], -8]]
                        ],
                        [
                            sym("$x16"),
                            [sym("or"), [sym("u>"), sym("tot"), 67108864], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                            "rt_string_join_slow",
                            sym("lst"),
                            sym("sep")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                        [
                            sym("$x3"),
                            [sym("i64->ptr"), sym("cur")],
                            0,
                            [sym("$x28"), [sym("-"), sym("nxt"), sym("cur")], 8, 16],
                            8,
                            sym("tot")
                        ],
                        [
                            sym("$x13"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("sep")]], 6],
                            [sym("tailcall"), "rt_str_join_fill0", sym("cur"), [sym("val->i64"), sym("lst")]]
                        ],
                        [
                            sym("tailcall"),
                            "rt_str_join_fill",
                            sym("cur"),
                            [sym("val->i64"), sym("lst")],
                            [sym("val->i64"), sym("sep")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_join_fill0",
            [[sym("$x7"), sym("dst"), sym("c")]],
            sym("val"),
            [
                sym("let"),
                [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                    [sym("cv"), sym("val"), [sym("i64->val"), sym("c")]]
                ],
                [
                    sym("while"),
                    [sym("!="), [sym("val->i64"), sym("cv")], 7],
                    [
                        sym("let"),
                        [[sym("wv"), sym("val"), [sym("load"), sym("val"), sym("cv"), 7]]],
                        [
                            sym("if"),
                            [sym("u<="), [sym("load"), sym("i64"), sym("wv"), 6], 16],
                            [
                                sym("$x9"),
                                [sym("n"), [sym("load"), sym("i64"), sym("wv"), 6]],
                                [
                                    sym("$x12"),
                                    sym("n"),
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("n"), 8],
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("n"), 4],
                                                [
                                                    sym("if"),
                                                    [sym("u<"), sym("n"), 2],
                                                    [sym("store"), sym("i8"), sym("dp"), 16, [sym("load"), sym("i8"), sym("wv"), 14]],
                                                    [
                                                        sym("progn"),
                                                        [sym("store"), sym("i16"), sym("dp"), 16, [sym("load"), sym("i16"), sym("wv"), 14]],
                                                        [
                                                            sym("store"),
                                                            sym("i16"),
                                                            [sym("ptr+"), sym("dp"), sym("n")],
                                                            14,
                                                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")]], 12]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i32"), sym("dp"), 16, [sym("load"), sym("i32"), sym("wv"), 14]],
                                                    [
                                                        sym("store"),
                                                        sym("i32"),
                                                        [sym("ptr+"), sym("dp"), sym("n")],
                                                        12,
                                                        [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")]], 10]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("wv"), 14]],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("ptr+"), sym("dp"), sym("n")],
                                                    8,
                                                    [sym("$x6"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")], 6]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), sym("n")]]
                                    ]
                                ]
                            ],
                            [
                                sym("$x8"),
                                [
                                    sym("n"),
                                    [sym("load"), sym("i64"), sym("wv"), 6],
                                    sym("off"),
                                    8,
                                    sym("lim"),
                                    [sym("-"), sym("n"), 8]
                                ],
                                [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("wv"), 14]],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("ptr+"), sym("dp"), sym("n")],
                                    8,
                                    [sym("$x6"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")], 6]
                                ],
                                [
                                    sym("while"),
                                    [sym("u<"), sym("off"), sym("lim")],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("ptr+"), sym("dp"), sym("off")],
                                        16,
                                        [sym("$x6"), [sym("+"), [sym("val->i64"), sym("wv")], sym("off")], 14]
                                    ],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                                ],
                                [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), [sym("+"), sym("lim"), 8]]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cv"), [sym("load"), sym("val"), sym("cv"), 15]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2]]]
            ]
        ]
    ]

# Core string and symbol routines rt_str_join_fill through rt_string_join_slow (part 5 of 9 of xa-air-rt-core-str-routines).
# local
def xa_air_rt_core_str_part_5():
    return [[sym("routine"), "rt_str_join_fill", [[sym("$x7"), sym("dst"), sym("c"), sym("wsep")]], sym("val"), [sym("$x9"), [sym("dw"), sym("dst")], [
        sym("while"),
        [sym("=="), 1, 1],
        [
            sym("$x8"),
            [
                sym("we"),
                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 7]],
                sym("n"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("we")], 6]
            ],
            [
                sym("$x12"),
                sym("n"),
                [
                    sym("if"),
                    [sym("u<="), sym("n"), 16],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("u<"), sym("n"), 8],
                            [
                                sym("if"),
                                [sym("u<"), sym("n"), 4],
                                [
                                    sym("if"),
                                    [sym("u<"), sym("n"), 2],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), sym("dw")],
                                        16,
                                        [sym("load"), sym("i8"), [sym("i64->ptr"), sym("we")], 14]
                                    ],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i16"),
                                            [sym("i64->ptr"), sym("dw")],
                                            16,
                                            [sym("load"), sym("i16"), [sym("i64->ptr"), sym("we")], 14]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i16"),
                                            [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                            14,
                                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("n")]], 12]
                                        ]
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i32"),
                                        [sym("i64->ptr"), sym("dw")],
                                        16,
                                        [sym("load"), sym("i32"), [sym("i64->ptr"), sym("we")], 14]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i32"),
                                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                        12,
                                        [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("n")]], 10]
                                    ]
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dw")], 16, [sym("$x6"), sym("we"), 14]],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                    8,
                                    [sym("$x6"), [sym("+"), sym("we"), sym("n")], 6]
                                ]
                            ]
                        ],
                        [sym("$x23"), sym("dw"), sym("n")]
                    ],
                    [
                        sym("$x9"),
                        [sym("off"), 8, sym("lim"), [sym("-"), sym("n"), 8]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dw")], 16, [sym("$x6"), sym("we"), 14]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                            8,
                            [sym("$x6"), [sym("+"), sym("we"), sym("n")], 6]
                        ],
                        [
                            sym("while"),
                            [sym("u<"), sym("off"), sym("lim")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("dw"), sym("off")]],
                                16,
                                [sym("$x6"), [sym("+"), sym("we"), sym("off")], 14]
                            ],
                            [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                        ],
                        [sym("$x23"), sym("dw"), [sym("+"), sym("lim"), 8]]
                    ]
                ]
            ]
        ],
        [
            sym("set!"),
            sym("c"),
            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 15]]
        ],
        [sym("if"), [sym("=="), sym("c"), 7], [sym("break")]],
        [
            sym("$x9"),
            [sym("sl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsep")], 6]],
            [
                sym("if"),
                [sym("u<="), sym("sl"), 16],
                [
                    sym("progn"),
                    [
                        sym("if"),
                        [sym("u<"), sym("sl"), 8],
                        [
                            sym("if"),
                            [sym("u<"), sym("sl"), 4],
                            [
                                sym("if"),
                                [sym("u<"), sym("sl"), 2],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), sym("dw")],
                                    16,
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("wsep")], 14]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i16"),
                                        [sym("i64->ptr"), sym("dw")],
                                        16,
                                        [sym("load"), sym("i16"), [sym("i64->ptr"), sym("wsep")], 14]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i16"),
                                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                                        14,
                                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("sl")]], 12]
                                    ]
                                ]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("dw")],
                                    16,
                                    [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wsep")], 14]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                                    12,
                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("sl")]], 10]
                                ]
                            ]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dw")], 16, [sym("$x6"), sym("wsep"), 14]],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                                8,
                                [sym("$x6"), [sym("+"), sym("wsep"), sym("sl")], 6]
                            ]
                        ]
                    ],
                    [sym("$x23"), sym("dw"), sym("sl")]
                ],
                [
                    sym("$x9"),
                    [sym("off"), 8, sym("lim"), [sym("-"), sym("sl"), 8]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dw")], 16, [sym("$x6"), sym("wsep"), 14]],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                        8,
                        [sym("$x6"), [sym("+"), sym("wsep"), sym("sl")], 6]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("off"), sym("lim")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("dw"), sym("off")]],
                            16,
                            [sym("$x6"), [sym("+"), sym("wsep"), sym("off")], 14]
                        ],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                    ],
                    [sym("$x23"), sym("dw"), [sym("+"), sym("lim"), 8]]
                ]
            ]
        ]
    ], [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2]]]]], [
        sym("routine"),
        "rt_string_join_slow",
        [[sym("lst"), sym("val")], [sym("sep"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [[sym("wsep"), sym("i64"), [sym("val->i64"), sym("sep")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("wsep"), 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [sym("call-void"), "rt_sb_charge", 1],
            [
                sym("let"),
                [
                    [sym("cur"), sym("val"), sym("lst")],
                    [sym("$x2"), sym("sb"), [sym("tc-load"), sym("sandbox")], sym("cnt"), 0, sym("sum"), 0]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [sym("if"), [sym("=="), sym("sb"), 2], [sym("call-void"), "rt_sb_charge", 1]],
                    [
                        sym("let*"),
                        [
                            [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]]],
                            [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8]],
                            [sym("we"), sym("i64"), [sym("val->i64"), sym("el")]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("we"), 7], 2],
                            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                        ],
                        [
                            sym("let"),
                            [[sym("elen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("we"), 2]], 8]]],
                            [sym("set!"), sym("sum"), [sym("+"), sym("sum"), sym("elen")]],
                            [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                            [sym("set!"), sym("cur"), [sym("load"), sym("val"), sym("cp"), 16]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("val->i64"), sym("cur")], 7],
                    [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
                ],
                [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("if"),
                    [sym("=="), sym("cnt"), 1],
                    [
                        sym("ret"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("lst")], 1]], 8]
                    ]
                ],
                [
                    sym("$x8"),
                    [
                        sym("seplen"),
                        [sym("$x6"), [sym("-"), [sym("val->i64"), sym("sep")], 2], 8],
                        sym("tot"),
                        [sym("+"), sym("sum"), [sym("*"), [sym("-"), sym("cnt"), 1], sym("seplen")]]
                    ],
                    [sym("if"), [sym("=="), sym("tot"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                    [
                        sym("if"),
                        [sym("=="), sym("sb"), 2],
                        [
                            sym("call-void"),
                            "rt_sb_charge",
                            [sym("shr"), [sym("if"), [sym("u>"), sym("tot"), 67108864], 67108864, sym("tot")], 6]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
                            [sym("dst_off"), sym("i64"), 0],
                            [sym("c2"), sym("val"), sym("lst")],
                            [sym("fst"), sym("i64"), 1]
                        ],
                        [
                            sym("while"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("c2")], 7], 1],
                            [
                                sym("$x13"),
                                sym("fst"),
                                [
                                    sym("$x8"),
                                    [
                                        sym("os"),
                                        [sym("-"), [sym("val->i64"), sym("sep")], 2],
                                        sym("sl"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8],
                                        sym("oo"),
                                        [sym("-"), [sym("val->i64"), sym("out")], 2]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("sl"), 0],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("dst_off")]],
                                            [sym("i64->ptr"), [sym("+"), sym("os"), 16]],
                                            sym("sl")
                                        ]
                                    ],
                                    [sym("$x23"), sym("dst_off"), sym("sl")]
                                ]
                            ],
                            [sym("set!"), sym("fst"), 0],
                            [
                                sym("let*"),
                                [
                                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]]],
                                    [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8]],
                                    [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16]],
                                    [
                                        sym("$x2"),
                                        sym("oe"),
                                        [sym("-"), [sym("val->i64"), sym("el")], 2],
                                        sym("el_len"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oe")], 8],
                                        sym("oo"),
                                        [sym("-"), [sym("val->i64"), sym("out")], 2]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym(">"), sym("el_len"), 0],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("dst_off")]],
                                        [sym("i64->ptr"), [sym("+"), sym("oe"), 16]],
                                        sym("el_len")
                                    ]
                                ],
                                [sym("$x23"), sym("dst_off"), sym("el_len")],
                                [sym("set!"), sym("c2"), sym("tl")]
                            ]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ]
    ]]

# Core string and symbol routines rt_b_substring through rt_str_fill_at (part 6 of 9 of xa-air-rt-core-str-routines).
# local
def xa_air_rt_core_str_part_6():
    return [
        [
            sym("routine"),
            "rt_b_substring",
            [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
            sym("val"),
            [
                sym("$x16"),
                [
                    sym("or"),
                    [
                        sym("!="),
                        [
                            sym("and"),
                            [
                                sym("or"),
                                [sym("xor"), [sym("val->i64"), sym("s")], 2],
                                [sym("or"), [sym("val->i64"), sym("start")], [sym("val->i64"), sym("end")]]
                            ],
                            7
                        ],
                        0
                    ],
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                "rt_substring_slow",
                sym("s"),
                sym("start"),
                sym("end")
            ],
            [
                sym("$x8"),
                [
                    sym("slen"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("s")]], 6],
                    sym("si"),
                    [sym("sar"), [sym("val->i64"), sym("start")], 3],
                    sym("ei"),
                    [sym("sar"), [sym("val->i64"), sym("end")], 3]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("si"), sym("slen")],
                    [
                        sym("if"),
                        [sym("<"), sym("si"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("si"), [sym("+"), sym("si"), sym("slen")]],
                            [sym("if"), [sym("<"), sym("si"), 0], [sym("set!"), sym("si"), 0]]
                        ],
                        [sym("set!"), sym("si"), sym("slen")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("ei"), sym("slen")],
                    [
                        sym("if"),
                        [sym("<"), sym("ei"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("ei"), [sym("+"), sym("ei"), sym("slen")]],
                            [sym("if"), [sym("<"), sym("ei"), 0], [sym("set!"), sym("ei"), 0]]
                        ],
                        [sym("set!"), sym("ei"), sym("slen")]
                    ]
                ],
                [
                    sym("$x9"),
                    [sym("n"), [sym("-"), sym("ei"), sym("si")]],
                    [sym("if"), [sym("<="), sym("n"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                    [sym("if"), [sym("=="), sym("n"), sym("slen")], [sym("ret"), sym("s")]],
                    [
                        sym("$x8"),
                        [
                            sym("cur"),
                            [sym("hp-get")],
                            sym("nxt"),
                            [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("n"), 24], -8]],
                            sym("w"),
                            [sym("+"), [sym("val->i64"), sym("s")], sym("si")]
                        ],
                        [
                            sym("$x16"),
                            [sym("or"), [sym("u>"), sym("n"), 67108864], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                            "rt_substring_slow",
                            sym("s"),
                            sym("start"),
                            sym("end")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                        [
                            sym("$x3"),
                            [sym("i64->ptr"), sym("cur")],
                            0,
                            [sym("$x28"), [sym("-"), sym("nxt"), sym("cur")], 8, 16],
                            8,
                            sym("n")
                        ],
                        [
                            sym("if"),
                            [sym("u<="), sym("n"), 16],
                            [
                                sym("if"),
                                [sym("u<"), sym("n"), 8],
                                [
                                    sym("if"),
                                    [sym("u<"), sym("n"), 4],
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("n"), 2],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                [sym("i64->ptr"), sym("cur")],
                                                16,
                                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("w")], 14]
                                            ],
                                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i16"),
                                                [sym("i64->ptr"), sym("cur")],
                                                16,
                                                [sym("load"), sym("i16"), [sym("i64->ptr"), sym("w")], 14]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i16"),
                                                [sym("i64->ptr"), [sym("+"), sym("cur"), sym("n")]],
                                                14,
                                                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 12]
                                            ],
                                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            [sym("i64->ptr"), sym("cur")],
                                            16,
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), sym("w")], 14]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("cur"), sym("n")]],
                                            12,
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 10]
                                        ],
                                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("cur")],
                                        16,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("cur"), sym("n")]],
                                        8,
                                        [sym("$x6"), [sym("+"), sym("w"), sym("n")], 6]
                                    ],
                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                ]
                            ]
                        ],
                        [sym("tailcall"), "rt_str_fill_long", sym("cur"), sym("w"), sym("n")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_fill_long",
            [[sym("$x7"), sym("dst"), sym("w"), sym("n")]],
            sym("val"),
            [
                sym("if"),
                [sym("u>="), sym("n"), 64],
                [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("dst"), 16]],
                    [sym("i64->ptr"), [sym("+"), sym("w"), 14]],
                    sym("n")
                ],
                [
                    sym("$x9"),
                    [sym("off"), 8, sym("lim"), [sym("-"), sym("n"), 8]],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("dst")],
                        16,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("dst"), sym("n")]],
                        8,
                        [sym("$x6"), [sym("+"), sym("w"), sym("n")], 6]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("off"), sym("lim")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]],
                            16,
                            [sym("$x6"), [sym("+"), sym("w"), sym("off")], 14]
                        ],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                    ]
                ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2]]]
        ],
        [
            sym("routine"),
            "rt_str_fill_at",
            [[sym("$x7"), sym("dst"), sym("d"), sym("w"), sym("n")]],
            sym("val"),
            [
                sym("if"),
                [sym("u<="), sym("n"), 16],
                [
                    sym("if"),
                    [sym("u<"), sym("n"), 8],
                    [
                        sym("if"),
                        [sym("u<"), sym("n"), 4],
                        [
                            sym("if"),
                            [sym("u<"), sym("n"), 2],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("d")],
                                16,
                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("w")], 14]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i16"),
                                    [sym("i64->ptr"), sym("d")],
                                    16,
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), sym("w")], 14]
                                ],
                                [
                                    sym("store"),
                                    sym("i16"),
                                    [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
                                    14,
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 12]
                                ]
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("d")],
                                16,
                                [sym("load"), sym("i32"), [sym("i64->ptr"), sym("w")], 14]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
                                12,
                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 10]
                            ]
                        ]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("d")],
                            16,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
                            8,
                            [sym("$x6"), [sym("+"), sym("w"), sym("n")], 6]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("n"), 64],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("d"), 16]],
                        [sym("i64->ptr"), [sym("+"), sym("w"), 14]],
                        sym("n")
                    ],
                    [
                        sym("$x9"),
                        [sym("off"), 8, sym("lim"), [sym("-"), sym("n"), 8]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("d")],
                            16,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
                            8,
                            [sym("$x6"), [sym("+"), sym("w"), sym("n")], 6]
                        ],
                        [
                            sym("while"),
                            [sym("u<"), sym("off"), sym("lim")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("d"), sym("off")]],
                                16,
                                [sym("$x6"), [sym("+"), sym("w"), sym("off")], 14]
                            ],
                            [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                        ]
                    ]
                ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2]]]
        ]
    ]

# Core string and symbol routines rt_substring_slow through rt_b_string_downcase (part 7 of 9 of xa-air-rt-core-str-routines).
# local
def xa_air_rt_core_str_part_7():
    return [
        [
            sym("routine"),
            "rt_substring_slow",
            [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x9"),
                [
                    sym("ws"),
                    [sym("val->i64"), sym("s")],
                    sym("w1"),
                    [sym("val->i64"), sym("start")],
                    sym("w2"),
                    [sym("val->i64"), sym("end")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("w1"), 7], 0], [sym("!="), [sym("and"), sym("w2"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("slen"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8],
                        sym("si"),
                        [sym("sar"), sym("w1"), 3],
                        sym("ei"),
                        [sym("sar"), sym("w2"), 3]
                    ],
                    [sym("$x15"), [sym("<"), sym("si"), 0], sym("si"), [sym("+"), sym("si"), sym("slen")]],
                    [sym("if"), [sym("<"), sym("si"), 0], [sym("set!"), sym("si"), 0]],
                    [sym("if"), [sym(">"), sym("si"), sym("slen")], [sym("set!"), sym("si"), sym("slen")]],
                    [sym("$x15"), [sym("<"), sym("ei"), 0], sym("ei"), [sym("+"), sym("ei"), sym("slen")]],
                    [sym("if"), [sym("<"), sym("ei"), 0], [sym("set!"), sym("ei"), 0]],
                    [sym("if"), [sym(">"), sym("ei"), sym("slen")], [sym("set!"), sym("ei"), sym("slen")]],
                    [
                        sym("let"),
                        [[sym("sub_len"), sym("i64"), [sym("-"), sym("ei"), sym("si")]]],
                        [
                            sym("$x11"),
                            [sym("<="), sym("sub_len"), 0],
                            [sym("call-void"), "rt_sb_charge", 1],
                            [sym("ret"), [sym("data"), "rt_d_empty"]]
                        ],
                        [sym("call-void"), "rt_sb_charge", [sym("+"), 1, [sym("shr"), sym("sub_len"), 6]]],
                        [sym("if"), [sym("=="), sym("sub_len"), sym("slen")], [sym("ret"), sym("s")]],
                        [
                            sym("let*"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("sub_len")]],
                                [
                                    sym("$x2"),
                                    sym("oo"),
                                    [sym("-"), [sym("val->i64"), sym("out")], 2],
                                    sym("os"),
                                    [sym("-"), [sym("val->i64"), sym("s")], 2]
                                ]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("os"), 16], sym("si")]],
                                sym("sub_len")
                            ],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_string_downcase_slow",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x8"),
                [
                    sym("ws"),
                    [sym("val->i64"), sym("s")],
                    sym("slen"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]
                ],
                [sym("call-void"), "rt_sb_charge", [sym("+"), 1, [sym("shr"), sym("slen"), 6]]],
                [sym("if"), [sym("=="), sym("slen"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("let"),
                    [
                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2], 16]]],
                        [
                            sym("$x2"),
                            sym("m80"),
                            -9187201950435737472,
                            sym("c3f"),
                            4557430888798830399,
                            sym("c25"),
                            2676586395008836901,
                            sym("has_up"),
                            0,
                            sym("si"),
                            0
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("si"), 8], sym("slen")],
                        [
                            sym("$x9"),
                            [sym("w"), [sym("load"), sym("i64"), sym("sp"), sym("si")]],
                            [
                                sym("$x13"),
                                [sym("and"), sym("w"), sym("m80")],
                                [
                                    sym("$x12"),
                                    [
                                        sym("and"),
                                        [sym("xor"), [sym("+"), sym("w"), sym("c3f")], [sym("+"), sym("w"), sym("c25")]],
                                        sym("m80")
                                    ],
                                    [sym("progn"), [sym("set!"), sym("has_up"), 1], [sym("break")]]
                                ],
                                [
                                    sym("$x9"),
                                    [sym("e8"), [sym("+"), sym("si"), 8], sym("j"), sym("si")],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("j"), sym("e8")],
                                        [
                                            sym("let"),
                                            [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("j")]]]],
                                            [
                                                sym("$x11"),
                                                [sym("u<"), [sym("-"), sym("c"), 65], 26],
                                                [sym("set!"), sym("has_up"), 1],
                                                [sym("break")]
                                            ]
                                        ],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                    ],
                                    [sym("$x12"), sym("has_up"), [sym("break")]]
                                ]
                            ]
                        ],
                        [sym("$x23"), sym("si"), 8]
                    ],
                    [
                        sym("$x13"),
                        sym("has_up"),
                        [
                            sym("while"),
                            [sym("<"), sym("si"), sym("slen")],
                            [
                                sym("$x9"),
                                [sym("c"), [sym("$x5"), sym("sp"), sym("si")]],
                                [
                                    sym("$x11"),
                                    [sym("u<"), [sym("-"), sym("c"), 65], 26],
                                    [sym("set!"), sym("has_up"), 1],
                                    [sym("break")]
                                ]
                            ],
                            [sym("set!"), sym("si"), [sym("+"), sym("si"), 1]]
                        ]
                    ],
                    [sym("$x13"), sym("has_up"), [sym("ret"), sym("s")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("slen")]],
                        [
                            sym("$x2"),
                            sym("oo"),
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16],
                            sym("os"),
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16],
                            sym("m80"),
                            -9187201950435737472,
                            sym("c3f"),
                            4557430888798830399,
                            sym("c25"),
                            2676586395008836901,
                            sym("i"),
                            0
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("i"), 8], sym("slen")],
                        [
                            sym("$x9"),
                            [sym("w"), [sym("$x6"), [sym("+"), sym("os"), sym("i")], 0]],
                            [
                                sym("$x13"),
                                [sym("and"), sym("w"), sym("m80")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("up"),
                                            sym("i64"),
                                            [
                                                sym("and"),
                                                [sym("xor"), [sym("+"), sym("w"), sym("c3f")], [sym("+"), sym("w"), sym("c25")]],
                                                sym("m80")
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("oo"), sym("i")]],
                                        0,
                                        [sym("or"), sym("w"), [sym("shr"), sym("up"), 2]]
                                    ]
                                ],
                                [
                                    sym("$x9"),
                                    [sym("e8"), [sym("+"), sym("i"), 8], sym("j"), sym("i")],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("j"), sym("e8")],
                                        [
                                            sym("$x9"),
                                            [sym("c"), [sym("$x5"), [sym("i64->ptr"), sym("os")], sym("j")]],
                                            [
                                                sym("if"),
                                                [sym("u<"), [sym("-"), sym("c"), 65], 26],
                                                [sym("set!"), sym("c"), [sym("+"), sym("c"), 32]]
                                            ],
                                            [sym("$x4"), [sym("i64->ptr"), sym("oo")], sym("j"), sym("c")],
                                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("$x9"),
                            [sym("c"), [sym("$x5"), [sym("i64->ptr"), sym("os")], sym("i")]],
                            [
                                sym("if"),
                                [sym("u<"), [sym("-"), sym("c"), 65], 26],
                                [sym("set!"), sym("c"), [sym("+"), sym("c"), 32]]
                            ],
                            [sym("$x4"), [sym("i64->ptr"), sym("oo")], sym("i"), sym("c")],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_downcase",
            [[sym("s"), sym("val")]],
            sym("val"),
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_err_not_str_val"]],
                [sym("$x16"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], "rt_string_downcase_slow", sym("s")],
                [
                    sym("let"),
                    [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]],
                    [sym("if"), [sym("=="), sym("slen"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                    [
                        sym("let"),
                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]], [sym("w"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym("u<="), sym("slen"), 8],
                            [
                                sym("set!"),
                                sym("w"),
                                [
                                    sym("and"),
                                    [sym("load"), sym("i64"), sym("sp"), 0],
                                    [sym("shr"), -1, [sym("shl"), [sym("-"), 8, sym("slen")], 3]]
                                ]
                            ],
                            [
                                sym("$x9"),
                                [sym("si"), 0, sym("lim"), [sym("-"), sym("slen"), 8]],
                                [
                                    sym("while"),
                                    [sym("u<"), sym("si"), sym("lim")],
                                    [
                                        sym("$x8"),
                                        [
                                            sym("cw"),
                                            [sym("load"), sym("i64"), sym("sp"), sym("si")],
                                            sym("lo"),
                                            [sym("and"), sym("cw"), 9187201950435737471]
                                        ],
                                        [
                                            sym("$x12"),
                                            [
                                                sym("and"),
                                                [
                                                    sym("and"),
                                                    [sym("xor"), [sym("+"), sym("lo"), 4557430888798830399], [sym("+"), sym("lo"), 2676586395008836901]],
                                                    [sym("xor"), sym("cw"), -1]
                                                ],
                                                -9187201950435737472
                                            ],
                                            [sym("tailcall"), "rt_string_downcase_slow", sym("s")]
                                        ]
                                    ],
                                    [sym("$x23"), sym("si"), 8]
                                ],
                                [sym("set!"), sym("w"), [sym("load"), sym("i64"), sym("sp"), sym("lim")]]
                            ]
                        ],
                        [
                            sym("$x9"),
                            [sym("lo"), [sym("and"), sym("w"), 9187201950435737471]],
                            [
                                sym("$x12"),
                                [
                                    sym("and"),
                                    [
                                        sym("and"),
                                        [sym("xor"), [sym("+"), sym("lo"), 4557430888798830399], [sym("+"), sym("lo"), 2676586395008836901]],
                                        [sym("xor"), sym("w"), -1]
                                    ],
                                    -9187201950435737472
                                ],
                                [sym("tailcall"), "rt_string_downcase_slow", sym("s")]
                            ]
                        ],
                        [sym("ret"), sym("s")]
                    ]
                ]
            ]
        ]
    ]

# Core string and symbol routines rt_b_string_ref through rt_b_str (part 8 of 9 of xa-air-rt-core-str-routines).
# local
def xa_air_rt_core_str_part_8():
    return [
        [
            sym("routine"),
            "rt_b_string_ref",
            [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x9"),
                [sym("ws"), [sym("val->i64"), sym("s")], sym("wi"), [sym("val->i64"), sym("idx")]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("call-void"), "rt_err_not_num"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("slen"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8],
                        sym("i"),
                        [sym("sar"), sym("wi"), 3]
                    ],
                    [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("slen")]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("slen")]],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 1]],
                            [
                                sym("$x2"),
                                sym("os"),
                                [sym("-"), [sym("val->i64"), sym("s")], 2],
                                sym("oo"),
                                [sym("-"), [sym("val->i64"), sym("out")], 2]
                            ],
                            [
                                sym("b"),
                                sym("i8"),
                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("i")]
                            ]
                        ],
                        [sym("store"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("oo"), 16]], 0, sym("b")],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_char_code",
            [[sym("s"), sym("val")]],
            sym("val"),
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 2], [sym("tailcall"), "rt_err_not_str_val"]],
                [
                    sym("$x9"),
                    [sym("slen"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6]],
                    [sym("if"), [sym("<="), sym("slen"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                    [
                        sym("let"),
                        [[sym("b"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("w")], 14]]],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_symbol_to_string",
            [[sym("sym"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("w"), [sym("val->i64"), sym("sym")]],
                [
                    sym("$x13"),
                    [sym("and"), [sym("-"), sym("w"), 3], 7],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("w")], 5]]
                ],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [sym("data"), "rt_d_nil"]]],
                [
                    sym("if"),
                    [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
                    [sym("ret"), [sym("data"), "rt_d_t"]]
                ],
                [sym("tailcall"), "rt_err_type_val"]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_to_symbol",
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
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("os"),
                            [sym("-"), sym("ws"), 2],
                            sym("slen"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("slen"), 1],
                        [
                            sym("$x9"),
                            [sym("c0"), [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], 0]],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("c0"), 116], [sym("=="), sym("c0"), 84]],
                                [
                                    sym("let"),
                                    [[sym("tv"), sym("i64"), [sym("val->i64"), [sym("true")]]]],
                                    [sym("if"), [sym("!="), sym("tv"), 7], [sym("ret"), [sym("i64->val"), sym("tv")]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("$x9"),
                        [sym("h"), -3750763034362895579, sym("i"), 0],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("slen")],
                            [
                                sym("$x9"),
                                [sym("c"), [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("i")]],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("c"), 65], [sym("<="), sym("c"), 90]],
                                    [sym("set!"), sym("c"), [sym("+"), sym("c"), 32]]
                                ],
                                [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("c")], 1099511628211]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("h")],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("nv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cur")], 8]],
                                            [
                                                sym("$x2"),
                                                sym("no"),
                                                [sym("-"), [sym("val->i64"), sym("nv")], 2],
                                                sym("nl"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("nl"), sym("slen")],
                                            [
                                                sym("$x9"),
                                                [sym("eq_p"), 1, sym("k"), 0],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("k"), sym("slen")],
                                                    [
                                                        sym("$x9"),
                                                        [
                                                            sym("c1"),
                                                            [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("k")],
                                                            sym("c2"),
                                                            [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("no"), 16]], sym("k")]
                                                        ],
                                                        [
                                                            sym("$x15"),
                                                            [sym("and"), [sym(">="), sym("c1"), 65], [sym("<="), sym("c1"), 90]],
                                                            sym("c1"),
                                                            [sym("+"), sym("c1"), 32]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("c1"), sym("c2")],
                                                            [sym("progn"), [sym("set!"), sym("eq_p"), 0], [sym("break")]]
                                                        ],
                                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("eq_p"), 0],
                                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3]]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("nm"), sym("val"), [sym("call"), "rt_b_string_downcase", sym("s")]],
                                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32]],
                                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                                [sym("head"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]
                            ],
                            [sym("store"), sym("i64"), sym("pp"), 0, 8216],
                            [sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                            [sym("$x3"), sym("pp"), 16, sym("h"), 24, sym("head")],
                            [sym("tc-store"), sym("weak-sym-head"), sym("p")],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_buf",
            [[sym("$x7"), sym("buf"), sym("n")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]]],
                [
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [
                        sym("let"),
                        [[sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]]],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("os"), 16]],
                            [sym("i64->ptr"), sym("buf")],
                            sym("n")
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_b_string_to_symbol", sym("s")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sym",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7]]],
                [sym("if"), [sym("=="), sym("tg"), 3], [sym("ret"), sym("x")]],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_b_string_to_symbol", sym("x")]],
                [sym("call-void"), "rt_err_user"],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_str",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7]],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("ret"), sym("x")]],
                [sym("if"), [sym("=="), sym("tg"), 0], [sym("tailcall"), "rt_b_number_to_string", sym("x")]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 3], [sym("=="), sym("w"), 7]],
                    [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
                ],
                [sym("tailcall"), "rt_b_format_sexp", sym("x")]
            ]
        ]
    ]

# Core string and symbol routines rt_b_number_to_string through rt_b_int (part 9 of 9 of xa-air-rt-core-str-routines).
# local
def xa_air_rt_core_str_part_9():
    return [
        [
            sym("routine"),
            "rt_b_number_to_string",
            [[sym("n"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("n")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("x"),
                        [sym("sar"), sym("w"), 3],
                        sym("neg"),
                        [sym("if"), [sym("<"), sym("x"), 0], 1, 0],
                        sym("u"),
                        [sym("if"), [sym("<"), sym("x"), 0], [sym("-"), 0, sym("x")], sym("x")],
                        sym("tmp"),
                        sym("u"),
                        sym("nd"),
                        1
                    ],
                    [
                        sym("while"),
                        [sym("u>="), sym("tmp"), 10],
                        [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1]],
                        [sym("set!"), sym("tmp"), [sym("udiv"), sym("tmp"), 10]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("tot"), sym("i64"), [sym("+"), sym("nd"), sym("neg")]],
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
                            [
                                sym("$x2"),
                                sym("oo"),
                                [sym("-"), [sym("val->i64"), sym("out")], 2],
                                sym("idx"),
                                [sym("-"), sym("tot"), 1]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("u>="), sym("u"), 10],
                            [
                                sym("$x9"),
                                [sym("d"), [sym("+"), [sym("urem"), sym("u"), 10], 48]],
                                [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("oo"), 16]], sym("idx"), sym("d")],
                                [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]],
                                [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1]]
                            ]
                        ],
                        [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("oo"), 16]], sym("idx"), [sym("+"), sym("u"), 48]],
                        [
                            sym("if"),
                            [sym("!="), sym("neg"), 0],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                0,
                                [sym("trunc"), sym("i8"), 45]
                            ]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_to_number",
            [[sym("s"), sym("val")]],
            sym("val"),
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("os"),
                        [sym("-"), sym("ws"), 2],
                        sym("slen"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8],
                        sym("i"),
                        0,
                        sym("sign"),
                        1
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("$x9"),
                            [sym("c"), [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("i")]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("c"), 32],
                                    [sym("=="), sym("c"), 10],
                                    [sym("=="), sym("c"), 9],
                                    [sym("=="), sym("c"), 13]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [sym("break")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("$x9"),
                            [sym("c"), [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("i")]],
                            [
                                sym("if"),
                                [sym("=="), sym("c"), 45],
                                [sym("progn"), [sym("set!"), sym("sign"), -1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                                [sym("if"), [sym("=="), sym("c"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("acc"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("slen")],
                            [
                                sym("$x9"),
                                [sym("d"), [sym("-"), [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("i")], 48]],
                                [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10], sym("d")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("*"), sym("acc"), sym("sign")], 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_int",
            [[sym("x"), sym("val")]],
            sym("val"),
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7]]],
                [sym("if"), [sym("=="), sym("tg"), 0], [sym("ret"), sym("x")]],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_b_string_to_number", sym("x")]],
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), [None]]
            ]
        ]
    ]

# Returns M4a core string allocation, indexing, concatenation, downcasing, symbol interning, and number/string conversions.
# Raw compacted core string/symbol routines.
# local
def xa_air_rt_core_str_raw():
    __th_1 = xa_air_rt_core_str_part_9()
    __th_2 = xa_append_fast(xa_air_rt_core_str_part_8(), __th_1)
    __th_3 = xa_append_fast(xa_air_rt_core_str_part_7(), __th_2)
    __th_4 = xa_append_fast(xa_air_rt_core_str_part_6(), __th_3)
    __th_5 = xa_append_fast(xa_air_rt_core_str_part_5(), __th_4)
    __th_6 = xa_append_fast(xa_air_rt_core_str_part_4(), __th_5)
    __th_7 = xa_append_fast(xa_air_rt_core_str_part_3(), __th_6)
    __th_8 = xa_append_fast(xa_air_rt_core_str_part_2(), __th_7)
    return xa_append_fast(xa_air_rt_core_str_part_1(), __th_8)

# Public export assembling core string/symbol routines (eagerly expanded).
def xa_air_rt_core_str_routines():
    return xa_air_rt_w1n_expand_list(xa_air_rt_core_str_raw(), None, xa_air_rt_w1n_stmpl(), None)

# Lazy core string/symbol routines keeping compacted bodies unexpanded until reachable.
def xa_air_rt_core_str_routines_lazy():
    return xa_air_rt_w1n_lazy_list(xa_air_rt_core_str_raw(), sym("w2p"), None, None)

# Core vector, formatting and printing routines rt_vec_slow through rt_vec_ref_raw (part 1 of 5 of xa-air-rt-core-vec-io-routines).
# local
def xa_air_rt_core_vec_io_part_1():
    return [
        [
            sym("routine"),
            "rt_vec_slow",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("val"),
            [
                sym("if"),
                [sym("u>"), sym("argc"), 33554432],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("av"),
                        [sym("ptr->i64"), sym("argv")],
                        sym("totb"),
                        [sym("+"), 16, [sym("shl"), sym("argc"), 3]],
                        sym("p"),
                        [sym("call"), "rt_alloc", sym("totb")]
                    ],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 104], 8, sym("argc")],
                [
                    sym("if"),
                    [sym(">"), sym("argc"), 0],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("p"), 16]],
                        [sym("i64->ptr"), sym("av")],
                        [sym("shl"), sym("argc"), 3]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_vec",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("val"),
            [sym("$x16"), [sym("u>"), sym("argc"), 33554432], "rt_vec_slow", sym("argc"), sym("argv")],
            [
                sym("$x8"),
                [
                    sym("bytes"),
                    [sym("shl"), sym("argc"), 3],
                    sym("totb"),
                    [sym("+"), 16, sym("bytes")],
                    sym("cur"),
                    [sym("hp-get")],
                    sym("nxt"),
                    [sym("+"), sym("cur"), sym("totb")]
                ],
                [sym("$x16"), [sym("u>"), sym("nxt"), [sym("hl-get")]], "rt_vec_slow", sym("argc"), sym("argv")],
                [sym("hp-set"), sym("nxt")],
                [
                    sym("let"),
                    [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                    [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 104], 8, sym("argc")],
                    [
                        sym("if"),
                        [sym("u>="), sym("bytes"), 32],
                        [
                            sym("let"),
                            [
                                [sym("dp"), sym("ptr"), [sym("ptr+"), sym("pp"), 16]],
                                [sym("sp"), sym("ptr"), sym("argv")],
                                [sym("end32"), sym("i64"), [sym("-"), sym("nxt"), 32]]
                            ],
                            [
                                sym("while"),
                                [sym("u<"), [sym("ptr->i64"), sym("dp")], sym("end32")],
                                [sym("store"), sym("val"), sym("dp"), 0, [sym("load"), sym("val"), sym("sp"), 0]],
                                [sym("store"), sym("val"), sym("dp"), 8, [sym("load"), sym("val"), sym("sp"), 8]],
                                [sym("store"), sym("val"), sym("dp"), 16, [sym("load"), sym("val"), sym("sp"), 16]],
                                [sym("store"), sym("val"), sym("dp"), 24, [sym("load"), sym("val"), sym("sp"), 24]],
                                [sym("$x10"), sym("dp"), [sym("ptr+"), sym("dp"), 32], sym("sp"), [sym("ptr+"), sym("sp"), 32]]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("ts"), sym("ptr"), [sym("ptr+"), sym("argv"), [sym("-"), sym("bytes"), 32]]],
                                    [sym("td"), sym("ptr"), [sym("i64->ptr"), sym("end32")]]
                                ],
                                [sym("store"), sym("val"), sym("td"), 0, [sym("load"), sym("val"), sym("ts"), 0]],
                                [sym("store"), sym("val"), sym("td"), 8, [sym("load"), sym("val"), sym("ts"), 8]],
                                [sym("store"), sym("val"), sym("td"), 16, [sym("load"), sym("val"), sym("ts"), 16]],
                                [sym("store"), sym("val"), sym("td"), 24, [sym("load"), sym("val"), sym("ts"), 24]]
                            ]
                        ],
                        [
                            sym("$x11"),
                            [sym(">"), sym("bytes"), 0],
                            [sym("store"), sym("val"), sym("pp"), 16, [sym("load"), sym("val"), sym("argv"), 0]],
                            [
                                sym("$x11"),
                                [sym("u>="), sym("bytes"), 16],
                                [sym("store"), sym("val"), sym("pp"), 24, [sym("load"), sym("val"), sym("argv"), 8]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("bytes"), 24],
                                    [sym("store"), sym("val"), sym("pp"), 32, [sym("load"), sym("val"), sym("argv"), 16]]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_vec2_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("val"),
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("$x3"), sym("pp"), 0, 8296, 8, 2],
                [sym("store"), sym("val"), sym("pp"), 16, sym("a")],
                [sym("store"), sym("val"), sym("pp"), 24, sym("b")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_vec2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("val"),
            [
                sym("$x8"),
                [sym("cur"), [sym("hp-get")], sym("nxt"), [sym("+"), sym("cur"), 32]],
                [
                    sym("if"),
                    [sym("u<="), sym("nxt"), [sym("hl-get")]],
                    [
                        sym("progn"),
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                            [sym("$x3"), sym("pp"), 0, 8296, 8, 2],
                            [sym("store"), sym("val"), sym("pp"), 16, sym("a")],
                            [sym("store"), sym("val"), sym("pp"), 24, sym("b")],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5]]]
                        ]
                    ],
                    [sym("tailcall"), "rt_vec2_slow", sym("a"), sym("b")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_vec_len",
            [[sym("v"), sym("val")]],
            sym("val"),
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("hdr"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0],
                        sym("sub"),
                        [sym("and"), sym("hdr"), 248]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
                        [sym("ret"), [sym("fix-word"), [sym("-"), [sym("shr"), sym("hdr"), 8], 8]]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("sub"), 104],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8], 3]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_f64_box",
            [[sym("x"), sym("f64")]],
            sym("val"),
            [
                sym("$x8"),
                [sym("cur"), [sym("hp-get")], sym("nxt"), [sym("+"), sym("cur"), 16]],
                [
                    sym("if"),
                    [sym("u<="), sym("nxt"), [sym("hl-get")]],
                    [
                        sym("progn"),
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                            [sym("store"), sym("i64"), sym("pp"), 0, 4312],
                            [sym("store"), sym("f64"), sym("pp"), 8, sym("x")],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5]]]
                        ]
                    ],
                    [sym("tailcall"), "rt_f64_box_slow", sym("x")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_f64_box_slow",
            [[sym("x"), sym("f64")]],
            sym("val"),
            [
                sym("let*"),
                [
                    [sym("$x2"), sym("bits"), [sym("f64->bits"), sym("x")], sym("p"), [sym("call"), "rt_alloc", 16]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("$x3"), sym("pp"), 0, 4312, 8, sym("bits")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_vec_ref",
            [[sym("v"), sym("val")], [sym("idx"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("wv"), [sym("val->i64"), sym("v")], sym("wi"), [sym("val->i64"), sym("idx")]],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), sym("wv"), 7], 5],
                    [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vref"], sym("wv")],
                    [sym("ret"), [None]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("sub"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 0], 248]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 120],
                        [sym("tailcall"), "rt_vec_ref_raw", sym("v"), sym("idx"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 152],
                        [sym("tailcall"), "rt_vec_ref_raw", sym("v"), sym("idx"), 1]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), sym("sub"), 104],
                        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vref"], sym("wv")],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("wi"), 7], 0],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("n"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 8],
                            sym("i"),
                            [sym("sar"), sym("wi"), 3]
                        ],
                        [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                        [
                            sym("$x11"),
                            [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                            [sym("call-void"), "rt_prim_oob"],
                            [sym("ret"), [None]]
                        ],
                        [
                            sym("ret"),
                            [sym("loadx"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], sym("i"), 8, 16]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_vec_ref_raw",
            [[sym("col"), sym("val")], [sym("idx"), sym("val")], [sym("is_i64"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x8"),
                [
                    sym("oc"),
                    [sym("-"), [sym("val->i64"), sym("col")], 5],
                    sym("hdr"),
                    [sym("$x6"), sym("oc"), 0],
                    sym("n"),
                    [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 8], 3],
                    sym("wi"),
                    [sym("val->i64"), sym("idx")],
                    sym("i"),
                    [sym("sar"), sym("wi"), 3]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                [
                    sym("$x11"),
                    [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                    [sym("call-void"), "rt_prim_oob"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("i"), 0],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("oc")], 8]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("is_i64"), 0],
                    [
                        sym("tailcall"),
                        "rt_i64_to_val",
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                    ],
                    [
                        sym("tailcall"),
                        "rt_f64_box",
                        [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                    ]
                ]
            ]
        ]
    ]

# Core vector, formatting and printing routines rt_try_unbox_i64 through rt_b_at (part 2 of 5 of xa-air-rt-core-vec-io-routines).
# local
def xa_air_rt_core_vec_io_part_2():
    return [
        [
            sym("routine"),
            "rt_try_unbox_i64",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("x")], sym("tag"), [sym("and"), sym("w"), 7]],
                [sym("if"), [sym("=="), sym("tag"), 0], [sym("ret"), [sym("sar"), sym("w"), 3], 1]],
                [sym("if"), [sym("!="), sym("tag"), 6], [sym("ret"), 0, 0]],
                [
                    sym("let*"),
                    [
                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 6]]],
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 16]]
                    ],
                    [sym("if"), [sym("u>"), sym("n"), 2], [sym("ret"), 0, 0]],
                    [
                        sym("$x9"),
                        [
                            sym("mag"),
                            [
                                sym("if"),
                                [sym(">"), sym("n"), 0],
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 24]],
                                0
                            ]
                        ],
                        [
                            sym("$x15"),
                            [sym("=="), sym("n"), 2],
                            sym("mag"),
                            [sym("$x20"), sym("mag"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 28]], 32]
                        ],
                        [
                            sym("$x11"),
                            [sym("<"), [sym("load"), sym("i64"), sym("p"), 8], 0],
                            [sym("if"), [sym("u>"), sym("mag"), -9223372036854775808], [sym("ret"), 0, 0]],
                            [sym("ret"), [sym("-"), 0, sym("mag")], 1]
                        ],
                        [sym("if"), [sym("<"), sym("mag"), 0], [sym("ret"), 0, 0]],
                        [sym("ret"), sym("mag"), 1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_vec_set_raw",
            [
                [sym("v"), sym("val")],
                [sym("idx"), sym("val")],
                [sym("replacement"), sym("val")],
                [sym("sub"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("$x8"),
                [
                    sym("totb"),
                    [
                        sym("shr"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]], 0],
                        8
                    ],
                    sym("n"),
                    [sym("shr"), [sym("-"), sym("totb"), 8], 3],
                    sym("wi"),
                    [sym("val->i64"), sym("idx")],
                    sym("i"),
                    [sym("sar"), sym("wi"), 3],
                    sym("raw_bits"),
                    0,
                    sym("raw_ok"),
                    0
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                [
                    sym("$x11"),
                    [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                    [sym("call-void"), "rt_prim_oob"],
                    [sym("ret"), [None]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("i"), 0],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 152],
                        [
                            sym("let-mv"),
                            [[sym("bits"), sym("i64")], [sym("ok"), sym("i64")]],
                            [sym("call"), "rt_try_unbox_i64", sym("replacement")],
                            [sym("$x10"), sym("raw_bits"), sym("bits"), sym("raw_ok"), sym("ok")]
                        ],
                        [
                            sym("$x9"),
                            [sym("w"), [sym("val->i64"), sym("replacement")]],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("w"), 7], 5],
                                [
                                    sym("let"),
                                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]]]],
                                    [
                                        sym("$x11"),
                                        [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), 0], 248], 216],
                                        [sym("$x10"), sym("raw_bits"), [sym("load"), sym("i64"), sym("p"), 8], sym("raw_ok"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("$x12"),
                    sym("raw_ok"),
                    [
                        sym("let*"),
                        [
                            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                            [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]]]
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("p")], sym("src"), sym("totb")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("p")],
                            0,
                            [sym("or"), [sym("shl"), sym("totb"), 8], sym("sub")]
                        ],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8, 8, sym("raw_bits")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("rev"), sym("val"), [None]], [sym("j"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("n")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("el"),
                                    sym("val"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("j"), sym("i")],
                                        sym("replacement"),
                                        [
                                            sym("call"),
                                            "rt_vec_ref_raw",
                                            sym("v"),
                                            [sym("fix-word"), [sym("shl"), sym("j"), 3]],
                                            [sym("if"), [sym("=="), sym("sub"), 152], 1, 0]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("rev"), [sym("call"), "rt_b_cons", sym("el"), sym("rev")]]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x2"),
                                sym("size"),
                                [sym("+"), 16, [sym("*"), sym("n"), 8]],
                                sym("p"),
                                [sym("call"), "rt_alloc", sym("size")]
                            ],
                            [sym("cur"), sym("val"), sym("rev")],
                            [sym("j2"), sym("i64"), [sym("-"), sym("n"), 1]]
                        ],
                        [
                            sym("$x3"),
                            [sym("i64->ptr"), sym("p")],
                            0,
                            [sym("or"), [sym("shl"), sym("size"), 8], 104],
                            8,
                            sym("n")
                        ],
                        [
                            sym("while"),
                            [sym(">="), sym("j2"), 0],
                            [
                                sym("let"),
                                [[sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]]]],
                                [
                                    sym("storex"),
                                    sym("val"),
                                    [sym("i64->ptr"), sym("p")],
                                    sym("j2"),
                                    8,
                                    16,
                                    [sym("load"), sym("val"), sym("cp"), 8]
                                ],
                                [sym("set!"), sym("cur"), [sym("load"), sym("val"), sym("cp"), 16]]
                            ],
                            [sym("$x24"), sym("j2"), 1]
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_vec_set",
            [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x9"),
                [sym("wv"), [sym("val->i64"), sym("v")], sym("wi"), [sym("val->i64"), sym("idx")]],
                [
                    sym("$x11"),
                    [sym("!="), [sym("and"), sym("wv"), 7], 5],
                    [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vset"], sym("wv")],
                    [sym("ret"), [None]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("sub"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 0], 248]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
                        [sym("tailcall"), "rt_vec_set_raw", sym("v"), sym("idx"), sym("val_v"), sym("sub")]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), sym("sub"), 104],
                        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vset"], sym("wv")],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("n"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 8],
                        sym("i"),
                        [sym("sar"), sym("wi"), 3]
                    ],
                    [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                    [
                        sym("$x11"),
                        [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                        [sym("call-void"), "rt_prim_oob"],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("totb"),
                            [sym("+"), 16, [sym("*"), sym("n"), 8]],
                            sym("p"),
                            [sym("call"), "rt_alloc", sym("totb")],
                            sym("ov"),
                            [sym("-"), [sym("val->i64"), sym("v")], 5]
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("ov")], sym("totb")],
                        [sym("storex"), sym("val"), [sym("i64->ptr"), sym("p")], sym("i"), 8, 16, sym("val_v")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_len",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("v")], sym("tg"), [sym("and"), sym("w"), 7]],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [sym("i64->val"), 0]]],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_b_string_length", sym("v")]],
                [sym("if"), [sym("=="), sym("tg"), 1], [sym("tailcall"), "rt_b_length", sym("v")]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [
                            [
                                sym("sub"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                            ]
                        ],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym("=="), sym("sub"), 104],
                                [sym("=="), sym("sub"), 120],
                                [sym("=="), sym("sub"), 152]
                            ],
                            "rt_b_vec_len",
                            sym("v")
                        ]
                    ]
                ],
                [sym("call-void"), "rt_err_len_type", sym("v")],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_at",
            [[sym("col"), sym("val")], [sym("idx"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("col")], sym("tg"), [sym("and"), sym("w"), 7]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 2],
                    [sym("tailcall"), "rt_b_char_code_at", sym("col"), sym("idx")]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 1], [sym("=="), sym("w"), 7]],
                    [sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [
                            [
                                sym("sub"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("sub"), 104],
                                [sym("=="), sym("sub"), 120],
                                [sym("=="), sym("sub"), 152]
                            ],
                            [sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_err_user"],
                [sym("ret"), [None]]
            ]
        ]
    ]

# Core vector, formatting and printing routines rt_b_put through rt_b_print_err (part 3 of 5 of xa-air-rt-core-vec-io-routines).
# local
def xa_air_rt_core_vec_io_part_3():
    return [
        [
            sym("routine"),
            "rt_b_put",
            [[sym("col"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("col")], sym("tg"), [sym("and"), sym("w"), 7]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [
                            [
                                sym("sub"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("sub"), 104],
                                [sym("=="), sym("sub"), 120],
                                [sym("=="), sym("sub"), 152]
                            ],
                            [sym("tailcall"), "rt_b_vec_set", sym("col"), sym("k"), sym("v")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_err_not_vec"],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_quote_str",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x8"),
                [
                    sym("os0"),
                    [sym("-"), [sym("val->i64"), sym("s")], 2],
                    sym("slen"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8],
                    sym("extra"),
                    2,
                    sym("i"),
                    0
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("slen")],
                    [
                        sym("$x9"),
                        [sym("c"), [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16]], sym("i")]],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("c"), 34], [sym("=="), sym("c"), 92]],
                            [sym("set!"), sym("extra"), [sym("+"), sym("extra"), 1]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("slen"), sym("extra")]]],
                        [
                            sym("$x2"),
                            sym("oo"),
                            [sym("-"), [sym("val->i64"), sym("out")], 2],
                            sym("os"),
                            [sym("-"), [sym("val->i64"), sym("s")], 2],
                            sym("wp"),
                            1,
                            sym("j"),
                            0
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                        0,
                        [sym("trunc"), sym("i8"), 34]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("slen")],
                        [
                            sym("$x9"),
                            [sym("c"), [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("j")]],
                            [
                                sym("$x11"),
                                [sym("or"), [sym("=="), sym("c"), 34], [sym("=="), sym("c"), 92]],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                    sym("wp"),
                                    [sym("trunc"), sym("i8"), 92]
                                ],
                                [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1]]
                            ],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                sym("wp"),
                                [sym("trunc"), sym("i8"), sym("c")]
                            ],
                            [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1]],
                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                        sym("wp"),
                        [sym("trunc"), sym("i8"), 34]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_format_sexp",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x8"),
                [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7]],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [sym("data"), "rt_d_nil"]]],
                [
                    sym("if"),
                    [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
                    [sym("ret"), [sym("data"), "rt_d_t"]]
                ],
                [sym("if"), [sym("=="), sym("tg"), 0], [sym("tailcall"), "rt_b_number_to_string", sym("x")]],
                [sym("$x16"), [sym("=="), sym("tg"), 2], "rt_quote_str", sym("x")],
                [sym("if"), [sym("=="), sym("tg"), 3], [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]],
                [sym("if"), [sym("=="), sym("tg"), 4], [sym("ret"), [sym("data"), "rt_d_clo_str"]]],
                [sym("$x14"), [sym("=="), sym("tg"), 6], [sym("data"), "rt_d_big_str"]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 1],
                    [
                        sym("let*"),
                        [
                            [sym("hd"), sym("val"), [sym("call"), "rt_b_car", sym("x")]],
                            [sym("hs"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("hd")]],
                            [sym("acc"), sym("val"), [sym("call"), "rt_str_append2", [sym("data"), "rt_d_lparen"], sym("hs")]],
                            [sym("cur"), sym("val"), [sym("call"), "rt_b_cdr", sym("x")]]
                        ],
                        [
                            sym("while"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                            [
                                sym("let*"),
                                [
                                    [sym("eh"), sym("val"), [sym("call"), "rt_b_car", sym("cur")]],
                                    [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("eh")]],
                                    [sym("sp"), sym("val"), [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_sp"]]]
                                ],
                                [
                                    sym("$x10"),
                                    sym("acc"),
                                    [sym("call"), "rt_str_append2", sym("sp"), sym("es")],
                                    sym("cur"),
                                    [sym("call"), "rt_b_cdr", sym("cur")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("val->i64"), sym("cur")], 7],
                            [
                                sym("let*"),
                                [
                                    [sym("ds"), sym("val"), [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_dot"]]],
                                    [sym("ts"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("cur")]]
                                ],
                                [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("ds"), sym("ts")]]
                            ]
                        ],
                        [sym("tailcall"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_rparen"]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [
                            [
                                sym("sub"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                            ]
                        ],
                        [sym("$x14"), [sym("=="), sym("sub"), 216], [sym("data"), "rt_d_f64_str"]],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 104],
                            [
                                sym("let"),
                                [
                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]],
                                    [sym("acc"), sym("val"), [sym("data"), "rt_d_vec_open"]],
                                    [sym("i"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("n")],
                                    [
                                        sym("$x15"),
                                        [sym(">"), sym("i"), 0],
                                        sym("acc"),
                                        [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_sp"]]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("el"),
                                                sym("val"),
                                                [
                                                    sym("loadx"),
                                                    sym("val"),
                                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 5]],
                                                    sym("i"),
                                                    8,
                                                    16
                                                ]
                                            ],
                                            [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
                                        ],
                                        [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("acc"), sym("es")]],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                [sym("tailcall"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_rparen"]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), [sym("data"), "rt_d_obj_str"]]
            ]
        ],
        [
            sym("routine"),
            "rt_print_fd",
            [[sym("$x7"), sym("fd"), sym("argc")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
                    [sym("last"), sym("val"), [None]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 1], 0]
                    ],
                    [sym("call-void"), "rt_sb_cap_err"]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("if"),
                        [sym(">"), sym("i"), 0],
                        [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_sp"]]
                    ],
                    [
                        sym("let"),
                        [[sym("arg"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8, 0]]],
                        [sym("set!"), sym("last"), sym("arg")],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("arg")], 7], 2],
                            [sym("call-void"), "rt_write_cstr", sym("fd"), sym("arg")],
                            [
                                sym("let"),
                                [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("arg")]]],
                                [sym("call-void"), "rt_write_cstr", sym("fd"), sym("s")]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_nl"]],
                [sym("ret"), sym("last")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_print",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_print_fd", 1, sym("argc"), sym("argv")]
        ],
        [
            sym("routine"),
            "rt_b_print_err",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_print_fd", 2, sym("argc"), sym("argv")]
        ],
        [
            sym("routine"),
            "rt_b_print_str",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 1], 0]
                ],
                [sym("call-void"), "rt_sb_cap_err"]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("s")], 7], 2],
                [sym("call-void"), "rt_err_type"]
            ],
            [sym("call-void"), "rt_write_cstr", 1, sym("s")],
            [sym("call-void"), "rt_write_cstr", 1, [sym("data"), "rt_d_nl"]],
            [sym("ret"), sym("s")]
        ],
        [
            sym("routine"),
            "rt_b_print_err_str",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 1], 0]
                ],
                [sym("call-void"), "rt_sb_cap_err"]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("s")], 7], 2],
                [sym("call-void"), "rt_err_type"]
            ],
            [sym("call-void"), "rt_write_cstr", 2, sym("s")],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
            [sym("ret"), sym("s")]
        ]
    ]

# Core vector, formatting and printing routines rt_b_error_str through rt_prof_write_u00xx (part 4 of 5 of xa-air-rt-core-vec-io-routines).
# local
def xa_air_rt_core_vec_io_part_4():
    return [
        [
            sym("routine"),
            "rt_b_error_str",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("msg")], 7], 2],
                [sym("set!"), sym("msg"), [sym("data"), "rt_d_msg_error"]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("tc-load"), sym("sandbox")], 0],
                    [
                        sym("!="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 63392]], 0],
                        0
                    ]
                ],
                [sym("tailcall"), "rt_fatal_str", sym("msg")]
            ],
            [sym("tailcall"), "rt_fatal_str_ex", sym("msg"), 1]
        ],
        [
            sym("routine"),
            "rt_b_error",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("$x9"),
                [sym("av"), [sym("ptr->i64"), sym("argv")], sym("i"), 0],
                [sym("call-void"), "rt_restore_heap_regs"],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_err_pfx"]],
                [
                    sym("if"),
                    [sym("<="), sym("argc"), 0],
                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_msg_error"]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("if"),
                        [sym(">"), sym("i"), 0],
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_sp"]]
                    ],
                    [
                        sym("let"),
                        [[sym("arg"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8, 0]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("arg")], 7], 2],
                            [sym("call-void"), "rt_write_cstr", 2, sym("arg")],
                            [
                                sym("let"),
                                [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("arg")]]],
                                [sym("call-void"), "rt_write_cstr", 2, sym("s")]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
                [sym("call-void"), "rt_print_backtrace"],
                [sym("sys-void"), sym("exit_group"), 1],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_err_val",
            [[sym("arg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("if"),
                [sym("=="), [sym("and"), [sym("val->i64"), sym("arg")], 7], 2],
                [sym("tailcall"), "rt_fatal_str_ex", sym("arg"), 1]
            ],
            [sym("call-void"), "rt_restore_heap_regs"],
            [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("arg")]]],
                [sym("tailcall"), "rt_fatal_str_ex", sym("s"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_time_ns",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("ts"), sym("ptr"), [sym("alloca"), 16]]],
                [sym("$x3"), sym("ts"), 0, 0, 8, 0],
                [
                    sym("$x8"),
                    [
                        sym("_rc"),
                        [sym("sys"), sym("clock_gettime"), 1, [sym("ptr->i64"), sym("ts")]],
                        sym("sec"),
                        [sym("load"), sym("i64"), sym("ts"), 0],
                        sym("nsec"),
                        [sym("load"), sym("i64"), sym("ts"), 8],
                        sym("tot"),
                        [sym("+"), [sym("*"), sym("sec"), 1000000000], sym("nsec")]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("tot"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_wall_seconds",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("ts"), sym("ptr"), [sym("alloca"), 16]]],
                [sym("store"), sym("i64"), sym("ts"), 0, 0],
                [sym("store"), sym("i64"), sym("ts"), 8, 0],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 0, [sym("ptr->i64"), sym("ts")]]]],
                    [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), [sym("fix-word"), -8]]],
                    [
                        sym("let"),
                        [[sym("sec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 0]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">="), sym("sec"), 0],
                                [sym("=="), [sym("sar"), [sym("shl"), sym("sec"), 3], 3], sym("sec")]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("sec"), 3]]]
                        ],
                        [sym("ret"), [sym("fix-word"), -8]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_prof_write_u64",
            [[sym("$x7"), sym("fd"), sym("v")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("buf"), sym("ptr"), [sym("alloca"), 24]], [sym("$x2"), sym("pos"), 24, sym("u"), sym("v")]],
                [
                    sym("$x13"),
                    sym("u"),
                    [
                        sym("progn"),
                        [sym("set!"), sym("pos"), 23],
                        [sym("store"), sym("i8"), sym("buf"), 23, [sym("trunc"), sym("i8"), 48]]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("u"), 0],
                        [sym("set!"), sym("pos"), [sym("-"), sym("pos"), 1]],
                        [sym("$x4"), sym("buf"), sym("pos"), [sym("+"), [sym("urem"), sym("u"), 10], 48]],
                        [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_write_all",
                    sym("fd"),
                    [sym("+"), [sym("ptr->i64"), sym("buf")], sym("pos")],
                    [sym("-"), 24, sym("pos")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_prof_write_cstr_raw",
            [[sym("$x7"), sym("fd"), sym("cstr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("cstr"), 0], [sym("ret")]],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("cstr")]], [sym("n"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("n")]], 0],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [sym("call-void"), "rt_write_all", sym("fd"), sym("cstr"), sym("n")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_prof_utf8_len",
            [[sym("p"), sym("ptr")], [sym("$x7"), sym("i"), sym("b")]],
            sym("i64"),
            [
                sym("if"),
                [sym("and"), [sym(">="), sym("b"), 194], [sym("<="), sym("b"), 223]],
                [
                    sym("$x9"),
                    [sym("b1"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1]]]],
                    [
                        sym("if"),
                        [sym("and"), [sym(">="), sym("b1"), 128], [sym("<="), sym("b1"), 191]],
                        [sym("ret"), 2],
                        [sym("ret"), 0]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("and"), [sym(">="), sym("b"), 224], [sym("<="), sym("b"), 239]],
                [
                    sym("$x9"),
                    [sym("b1"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1]]]],
                    [sym("$x13"), sym("b1"), [sym("ret"), 0]],
                    [
                        sym("$x9"),
                        [sym("b2"), [sym("$x5"), sym("p"), [sym("+"), sym("i"), 2]]],
                        [sym("if"), [sym("or"), [sym("<"), sym("b2"), 128], [sym(">"), sym("b2"), 191]], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [sym("=="), sym("b"), 224],
                            [
                                sym("if"),
                                [sym("and"), [sym(">="), sym("b1"), 160], [sym("<="), sym("b1"), 191]],
                                [sym("ret"), 3],
                                [sym("ret"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("b"), 237],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("b1"), 128], [sym("<="), sym("b1"), 159]],
                                    [sym("ret"), 3],
                                    [sym("ret"), 0]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("b1"), 128], [sym("<="), sym("b1"), 191]],
                                    [sym("ret"), 3],
                                    [sym("ret"), 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("and"), [sym(">="), sym("b"), 240], [sym("<="), sym("b"), 244]],
                [
                    sym("$x9"),
                    [sym("b1"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1]]]],
                    [sym("$x13"), sym("b1"), [sym("ret"), 0]],
                    [
                        sym("$x9"),
                        [sym("b2"), [sym("$x5"), sym("p"), [sym("+"), sym("i"), 2]]],
                        [sym("if"), [sym("or"), [sym("<"), sym("b2"), 128], [sym(">"), sym("b2"), 191]], [sym("ret"), 0]],
                        [
                            sym("$x9"),
                            [sym("b3"), [sym("$x5"), sym("p"), [sym("+"), sym("i"), 3]]],
                            [sym("if"), [sym("or"), [sym("<"), sym("b3"), 128], [sym(">"), sym("b3"), 191]], [sym("ret"), 0]],
                            [
                                sym("if"),
                                [sym("=="), sym("b"), 240],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("b1"), 144], [sym("<="), sym("b1"), 191]],
                                    [sym("ret"), 4],
                                    [sym("ret"), 0]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("b"), 244],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("b1"), 128], [sym("<="), sym("b1"), 143]],
                                        [sym("ret"), 4],
                                        [sym("ret"), 0]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("b1"), 128], [sym("<="), sym("b1"), 191]],
                                        [sym("ret"), 4],
                                        [sym("ret"), 0]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_prof_write_u00xx",
            [[sym("$x7"), sym("fd"), sym("b")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("buf"), sym("ptr"), [sym("alloca"), 8]],
                    [
                        sym("$x2"),
                        sym("hi"),
                        [sym("and"), [sym("shr"), sym("b"), 4], 15],
                        sym("lo"),
                        [sym("and"), sym("b"), 15],
                        sym("hc"),
                        [sym("if"), [sym("<"), sym("hi"), 10], [sym("+"), sym("hi"), 48], [sym("+"), sym("hi"), 87]],
                        sym("lc"),
                        [sym("if"), [sym("<"), sym("lo"), 10], [sym("+"), sym("lo"), 48], [sym("+"), sym("lo"), 87]]
                    ]
                ],
                [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 92]],
                [sym("$x4"), sym("buf"), 1, 117],
                [sym("$x4"), sym("buf"), 2, 48],
                [sym("$x4"), sym("buf"), 3, 48],
                [sym("$x4"), sym("buf"), 4, sym("hc")],
                [sym("$x4"), sym("buf"), 5, sym("lc")],
                [sym("call-void"), "rt_write_all", sym("fd"), [sym("ptr->i64"), sym("buf")], 6]
            ]
        ]
    ]

# Core vector, formatting and printing routines rt_prof_write_json_cstr through rt_cli_env_telemetry (part 5 of 5 of xa-air-rt-core-vec-io-routines).
# local
def xa_air_rt_core_vec_io_part_5():
    return [
        [
            sym("routine"),
            "rt_prof_write_json_cstr",
            [[sym("$x7"), sym("fd"), sym("cstr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("cstr"), 0], [sym("ret")]],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("cstr")]], [sym("$x2"), sym("start"), 0, sym("i"), 0]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("$x9"),
                        [sym("b"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]]],
                        [sym("if"), [sym("=="), sym("b"), 0], [sym("break")]],
                        [
                            sym("if"),
                            [sym(">="), sym("b"), 128],
                            [
                                sym("$x9"),
                                [sym("k"), [sym("call"), "rt_prof_utf8_len", sym("p"), sym("i"), sym("b")]],
                                [
                                    sym("if"),
                                    [sym(">"), sym("k"), 0],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("k")]],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym(">"), sym("i"), sym("start")],
                                            [
                                                sym("call-void"),
                                                "rt_write_all",
                                                sym("fd"),
                                                [sym("+"), sym("cstr"), sym("start")],
                                                [sym("-"), sym("i"), sym("start")]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_profj_ufffd"]],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                        [sym("set!"), sym("start"), sym("i")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("b"), 34],
                                    [sym("=="), sym("b"), 92],
                                    [sym("<"), sym("b"), 32],
                                    [sym("=="), sym("b"), 127]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym(">"), sym("i"), sym("start")],
                                        [
                                            sym("call-void"),
                                            "rt_write_all",
                                            sym("fd"),
                                            [sym("+"), sym("cstr"), sym("start")],
                                            [sym("-"), sym("i"), sym("start")]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("b"), 34],
                                        [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_profj_esc_q"]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("b"), 92],
                                            [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_profj_esc_bs"]],
                                            [sym("call-void"), "rt_prof_write_u00xx", sym("fd"), sym("b")]
                                        ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                    [sym("set!"), sym("start"), sym("i")]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("i"), sym("start")],
                    [
                        sym("call-void"),
                        "rt_write_all",
                        sym("fd"),
                        [sym("+"), sym("cstr"), sym("start")],
                        [sym("-"), sym("i"), sym("start")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_print_profile",
            [[sym("json_flag"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("$x9"),
                [sym("tab"), [sym("sym-addr"), "xa_prof_table"], sym("emitted"), 0, sym("top"), 0],
                [
                    sym("$x13"),
                    sym("json_flag"),
                    [
                        sym("progn"),
                        [sym("$x13"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0], [sym("ret")]],
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_prof_hdr"]]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_hdr"]],
                        [
                            sym("$x13"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_end"]],
                                [sym("ret")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("top"), 25],
                    [
                        sym("$x9"),
                        [sym("cur"), sym("tab"), sym("best_p"), 0, sym("best_cyc"), 0],
                        [
                            sym("while"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], 0],
                            [
                                sym("$x9"),
                                [
                                    sym("calls"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8],
                                    sym("cyc"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]
                                ],
                                [
                                    sym("$x11"),
                                    [
                                        sym("and"),
                                        [sym("u>"), sym("calls"), 0],
                                        [sym("or"), [sym("=="), sym("best_p"), 0], [sym("u>"), sym("cyc"), sym("best_cyc")]]
                                    ],
                                    [sym("$x10"), sym("best_p"), sym("cur"), sym("best_cyc"), sym("cyc")]
                                ]
                            ],
                            [sym("$x23"), sym("cur"), 24]
                        ],
                        [sym("$x13"), sym("best_p"), [sym("break")]],
                        [
                            sym("$x9"),
                            [
                                sym("nm"),
                                [sym("$x6"), sym("best_p"), 0],
                                sym("calls"),
                                [sym("$x6"), sym("best_p"), 8],
                                sym("cyc"),
                                [sym("$x6"), sym("best_p"), 16]
                            ],
                            [
                                sym("$x13"),
                                sym("json_flag"),
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_prof_at"]],
                                    [sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("nm")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_prof_calls"]],
                                    [sym("call-void"), "rt_prof_write_u64", 2, sym("calls")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_prof_cyc"]],
                                    [sym("call-void"), "rt_prof_write_u64", 2, sym("cyc")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym(">"), sym("emitted"), 0],
                                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_comma"]]
                                    ],
                                    [sym("$x23"), sym("emitted"), 1],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_fn"]],
                                    [sym("call-void"), "rt_prof_write_json_cstr", 2, sym("nm")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_calls"]],
                                    [sym("call-void"), "rt_prof_write_u64", 2, sym("calls")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_cyc"]],
                                    [sym("call-void"), "rt_prof_write_u64", 2, sym("cyc")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_rbrace"]]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("best_p")], 8, 0],
                            [sym("$x23"), sym("top"), 1]
                        ]
                    ]
                ],
                [
                    sym("$x12"),
                    sym("json_flag"),
                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_end"]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_print_profile_empty",
            [[sym("json_flag"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("$x12"),
                sym("json_flag"),
                [
                    sym("progn"),
                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_hdr"]],
                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_end"]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_env_prefix_eq1",
            [[sym("ent"), sym("i64")], [sym("pfx_s"), sym("val")], [sym("plen"), sym("i64")]],
            sym("i64"),
            [
                sym("let"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("ent")]],
                    [
                        sym("pp"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("pfx_s")], 2], 16]]
                    ],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("plen")],
                    [sym("$x14"), [sym("!="), [sym("$x5"), sym("ep"), sym("i")], [sym("$x5"), sym("pp"), sym("i")]], 0],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("$x5"), sym("ep"), sym("plen")], 49],
                        [sym("=="), [sym("$x5"), sym("ep"), [sym("+"), sym("plen"), 1]], 0]
                    ],
                    [sym("ret"), 1],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_env_telemetry",
            None,
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("envp"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0],
                    sym("flags"),
                    0,
                    sym("idx"),
                    0
                ],
                [sym("if"), [sym("=="), sym("envp"), 0], [sym("ret"), 0]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("ent"),
                                sym("i64"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("envp")], sym("idx"), 8, 0]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("ent"), 0], [sym("break")]],
                        [
                            sym("$x11"),
                            [sym("=="), [sym("$x5"), [sym("i64->ptr"), sym("ent")], 0], 65],
                            [
                                sym("$x12"),
                                [sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), [sym("data"), "rt_d_env_gcstats"], 15],
                                [sym("set!"), sym("flags"), [sym("or"), sym("flags"), 1]]
                            ],
                            [
                                sym("$x12"),
                                [sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), [sym("data"), "rt_d_env_profjson"], 19],
                                [sym("set!"), sym("flags"), [sym("or"), sym("flags"), 2]]
                            ],
                            [
                                sym("$x12"),
                                [sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), [sym("data"), "rt_d_env_noavx2"], 14],
                                [sym("set!"), sym("flags"), [sym("or"), sym("flags"), 4]]
                            ]
                        ],
                        [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]]
                    ]
                ],
                [sym("ret"), sym("flags")]
            ]
        ]
    ]

# Returns M4a core vector ops, f64 boxing, polymorphic len/at/put stubs, S-exp formatter, print, and error routines.
# Raw compacted core vector/formatting/printing routines.
# local
def xa_air_rt_core_vec_io_raw():
    __th_1 = xa_air_rt_core_vec_io_part_5()
    __th_2 = xa_append_fast(xa_air_rt_core_vec_io_part_4(), __th_1)
    __th_3 = xa_append_fast(xa_air_rt_core_vec_io_part_3(), __th_2)
    __th_4 = xa_append_fast(xa_air_rt_core_vec_io_part_2(), __th_3)
    return xa_append_fast(xa_air_rt_core_vec_io_part_1(), __th_4)

# Public export assembling core vector/formatting/printing routines (eagerly expanded).
def xa_air_rt_core_vec_io_routines():
    return xa_air_rt_w1n_expand_list(xa_air_rt_core_vec_io_raw(), None, xa_air_rt_w1n_stmpl(), None)

# Lazy core vector/formatting/printing routines keeping compacted bodies unexpanded until reachable.
def xa_air_rt_core_vec_io_routines_lazy():
    return xa_air_rt_w1n_lazy_list(xa_air_rt_core_vec_io_raw(), sym("w2p"), None, None)

