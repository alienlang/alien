# [Alien pure view (python) | 26 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Compact Wave 2 parallel lock, channel, and codec routines (part 1).
# local
def xa_air_rt_w2p_lock_g_1():
    return [[
        sym("routine"),
        "rt_spin_lock",
        [[sym("lock_ptr"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
            sym("let"),
            [[sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("lock_ptr")]]],
            [sym("if"), [sym("=="), [sym("xchg"), sym("i64"), sym("lp"), 0, 1], 0], [sym("ret")]],
            [
                sym("while"),
                [sym("=="), 1, 1],
                [sym("while"), [sym("!="), [sym("load-acq"), sym("i64"), sym("lp"), 0], 0], [sym("spin-hint")]],
                [sym("if"), [sym("=="), [sym("xchg"), sym("i64"), sym("lp"), 0, 1], 0], [sym("ret")]]
            ]
        ]
    ], [
        sym("routine"),
        "rt_spin_unlock",
        [[sym("lock_ptr"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("lock_ptr")], 0, 0]
    ], [
        sym("routine"),
        "rt_w2p_tc_lock_set",
        [[sym("bit"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432]]]],
            [
                sym("store"),
                sym("i64"),
                sym("lp"),
                0,
                [sym("or"), [sym("load"), sym("i64"), sym("lp"), 0], sym("bit")]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w2p_tc_lock_clr",
        [[sym("bit"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432]]]],
            [
                sym("store"),
                sym("i64"),
                sym("lp"),
                0,
                [sym("and"), [sym("load"), sym("i64"), sym("lp"), 0], [sym("xor"), -1, sym("bit")]]
            ]
        ]
    ], [sym("routine"), "rt_perm_alloc_try", [[sym("nbytes"), sym("i64")]], sym("i64"), [sym("if"), [sym("u>"), sym("nbytes"), 536870912], [sym("ret"), 0]], [
        sym("$x8"),
        [
            sym("sz"),
            [sym("if"), [sym("<="), sym("nbytes"), 0], 8, [sym("and"), [sym("+"), sym("nbytes"), 7], -8]],
            sym("tc"),
            [sym("tc-load"), sym("base")],
            sym("sb"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0]
        ],
        [
            sym("if"),
            [sym("and"), [sym("!="), sym("sb"), 2], [sym("u<="), sym("sz"), 4096]],
            [
                sym("$x9"),
                [
                    sym("tp"),
                    [sym("$x6"), [sym("+"), sym("tc"), 69936], 0],
                    sym("te"),
                    [sym("$x6"), [sym("+"), sym("tc"), 69944], 0]
                ],
                [
                    sym("$x11"),
                    [
                        sym("and"),
                        [sym("u<="), sym("tp"), sym("te")],
                        [sym("u<="), sym("sz"), [sym("-"), sym("te"), sym("tp")]]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 69936]],
                        0,
                        [sym("+"), sym("tp"), sym("sz")]
                    ],
                    [sym("ret"), sym("tp")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("laddr"), sym("i64"), [sym("sym-addr"), "rt_perm_lock"]],
                        [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("laddr")]],
                        [sym("tlp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432]]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("xchg"), sym("i64"), sym("lp"), 0, 1], 0],
                        [sym("call-void"), "rt_spin_lock", sym("laddr")]
                    ],
                    [sym("store"), sym("i64"), sym("tlp"), 0, [sym("or"), [sym("load"), sym("i64"), sym("tlp"), 0], 1]],
                    [
                        sym("let*"),
                        [
                            [sym("pp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]]],
                            [sym("pe_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]]],
                            [
                                sym("$x2"),
                                sym("p"),
                                [sym("load"), sym("i64"), sym("pp_addr"), 0],
                                sym("pend"),
                                [sym("load"), sym("i64"), sym("pe_addr"), 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), [sym("+"), sym("p"), 32768], sym("pend")],
                            [
                                sym("let"),
                                [[sym("hp_i"), sym("i64"), 0], [sym("slab_sz"), sym("i64"), 8388608]],
                                [
                                    sym("impl"),
                                    [sym("static"), [sym("progn")]],
                                    [
                                        sym("portable"),
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("hp_i"), [sym("sym-addr"), "rt_perm_chunk_head"]],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hp_i")], 0], 0],
                                                [sym("set!"), sym("slab_sz"), 65536]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("$x9"),
                                    [sym("m"), [sym("sys"), sym("mmap"), 0, sym("slab_sz"), 3, 34, -1, 0]],
                                    [
                                        sym("$x11"),
                                        [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            sym("tlp"),
                                            0,
                                            [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0], -2]
                                        ],
                                        [sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                                        [sym("ret"), 0]
                                    ],
                                    [
                                        sym("impl"),
                                        [
                                            sym("static"),
                                            [sym("$x10"), sym("p"), sym("m"), sym("pend"), [sym("+"), sym("m"), sym("slab_sz")]],
                                            [sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                                        ],
                                        [
                                            sym("portable"),
                                            [
                                                sym("let"),
                                                [[sym("hp_addr"), sym("ptr"), [sym("i64->ptr"), sym("hp_i")]]],
                                                [
                                                    sym("$x3"),
                                                    [sym("i64->ptr"), sym("m")],
                                                    0,
                                                    [sym("load"), sym("i64"), sym("hp_addr"), 0],
                                                    8,
                                                    sym("slab_sz")
                                                ],
                                                [sym("store"), sym("i64"), sym("hp_addr"), 0, sym("m")]
                                            ],
                                            [sym("$x10"), sym("p"), [sym("+"), sym("m"), 16], sym("pend"), [sym("+"), sym("m"), sym("slab_sz")]],
                                            [sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), sym("pp_addr"), 0, [sym("+"), sym("p"), 32768]],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("tlp"),
                            0,
                            [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0], -2]
                        ],
                        [sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 69936]],
                            0,
                            [sym("+"), sym("p"), sym("sz")]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 69944]],
                            0,
                            [sym("+"), sym("p"), 32768]
                        ],
                        [sym("ret"), sym("p")]
                    ]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("sb"), 2],
            [
                sym("$x8"),
                [
                    sym("cur_hp"),
                    [sym("hp-get")],
                    sym("sbhp"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0],
                    sym("used"),
                    [sym("if"), [sym("u>"), sym("cur_hp"), sym("sbhp")], [sym("-"), sym("cur_hp"), sym("sbhp")], 0],
                    sym("mlft"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("used"), sym("mlft")],
                        [sym("u>"), sym("sz"), [sym("-"), sym("mlft"), sym("used")]]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), 0]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("nrem"),
                        [sym("-"), [sym("-"), sym("mlft"), sym("used")], sym("sz")],
                        sym("orig_hl"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0],
                        sym("avail"),
                        [
                            sym("if"),
                            [sym("u>="), sym("orig_hl"), sym("cur_hp")],
                            [sym("-"), sym("orig_hl"), sym("cur_hp")],
                            0
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, sym("nrem")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("cur_hp")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("cur_hp")],
                    [
                        sym("hl-set"),
                        [
                            sym("if"),
                            [sym("u<"), sym("nrem"), sym("avail")],
                            [sym("+"), sym("cur_hp"), sym("nrem")],
                            sym("orig_hl")
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("let*"),
            [
                [sym("laddr"), sym("i64"), [sym("sym-addr"), "rt_perm_lock"]],
                [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("laddr")]],
                [sym("tlp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432]]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("xchg"), sym("i64"), sym("lp"), 0, 1], 0],
                [sym("call-void"), "rt_spin_lock", sym("laddr")]
            ],
            [sym("store"), sym("i64"), sym("tlp"), 0, [sym("or"), [sym("load"), sym("i64"), sym("tlp"), 0], 1]],
            [
                sym("let*"),
                [
                    [sym("pp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]]],
                    [sym("pe_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]]],
                    [
                        sym("$x2"),
                        sym("p"),
                        [sym("load"), sym("i64"), sym("pp_addr"), 0],
                        sym("pend"),
                        [sym("load"), sym("i64"), sym("pe_addr"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), [sym("+"), sym("p"), sym("sz")], sym("pend")],
                    [
                        sym("$x8"),
                        [
                            sym("need"),
                            [sym("+"), sym("sz"), 16],
                            sym("chunk"),
                            [
                                sym("if"),
                                [sym("u<"), sym("need"), 8388608],
                                8388608,
                                [sym("and"), [sym("+"), sym("need"), 4095], -4096]
                            ],
                            sym("m"),
                            [sym("sys"), sym("mmap"), 0, sym("chunk"), 3, 34, -1, 0]
                        ],
                        [
                            sym("$x11"),
                            [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("tlp"),
                                0,
                                [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0], -2]
                            ],
                            [sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                            [sym("ret"), 0]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("static"),
                                [sym("set!"), sym("p"), sym("m")],
                                [sym("set!"), sym("pend"), [sym("+"), sym("m"), sym("chunk")]],
                                [sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("let"),
                                    [[sym("hp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]]]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("m")],
                                        0,
                                        [sym("load"), sym("i64"), sym("hp_addr"), 0]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, sym("chunk")],
                                    [sym("store"), sym("i64"), sym("hp_addr"), 0, sym("m")]
                                ],
                                [sym("set!"), sym("p"), [sym("+"), sym("m"), 16]],
                                [sym("set!"), sym("pend"), [sym("+"), sym("m"), sym("chunk")]],
                                [sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                            ]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), sym("pp_addr"), 0, [sym("+"), sym("p"), sym("sz")]],
                [
                    sym("store"),
                    sym("i64"),
                    sym("tlp"),
                    0,
                    [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0], -2]
                ],
                [sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                [sym("ret"), sym("p")]
            ]
        ]
    ]], [
        sym("routine"),
        "rt_perm_alloc",
        [[sym("nbytes"), sym("i64")]],
        sym("i64"),
        [
            sym("if"),
            [sym("u>"), sym("nbytes"), 536870912],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0]]
        ],
        [
            sym("$x9"),
            [sym("p"), [sym("call"), "rt_perm_alloc_try", sym("nbytes")]],
            [
                sym("if"),
                [sym("=="), sym("p"), 0],
                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
            ],
            [sym("ret"), sym("p")]
        ]
    ], [
        sym("routine"),
        "rt_w2p_alloc_local_id",
        None,
        sym("i64"),
        [
            sym("let"),
            [[sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_next_local_id"]]]],
            [
                sym("while"),
                [sym("=="), 1, 1],
                [
                    sym("$x8"),
                    [
                        sym("cur"),
                        [sym("load-acq"), sym("i64"), sym("ap"), 0],
                        sym("base"),
                        [sym("if"), [sym("<"), sym("cur"), 2], 2, sym("cur")],
                        sym("nxt"),
                        [sym("+"), sym("base"), 1]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("ap"), 0, sym("cur"), sym("nxt")],
                        [sym("if"), sym("ok"), [sym("ret"), sym("base")]]
                    ]
                ]
            ],
            [sym("ret"), 0]
        ]
    ], [
        sym("routine"),
        "rt_w2p_semi_sz",
        None,
        sym("i64"),
        [
            sym("$x9"),
            [sym("s"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]], 0]],
            [sym("ret"), [sym("if"), [sym("<="), sym("s"), 0], 33554432, sym("s")]]
        ]
    ]]

# Compact Wave 2 parallel lock, channel, and codec routines (part 2).
# local
def xa_air_rt_w2p_lock_g_2():
    return [
        [
            sym("routine"),
            "rt_w2p_sym_find_range",
            [
                [
                    sym("$x7"),
                    sym("cur_in"),
                    sym("stop"),
                    sym("src_bytes"),
                    sym("slen"),
                    sym("h"),
                    sym("downcase_src")
                ]
            ],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("m80"),
                    -9187201950435737472,
                    sym("c3f"),
                    4557430888798830399,
                    sym("c25"),
                    2676586395008836901,
                    sym("cur"),
                    sym("cur_in")
                ],
                [
                    sym("while"),
                    [sym("and"), [sym("!="), sym("cur"), 0], [sym("!="), sym("cur"), sym("stop")]],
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
                                    [sym("sb"), [sym("+"), sym("no"), 16], sym("k"), 0, sym("ok"), 1],
                                    [
                                        sym("while"),
                                        [sym("<="), [sym("+"), sym("k"), 8], sym("slen")],
                                        [
                                            sym("$x9"),
                                            [
                                                sym("q1"),
                                                [sym("$x6"), [sym("+"), sym("src_bytes"), sym("k")], 0],
                                                sym("q2"),
                                                [sym("$x6"), [sym("+"), sym("sb"), sym("k")], 0]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("q1"), sym("q2")],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("!="), sym("downcase_src"), 0],
                                                        [sym("=="), [sym("and"), sym("q1"), sym("m80")], 0]
                                                    ],
                                                    [
                                                        sym("$x9"),
                                                        [
                                                            sym("up"),
                                                            [
                                                                sym("and"),
                                                                [sym("xor"), [sym("+"), sym("q1"), sym("c3f")], [sym("+"), sym("q1"), sym("c25")]],
                                                                sym("m80")
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), [sym("or"), sym("q1"), [sym("shr"), sym("up"), 2]], sym("q2")],
                                                            [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("$x13"),
                                                        sym("downcase_src"),
                                                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]],
                                                        [sym("break")]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                    ],
                                    [
                                        sym("$x12"),
                                        sym("ok"),
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("slen")],
                                            [
                                                sym("$x9"),
                                                [
                                                    sym("c1"),
                                                    [sym("$x5"), [sym("i64->ptr"), sym("src_bytes")], sym("k")],
                                                    sym("c2"),
                                                    [sym("$x5"), [sym("i64->ptr"), sym("sb")], sym("k")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("c1"), sym("c2")],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("=="), sym("downcase_src"), 0],
                                                            [sym("u>="), [sym("-"), sym("c1"), 65], 26],
                                                            [sym("!="), [sym("+"), sym("c1"), 32], sym("c2")]
                                                        ],
                                                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                                    ]
                                                ],
                                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym("!="), sym("ok"), 0], [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3]]]]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                ],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_sym_find_bucket",
            [[sym("$x7"), sym("bkt"), sym("src_bytes"), sym("slen"), sym("h"), sym("downcase_src")]],
            sym("val"),
            [
                sym("$x8"),
                [
                    sym("bkts"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                    sym("cur"),
                    [
                        sym("load-acq"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3]]],
                        0
                    ]
                ],
                [
                    sym("tailcall"),
                    "rt_w2p_sym_find_range",
                    sym("cur"),
                    0,
                    sym("src_bytes"),
                    sym("slen"),
                    sym("h"),
                    sym("downcase_src")
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_copy_lower",
            [[sym("$x7"), sym("dst"), sym("buf"), sym("slen")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("$x9"),
                [
                    sym("m80"),
                    -9187201950435737472,
                    sym("c3f"),
                    4557430888798830399,
                    sym("c25"),
                    2676586395008836901,
                    sym("j"),
                    0
                ],
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("j"), 8], sym("slen")],
                    [
                        sym("$x9"),
                        [sym("w"), [sym("$x6"), [sym("+"), sym("buf"), sym("j")], 0]],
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
                                    [sym("i64->ptr"), [sym("+"), sym("dst"), sym("j")]],
                                    0,
                                    [sym("or"), sym("w"), [sym("shr"), sym("up"), 2]]
                                ]
                            ],
                            [
                                sym("$x9"),
                                [sym("e8"), [sym("+"), sym("j"), 8], sym("k"), sym("j")],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("e8")],
                                    [
                                        sym("$x9"),
                                        [
                                            sym("c"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("k")]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("u<"), [sym("-"), sym("c"), 65], 26],
                                            [sym("set!"), sym("c"), [sym("+"), sym("c"), 32]]
                                        ],
                                        [sym("$x4"), [sym("i64->ptr"), sym("dst")], sym("k"), sym("c")],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 8]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("j"), sym("slen")],
                    [
                        sym("$x9"),
                        [sym("c"), [sym("$x5"), [sym("i64->ptr"), sym("buf")], sym("j")]],
                        [
                            sym("if"),
                            [sym("u<"), [sym("-"), sym("c"), 65], 26],
                            [sym("set!"), sym("c"), [sym("+"), sym("c"), 32]]
                        ],
                        [sym("$x4"), [sym("i64->ptr"), sym("dst")], sym("j"), sym("c")],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_perm_sym_str_ptr",
            [[sym("$x7"), sym("buf"), sym("slen")]],
            sym("i64"),
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("stot"),
                        [sym("and"), [sym("+"), [sym("+"), 16, sym("slen")], 8], -8],
                        sym("sp"),
                        [sym("call"), "rt_perm_alloc", sym("stot")]
                    ],
                    [sym("spp"), sym("ptr"), [sym("i64->ptr"), sym("sp")]]
                ],
                [sym("if"), [sym("=="), sym("sp"), 0], [sym("ret"), 0]],
                [sym("$x3"), sym("spp"), 0, [sym("$x28"), sym("stot"), 8, 16], 8, sym("slen")],
                [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16], sym("buf"), sym("slen")],
                [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("sp"), 16]], sym("slen"), 0],
                [sym("ret"), sym("sp")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_perm_sym_str",
            [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
            sym("i64"),
            [
                sym("$x9"),
                [sym("os3"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                [sym("tailcall"), "rt_w2p_perm_sym_str_ptr", [sym("+"), sym("os3"), 16], sym("slen")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_perm_alloc_sym",
            [[sym("tot"), sym("i64")]],
            sym("i64"),
            [
                sym("if"),
                [sym("u<="), sym("tot"), 64],
                [
                    sym("$x8"),
                    [
                        sym("tc"),
                        [sym("tc-load"), sym("base")],
                        sym("sb"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("sb"), 2],
                        [
                            sym("$x8"),
                            [
                                sym("tp"),
                                [sym("$x6"), [sym("+"), sym("tc"), 69936], 0],
                                sym("te"),
                                [sym("$x6"), [sym("+"), sym("tc"), 69944], 0],
                                sym("ap"),
                                [sym("and"), [sym("+"), sym("tp"), 63], -64]
                            ],
                            [
                                sym("$x11"),
                                [sym("and"), [sym("u>="), sym("ap"), sym("tp")], [sym("u<="), [sym("+"), sym("ap"), 64], sym("te")]],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69936]],
                                    0,
                                    [sym("+"), sym("ap"), 64]
                                ],
                                [sym("ret"), sym("ap")]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_perm_alloc", sym("tot")]
        ]
    ]

# Compact Wave 2 parallel lock, channel, and codec routines (part 3).
# local
def xa_air_rt_w2p_lock_g_3():
    return [[
        sym("routine"),
        "rt_intern_buf_miss",
        [[sym("$x7"), sym("buf"), sym("n"), sym("bkt"), sym("h")]],
        sym("->"),
        [sym("val")],
        [
            sym("$x12"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
            [
                sym("$x8"),
                [
                    sym("bkts"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                    sym("slot_a"),
                    [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3]],
                    sym("head0"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0]
                ],
                [
                    sym("$x12"),
                    sym("head0"),
                    [
                        sym("let"),
                        [
                            [
                                sym("found"),
                                sym("val"),
                                [sym("call"), "rt_w2p_sym_find_range", sym("head0"), 0, sym("buf"), sym("n"), sym("h"), 1]
                            ]
                        ],
                        [sym("if"), [sym("!="), [sym("val->i64"), sym("found")], 7], [sym("ret"), sym("found")]]
                    ]
                ],
                [
                    sym("$x8"),
                    [
                        sym("stot"),
                        [sym("and"), [sym("+"), [sym("+"), 16, sym("n")], 8], -8],
                        sym("np"),
                        [sym("call"), "rt_w2p_perm_alloc_sym", [sym("+"), 32, sym("stot")]]
                    ],
                    [sym("if"), [sym("=="), sym("np"), 0], [sym("ret"), [None]]],
                    [
                        sym("$x9"),
                        [sym("sp"), [sym("+"), sym("np"), 32]],
                        [sym("$x3"), [sym("i64->ptr"), sym("sp")], 0, [sym("$x28"), sym("stot"), 8, 16], 8, sym("n")],
                        [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16], sym("buf"), sym("n")],
                        [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("sp"), 16]], sym("n"), 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 0, 8216],
                        [
                            sym("store"),
                            sym("val"),
                            [sym("i64->ptr"), sym("np")],
                            8,
                            [sym("i64->val"), [sym("or"), sym("sp"), 2]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 16, sym("h")],
                        [
                            sym("$x9"),
                            [sym("head"), sym("head0"), sym("checked"), sym("head0")],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("if"),
                                    [sym("!="), sym("head"), sym("checked")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("f2"),
                                                sym("val"),
                                                [
                                                    sym("call"),
                                                    "rt_w2p_sym_find_range",
                                                    sym("head"),
                                                    sym("checked"),
                                                    sym("buf"),
                                                    sym("n"),
                                                    sym("h"),
                                                    1
                                                ]
                                            ]
                                        ],
                                        [sym("$x14"), [sym("!="), [sym("val->i64"), sym("f2")], 7], sym("f2")],
                                        [sym("set!"), sym("checked"), sym("head")]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 24, sym("head")],
                                [
                                    sym("let-mv"),
                                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0, sym("head"), sym("np")],
                                    [sym("$x14"), sym("ok"), [sym("i64->val"), [sym("or"), sym("np"), 3]]],
                                    [sym("set!"), sym("head"), sym("old")]
                                ]
                            ]
                        ],
                        [sym("ret"), [None]]
                    ]
                ]
            ]
        ],
        [
            sym("if"),
            [sym(">"), [sym("tc-load"), sym("arena-depth")], 0],
            [
                sym("$x8"),
                [
                    sym("stot"),
                    [sym("and"), [sym("+"), [sym("+"), 16, sym("n")], 8], -8],
                    sym("np"),
                    [sym("call"), "rt_w2p_perm_alloc_sym", [sym("+"), 32, sym("stot")]]
                ],
                [sym("if"), [sym("=="), sym("np"), 0], [sym("ret"), [None]]],
                [
                    sym("let*"),
                    [
                        [sym("sp"), sym("i64"), [sym("+"), sym("np"), 32]],
                        [sym("spp"), sym("ptr"), [sym("i64->ptr"), sym("sp")]],
                        [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
                        [
                            sym("$x2"),
                            sym("bkts"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                            sym("slot_a"),
                            [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3]],
                            sym("head"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0]
                        ]
                    ],
                    [sym("$x3"), sym("spp"), 0, [sym("$x28"), sym("stot"), 8, 16], 8, sym("n")],
                    [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16], sym("buf"), sym("n")],
                    [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("sp"), 16]], sym("n"), 0],
                    [sym("store"), sym("i64"), sym("npp"), 0, 8216],
                    [sym("store"), sym("val"), sym("npp"), 8, [sym("i64->val"), [sym("or"), sym("sp"), 2]]],
                    [sym("$x3"), sym("npp"), 16, sym("h"), 24, sym("head")],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0, sym("np")],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("np"), 3]]]
                ]
            ]
        ],
        [
            sym("let"),
            [[sym("nm"), sym("val"), [sym("data"), "rt_d_empty"]]],
            [
                sym("if"),
                [sym(">"), sym("n"), 0],
                [
                    sym("if"),
                    [sym("<="), sym("n"), 512],
                    [
                        sym("let"),
                        [[sym("tmp_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]]],
                        [sym("call-void"), "rt_w2p_copy_lower", sym("tmp_i"), sym("buf"), sym("n")],
                        [sym("set!"), sym("nm"), [sym("call"), "rt_str_alloc", sym("n")]],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16]],
                            [sym("i64->ptr"), sym("tmp_i")],
                            sym("n")
                        ]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("$x9"),
                            [
                                sym("ns"),
                                [sym("tc-load"), sym("nursery-start")],
                                sym("ne"),
                                [sym("tc-load"), sym("nursery-end")],
                                sym("os"),
                                [sym("tc-load"), sym("old-start")],
                                sym("oe"),
                                [sym("tc-load"), sym("old-end")]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("ns"), 0],
                                        [sym("u>="), sym("buf"), sym("ns")],
                                        [sym("u<"), sym("buf"), sym("ne")]
                                    ],
                                    [
                                        sym("and"),
                                        [sym("!="), sym("os"), 0],
                                        [sym("u>="), sym("buf"), sym("os")],
                                        [sym("u<"), sym("buf"), sym("oe")]
                                    ]
                                ],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_intern_heap"]]
                            ]
                        ],
                        [sym("set!"), sym("nm"), [sym("call"), "rt_str_alloc", sym("n")]],
                        [
                            sym("call-void"),
                            "rt_w2p_copy_lower",
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16],
                            sym("buf"),
                            sym("n")
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                    [
                        sym("$x2"),
                        sym("slot_a"),
                        [
                            sym("+"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                            [sym("shl"), sym("bkt"), 3]
                        ],
                        sym("head"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0]
                    ]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, 8216],
                [sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                [sym("$x3"), sym("pp"), 16, sym("h"), 24, sym("head")],
                [sym("call-void"), "rt_rem_slot", [sym("+"), sym("p"), 8], [sym("val->i64"), sym("nm")]],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0, sym("p")],
                [sym("call-void"), "rt_w2p_sym_young", sym("bkt")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3]]]
            ]
        ]
    ]]

# Compact Wave 2 parallel lock, channel, and codec routines (part 4).
# local
def xa_air_rt_w2p_lock_g_4():
    return [[sym("routine"), "rt_w2p_enter_multicore", None, sym("->"), None, [
        sym("if"),
        [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
            0
        ],
        [sym("ret")]
    ], [sym("$x9"), [sym("slk"), [sym("sym-addr"), "rt_sym_lock"], sym("sb_mc"), [sym("call"), "rt_w2s_freeze_enter"]], [sym("call-void"), "rt_spin_lock", sym("slk")], [sym("call-void"), "rt_w2p_tc_lock_set", 2], [
        sym("$x11"),
        [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
            0
        ],
        [sym("call-void"), "rt_w2p_tc_lock_clr", 2],
        [sym("call-void"), "rt_spin_unlock", sym("slk")],
        [sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), 0]
    ], [
        sym("$x11"),
        [
            sym("and"),
            [sym("=="), [sym("tc-load"), sym("weak-sym-dirty")], 0],
            [sym("=="), [sym("tc-load"), sym("weak-sym-head")], 0]
        ],
        [
            sym("$x9"),
            [
                sym("bkts0"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                sym("poff"),
                0
            ],
            [
                sym("while"),
                [sym("<"), sym("poff"), 131072],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bkts0"), sym("poff")]]]],
                    [sym("store"), sym("i64"), sym("p"), 0, [sym("load"), sym("i64"), sym("p"), 0]]
                ],
                [sym("$x23"), sym("poff"), 4096]
            ]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0, 1],
        [sym("call-void"), "rt_w2p_tc_lock_clr", 2],
        [sym("call-void"), "rt_spin_unlock", sym("slk")],
        [sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), [sym("call"), "rt_w2s_freeze_chain_gc"]]
    ], [
        sym("$x9"),
        [
            sym("bkts"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
            sym("ns"),
            [sym("tc-load"), sym("nursery-start")],
            sym("ne"),
            [sym("tc-load"), sym("nursery-end")],
            sym("os"),
            [sym("tc-load"), sym("old-start")],
            sym("oe"),
            [sym("tc-load"), sym("old-end")],
            sym("need_gc"),
            0,
            sym("bkt"),
            0
        ],
        [
            sym("while"),
            [sym("<"), sym("bkt"), 16384],
            [
                sym("$x8"),
                [
                    sym("pa"),
                    [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3]],
                    sym("cur"),
                    [sym("$x6"), sym("pa"), 0]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x2"),
                                sym("nxt"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24],
                                sym("h"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]
                            ],
                            [
                                sym("in_n"),
                                sym("b1"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("ns"), 0],
                                    [sym("u>="), sym("cur"), sym("ns")],
                                    [sym("u<"), sym("cur"), sym("ne")]
                                ]
                            ],
                            [
                                sym("in_o"),
                                sym("b1"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("os"), 0],
                                    [sym("u>="), sym("cur"), sym("os")],
                                    [sym("u<"), sym("cur"), sym("oe")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), sym("in_n"), sym("in_o")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("$x2"),
                                        sym("nv"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8],
                                        sym("fnv"),
                                        [sym("call"), "rt_w1s_freeze_val", sym("nv")],
                                        sym("np"),
                                        [sym("call"), "rt_perm_alloc", 32]
                                    ],
                                    [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]]
                                ],
                                [
                                    sym("$x12"),
                                    sym("np"),
                                    [
                                        sym("progn"),
                                        [sym("$x3"), sym("npp"), 0, 8216, 8, sym("fnv"), 16, sym("h"), 24, sym("nxt")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0, sym("np")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, [sym("or"), sym("np"), 1]],
                                        [sym("$x10"), sym("pa"), [sym("+"), sym("np"), 24], sym("need_gc"), 1]
                                    ],
                                    [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24]]
                                ]
                            ],
                            [
                                sym("$x8"),
                                [
                                    sym("nv"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8],
                                    sym("fnv"),
                                    [sym("call"), "rt_w1s_freeze_val", sym("nv")]
                                ],
                                [
                                    sym("$x11"),
                                    [sym("!="), sym("fnv"), sym("nv")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8, sym("fnv")],
                                    [sym("set!"), sym("need_gc"), 1]
                                ],
                                [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24]]
                            ]
                        ],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ],
            [sym("$x23"), sym("bkt"), 1]
        ],
        [
            sym("$x9"),
            [sym("wcur"), [sym("tc-load"), sym("weak-sym-head")]],
            [
                sym("while"),
                [sym("!="), sym("wcur"), 0],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("nxt"),
                            [sym("$x6"), sym("wcur"), 24],
                            sym("h"),
                            [sym("$x6"), sym("wcur"), 16],
                            sym("wbkt"),
                            [sym("and"), sym("h"), 16383]
                        ],
                        [
                            sym("in_n"),
                            sym("b1"),
                            [
                                sym("and"),
                                [sym("!="), sym("ns"), 0],
                                [sym("u>="), sym("wcur"), sym("ns")],
                                [sym("u<"), sym("wcur"), sym("ne")]
                            ]
                        ],
                        [
                            sym("in_o"),
                            sym("b1"),
                            [
                                sym("and"),
                                [sym("!="), sym("os"), 0],
                                [sym("u>="), sym("wcur"), sym("os")],
                                [sym("u<"), sym("wcur"), sym("oe")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), sym("in_n"), sym("in_o")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("$x2"),
                                    sym("nv"),
                                    [sym("$x6"), sym("wcur"), 8],
                                    sym("fnv"),
                                    [sym("call"), "rt_w1s_freeze_val", sym("nv")],
                                    sym("np"),
                                    [sym("call"), "rt_perm_alloc", 32]
                                ],
                                [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
                                [
                                    sym("head"),
                                    sym("i64"),
                                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0]
                                ]
                            ],
                            [
                                sym("$x12"),
                                sym("np"),
                                [
                                    sym("progn"),
                                    [sym("$x3"), sym("npp"), 0, 8216, 8, sym("fnv"), 16, sym("h"), 24, sym("head")],
                                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0, sym("np")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 0, [sym("or"), sym("np"), 1]],
                                    [sym("set!"), sym("need_gc"), 1]
                                ]
                            ]
                        ],
                        [
                            sym("$x8"),
                            [
                                sym("nv"),
                                [sym("$x6"), sym("wcur"), 8],
                                sym("fnv"),
                                [sym("call"), "rt_w1s_freeze_val", sym("nv")],
                                sym("head"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0]
                            ],
                            [sym("$x15"), [sym("!="), sym("fnv"), sym("nv")], sym("need_gc"), 1],
                            [sym("$x3"), [sym("i64->ptr"), sym("wcur")], 8, sym("fnv"), 24, sym("head")],
                            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0, sym("wcur")]
                        ]
                    ],
                    [sym("set!"), sym("wcur"), sym("nxt")]
                ]
            ],
            [sym("tc-store"), sym("weak-sym-head"), 0],
            [sym("call-void"), "rt_w2p_sym_young_clear"]
        ],
        [
            sym("$x9"),
            [sym("poff"), 0],
            [
                sym("while"),
                [sym("<"), sym("poff"), 131072],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bkts"), sym("poff")]]]],
                    [sym("store"), sym("i64"), sym("p"), 0, [sym("load"), sym("i64"), sym("p"), 0]]
                ],
                [sym("$x23"), sym("poff"), 4096]
            ]
        ],
        [
            sym("$x9"),
            [sym("tc_mc"), [sym("tc-load"), sym("base")]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc_mc"), 73712]], 0, -1],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc_mc"), 73720]], 0, -1]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0, 1],
        [sym("call-void"), "rt_w2p_tc_lock_clr", 2],
        [sym("call-void"), "rt_spin_unlock", sym("slk")],
        [
            sym("$x9"),
            [sym("gc_mc"), [sym("or"), [sym("call"), "rt_w2s_freeze_chain_roots"], sym("need_gc")]],
            [
                sym("$x12"),
                sym("gc_mc"),
                [sym("progn"), [sym("tc-store"), sym("is-major"), 1], [sym("call-void"), "rt_gc_entry"]]
            ],
            [sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), sym("gc_mc")]
        ]
    ]]]]

# Compact Wave 2 parallel lock, channel, and codec routines (part 5).
# local
def xa_air_rt_w2p_lock_g_5():
    return [
        [
            sym("routine"),
            "rt_w2p_alloc_thread_tc",
            [
                [
                    sym("$x7"),
                    sym("local_id"),
                    sym("kind"),
                    sym("nursery_sz"),
                    sym("stack_guard"),
                    sym("cap_base"),
                    sym("cap_bump"),
                    sym("cap_end")
                ]
            ],
            sym("i64"),
            [
                sym("$x9"),
                [sym("tc"), [sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]],
                [sym("if"), [sym("or"), [sym("<="), sym("tc"), 0], [sym("u>"), sym("tc"), -4096]], [sym("ret"), 0]],
                [
                    sym("$x9"),
                    [
                        sym("ns"),
                        0,
                        sym("ne"),
                        0,
                        sym("os"),
                        sym("cap_base"),
                        sym("oe"),
                        sym("cap_end"),
                        sym("ob"),
                        sym("cap_bump"),
                        sym("rb"),
                        0,
                        sym("rcap"),
                        0
                    ],
                    [
                        sym("$x11"),
                        [sym(">"), sym("nursery_sz"), 0],
                        [sym("set!"), sym("ns"), [sym("sys"), sym("mmap"), 0, sym("nursery_sz"), 3, 34, -1, 0]],
                        [
                            sym("$x11"),
                            [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]],
                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                            [sym("ret"), 0]
                        ],
                        [sym("set!"), sym("ne"), [sym("+"), sym("ns"), sym("nursery_sz")]],
                        [
                            sym("$x9"),
                            [sym("rbytes"), [sym("if"), [sym("=="), sym("kind"), 2], 16384, 4096]],
                            [
                                sym("$x10"),
                                sym("rcap"),
                                [sym("shr"), sym("rbytes"), 3],
                                sym("rb"),
                                [sym("sys"), sym("mmap"), 0, sym("rbytes"), 3, 34, -1, 0]
                            ],
                            [
                                sym("$x11"),
                                [sym("or"), [sym("<="), sym("rb"), 0], [sym("u>"), sym("rb"), -4096]],
                                [sym("sys-void"), sym("munmap"), sym("ns"), sym("nursery_sz")],
                                [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                [sym("ret"), 0]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
                            [
                                sym("nid"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                            ]
                        ],
                        [
                            sym("$x3"),
                            sym("tp"),
                            0,
                            sym("tc"),
                            8,
                            [sym("or"), [sym("shl"), sym("nid"), 32], [sym("and"), sym("local_id"), 4294967295]],
                            16,
                            sym("ns"),
                            24,
                            sym("ne"),
                            32,
                            sym("nursery_sz"),
                            40,
                            sym("os"),
                            48,
                            sym("oe"),
                            56,
                            sym("ob"),
                            64,
                            0,
                            72,
                            0
                        ],
                        [
                            sym("$x9"),
                            [sym("fb_nsz"), sym("nursery_sz")],
                            [
                                sym("if"),
                                [sym("<="), sym("fb_nsz"), 0],
                                [
                                    sym("$x9"),
                                    [sym("s"), [sym("call"), "rt_w2p_semi_sz"]],
                                    [sym("set!"), sym("fb_nsz"), [sym("if"), [sym("u>"), sym("s"), 2097152], 2097152, sym("s")]]
                                ]
                            ],
                            [sym("store"), sym("i64"), sym("tp"), 80, sym("fb_nsz")]
                        ],
                        [sym("$x3"), sym("tp"), 120, sym("rb"), 136, sym("rcap")],
                        [sym("store"), sym("val"), sym("tp"), 232, [None]],
                        [sym("store"), sym("val"), sym("tp"), 240, [None]],
                        [sym("store"), sym("val"), sym("tp"), 248, [None]],
                        [sym("store"), sym("val"), sym("tp"), 256, [None]],
                        [sym("$x3"), sym("tp"), 272, sym("kind"), 504, sym("stack_guard")],
                        [sym("store"), sym("val"), sym("tp"), 65480, [None]],
                        [sym("store"), sym("i64"), sym("tp"), 69648, 0],
                        [sym("ret"), sym("tc")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_dead_push",
            [[sym("$x7"), sym("sbase"), sym("ssz"), sym("tc"), sym("tid")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("$x9"),
                [sym("node"), [sym("call"), "rt_perm_alloc_try", 40]],
                [
                    sym("$x12"),
                    sym("node"),
                    [
                        sym("let"),
                        [
                            [sym("np"), sym("ptr"), [sym("i64->ptr"), sym("node")]],
                            [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_dead_thr_lock"]],
                            [sym("hd_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        [sym("$x3"), sym("np"), 0, sym("sbase"), 8, sym("ssz"), 16, sym("tc"), 24, sym("tid")],
                        [sym("call-void"), "rt_spin_lock", sym("lk")],
                        [sym("store"), sym("i64"), sym("np"), 32, [sym("load"), sym("i64"), sym("hd_addr"), 0]],
                        [sym("store"), sym("i64"), sym("hd_addr"), 0, sym("node")],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")]
                    ]
                ]
            ],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0, -1],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [sym("<"), sym("tid"), 0],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0, -1]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("if"),
                        [sym("<"), sym("tid"), 0],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0, -1]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_tid_dead_p",
            [[sym("tid"), sym("i64")]],
            sym("i64"),
            [sym("$x13"), sym("tid"), [sym("ret"), 0]],
            [
                sym("impl"),
                [sym("static"), [sym("progn")]],
                [sym("linux"), [sym("ret"), [sym("call"), "rt_pal_thread_tryjoin", sym("tid")]]]
            ],
            [
                sym("let"),
                [
                    [sym("pbuf"), sym("ptr"), [sym("alloca"), 64]],
                    [sym("pfx"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_proc_task"]]]]
                ],
                [sym("memcpy"), sym("pbuf"), sym("pfx"), 16],
                [
                    sym("let"),
                    [[sym("tmp"), sym("ptr"), [sym("alloca"), 32]], [sym("$x2"), sym("u"), sym("tid"), sym("len_d"), 0]],
                    [
                        sym("while"),
                        [sym(">"), sym("u"), 0],
                        [sym("$x4"), sym("tmp"), sym("len_d"), [sym("+"), [sym("urem"), sym("u"), 10], 48]],
                        [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]],
                        [sym("$x23"), sym("len_d"), 1]
                    ],
                    [
                        sym("let"),
                        [[sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("len_d")],
                            [
                                sym("store"),
                                sym("i8"),
                                sym("pbuf"),
                                [sym("+"), 16, sym("i")],
                                [sym("load"), sym("i8"), sym("tmp"), [sym("-"), [sym("-"), sym("len_d"), 1], sym("i")]]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("$x4"), sym("pbuf"), [sym("+"), 16, sym("len_d")], 0],
                    [
                        sym("$x9"),
                        [sym("fd"), [sym("sys"), sym("openat"), -100, [sym("ptr->i64"), sym("pbuf")], 0, 0]],
                        [
                            sym("if"),
                            [sym(">="), sym("fd"), 0],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("fd"), -2],
                            [
                                sym("$x9"),
                                [
                                    sym("dfd"),
                                    [sym("sys"), sym("openat"), -100, [sym("val->i64"), [sym("data"), "rt_d_w2p_proc_task"]], 0, 0]
                                ],
                                [
                                    sym("$x11"),
                                    [sym(">="), sym("dfd"), 0],
                                    [sym("sys-void"), sym("close"), sym("dfd")],
                                    [sym("ret"), 1]
                                ]
                            ]
                        ],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ]
    ]

# Compact Wave 2 parallel lock, channel, and codec routines (part 6).
# local
def xa_air_rt_w2p_lock_g_6():
    return [[sym("routine"), "rt_w2p_reap_dead_threads", None, sym("->"), None, [sym("attrs"), sym("noguard")], [
        sym("impl"),
        [sym("static"), [sym("progn")]],
        [sym("portable"), [sym("call-void"), "rt_lib_drain_orphans"]]
    ], [
        sym("let"),
        [
            [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_dead_thr_lock"]],
            [sym("hd_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
        ],
        [sym("$x13"), [sym("load-acq"), sym("i64"), sym("hd_addr"), 0], [sym("ret")]],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
            sym("$x9"),
            [sym("list"), [sym("load"), sym("i64"), sym("hd_addr"), 0]],
            [sym("store"), sym("i64"), sym("hd_addr"), 0, 0],
            [sym("call-void"), "rt_spin_unlock", sym("lk")],
            [
                sym("$x9"),
                [sym("keep"), 0, sym("cur"), sym("list")],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("$x9"),
                        [
                            sym("nxt"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32],
                            sym("tid"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("apple"),
                                [
                                    sym("if"),
                                    [
                                        sym("!="),
                                        [
                                            sym("load-acq"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], 192]],
                                            0
                                        ],
                                        0
                                    ],
                                    [
                                        sym("$x9"),
                                        [
                                            sym("sb"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0],
                                            sym("ssz"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8],
                                            sym("tc"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]
                                        ],
                                        [sym("call-void"), "rt_pal_thread_join", sym("tid")],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("ssz"), 0]],
                                            [sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                                        ],
                                        [sym("if"), [sym("!="), sym("tc"), 0], [sym("sys-void"), sym("munmap"), sym("tc"), 131072]]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32, sym("keep")],
                                        [sym("set!"), sym("keep"), sym("cur")]
                                    ]
                                ]
                            ],
                            [
                                sym("android"),
                                [
                                    sym("if"),
                                    [
                                        sym("!="),
                                        [
                                            sym("load-acq"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], 192]],
                                            0
                                        ],
                                        0
                                    ],
                                    [
                                        sym("$x9"),
                                        [
                                            sym("sb"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0],
                                            sym("ssz"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8],
                                            sym("tc"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]
                                        ],
                                        [sym("if"), [sym("<"), sym("tid"), 0], [sym("call-void"), "rt_pal_thread_join", sym("tid")]],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("ssz"), 0]],
                                            [sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                                        ],
                                        [sym("if"), [sym("!="), sym("tc"), 0], [sym("sys-void"), sym("munmap"), sym("tc"), 131072]]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32, sym("keep")],
                                        [sym("set!"), sym("keep"), sym("cur")]
                                    ]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("if"),
                                    [sym("!="), [sym("call"), "rt_w2p_tid_dead_p", sym("tid")], 0],
                                    [
                                        sym("$x9"),
                                        [
                                            sym("sb"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0],
                                            sym("ssz"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8],
                                            sym("tc"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("ssz"), 0]],
                                            [sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                                        ],
                                        [sym("if"), [sym("!="), sym("tc"), 0], [sym("sys-void"), sym("munmap"), sym("tc"), 131072]]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32, sym("keep")],
                                        [sym("set!"), sym("keep"), sym("cur")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [
                    sym("$x12"),
                    sym("keep"),
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_spin_lock", sym("lk")],
                        [
                            sym("$x9"),
                            [sym("tail"), sym("keep")],
                            [
                                sym("while"),
                                [sym("!="), [sym("$x6"), sym("tail"), 32], 0],
                                [sym("set!"), sym("tail"), [sym("$x6"), sym("tail"), 32]]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("tail")],
                                32,
                                [sym("load"), sym("i64"), sym("hd_addr"), 0]
                            ],
                            [sym("store"), sym("i64"), sym("hd_addr"), 0, sym("keep")]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")]
                    ]
                ]
            ]
        ]
    ]], [
        sym("routine"),
        "rt_w2p_msg_alloc",
        [[sym("cap_hint"), sym("i64")]],
        sym("i64"),
        [
            sym("if"),
            [sym("u>"), sym("cap_hint"), 67108864],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0]]
        ],
        [
            sym("$x9"),
            [
                sym("need"),
                [sym("and"), [sym("$x40"), sym("cap_hint"), 24, 4095], -4096],
                sym("nsz"),
                [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096],
                sym("nsh"),
                [sym("if"), [sym("=="), [sym("arch-id")], 1], 14, 12],
                sym("ncap"),
                [sym("if"), [sym("=="), [sym("arch-id")], 1], 64, 256]
            ],
            [
                sym("if"),
                [sym("<="), sym("need"), sym("nsz")],
                [
                    sym("let*"),
                    [
                        [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_lock"]],
                        [sym("lkp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]],
                        [sym("hd_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_head"]]],
                        [sym("cnt_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]]]
                    ],
                    [
                        sym("$x12"),
                        [sym("xchg"), sym("i64"), sym("lkp"), 0, 1],
                        [sym("call-void"), "rt_spin_lock", sym("lk")]
                    ],
                    [
                        sym("$x9"),
                        [sym("n"), [sym("load"), sym("i64"), sym("hd_a"), 0]],
                        [
                            sym("$x12"),
                            sym("n"),
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i64"),
                                    sym("hd_a"),
                                    0,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    sym("cnt_a"),
                                    0,
                                    [sym("-"), [sym("load"), sym("i64"), sym("cnt_a"), 0], 1]
                                ],
                                [sym("store-rel"), sym("i64"), sym("lkp"), 0, 0],
                                [sym("$x3"), [sym("i64->ptr"), sym("n")], 0, 0, 8, sym("nsz"), 16, 0],
                                [sym("ret"), sym("n")]
                            ]
                        ]
                    ],
                    [sym("store-rel"), sym("i64"), sym("lkp"), 0, 0],
                    [
                        sym("$x9"),
                        [
                            sym("bm"),
                            [sym("sys"), sym("mmap"), 0, 65536, 3, 34, -1, 0],
                            sym("nper"),
                            [sym("shr"), 65536, sym("nsh")]
                        ],
                        [
                            sym("$x11"),
                            [sym("and"), [sym(">"), sym("bm"), 0], [sym("u<="), sym("bm"), -4096]],
                            [
                                sym("let"),
                                [[sym("k"), sym("i64"), 1]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), [sym("-"), sym("nper"), 1]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("bm"), [sym("shl"), sym("k"), sym("nsh")]]],
                                        0,
                                        [sym("+"), sym("bm"), [sym("shl"), [sym("+"), sym("k"), 1], sym("nsh")]]
                                    ],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ]
                            ],
                            [
                                sym("$x12"),
                                [sym("xchg"), sym("i64"), sym("lkp"), 0, 1],
                                [sym("call-void"), "rt_spin_lock", sym("lk")]
                            ],
                            [
                                sym("$x9"),
                                [sym("cnt"), [sym("load"), sym("i64"), sym("cnt_a"), 0]],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("+"), sym("cnt"), [sym("-"), sym("nper"), 1]], sym("ncap")],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("bm"), [sym("-"), 65536, sym("nsz")]]],
                                            0,
                                            [sym("load"), sym("i64"), sym("hd_a"), 0]
                                        ],
                                        [sym("store"), sym("i64"), sym("hd_a"), 0, [sym("+"), sym("bm"), sym("nsz")]],
                                        [sym("store"), sym("i64"), sym("cnt_a"), 0, [sym("+"), sym("cnt"), [sym("-"), sym("nper"), 1]]],
                                        [sym("store-rel"), sym("i64"), sym("lkp"), 0, 0]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store-rel"), sym("i64"), sym("lkp"), 0, 0],
                                        [sym("sys-void"), sym("munmap"), [sym("+"), sym("bm"), sym("nsz")], [sym("-"), 65536, sym("nsz")]]
                                    ]
                                ]
                            ],
                            [sym("$x3"), [sym("i64->ptr"), sym("bm")], 0, 0, 8, sym("nsz"), 16, 0],
                            [sym("ret"), sym("bm")]
                        ]
                    ],
                    [sym("set!"), sym("need"), sym("nsz")]
                ]
            ],
            [
                sym("$x9"),
                [sym("m"), [sym("sys"), sym("mmap"), 0, sym("need"), 3, 34, -1, 0]],
                [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], [sym("ret"), 0]],
                [sym("$x3"), [sym("i64->ptr"), sym("m")], 0, 0, 8, sym("need"), 16, 0],
                [sym("ret"), sym("m")]
            ]
        ]
    ]]

# Compact Wave 2 parallel lock, channel, and codec routines (part 7).
# local
def xa_air_rt_w2p_lock_g_7():
    return [[sym("routine"), "rt_w2p_msg_free_sbins", [[sym("$x7"), sym("cur_in"), sym("end"), sym("depth")]], sym("i64"), [
        sym("if"),
        [sym("or"), [sym(">="), sym("depth"), 260], [sym("u>="), sym("cur_in"), sym("end")]],
        [sym("ret"), 0]
    ], [
        sym("$x9"),
        [
            sym("op"),
            [sym("$x5"), [sym("i64->ptr"), sym("cur_in")], 0],
            sym("cur"),
            [sym("+"), sym("cur_in"), 1]
        ],
        [sym("if"), [sym("=="), sym("op"), 0], [sym("ret"), sym("cur")]],
        [
            sym("$x14"),
            [sym("or"), [sym("=="), sym("op"), 1], [sym("=="), sym("op"), 8], [sym("=="), sym("op"), 11]],
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")], 0, [sym("+"), sym("cur"), 8]]
        ],
        [
            sym("$x11"),
            [sym("=="), sym("op"), 10],
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")], [sym("ret"), 0]],
            [
                sym("$x8"),
                [
                    sym("sv"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0],
                    sym("m"),
                    [sym("-"), [sym("-"), sym("sv"), 2], 16]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, -1], 1],
                    [
                        sym("sys-void"),
                        sym("munmap"),
                        sym("m"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]
                    ]
                ]
            ],
            [sym("ret"), [sym("+"), sym("cur"), 8]]
        ],
        [
            sym("$x11"),
            [sym("or"), [sym("=="), sym("op"), 3], [sym("=="), sym("op"), 4], [sym("=="), sym("op"), 15]],
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
            [
                sym("$x9"),
                [sym("n"), [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0], sym("p0"), [sym("+"), sym("cur"), 4]],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [sym("u>"), sym("n"), [sym("-"), sym("end"), sym("p0")]],
                        0,
                        [sym("+"), sym("p0"), sym("n")]
                    ]
                ]
            ]
        ],
        [
            sym("$x11"),
            [sym("=="), sym("op"), 2],
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 12], sym("end")], [sym("ret"), 0]],
            [
                sym("$x8"),
                [
                    sym("nl"),
                    [sym("$x29"), [sym("i64->ptr"), sym("cur")], 8],
                    sym("p0"),
                    [sym("+"), sym("cur"), 12],
                    sym("lb"),
                    [sym("shl"), sym("nl"), 2]
                ],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [sym("u>"), sym("lb"), [sym("-"), sym("end"), sym("p0")]],
                        0,
                        [sym("+"), sym("p0"), sym("lb")]
                    ]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("op"), 5],
            [
                sym("let"),
                [[sym("c"), sym("i64"), sym("cur")]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("set!"),
                        sym("c"),
                        [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("c"), 0], [sym("u>="), sym("c"), sym("end")]],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("$x5"), [sym("i64->ptr"), sym("c")], 0], 5],
                        [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]],
                        [
                            sym("ret"),
                            [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1]]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("$x11"),
            [sym("or"), [sym("=="), sym("op"), 6], [sym("=="), sym("op"), 7]],
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
            [
                sym("$x9"),
                [
                    sym("cnt"),
                    [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0],
                    sym("c"),
                    [sym("+"), sym("cur"), 4],
                    sym("i"),
                    0
                ],
                [sym("$x15"), [sym("=="), sym("op"), 7], sym("cnt"), [sym("shl"), sym("cnt"), 1]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("cnt")],
                    [
                        sym("set!"),
                        sym("c"),
                        [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1]]
                    ],
                    [sym("if"), [sym("=="), sym("c"), 0], [sym("ret"), 0]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("c")]
            ]
        ],
        [
            sym("$x11"),
            [
                sym("or"),
                [sym("=="), sym("op"), 12],
                [sym("=="), sym("op"), 21],
                [sym("=="), sym("op"), 16],
                [sym("=="), sym("op"), 17],
                [sym("=="), sym("op"), 18]
            ],
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
            [
                sym("$x8"),
                [
                    sym("cnt"),
                    [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0],
                    sym("p0"),
                    [sym("+"), sym("cur"), 4],
                    sym("eb"),
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("op"), 12], [sym("=="), sym("op"), 21]],
                        8,
                        [sym("if"), [sym("or"), [sym("=="), sym("op"), 16], [sym("=="), sym("op"), 17]], 4, 1]
                    ],
                    sym("db"),
                    [sym("*"), sym("cnt"), sym("eb")]
                ],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("p0")]],
                        0,
                        [sym("+"), sym("p0"), sym("db")]
                    ]
                ]
            ]
        ],
        [
            sym("$x11"),
            [sym("or"), [sym("=="), sym("op"), 13], [sym("=="), sym("op"), 14]],
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
            [
                sym("$x8"),
                [
                    sym("nf"),
                    [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0],
                    sym("c"),
                    [
                        sym("call"),
                        "rt_w2p_msg_free_sbins",
                        [sym("+"), sym("cur"), 4],
                        sym("end"),
                        [sym("+"), sym("depth"), 1]
                    ],
                    sym("db"),
                    [sym("shl"), sym("nf"), 3]
                ],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("c"), 0], [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("c")]]],
                        0,
                        [sym("+"), sym("c"), sym("db")]
                    ]
                ]
            ]
        ],
        [
            sym("$x11"),
            [sym("=="), sym("op"), 19],
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")], [sym("ret"), 0]],
            [
                sym("$x9"),
                [sym("pend"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("pend"), 0], [sym("!="), sym("pend"), 1], [sym("!="), sym("pend"), 2]],
                    [sym("call-void"), "rt_w2p_fut_release_blk", sym("pend")]
                ]
            ],
            [
                sym("ret"),
                [
                    sym("call"),
                    "rt_w2p_msg_free_sbins",
                    [sym("+"), sym("cur"), 8],
                    sym("end"),
                    [sym("+"), sym("depth"), 1]
                ]
            ]
        ],
        [
            sym("$x11"),
            [sym("=="), sym("op"), 20],
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 20], sym("end")], [sym("ret"), 0]],
            [
                sym("$x9"),
                [
                    sym("cnt"),
                    [sym("+"), [sym("$x29"), [sym("i64->ptr"), sym("cur")], 16], 1],
                    sym("c"),
                    [sym("+"), sym("cur"), 20],
                    sym("i"),
                    0
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("cnt")],
                    [
                        sym("set!"),
                        sym("c"),
                        [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1]]
                    ],
                    [sym("if"), [sym("=="), sym("c"), 0], [sym("ret"), 0]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("c")]
            ]
        ],
        [sym("ret"), 0]
    ]], [
        sym("routine"),
        "rt_w2p_msg_free",
        [[sym("msg"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [sym("if"), [sym("=="), sym("msg"), 0], [sym("ret")]],
        [
            sym("let*"),
            [
                [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
                [
                    sym("$x2"),
                    sym("fl"),
                    [sym("load"), sym("i64"), sym("mp"), 16],
                    sym("ab"),
                    [sym("load"), sym("i64"), sym("mp"), 8]
                ]
            ],
            [
                sym("$x12"),
                [sym("and"), sym("fl"), 3746994889972252672],
                [
                    sym("progn"),
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 58], 1], 0],
                        [
                            sym("call-void"),
                            "rt_w2p_xf_release_refs",
                            [sym("+"), [sym("+"), sym("msg"), 48], [sym("load"), sym("i64"), sym("mp"), 32]],
                            [sym("load"), sym("i64"), sym("mp"), 40]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), [sym("and"), [sym("shr"), sym("fl"), 62], 1], 0],
                            [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 60], 1], 0]
                        ],
                        [
                            sym("let"),
                            [[sym("plen"), sym("i64"), [sym("and"), sym("fl"), 4294967295]]],
                            [
                                sym("if"),
                                [sym(">"), sym("plen"), 0],
                                [
                                    sym("call"),
                                    "rt_w2p_msg_free_sbins",
                                    [sym("+"), sym("msg"), 24],
                                    [sym("+"), [sym("+"), sym("msg"), 24], sym("plen")],
                                    0
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("$x12"),
                        [sym("and"), [sym("shr"), sym("fl"), 61], 1],
                        [
                            sym("$x9"),
                            [sym("tok"), [sym("and"), [sym("shr"), sym("fl"), 32], 2097151], sym("gen"), 0, sym("idx"), 0],
                            [
                                sym("xadd"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]],
                                0,
                                [sym("-"), 0, sym("ab")]
                            ],
                            [sym("$x10"), sym("gen"), [sym("shr"), sym("tok"), 8], sym("idx"), [sym("and"), sym("tok"), 255]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("slot_p"),
                                        sym("ptr"),
                                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3]]]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [sym("=="), 1, 1],
                                    [
                                        sym("$x8"),
                                        [
                                            sym("cur"),
                                            [sym("load-acq"), sym("i64"), sym("slot_p"), 0],
                                            sym("cgen"),
                                            [sym("and"), [sym("shr"), sym("cur"), 48], 8191],
                                            sym("cnt"),
                                            [sym("and"), sym("cur"), 1099511627775]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("!="), sym("cgen"), sym("gen")], [sym("u<"), sym("cnt"), sym("ab")]],
                                            [sym("break")]
                                        ],
                                        [
                                            sym("let-mv"),
                                            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                            [sym("cas"), sym("i64"), sym("slot_p"), 0, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                                            [sym("if"), sym("ok"), [sym("break")]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("$x16"),
                [sym("=="), sym("ab"), 1],
                "rt_w2p_poa_unref",
                [sym("load"), sym("i64"), sym("mp"), 0]
            ],
            [
                sym("if"),
                [sym("=="), sym("ab"), 256],
                [
                    sym("$x9"),
                    [
                        sym("sc"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                    ],
                    [
                        sym("$x12"),
                        sym("sc"),
                        [
                            sym("let*"),
                            [
                                [sym("slk"), sym("i64"), [sym("+"), sym("sc"), 2128]],
                                [sym("slkp"), sym("ptr"), [sym("i64->ptr"), sym("slk")]],
                                [sym("shd_a"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2136]]]
                            ],
                            [
                                sym("$x12"),
                                [sym("xchg"), sym("i64"), sym("slkp"), 0, 1],
                                [sym("call-void"), "rt_spin_lock", sym("slk")]
                            ],
                            [sym("store"), sym("i64"), sym("mp"), 0, [sym("load"), sym("i64"), sym("shd_a"), 0]],
                            [sym("store"), sym("i64"), sym("shd_a"), 0, sym("msg")],
                            [sym("store-rel"), sym("i64"), sym("slkp"), 0, 0],
                            [sym("ret")]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("=="), sym("ab"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096]],
                [
                    sym("let*"),
                    [
                        [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_lock"]],
                        [sym("lkp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]],
                        [sym("hd_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_head"]]],
                        [sym("cnt_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]]]
                    ],
                    [
                        sym("$x12"),
                        [sym("xchg"), sym("i64"), sym("lkp"), 0, 1],
                        [sym("call-void"), "rt_spin_lock", sym("lk")]
                    ],
                    [
                        sym("$x9"),
                        [sym("cnt"), [sym("load"), sym("i64"), sym("cnt_a"), 0]],
                        [
                            sym("$x11"),
                            [sym("<"), sym("cnt"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 64, 256]],
                            [sym("store"), sym("i64"), sym("mp"), 0, [sym("load"), sym("i64"), sym("hd_a"), 0]],
                            [sym("store"), sym("i64"), sym("hd_a"), 0, sym("msg")],
                            [sym("store"), sym("i64"), sym("cnt_a"), 0, [sym("+"), sym("cnt"), 1]],
                            [sym("store-rel"), sym("i64"), sym("lkp"), 0, 0],
                            [sym("ret")]
                        ]
                    ],
                    [sym("store-rel"), sym("i64"), sym("lkp"), 0, 0]
                ]
            ],
            [sym("tailcall"), "rt_w2p_xf_blk_release", sym("msg"), sym("ab")]
        ]
    ]]

# Compact Wave 2 parallel lock, channel, and codec routines (part 8).
# local
def xa_air_rt_w2p_lock_g_8():
    return [
        [
            sym("routine"),
            "rt_w2p_fut_drain_dead",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("$x9"),
                    [sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16]],
                    [sym("if"), [sym("=="), sym("cur"), 0], [sym("ret")]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16, 0],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("$x8"),
                            [
                                sym("nxt"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0],
                                sym("enc"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 40]], 0]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), [sym("and"), sym("enc"), 7], 0], [sym("!="), sym("enc"), 7]],
                                [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("enc"), -8]]
                            ],
                            [
                                sym("$x3"),
                                [sym("i64->ptr"), sym("cur")],
                                8,
                                [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096],
                                16,
                                0
                            ],
                            [sym("call-void"), "rt_w2p_msg_free", sym("cur")],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_sbin_drop",
            [[sym("m"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1s_slab_drop_tc", [sym("tc-load"), sym("base")], sym("m")]
        ],
        [
            sym("routine"),
            "rt_w2p_sbin_grow",
            [[sym("$x7"), sym("tc"), sym("tab")]],
            sym("i64"),
            [
                sym("$x8"),
                [
                    sym("cap"),
                    [
                        sym("if"),
                        [sym("=="), sym("tab"), 0],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]
                    ],
                    sym("len"),
                    [
                        sym("if"),
                        [sym("=="), sym("tab"), 0],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]
                    ],
                    sym("ncap"),
                    [sym("if"), [sym("=="), sym("cap"), 0], 128, [sym("shl"), sym("cap"), 1]],
                    sym("sz"),
                    [sym("call"), "rt_w1s_sbin_bytes", sym("ncap")],
                    sym("ntab"),
                    [sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("ntab"), 0], [sym("u>"), sym("ntab"), -4096]],
                    [sym("ret"), 0]
                ],
                [sym("$x3"), [sym("i64->ptr"), sym("ntab")], 0, sym("ncap"), 8, sym("len")],
                [
                    sym("$x11"),
                    [sym("!="), sym("tab"), 0],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("ntab"), 16]],
                        [sym("i64->ptr"), [sym("+"), sym("tab"), 16]],
                        [sym("shl"), sym("len"), 3]
                    ],
                    [sym("call-void"), "rt_w1s_sbin_reindex", sym("ntab"), sym("len")],
                    [sym("sys-void"), sym("munmap"), sym("tab"), [sym("call"), "rt_w1s_sbin_bytes", sym("cap")]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0, sym("ntab")],
                [sym("ret"), sym("ntab")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_sbin_register_tc",
            [[sym("$x7"), sym("tc"), sym("m")]],
            sym("i64"),
            [
                sym("$x8"),
                [
                    sym("tab"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0],
                    sym("slot"),
                    0,
                    sym("len"),
                    0
                ],
                [
                    sym("$x11"),
                    [sym("!="), sym("tab"), 0],
                    [sym("set!"), sym("slot"), [sym("call"), "rt_w1s_sbin_slot", sym("tab"), sym("m")]],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0], 0],
                        [sym("ret"), 1]
                    ],
                    [sym("set!"), sym("len"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]]
                ],
                [
                    sym("$x11"),
                    [
                        sym("or"),
                        [sym("=="), sym("tab"), 0],
                        [sym(">="), sym("len"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]]
                    ],
                    [sym("set!"), sym("tab"), [sym("call"), "rt_w2p_sbin_grow", sym("tc"), sym("tab")]],
                    [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret"), 0]],
                    [sym("set!"), sym("slot"), [sym("call"), "rt_w1s_sbin_slot", sym("tab"), sym("m")]]
                ],
                [
                    sym("storex"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tab"), 16]],
                    sym("len"),
                    8,
                    0,
                    sym("m")
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, [sym("+"), sym("len"), 1]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, [sym("+"), sym("len"), 1]],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, 1],
                [
                    sym("let*"),
                    [
                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69968]]],
                        [
                            sym("$x2"),
                            sym("mbytes"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0],
                            sym("x"),
                            [sym("+"), [sym("load"), sym("i64"), sym("p"), 24], sym("mbytes")],
                            sym("y"),
                            [sym("+"), [sym("$x6"), [sym("+"), sym("tc"), 168], 0], sym("x")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]],
                        0,
                        [
                            sym("+"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0],
                            sym("mbytes")
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("p"), 24, sym("x")],
                    [
                        sym("if"),
                        [sym("u>"), sym("x"), [sym("load"), sym("i64"), sym("p"), 8]],
                        [sym("store"), sym("i64"), sym("p"), 8, sym("x")]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("y"), [sym("load"), sym("i64"), sym("p"), 0]],
                        [sym("store"), sym("i64"), sym("p"), 0, sym("y")]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]],
                        0,
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0], 1]
                    ]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_sbin_register",
            [[sym("m"), sym("i64")]],
            sym("i64"),
            [sym("tailcall"), "rt_w2p_sbin_register_tc", [sym("tc-load"), sym("base")], sym("m")]
        ],
        [
            sym("routine"),
            "rt_w2p_sbin_release_all_tc",
            [[sym("$x7"), sym("tc"), sym("unmap_tab")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0, 0],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0, 0],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69992]], 0, 0],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [
                            sym("$x2"),
                            sym("len"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8],
                            sym("cap"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0],
                            sym("ep"),
                            [sym("+"), sym("tab"), 16]
                        ],
                        [
                            sym("direct"),
                            sym("b1"),
                            [
                                sym("or"),
                                [sym("!="), sym("unmap_tab"), 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0], 0]
                            ]
                        ],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("m"),
                                    sym("i64"),
                                    [sym("and"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("i"), 8, 0], -2]
                                ]
                            ],
                            [
                                sym("if"),
                                sym("direct"),
                                [sym("call-void"), "rt_w1s_los_drop", sym("m")],
                                [sym("call-void"), "rt_w1s_slab_drop_tc", sym("tc"), sym("m")]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("unmap_tab"), 0],
                        [
                            sym("let"),
                            [[sym("bytes"), sym("i64"), [sym("call"), "rt_w1s_sbin_bytes", sym("cap")]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0, 0],
                            [
                                sym("impl"),
                                [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("tab"), sym("bytes")]],
                                [sym("portable"), [sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]]
                            ]
                        ],
                        [sym("if"), [sym("!="), sym("len"), 0], [sym("call-void"), "rt_w1s_sbin_reindex", sym("tab"), 0]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_sbin_release_all",
            [[sym("unmap_tab"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w2p_sbin_release_all_tc", [sym("tc-load"), sym("base")], sym("unmap_tab")]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_abort",
            [[sym("$x7"), sym("est"), sym("err_kind")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [
                        sym("$x2"),
                        sym("m"),
                        [sym("load"), sym("i64"), sym("ep"), 0],
                        sym("used"),
                        [sym("load"), sym("i64"), sym("ep"), 8],
                        sym("no_throw"),
                        [sym("load"), sym("i64"), sym("ep"), 32]
                    ]
                ],
                [sym("store"), sym("i64"), sym("ep"), 40, sym("err_kind")],
                [
                    sym("$x12"),
                    sym("m"),
                    [
                        sym("$x9"),
                        [sym("old_fl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("m")],
                            16,
                            [sym("or"), [sym("and"), sym("old_fl"), [sym("shl"), 1, 60]], sym("used")]
                        ],
                        [sym("store"), sym("i64"), sym("ep"), 0, 0],
                        [sym("call-void"), "rt_w2p_msg_free", sym("m")]
                    ]
                ],
                [sym("$x12"), sym("no_throw"), [sym("ret")]],
                [
                    sym("if"),
                    [sym("=="), sym("err_kind"), 1],
                    [sym("call-void"), "rt_prim_oob"],
                    [
                        sym("if"),
                        [sym("=="), sym("err_kind"), 2],
                        [sym("call-void"), "rt_gc_oom"],
                        [
                            sym("if"),
                            [sym("=="), sym("err_kind"), 3],
                            [sym("call-void"), "rt_sb_stack_err"],
                            [
                                sym("if"),
                                [sym("=="), sym("err_kind"), 4],
                                [sym("call-void"), "rt_sandbox_fuel_err"],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_unser"]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Compact Wave 2 parallel lock, channel, and codec routines (part 9).
# local
def xa_air_rt_w2p_lock_g_9():
    return [
        [
            sym("routine"),
            "rt_w2p_enc_reserve",
            [[sym("$x7"), sym("est"), sym("need")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [sym("old_msg"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0]]
                ],
                [sym("$x13"), sym("old_msg"), [sym("ret")]],
                [
                    sym("$x8"),
                    [
                        sym("used"),
                        [sym("load"), sym("i64"), sym("ep"), 8],
                        sym("cap"),
                        [sym("load"), sym("i64"), sym("ep"), 16],
                        sym("rem"),
                        [sym("-"), sym("cap"), sym("used")]
                    ],
                    [sym("if"), [sym("u>="), sym("rem"), sym("need")], [sym("ret")]],
                    [
                        sym("$x8"),
                        [
                            sym("is_rem"),
                            [sym("load"), sym("i64"), sym("ep"), 24],
                            sym("lim"),
                            [sym("if"), [sym("=="), sym("is_rem"), 1], 16781312, 67108864],
                            sym("old_ab"),
                            [sym("$x6"), sym("old_msg"), 8],
                            sym("req"),
                            [sym("+"), [sym("+"), 24, sym("used")], sym("need")],
                            sym("new_ab"),
                            [sym("shl"), sym("old_ab"), 1]
                        ],
                        [
                            sym("while"),
                            [sym("u<"), sym("new_ab"), sym("req")],
                            [sym("set!"), sym("new_ab"), [sym("shl"), sym("new_ab"), 1]]
                        ],
                        [sym("set!"), sym("new_ab"), [sym("and"), [sym("+"), sym("new_ab"), 4095], -4096]],
                        [
                            sym("$x11"),
                            [sym("u>"), sym("new_ab"), sym("lim")],
                            [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0],
                            [sym("ret")]
                        ],
                        [
                            sym("$x9"),
                            [sym("nm"), [sym("call"), "rt_w2p_msg_alloc", [sym("-"), sym("new_ab"), 24]]],
                            [
                                sym("$x11"),
                                [sym("=="), sym("nm"), 0],
                                [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 2],
                                [sym("ret")]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), sym("nm")],
                                [sym("i64->ptr"), sym("old_msg")],
                                [sym("+"), 24, sym("used")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nm")], 8, sym("new_ab")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("old_msg")], 16, 0],
                            [sym("call-void"), "rt_w2p_msg_free", sym("old_msg")],
                            [
                                sym("let"),
                                [[sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]]],
                                [sym("$x3"), sym("ep2"), 0, sym("nm"), 16, [sym("-"), sym("new_ab"), 24]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_u8",
            [[sym("$x7"), sym("est"), sym("b")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("$x9"),
                [sym("m"), [sym("$x6"), sym("est"), 0], sym("u"), [sym("$x6"), sym("est"), 8]],
                [
                    sym("$x11"),
                    [sym("or"), [sym("=="), sym("m"), 0], [sym("u>="), sym("u"), [sym("$x6"), sym("est"), 16]]],
                    [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 1],
                    [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0]],
                    [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                ],
                [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 24]], sym("u"), sym("b")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), 1]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_u32",
            [[sym("$x7"), sym("est"), sym("v")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("$x9"),
                [sym("m"), [sym("$x6"), sym("est"), 0], sym("u"), [sym("$x6"), sym("est"), 8]],
                [
                    sym("$x11"),
                    [
                        sym("or"),
                        [sym("=="), sym("m"), 0],
                        [sym("u>"), [sym("+"), sym("u"), 4], [sym("$x6"), sym("est"), 16]]
                    ],
                    [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 4],
                    [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0]],
                    [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), sym("m"), 24]],
                    sym("u"),
                    [sym("trunc"), sym("i32"), sym("v")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), 4]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_u64",
            [[sym("$x7"), sym("est"), sym("v")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("$x9"),
                [sym("m"), [sym("$x6"), sym("est"), 0], sym("u"), [sym("$x6"), sym("est"), 8]],
                [
                    sym("$x11"),
                    [
                        sym("or"),
                        [sym("=="), sym("m"), 0],
                        [sym("u>"), [sym("+"), sym("u"), 8], [sym("$x6"), sym("est"), 16]]
                    ],
                    [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 8],
                    [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0]],
                    [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("m"), 24]], sym("u"), sym("v")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), 8]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_bytes",
            [[sym("$x7"), sym("est"), sym("src"), sym("n")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<="), sym("n"), 0], [sym("ret")]],
            [
                sym("let*"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [
                        sym("$x2"),
                        sym("m"),
                        [sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        [sym("load"), sym("i64"), sym("ep"), 8]
                    ]
                ],
                [
                    sym("$x11"),
                    [
                        sym("or"),
                        [sym("=="), sym("m"), 0],
                        [sym("u>"), [sym("+"), sym("u"), sym("n")], [sym("load"), sym("i64"), sym("ep"), 16]]
                    ],
                    [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("n")],
                    [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0]],
                    [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                ],
                [
                    sym("$x9"),
                    [sym("dst"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]],
                    [
                        sym("if"),
                        [sym("<"), sym("n"), 64],
                        [
                            sym("let"),
                            [
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                                [sym("k"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<="), [sym("+"), sym("k"), 8], sym("n")],
                                [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("k"), sym("n")],
                                [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                            ]
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("n")]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), sym("n")]]
            ]
        ]
    ]

# Compact Wave 2 parallel lock, channel, and codec routines (part 10).
# local
def xa_air_rt_w2p_lock_g_10():
    return [[
        sym("routine"),
        "rt_w2p_enc_str",
        [[sym("est"), sym("i64")], [sym("s"), sym("val")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("$x8"),
            [
                sym("w"),
                [sym("val->i64"), sym("s")],
                sym("obj"),
                [sym("-"), sym("w"), 2],
                sym("hdr"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0],
                sym("slen"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8],
                sym("is_rem"),
                [sym("$x6"), sym("est"), 24]
            ],
            [
                sym("$x11"),
                [sym("and"), [sym("=="), sym("is_rem"), 0], [sym("u>="), sym("slen"), 4096]],
                [
                    sym("$x11"),
                    [sym("=="), [sym("and"), sym("hdr"), 248], 144],
                    [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9],
                    [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("obj"), 16]], 8, 1],
                    [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 10],
                    [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("w")],
                    [
                        sym("$x9"),
                        [sym("m_cur"), [sym("$x6"), sym("est"), 0]],
                        [
                            sym("$x12"),
                            sym("m_cur"),
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("m_cur")],
                                16,
                                [sym("$x20"), [sym("$x6"), sym("m_cur"), 16], 1, 60]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("let"),
                    [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                    [
                        sym("$x11"),
                        [
                            sym("and"),
                            [sym("u>="), [sym("-"), sym("sb"), 1], 2],
                            [sym("=="), [sym("call"), "rt_w1s_max_heap_cap"], 0]
                        ],
                        [
                            sym("$x11"),
                            [sym("u>"), sym("slen"), 67108864],
                            [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 1],
                            [sym("ret")]
                        ],
                        [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9],
                        [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]],
                        [
                            sym("$x8"),
                            [
                                sym("mbytes"),
                                [sym("and"), [sym("+"), sym("slen"), 4128], -4096],
                                sym("m"),
                                [sym("sys"), sym("mmap"), 0, sym("mbytes"), 3, 34, -1, 0]
                            ],
                            [
                                sym("$x11"),
                                [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 2],
                                [sym("ret")]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("m")]],
                                    [
                                        sym("$x2"),
                                        sym("atotb"),
                                        [sym("and"), [sym("+"), sym("slen"), 24], -8],
                                        sym("shdr"),
                                        [sym("$x28"), sym("atotb"), 8, 144],
                                        sym("obj2"),
                                        [sym("-"), [sym("val->i64"), sym("s")], 2]
                                    ]
                                ],
                                [sym("$x3"), sym("mp"), 0, sym("mbytes"), 8, 1, 16, sym("shdr"), 24, sym("slen")],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), sym("m"), 32]],
                                    [sym("i64->ptr"), [sym("+"), sym("obj2"), 16]],
                                    sym("slen")
                                ],
                                [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 32]], sym("slen"), 0],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 10],
                                [sym("call-void"), "rt_w2p_enc_u64", sym("est"), [sym("or"), [sym("+"), sym("m"), 16], 2]],
                                [
                                    sym("$x9"),
                                    [sym("m_cur"), [sym("$x6"), sym("est"), 0]],
                                    [
                                        sym("$x12"),
                                        sym("m_cur"),
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("m_cur")],
                                            16,
                                            [sym("$x20"), [sym("$x6"), sym("m_cur"), 16], 1, 60]
                                        ]
                                    ]
                                ],
                                [sym("ret")]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [
                        sym("$x2"),
                        sym("m"),
                        [sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        [sym("load"), sym("i64"), sym("ep"), 8],
                        sym("need"),
                        [sym("+"), 5, sym("slen")]
                    ]
                ],
                [
                    sym("$x11"),
                    [
                        sym("or"),
                        [sym("=="), sym("m"), 0],
                        [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16]]
                    ],
                    [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
                    [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0]],
                    [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                ],
                [
                    sym("$x8"),
                    [
                        sym("bp"),
                        [sym("+"), [sym("+"), sym("m"), 24], sym("u")],
                        sym("src"),
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]
                    ],
                    [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0, 3],
                    [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1, [sym("trunc"), sym("i32"), sym("slen")]],
                    [
                        sym("if"),
                        [sym("<"), sym("slen"), 64],
                        [
                            sym("let"),
                            [
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5]]],
                                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                                [sym("k"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<="), [sym("+"), sym("k"), 8], sym("slen")],
                                [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("k"), sym("slen")],
                                [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                            ]
                        ],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("bp"), 5]],
                            [sym("i64->ptr"), sym("src")],
                            sym("slen")
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), sym("need")]]
                ]
            ]
        ]
    ]]

# Compact Wave 2 parallel lock, channel, and codec routines (part 11).
# local
def xa_air_rt_w2p_lock_g_11():
    return [[sym("routine"), "rt_w2p_enc_hnode", [[sym("est"), sym("i64")], [sym("hn"), sym("val")], [sym("depth"), sym("i64")]], sym("->"), None, [sym("attrs"), sym("noguard")], [sym("$x9"), [sym("w"), [sym("val->i64"), sym("hn")]], [sym("if"), [sym("=="), sym("w"), 7], [sym("ret")]], [sym("let"), [
        [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]],
        [
            sym("sb_fast"),
            sym("b1"),
            [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2], [sym("<="), sym("depth"), 256]]
        ]
    ], [
        sym("if"),
        [sym("=="), sym("tg"), 1],
        [
            sym("let*"),
            [
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]]],
                [sym("pk"), sym("val"), [sym("load"), sym("val"), sym("pp"), 8]],
                [sym("pv"), sym("val"), [sym("load"), sym("val"), sym("pp"), 16]]
            ],
            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pk"), sym("depth")],
            [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]],
            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pv"), sym("depth")],
            [sym("ret")]
        ]
    ], [sym("if"), [sym("!="), sym("tg"), 5], [sym("ret")]], [sym("$x8"), [
        sym("totb"),
        [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 8],
        sym("off"),
        16
    ], [sym("while"), [sym("u<"), sym("off"), sym("totb")], [sym("let*"), [
        [
            sym("el"),
            sym("val"),
            [
                sym("load"),
                sym("val"),
                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5]],
                sym("off")
            ]
        ],
        [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
    ], [sym("if"), [sym("=="), [sym("and"), sym("ew"), 7], 1], [
        sym("let*"),
        [
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1]]],
            [sym("pk"), sym("val"), [sym("load"), sym("val"), sym("pp"), 8]],
            [sym("pv"), sym("val"), [sym("load"), sym("val"), sym("pp"), 16]],
            [sym("$x2"), sym("pkw"), [sym("val->i64"), sym("pk")], sym("kdone"), 0]
        ],
        [
            sym("if"),
            sym("sb_fast"),
            [
                sym("let*"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [
                        sym("$x2"),
                        sym("m"),
                        [sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        [sym("load"), sym("i64"), sym("ep"), 8],
                        sym("cap"),
                        [sym("load"), sym("i64"), sym("ep"), 16]
                    ]
                ],
                [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("pkw"), 7], 3],
                    [
                        sym("let*"),
                        [
                            [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("pkw"), 3]], 8]],
                            [
                                sym("$x2"),
                                sym("no"),
                                [sym("-"), [sym("val->i64"), sym("ns")], 2],
                                sym("nl"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("u<="), sym("nl"), 56],
                                [sym("u<="), [sym("$x40"), sym("u"), 13, sym("nl")], sym("cap")]
                            ],
                            [
                                sym("$x9"),
                                [sym("bp"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]],
                                [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0, 4],
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1, [sym("trunc"), sym("i32"), sym("nl")]],
                                [
                                    sym("let"),
                                    [[sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5]]], [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16]]], [sym("k"), sym("i64"), 0]],
                                    [sym("while"), [sym("<"), sym("k"), sym("nl")], [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]], [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]]
                                ],
                                [sym("store"), sym("i64"), sym("ep"), 8, [sym("$x40"), sym("u"), 5, sym("nl")]],
                                [sym("set!"), sym("kdone"), 1]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), [sym("and"), sym("pkw"), 7], 0],
                            [sym("u<="), [sym("+"), sym("u"), 9], sym("cap")]
                        ],
                        [
                            sym("let"),
                            [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]]],
                            [sym("$x4"), sym("bp"), 0, 1],
                            [sym("store"), sym("i64"), sym("bp"), 1, [sym("sar"), sym("pkw"), 3]],
                            [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 9]],
                            [sym("set!"), sym("kdone"), 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("$x13"),
            sym("kdone"),
            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pk"), sym("depth")]
        ],
        [
            sym("let*"),
            [
                [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                [sym("$x2"), sym("m"), [sym("load"), sym("i64"), sym("ep"), 0], sym("vdone"), 0]
            ],
            [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]],
            [
                sym("if"),
                sym("sb_fast"),
                [
                    sym("$x9"),
                    [
                        sym("pvw"),
                        [sym("val->i64"), sym("pv")],
                        sym("u"),
                        [sym("load"), sym("i64"), sym("ep"), 8],
                        sym("cap"),
                        [sym("load"), sym("i64"), sym("ep"), 16]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), [sym("and"), sym("pvw"), 7], 0],
                            [sym("u<="), [sym("+"), sym("u"), 9], sym("cap")]
                        ],
                        [
                            sym("let"),
                            [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]]],
                            [sym("$x4"), sym("bp"), 0, 1],
                            [sym("store"), sym("i64"), sym("bp"), 1, [sym("sar"), sym("pvw"), 3]],
                            [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 9]],
                            [sym("set!"), sym("vdone"), 1]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("pvw"), 7], [sym("u<"), sym("u"), sym("cap")]],
                            [
                                sym("progn"),
                                [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 24]], sym("u"), 0],
                                [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 1]],
                                [sym("set!"), sym("vdone"), 1]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("pvw"), 7], 2],
                                [
                                    sym("$x8"),
                                    [sym("so"), [sym("-"), sym("pvw"), 2], sym("sl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]],
                                    [sym("if"), [sym("and"), [sym("u<="), sym("sl"), 56], [sym("u<="), [sym("$x40"), sym("u"), 13, sym("sl")], sym("cap")]], [sym("$x9"), [sym("bp"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]], [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0, 3], [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1, [sym("trunc"), sym("i32"), sym("sl")]], [sym("let"), [[sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5]]], [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("so"), 16]]], [sym("k"), sym("i64"), 0]], [sym("while"), [sym("<"), sym("k"), sym("sl")], [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]], [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]]], [sym("store"), sym("i64"), sym("ep"), 8, [sym("$x40"), sym("u"), 5, sym("sl")]], [sym("set!"), sym("vdone"), 1]]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("and"), sym("pvw"), 7], 3],
                                    [sym("let*"), [[sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("pvw"), 3]], 8]], [sym("$x2"), sym("no"), [sym("-"), [sym("val->i64"), sym("ns")], 2], sym("nl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8]]], [sym("if"), [sym("and"), [sym("u<="), sym("nl"), 56], [sym("u<="), [sym("$x40"), sym("u"), 13, sym("nl")], sym("cap")]], [sym("$x9"), [sym("bp"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]], [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0, 4], [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1, [sym("trunc"), sym("i32"), sym("nl")]], [sym("let"), [[sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5]]], [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16]]], [sym("k"), sym("i64"), 0]], [sym("while"), [sym("<"), sym("k"), sym("nl")], [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]], [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]]], [sym("store"), sym("i64"), sym("ep"), 8, [sym("$x40"), sym("u"), 5, sym("nl")]], [sym("set!"), sym("vdone"), 1]]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("$x13"),
                sym("vdone"),
                [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pv"), sym("depth")],
                    [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]]
                ]
            ]
        ]
    ], [
        sym("$x11"),
        [sym("=="), [sym("and"), sym("ew"), 7], 5],
        [sym("call-void"), "rt_w2p_enc_hnode", sym("est"), sym("el"), sym("depth")],
        [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]]
    ]]], [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]]]]]]]

# Compact Wave 2 parallel lock, channel, and codec routines (sub-part 12.1).
# local
def xa_air_rt_w2p_lock_g_12_s1():
    return [sym("if"), [sym("=="), sym("tg"), 5], [sym("$x8"), [
        sym("hdr"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0],
        sym("sub"),
        [sym("and"), sym("hdr"), 248]
    ], [sym("if"), [sym("=="), sym("sub"), 104], [
        sym("let*"),
        [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]],
            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
            [
                sym("$x2"),
                sym("m"),
                [sym("load"), sym("i64"), sym("ep"), 0],
                sym("u"),
                [sym("load"), sym("i64"), sym("ep"), 8]
            ],
            [
                sym("sb_fast"),
                sym("b1"),
                [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2], [sym("<"), sym("depth"), 256]]
            ],
            [sym("i"), sym("i64"), 0]
        ],
        [
            sym("if"),
            [sym("u<="), [sym("+"), sym("u"), 5], [sym("load"), sym("i64"), sym("ep"), 16]],
            [
                sym("let"),
                [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]]],
                [sym("$x4"), sym("bp"), 0, 6],
                [sym("store"), sym("i32"), sym("bp"), 1, [sym("trunc"), sym("i32"), sym("n")]],
                [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 5]]
            ],
            [
                sym("progn"),
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 6],
                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
                [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]]
            ]
        ],
        [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
                sym("let*"),
                [
                    [
                        sym("el"),
                        sym("val"),
                        [
                            sym("loadx"),
                            sym("val"),
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                            sym("i"),
                            8,
                            16
                        ]
                    ],
                    [sym("$x2"), sym("ew"), [sym("val->i64"), sym("el")], sym("etg"), [sym("and"), sym("ew"), 7]],
                    [sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [
                        sym("$x2"),
                        sym("m2"),
                        [sym("load"), sym("i64"), sym("ep2"), 0],
                        sym("u2"),
                        [sym("load"), sym("i64"), sym("ep2"), 8],
                        sym("cap2"),
                        [sym("load"), sym("i64"), sym("ep2"), 16],
                        sym("done"),
                        0
                    ]
                ],
                [sym("$x13"), sym("m2"), [sym("ret")]],
                [
                    sym("if"),
                    sym("sb_fast"),
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("etg"), 0], [sym("u<="), [sym("+"), sym("u2"), 9], sym("cap2")]],
                        [
                            sym("let"),
                            [[sym("bp2"), sym("ptr"), [sym("i64->ptr"), [sym("$x40"), sym("m2"), 24, sym("u2")]]]],
                            [sym("$x4"), sym("bp2"), 0, 1],
                            [sym("store"), sym("i64"), sym("bp2"), 1, [sym("sar"), sym("ew"), 3]],
                            [sym("store"), sym("i64"), sym("ep2"), 8, [sym("+"), sym("u2"), 9]],
                            [sym("set!"), sym("done"), 1]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("ew"), 7], [sym("u<"), sym("u2"), sym("cap2")]],
                            [
                                sym("progn"),
                                [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m2"), 24]], sym("u2"), 0],
                                [sym("store"), sym("i64"), sym("ep2"), 8, [sym("+"), sym("u2"), 1]],
                                [sym("set!"), sym("done"), 1]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("etg"), 3],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 3]], 8]],
                                        [
                                            sym("$x2"),
                                            sym("no"),
                                            [sym("-"), [sym("val->i64"), sym("ns")], 2],
                                            sym("nl"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("u<="), sym("nl"), 56],
                                            [sym("u<="), [sym("$x40"), sym("u2"), 13, sym("nl")], sym("cap2")]
                                        ],
                                        [
                                            sym("$x9"),
                                            [sym("bp2"), [sym("$x40"), sym("m2"), 24, sym("u2")]],
                                            [sym("$x4"), [sym("i64->ptr"), sym("bp2")], 0, 4],
                                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp2")], 1, [sym("trunc"), sym("i32"), sym("nl")]],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp2"), 5]]],
                                                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16]]],
                                                    [sym("k"), sym("i64"), 0]
                                                ],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("k"), sym("nl")],
                                                    [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                                ]
                                            ],
                                            [sym("store"), sym("i64"), sym("ep2"), 8, [sym("$x40"), sym("u2"), 5, sym("nl")]],
                                            [sym("set!"), sym("done"), 1]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("etg"), 2],
                                    [
                                        sym("$x8"),
                                        [
                                            sym("so"),
                                            [sym("-"), sym("ew"), 2],
                                            sym("sl"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("u<="), sym("sl"), 56],
                                                [sym("u<="), [sym("$x40"), sym("u2"), 13, sym("sl")], sym("cap2")]
                                            ],
                                            [
                                                sym("$x9"),
                                                [sym("bp2"), [sym("$x40"), sym("m2"), 24, sym("u2")]],
                                                [sym("$x4"), [sym("i64->ptr"), sym("bp2")], 0, 3],
                                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp2")], 1, [sym("trunc"), sym("i32"), sym("sl")]],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp2"), 5]]],
                                                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("so"), 16]]],
                                                        [sym("k"), sym("i64"), 0]
                                                    ],
                                                    [
                                                        sym("while"),
                                                        [sym("<"), sym("k"), sym("sl")],
                                                        [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), sym("ep2"), 8, [sym("$x40"), sym("u2"), 5, sym("sl")]],
                                                [sym("set!"), sym("done"), 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("$x13"),
                    sym("done"),
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("el"), [sym("+"), sym("depth"), 1]],
                        [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]]
                    ]
                ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
        ],
        [sym("ret")]
    ]], [
        sym("if"),
        [sym("=="), sym("sub"), 168],
        [
            sym("let*"),
            [
                [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]],
                [sym("root"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 16]],
                [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                [
                    sym("$x2"),
                    sym("m"),
                    [sym("load"), sym("i64"), sym("ep"), 0],
                    sym("u"),
                    [sym("load"), sym("i64"), sym("ep"), 8]
                ]
            ],
            [
                sym("if"),
                [sym("u<="), [sym("+"), sym("u"), 5], [sym("load"), sym("i64"), sym("ep"), 16]],
                [
                    sym("let"),
                    [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]]],
                    [sym("$x4"), sym("bp"), 0, 7],
                    [sym("store"), sym("i32"), sym("bp"), 1, [sym("trunc"), sym("i32"), sym("cnt")]],
                    [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 5]]
                ],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 7],
                    [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("cnt")],
                    [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]]
                ]
            ],
            [sym("call-void"), "rt_w2p_enc_hnode", sym("est"), sym("root"), [sym("+"), sym("depth"), 1]],
            [sym("ret")]
        ]
    ], [
        sym("if"),
        [sym("or"), [sym("=="), sym("sub"), 72], [sym("=="), sym("sub"), 216]],
        [
            sym("let*"),
            [
                [
                    sym("$x2"),
                    sym("raw0"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8],
                    sym("op"),
                    [sym("if"), [sym("=="), sym("sub"), 72], 8, 11]
                ],
                [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                [
                    sym("$x2"),
                    sym("raw_v"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("sub"), 72],
                            [sym("=="), [sym("load"), sym("i64"), sym("ep"), 24], 1],
                            [sym("=="), [sym("shr"), sym("raw0"), 32], 0]
                        ],
                        [
                            sym("$x20"),
                            sym("raw0"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0],
                            32
                        ],
                        sym("raw0")
                    ],
                    sym("m"),
                    [sym("load"), sym("i64"), sym("ep"), 0],
                    sym("u"),
                    [sym("load"), sym("i64"), sym("ep"), 8]
                ]
            ],
            [
                sym("if"),
                [sym("u<="), [sym("+"), sym("u"), 9], [sym("load"), sym("i64"), sym("ep"), 16]],
                [
                    sym("let"),
                    [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]]],
                    [sym("$x4"), sym("bp"), 0, sym("op")],
                    [sym("store"), sym("i64"), sym("bp"), 1, sym("raw_v")],
                    [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 9]],
                    [sym("ret")]
                ]
            ],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), sym("op")],
            [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("raw_v")],
            [sym("ret")]
        ]
    ], [
        sym("if"),
        [sym("or"), [sym("=="), sym("sub"), 136], [sym("=="), sym("sub"), 56]],
        [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), [sym("if"), [sym("=="), sym("sub"), 136], 12, 21]],
            [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
            [
                sym("call-void"),
                "rt_w2p_enc_bytes",
                sym("est"),
                [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5], 16],
                [sym("shl"), sym("n"), 3]
            ],
            [sym("ret")]
        ]
    ], [
        sym("if"),
        [sym("or"), [sym("=="), sym("sub"), 88], [sym("=="), sym("sub"), 184]],
        [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), [sym("if"), [sym("=="), sym("sub"), 88], 16, 17]],
            [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
            [
                sym("call-void"),
                "rt_w2p_enc_bytes",
                sym("est"),
                [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5], 16],
                [sym("shl"), sym("n"), 2]
            ],
            [sym("ret")]
        ]
    ], [
        sym("if"),
        [sym("=="), sym("sub"), 248],
        [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 18],
            [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
            [
                sym("call-void"),
                "rt_w2p_enc_bytes",
                sym("est"),
                [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5], 16],
                sym("n")
            ],
            [sym("ret")]
        ]
    ], [
        sym("if"),
        [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
        [
            sym("let"),
            [
                [sym("nf"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 16], 3]],
                [sym("tval"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]
            ],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), [sym("if"), [sym("=="), sym("sub"), 120], 13, 14]],
            [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nf")],
            [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]],
            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("tval"), [sym("+"), sym("depth"), 1]],
            [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]],
            [
                sym("call-void"),
                "rt_w2p_enc_bytes",
                sym("est"),
                [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5], 16],
                [sym("shl"), sym("nf"), 3]
            ],
            [sym("ret")]
        ]
    ], [
        sym("$x11"),
        [sym("=="), sym("sub"), 64],
        [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0],
        [sym("ret")]
    ], [
        sym("if"),
        [sym("=="), sym("sub"), 200],
        [
            sym("let*"),
            [
                [sym("op2"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]]],
                [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("op2"), 8]],
                [
                    sym("$x2"),
                    sym("off"),
                    [sym("load"), sym("i64"), sym("op2"), 16],
                    sym("slen"),
                    [sym("load"), sym("i64"), sym("op2"), 24]
                ]
            ],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 15],
            [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("slen")],
            [
                sym("call-void"),
                "rt_w2p_enc_bytes",
                sym("est"),
                [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2], 16], sym("off")],
                sym("slen")
            ],
            [sym("ret")]
        ]
    ], [
        sym("if"),
        [sym("=="), sym("sub"), 176],
        [
            sym("$x9"),
            [sym("is_rem"), [sym("$x6"), sym("est"), 24]],
            [
                sym("$x11"),
                [sym("=="), sym("is_rem"), 1],
                [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0],
                [sym("ret")]
            ],
            [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9],
            [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]],
            [
                sym("$x9"),
                [sym("pend"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 16]],
                [
                    sym("$x11"),
                    [sym("and"), [sym("!="), sym("pend"), 0], [sym("!="), sym("pend"), 1], [sym("!="), sym("pend"), 2]],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64]], 0, 1],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56]], 0, 1],
                    [
                        sym("$x9"),
                        [sym("m_cur"), [sym("$x6"), sym("est"), 0]],
                        [
                            sym("$x12"),
                            sym("m_cur"),
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("m_cur")],
                                16,
                                [sym("$x20"), [sym("$x6"), sym("m_cur"), 16], 1, 60]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("fslot"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]],
                    [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 19],
                    [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("pend")],
                    [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]],
                    [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("fslot"), [sym("+"), sym("depth"), 1]],
                    [sym("ret")]
                ]
            ]
        ]
    ]]]

# Compact Wave 2 parallel lock, channel, and codec routines (sub-part 12.2).
# local
def xa_air_rt_w2p_lock_g_12_s2():
    return [sym("if"), [sym("=="), sym("tg"), 1], [sym("let"), [
        [sym("cur"), sym("val"), sym("v")],
        [
            sym("sb_fast"),
            sym("b1"),
            [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2], [sym("<"), sym("depth"), 256]]
        ]
    ], [sym("while"), [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1], [
        sym("let*"),
        [
            [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]]],
            [sym("hd"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8]],
            [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16]],
            [sym("$x2"), sym("hw"), [sym("val->i64"), sym("hd")], sym("htg"), [sym("and"), sym("hw"), 7]],
            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
            [
                sym("$x2"),
                sym("m"),
                [sym("load"), sym("i64"), sym("ep"), 0],
                sym("u"),
                [sym("load"), sym("i64"), sym("ep"), 8],
                sym("cap"),
                [sym("load"), sym("i64"), sym("ep"), 16],
                sym("done"),
                0
            ]
        ],
        [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]],
        [
            sym("if"),
            sym("sb_fast"),
            [
                sym("if"),
                [sym("and"), [sym("=="), sym("htg"), 0], [sym("u<="), [sym("+"), sym("u"), 10], sym("cap")]],
                [
                    sym("let"),
                    [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]]],
                    [sym("$x4"), sym("bp"), 0, 5],
                    [sym("$x4"), sym("bp"), 1, 1],
                    [sym("store"), sym("i64"), sym("bp"), 2, [sym("sar"), sym("hw"), 3]],
                    [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 10]],
                    [sym("set!"), sym("done"), 1]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("hw"), 7], [sym("u<="), [sym("+"), sym("u"), 2], sym("cap")]],
                    [
                        sym("let"),
                        [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]]],
                        [sym("$x4"), sym("bp"), 0, 5],
                        [sym("$x4"), sym("bp"), 1, 0],
                        [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 2]],
                        [sym("set!"), sym("done"), 1]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("htg"), 3],
                        [
                            sym("let*"),
                            [
                                [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("hw"), 3]], 8]],
                                [
                                    sym("$x2"),
                                    sym("no"),
                                    [sym("-"), [sym("val->i64"), sym("ns")], 2],
                                    sym("nl"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("u<="), sym("nl"), 56],
                                    [sym("u<="), [sym("$x40"), sym("u"), 14, sym("nl")], sym("cap")]
                                ],
                                [
                                    sym("$x9"),
                                    [sym("bp"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]],
                                    [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0, 5],
                                    [sym("$x4"), [sym("i64->ptr"), sym("bp")], 1, 4],
                                    [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 2, [sym("trunc"), sym("i32"), sym("nl")]],
                                    [
                                        sym("let"),
                                        [
                                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 6]]],
                                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16]]],
                                            [sym("k"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("nl")],
                                            [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), sym("ep"), 8, [sym("$x40"), sym("u"), 6, sym("nl")]],
                                    [sym("set!"), sym("done"), 1]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("htg"), 2],
                            [
                                sym("$x8"),
                                [
                                    sym("so"),
                                    [sym("-"), sym("hw"), 2],
                                    sym("sl"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("u<="), sym("sl"), 56],
                                        [sym("u<="), [sym("$x40"), sym("u"), 14, sym("sl")], sym("cap")]
                                    ],
                                    [
                                        sym("$x9"),
                                        [sym("bp"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]],
                                        [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0, 5],
                                        [sym("$x4"), [sym("i64->ptr"), sym("bp")], 1, 3],
                                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 2, [sym("trunc"), sym("i32"), sym("sl")]],
                                        [
                                            sym("let"),
                                            [
                                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 6]]],
                                                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("so"), 16]]],
                                                [sym("k"), sym("i64"), 0]
                                            ],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("k"), sym("sl")],
                                                [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                            ]
                                        ],
                                        [sym("store"), sym("i64"), sym("ep"), 8, [sym("$x40"), sym("u"), 6, sym("sl")]],
                                        [sym("set!"), sym("done"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("$x13"),
            sym("done"),
            [
                sym("progn"),
                [
                    sym("if"),
                    [sym("u<"), sym("u"), sym("cap")],
                    [
                        sym("progn"),
                        [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 24]], sym("u"), 5],
                        [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 1]]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 5],
                        [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]]
                    ]
                ],
                [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("hd"), [sym("+"), sym("depth"), 1]],
                [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]]
            ]
        ],
        [sym("set!"), sym("cur"), sym("tl")]
    ]], [
        sym("let*"),
        [
            [sym("cw"), sym("i64"), [sym("val->i64"), sym("cur")]],
            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
            [
                sym("$x2"),
                sym("m"),
                [sym("load"), sym("i64"), sym("ep"), 0],
                sym("u"),
                [sym("load"), sym("i64"), sym("ep"), 8]
            ]
        ],
        [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]],
        [
            sym("$x11"),
            [
                sym("and"),
                sym("sb_fast"),
                [sym("=="), sym("cw"), 7],
                [sym("u<"), sym("u"), [sym("load"), sym("i64"), sym("ep"), 16]]
            ],
            [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 24]], sym("u"), 0],
            [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 1]],
            [sym("ret")]
        ]
    ], [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("cur"), [sym("+"), sym("depth"), 1]], [sym("ret")]]]

# Compact Wave 2 parallel lock, channel, and codec routines (part 12).
# local
def xa_air_rt_w2p_lock_g_12():
    return [append([
        sym("routine"),
        "rt_w2p_enc_val",
        [[sym("est"), sym("i64")], [sym("v"), sym("val")], [sym("depth"), sym("i64")]],
        sym("->"),
        None
    ], [[sym("attrs"), sym("noguard")], [
        sym("$x9"),
        [sym("tc"), [sym("tc-load"), sym("base")], sym("slim"), [sym("tc-load"), sym("stack-limit")]],
        [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 2],
            [
                sym("$x9"),
                [
                    sym("f"),
                    [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0], 1]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0, sym("f")],
                [
                    sym("$x11"),
                    [sym("<"), sym("f"), 0],
                    [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 4],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("$x11"),
            [sym("and"), [sym("!="), sym("slim"), 0], [sym("u<="), [sym("fp-get")], sym("slim")]],
            [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 3],
            [sym("ret")]
        ]
    ], [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]], [
        sym("$x11"),
        [sym(">"), sym("depth"), 256],
        [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0],
        [sym("ret")]
    ], [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("v")], sym("tg"), [sym("and"), sym("w"), 7]],
        [
            sym("$x13"),
            sym("tg"),
            [
                sym("let*"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [
                        sym("$x2"),
                        sym("m"),
                        [sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        [sym("load"), sym("i64"), sym("ep"), 8]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u<="), [sym("+"), sym("u"), 9], [sym("load"), sym("i64"), sym("ep"), 16]],
                    [
                        sym("let"),
                        [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]]],
                        [sym("$x4"), sym("bp"), 0, 1],
                        [sym("store"), sym("i64"), sym("bp"), 1, [sym("sar"), sym("w"), 3]],
                        [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 9]],
                        [sym("ret")]
                    ]
                ],
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 1],
                [sym("call-void"), "rt_w2p_enc_u64", sym("est"), [sym("sar"), sym("w"), 3]],
                [sym("ret")]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("w"), 7],
            [
                sym("let*"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [
                        sym("$x2"),
                        sym("m"),
                        [sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        [sym("load"), sym("i64"), sym("ep"), 8]
                    ]
                ],
                [
                    sym("$x11"),
                    [sym("u<"), sym("u"), [sym("load"), sym("i64"), sym("ep"), 16]],
                    [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 24]], sym("u"), 0],
                    [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 1]],
                    [sym("ret")]
                ],
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 0],
                [sym("ret")]
            ]
        ],
        xa_air_rt_w2p_lock_g_12_s2(),
        [
            sym("if"),
            [sym("=="), sym("tg"), 3],
            [
                sym("let*"),
                [
                    [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 3]], 8]],
                    [
                        sym("$x2"),
                        sym("no"),
                        [sym("-"), [sym("val->i64"), sym("ns")], 2],
                        sym("nl"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8]
                    ],
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [
                        sym("$x2"),
                        sym("m"),
                        [sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        [sym("load"), sym("i64"), sym("ep"), 8],
                        sym("need"),
                        [sym("+"), 5, sym("nl")]
                    ]
                ],
                [
                    sym("$x11"),
                    [
                        sym("or"),
                        [sym("=="), sym("m"), 0],
                        [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16]]
                    ],
                    [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
                    [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0]],
                    [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("bp"),
                        [sym("+"), [sym("+"), sym("m"), 24], sym("u")],
                        sym("cap2"),
                        [sym("$x6"), sym("est"), 16]
                    ],
                    [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0, 4],
                    [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1, [sym("trunc"), sym("i32"), sym("nl")]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("<"), sym("nl"), 64],
                            [sym("u<="), [sym("+"), [sym("+"), sym("u"), sym("need")], 8], sym("cap2")]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5]]],
                                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16]]],
                                [sym("k"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("k"), sym("nl")],
                                [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                            ]
                        ],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("bp"), 5]],
                            [sym("i64->ptr"), [sym("+"), sym("no"), 16]],
                            sym("nl")
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), sym("need")]],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("tg"), 2],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("obj"),
                        [sym("-"), sym("w"), 2],
                        sym("slen"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]
                    ],
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]]
                ],
                [
                    sym("$x11"),
                    [
                        sym("and"),
                        [sym("=="), [sym("load"), sym("i64"), sym("ep"), 24], 0],
                        [sym("u>="), sym("slen"), 4096]
                    ],
                    [sym("call-void"), "rt_w2p_enc_str", sym("est"), sym("v")],
                    [sym("ret")]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("$x2"),
                            sym("m"),
                            [sym("load"), sym("i64"), sym("ep"), 0],
                            sym("u"),
                            [sym("load"), sym("i64"), sym("ep"), 8],
                            sym("need"),
                            [sym("+"), 5, sym("slen")]
                        ]
                    ],
                    [
                        sym("$x11"),
                        [
                            sym("or"),
                            [sym("=="), sym("m"), 0],
                            [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16]]
                        ],
                        [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
                        [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0]],
                        [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("bp"),
                            [sym("+"), [sym("+"), sym("m"), 24], sym("u")],
                            sym("src"),
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 2], 16],
                            sym("cap2"),
                            [sym("$x6"), sym("est"), 16]
                        ],
                        [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0, 3],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1, [sym("trunc"), sym("i32"), sym("slen")]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("<"), sym("slen"), 64],
                                [sym("u<="), [sym("+"), [sym("+"), sym("u"), sym("need")], 8], sym("cap2")]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5]]],
                                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                                    [sym("k"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("slen")],
                                    [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                ]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("bp"), 5]],
                                [sym("i64->ptr"), sym("src")],
                                sym("slen")
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), sym("need")]],
                        [sym("ret")]
                    ]
                ]
            ]
        ],
        xa_air_rt_w2p_lock_g_12_s1(),
        [
            sym("if"),
            [sym("=="), sym("tg"), 6],
            [
                sym("let*"),
                [
                    [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 6]]],
                    [
                        sym("$x2"),
                        sym("sign"),
                        [sym("load"), sym("i64"), sym("op"), 8],
                        sym("nl"),
                        [sym("load"), sym("i64"), sym("op"), 16]
                    ]
                ],
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 2],
                [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("sign")],
                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nl")],
                [
                    sym("call-void"),
                    "rt_w2p_enc_bytes",
                    sym("est"),
                    [sym("+"), [sym("-"), sym("w"), 6], 24],
                    [sym("shl"), sym("nl"), 2]
                ],
                [sym("ret")]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("tg"), 4],
            [
                sym("$x9"),
                [sym("is_rem"), [sym("$x6"), sym("est"), 24]],
                [
                    sym("$x11"),
                    [sym("or"), [sym("=="), sym("is_rem"), 1], [sym("!="), [sym("$x6"), sym("est"), 48], 0]],
                    [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0],
                    [sym("ret")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 4]]],
                        [
                            sym("$x2"),
                            sym("fn_p"),
                            [sym("load"), sym("i64"), sym("cp"), 8],
                            sym("ar"),
                            [sym("load"), sym("i64"), sym("cp"), 16],
                            sym("nenv"),
                            [sym("load"), sym("i64"), sym("cp"), 24]
                        ],
                        [sym("sv"), sym("val"), [sym("load"), sym("val"), sym("cp"), 32]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 20],
                    [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("fn_p")],
                    [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("ar")],
                    [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nenv")],
                    [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]],
                    [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("sv"), [sym("+"), sym("depth"), 1]],
                    [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("nenv")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("ev"),
                                    sym("val"),
                                    [
                                        sym("loadx"),
                                        sym("val"),
                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 4]],
                                        sym("i"),
                                        8,
                                        40
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("ev"), [sym("+"), sym("depth"), 1]],
                            [sym("$x13"), [sym("$x6"), sym("est"), 0], [sym("ret")]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("ret")]
                ]
            ]
        ],
        [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0]
    ]])]

# Compact Wave 2 parallel lock, channel, and codec routines (part 13).
# local
def xa_air_rt_w2p_lock_g_13():
    return [
        [
            sym("routine"),
            "rt_w2p_encode_impl",
            [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_ext_bytes_prescan_no_host_chk", [sym("val->i64"), sym("v")]], 0],
                [sym("ret"), 0, 1]
            ],
            [
                sym("$x9"),
                [sym("msg"), [sym("call"), "rt_w2p_msg_alloc", 0]],
                [sym("if"), [sym("=="), sym("msg"), 0], [sym("ret"), 0, 2]],
                [
                    sym("let*"),
                    [
                        [sym("est"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 56]]],
                        [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]]
                    ],
                    [
                        sym("$x3"),
                        sym("ep"),
                        0,
                        sym("msg"),
                        8,
                        0,
                        16,
                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("msg")], 8], 24],
                        24,
                        [sym("and"), sym("is_remote"), 255],
                        32,
                        1,
                        40,
                        0,
                        48,
                        [sym("shr"), sym("is_remote"), 8]
                    ],
                    [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("v"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                            [
                                sym("$x2"),
                                sym("fmsg"),
                                [sym("load"), sym("i64"), sym("ep2"), 0],
                                sym("used"),
                                [sym("load"), sym("i64"), sym("ep2"), 8],
                                sym("ek"),
                                [sym("load"), sym("i64"), sym("ep2"), 40]
                            ]
                        ],
                        [sym("$x13"), sym("fmsg"), [sym("ret"), 0, sym("ek")]],
                        [
                            sym("let"),
                            [[sym("old_fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fmsg")], 16]]],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("fmsg")],
                                16,
                                [sym("or"), [sym("and"), sym("old_fl"), [sym("shl"), 1, 60]], sym("used")]
                            ],
                            [sym("ret"), sym("fmsg"), 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_wire_encode_status",
            [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let-mv"),
                [[sym("fmsg"), sym("i64")], [sym("ek"), sym("i64")]],
                [sym("call"), "rt_w2p_encode_impl", sym("v"), sym("is_remote")],
                [sym("ret"), sym("fmsg"), [sym("if"), [sym("!="), sym("fmsg"), 0], 1, 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_wire_encode",
            [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
            sym("i64"),
            [
                sym("let-mv"),
                [[sym("fmsg"), sym("i64")], [sym("ek"), sym("i64")]],
                [sym("call"), "rt_w2p_encode_impl", sym("v"), sym("is_remote")],
                [sym("if"), [sym("!="), sym("fmsg"), 0], [sym("ret"), sym("fmsg")]],
                [
                    sym("if"),
                    [sym("=="), sym("ek"), 1],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_eb_escape"]],
                    [
                        sym("if"),
                        [sym("=="), sym("ek"), 2],
                        [sym("call-void"), "rt_gc_oom"],
                        [
                            sym("if"),
                            [sym("=="), sym("ek"), 3],
                            [sym("call-void"), "rt_sb_stack_err"],
                            [
                                sym("if"),
                                [sym("=="), sym("ek"), 4],
                                [sym("call-void"), "rt_sandbox_fuel_err"],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_unser"]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_dec_fail",
            [[sym("cst"), sym("i64")]],
            sym("val"),
            [
                sym("let"),
                [[sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]]],
                [sym("store"), sym("i64"), sym("cp"), 16, 0],
                [
                    sym("$x13"),
                    [sym("load"), sym("i64"), sym("cp"), 24],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]]
                ],
                [sym("ret"), [None]]
            ]
        ]
    ]

# Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.1).
# local
def xa_air_rt_w2p_lock_g_14_s1():
    return [sym("if"), [sym("=="), sym("op"), 5], [
        sym("let"),
        [
            [sym("rlst"), sym("val"), [None]],
            [sym("cont"), sym("i64"), 1],
            [
                sym("sb_fast"),
                sym("b1"),
                [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2], [sym("<"), sym("depth"), 256]]
            ]
        ],
        [
            sym("while"),
            [sym("!="), sym("cont"), 0],
            [
                sym("let"),
                [
                    [sym("el"), sym("val"), [None]],
                    [
                        sym("$x2"),
                        sym("c0"),
                        [sym("$x6"), sym("cst"), 0],
                        sym("e0"),
                        [sym("$x6"), sym("cst"), 8],
                        sym("fast"),
                        0
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), sym("sb_fast"), [sym("u<"), sym("c0"), sym("e0")]],
                    [
                        sym("$x9"),
                        [sym("eop"), [sym("$x5"), [sym("i64->ptr"), sym("c0")], 0]],
                        [
                            sym("$x13"),
                            sym("eop"),
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("c0"), 1]],
                                [sym("set!"), sym("fast"), 1]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("eop"), 1], [sym("u<="), [sym("+"), sym("c0"), 9], sym("e0")]],
                                [
                                    sym("$x9"),
                                    [sym("xv"), [sym("$x6"), sym("c0"), 1]],
                                    [
                                        sym("$x11"),
                                        [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3], 3], sym("xv")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("c0"), 9]],
                                        [sym("$x10"), sym("el"), [sym("fix-word"), [sym("shl"), sym("xv"), 3]], sym("fast"), 1]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("eop"), 4], [sym("u<="), [sym("+"), sym("c0"), 5], sym("e0")]],
                                    [
                                        sym("$x9"),
                                        [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("c0")], 1], sym("p0"), [sym("+"), sym("c0"), 5]],
                                        [
                                            sym("$x11"),
                                            [
                                                sym("and"),
                                                [sym("u<="), sym("slen"), 4096],
                                                [sym("u<="), [sym("+"), sym("p0"), sym("slen")], sym("e0")]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("p0"), sym("slen")]],
                                            [sym("$x10"), sym("el"), [sym("call"), "rt_intern_buf_ptr", sym("p0"), sym("slen")], sym("fast"), 1]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("=="), sym("eop"), 3], [sym("u<="), [sym("+"), sym("c0"), 5], sym("e0")]],
                                        [
                                            sym("$x9"),
                                            [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("c0")], 1], sym("p0"), [sym("+"), sym("c0"), 5]],
                                            [
                                                sym("$x11"),
                                                [
                                                    sym("and"),
                                                    [sym("u<="), sym("slen"), 67108864],
                                                    [sym("u<="), [sym("+"), sym("p0"), sym("slen")], sym("e0")]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("p0"), sym("slen")]],
                                                [
                                                    sym("$x10"),
                                                    sym("el"),
                                                    [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")],
                                                    sym("fast"),
                                                    1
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
                    sym("$x13"),
                    sym("fast"),
                    [
                        sym("progn"),
                        [sym("set!"), sym("el"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]],
                        [sym("$x13"), [sym("$x6"), sym("cst"), 16], [sym("ret"), [None]]]
                    ]
                ],
                [
                    sym("$x8"),
                    [sym("hp0"), [sym("hp-get")], sym("nxt"), [sym("+"), sym("hp0"), 24]],
                    [
                        sym("if"),
                        [sym("and"), [sym("u>="), sym("nxt"), sym("hp0")], [sym("u<="), sym("nxt"), [sym("hl-get")]]],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
                            [sym("hp-set"), sym("nxt")],
                            [sym("store"), sym("i64"), sym("pp"), 0, 6152],
                            [sym("store"), sym("val"), sym("pp"), 8, sym("el")],
                            [sym("store"), sym("val"), sym("pp"), 16, sym("rlst")],
                            [sym("set!"), sym("rlst"), [sym("i64->val"), [sym("or"), sym("hp0"), 1]]]
                        ],
                        [sym("set!"), sym("rlst"), [sym("call"), "rt_b_cons", sym("el"), sym("rlst")]]
                    ]
                ]
            ],
            [
                sym("$x9"),
                [sym("nc"), [sym("$x6"), sym("cst"), 0], sym("ne"), [sym("$x6"), sym("cst"), 8]],
                [sym("$x14"), [sym("u>="), sym("nc"), sym("ne")], [sym("call"), "rt_w2p_dec_fail", sym("cst")]],
                [
                    sym("if"),
                    [sym("=="), [sym("$x5"), [sym("i64->ptr"), sym("nc")], 0], 5],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("nc"), 1]],
                    [sym("set!"), sym("cont"), 0]
                ]
            ]
        ],
        [
            sym("let"),
            [
                [sym("tl"), sym("val"), [None]],
                [sym("$x2"), sym("c1"), [sym("$x6"), sym("cst"), 0], sym("e1"), [sym("$x6"), sym("cst"), 8]]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    sym("sb_fast"),
                    [sym("u<"), sym("c1"), sym("e1")],
                    [sym("=="), [sym("$x5"), [sym("i64->ptr"), sym("c1")], 0], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("c1"), 1]],
                [
                    sym("progn"),
                    [sym("set!"), sym("tl"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]],
                    [sym("$x13"), [sym("$x6"), sym("cst"), 16], [sym("ret"), [None]]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("acc"), sym("val"), sym("tl")],
                    [sym("rc"), sym("val"), sym("rlst")],
                    [
                        sym("$x2"),
                        sym("ns"),
                        [sym("tc-load"), sym("nursery-start")],
                        sym("ne"),
                        [sym("tc-load"), sym("nursery-end")]
                    ]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("rc")], 7], 1],
                    [
                        sym("let*"),
                        [
                            [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("rc")], 1]],
                            [sym("nx"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 16]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("u>="), sym("obj"), sym("ns")], [sym("u<"), sym("obj"), sym("ne")]],
                            [sym("store"), sym("val"), [sym("i64->ptr"), sym("obj")], 16, sym("acc")],
                            [sym("call-void"), "rt_rem_slot", [sym("+"), sym("obj"), 16], [sym("val->i64"), sym("acc")]]
                        ],
                        [sym("$x10"), sym("acc"), sym("rc"), sym("rc"), sym("nx")]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ]
    ]]

# Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.2).
# local
def xa_air_rt_w2p_lock_g_14_s2():
    return [sym("$x11"), [sym("=="), sym("op"), 7], [
        sym("$x14"),
        [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ], [sym("$x9"), [sym("cnt"), [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0], sym("p0"), [sym("+"), sym("cur"), 4]], [
        sym("$x14"),
        [
            sym("or"),
            [sym("u>"), sym("cnt"), 16777216],
            [sym("u>"), [sym("shl"), sym("cnt"), 1], [sym("-"), sym("end"), sym("p0")]]
        ],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ], [sym("store"), sym("i64"), sym("cp"), 0, sym("p0")], [sym("let"), [
        [sym("m"), sym("val"), [sym("call"), "rt_b_make_map"]],
        [
            sym("sb_fast"),
            sym("b1"),
            [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2], [sym("<"), sym("depth"), 256]]
        ],
        [sym("i"), sym("i64"), 0]
    ], [
        sym("while"),
        [sym("<"), sym("i"), sym("cnt")],
        [
            sym("let"),
            [
                [sym("mk"), sym("val"), [None]],
                [
                    sym("$x2"),
                    sym("c0"),
                    [sym("$x6"), sym("cst"), 0],
                    sym("e0"),
                    [sym("$x6"), sym("cst"), 8],
                    sym("kfast"),
                    0
                ]
            ],
            [
                sym("if"),
                [sym("and"), sym("sb_fast"), [sym("u<"), sym("c0"), sym("e0")]],
                [
                    sym("$x9"),
                    [sym("kop"), [sym("$x5"), [sym("i64->ptr"), sym("c0")], 0]],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("kop"), 4], [sym("u<="), [sym("+"), sym("c0"), 5], sym("e0")]],
                        [
                            sym("$x9"),
                            [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("c0")], 1], sym("kp0"), [sym("+"), sym("c0"), 5]],
                            [
                                sym("$x11"),
                                [
                                    sym("and"),
                                    [sym("u<="), sym("slen"), 4096],
                                    [sym("u<="), [sym("+"), sym("kp0"), sym("slen")], sym("e0")]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("kp0"), sym("slen")]],
                                [
                                    sym("$x10"),
                                    sym("mk"),
                                    [sym("call"), "rt_intern_buf_ptr", sym("kp0"), sym("slen")],
                                    sym("kfast"),
                                    1
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("kop"), 1], [sym("u<="), [sym("+"), sym("c0"), 9], sym("e0")]],
                            [
                                sym("$x9"),
                                [sym("xv"), [sym("$x6"), sym("c0"), 1]],
                                [
                                    sym("$x11"),
                                    [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3], 3], sym("xv")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("c0"), 9]],
                                    [sym("$x10"), sym("mk"), [sym("fix-word"), [sym("shl"), sym("xv"), 3]], sym("kfast"), 1]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("$x13"),
                sym("kfast"),
                [
                    sym("progn"),
                    [sym("set!"), sym("mk"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]],
                    [sym("$x13"), [sym("$x6"), sym("cst"), 16], [sym("ret"), [None]]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("mv"), sym("val"), [None]],
                    [
                        sym("$x2"),
                        sym("c1"),
                        [sym("$x6"), sym("cst"), 0],
                        sym("e1"),
                        [sym("$x6"), sym("cst"), 8],
                        sym("vfast"),
                        0
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), sym("sb_fast"), [sym("u<"), sym("c1"), sym("e1")]],
                    [
                        sym("$x9"),
                        [sym("vop"), [sym("$x5"), [sym("i64->ptr"), sym("c1")], 0]],
                        [
                            sym("$x13"),
                            sym("vop"),
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("c1"), 1]],
                                [sym("set!"), sym("vfast"), 1]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("vop"), 1], [sym("u<="), [sym("+"), sym("c1"), 9], sym("e1")]],
                                [
                                    sym("$x9"),
                                    [sym("xv"), [sym("$x6"), sym("c1"), 1]],
                                    [
                                        sym("$x11"),
                                        [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3], 3], sym("xv")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("c1"), 9]],
                                        [sym("$x10"), sym("mv"), [sym("fix-word"), [sym("shl"), sym("xv"), 3]], sym("vfast"), 1]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("vop"), 3], [sym("u<="), [sym("+"), sym("c1"), 5], sym("e1")]],
                                    [
                                        sym("$x9"),
                                        [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("c1")], 1], sym("vp0"), [sym("+"), sym("c1"), 5]],
                                        [
                                            sym("$x11"),
                                            [
                                                sym("and"),
                                                [sym("u<="), sym("slen"), 67108864],
                                                [sym("u<="), [sym("+"), sym("vp0"), sym("slen")], sym("e1")]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("vp0"), sym("slen")]],
                                            [
                                                sym("$x10"),
                                                sym("mv"),
                                                [sym("call"), "rt_w1s_str_from_buf", sym("vp0"), sym("slen")],
                                                sym("vfast"),
                                                1
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("=="), sym("vop"), 4], [sym("u<="), [sym("+"), sym("c1"), 5], sym("e1")]],
                                        [
                                            sym("$x9"),
                                            [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("c1")], 1], sym("vp0"), [sym("+"), sym("c1"), 5]],
                                            [
                                                sym("$x11"),
                                                [
                                                    sym("and"),
                                                    [sym("u<="), sym("slen"), 4096],
                                                    [sym("u<="), [sym("+"), sym("vp0"), sym("slen")], sym("e1")]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("vp0"), sym("slen")]],
                                                [
                                                    sym("$x10"),
                                                    sym("mv"),
                                                    [sym("call"), "rt_intern_buf_ptr", sym("vp0"), sym("slen")],
                                                    sym("vfast"),
                                                    1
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
                    sym("$x13"),
                    sym("vfast"),
                    [
                        sym("progn"),
                        [sym("set!"), sym("mv"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]],
                        [sym("$x13"), [sym("$x6"), sym("cst"), 16], [sym("ret"), [None]]]
                    ]
                ],
                [sym("set!"), sym("m"), [sym("call"), "rt_fbip_map_put", sym("m"), sym("mk"), sym("mv")]]
            ]
        ],
        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
    ], [sym("ret"), sym("m")]]]]

# Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.3).
# local
def xa_air_rt_w2p_lock_g_14_s3():
    return [sym("$x11"), [sym("=="), sym("op"), 6], [
        sym("$x14"),
        [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ], [
        sym("$x9"),
        [sym("cnt"), [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0], sym("p0"), [sym("+"), sym("cur"), 4]],
        [
            sym("$x14"),
            [
                sym("or"),
                [sym("u>"), sym("cnt"), 33554432],
                [sym("u>"), sym("cnt"), [sym("-"), sym("end"), sym("p0")]]
            ],
            [sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        [sym("store"), sym("i64"), sym("cp"), 0, sym("p0")],
        [
            sym("let"),
            [
                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("cnt")]],
                [
                    sym("sb_fast"),
                    sym("b1"),
                    [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2], [sym("<"), sym("depth"), 256]]
                ],
                [sym("i"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                    sym("let"),
                    [
                        [sym("el"), sym("val"), [None]],
                        [
                            sym("$x2"),
                            sym("c0"),
                            [sym("$x6"), sym("cst"), 0],
                            sym("e0"),
                            [sym("$x6"), sym("cst"), 8],
                            sym("fast"),
                            0
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), sym("sb_fast"), [sym("u<"), sym("c0"), sym("e0")]],
                        [
                            sym("$x9"),
                            [sym("eop"), [sym("$x5"), [sym("i64->ptr"), sym("c0")], 0]],
                            [
                                sym("$x13"),
                                sym("eop"),
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("c0"), 1]],
                                    [sym("set!"), sym("fast"), 1]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("eop"), 1], [sym("u<="), [sym("+"), sym("c0"), 9], sym("e0")]],
                                    [
                                        sym("$x9"),
                                        [sym("xv"), [sym("$x6"), sym("c0"), 1]],
                                        [
                                            sym("$x11"),
                                            [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3], 3], sym("xv")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("c0"), 9]],
                                            [sym("$x10"), sym("el"), [sym("fix-word"), [sym("shl"), sym("xv"), 3]], sym("fast"), 1]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("=="), sym("eop"), 4], [sym("u<="), [sym("+"), sym("c0"), 5], sym("e0")]],
                                        [
                                            sym("$x9"),
                                            [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("c0")], 1], sym("sp0"), [sym("+"), sym("c0"), 5]],
                                            [
                                                sym("$x11"),
                                                [
                                                    sym("and"),
                                                    [sym("u<="), sym("slen"), 4096],
                                                    [sym("u<="), [sym("+"), sym("sp0"), sym("slen")], sym("e0")]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("sp0"), sym("slen")]],
                                                [
                                                    sym("$x10"),
                                                    sym("el"),
                                                    [sym("call"), "rt_intern_buf_ptr", sym("sp0"), sym("slen")],
                                                    sym("fast"),
                                                    2
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("=="), sym("eop"), 3], [sym("u<="), [sym("+"), sym("c0"), 5], sym("e0")]],
                                            [
                                                sym("$x9"),
                                                [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("c0")], 1], sym("sp0"), [sym("+"), sym("c0"), 5]],
                                                [
                                                    sym("$x11"),
                                                    [
                                                        sym("and"),
                                                        [sym("u<="), sym("slen"), 67108864],
                                                        [sym("u<="), [sym("+"), sym("sp0"), sym("slen")], sym("e0")]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("sp0"), sym("slen")]],
                                                    [
                                                        sym("$x10"),
                                                        sym("el"),
                                                        [sym("call"), "rt_w1s_str_from_buf", sym("sp0"), sym("slen")],
                                                        sym("fast"),
                                                        2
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
                        [sym("=="), sym("fast"), 1],
                        [
                            sym("storex"),
                            sym("val"),
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 5]],
                            sym("i"),
                            8,
                            16,
                            sym("el")
                        ],
                        [
                            sym("progn"),
                            [
                                sym("$x13"),
                                sym("fast"),
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("el"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]],
                                    [sym("$x13"), [sym("$x6"), sym("cst"), 16], [sym("ret"), [None]]]
                                ]
                            ],
                            [
                                sym("$x9"),
                                [
                                    sym("vobj"),
                                    [sym("-"), [sym("val->i64"), sym("out")], 5],
                                    sym("ns"),
                                    [sym("tc-load"), sym("nursery-start")],
                                    sym("ne"),
                                    [sym("tc-load"), sym("nursery-end")]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("u>="), sym("vobj"), sym("ns")], [sym("u<"), sym("vobj"), sym("ne")]],
                                    [sym("storex"), sym("val"), [sym("i64->ptr"), sym("vobj")], sym("i"), 8, 16, sym("el")],
                                    [
                                        sym("call-void"),
                                        "rt_rem_slot",
                                        [sym("+"), sym("vobj"), [sym("+"), 16, [sym("shl"), sym("i"), 3]]],
                                        [sym("val->i64"), sym("el")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ],
            [sym("ret"), sym("out")]
        ]
    ]]

# Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.4).
# local
def xa_air_rt_w2p_lock_g_14_s4():
    return [
        sym("$x11"),
        [
            sym("or"),
            [sym("=="), sym("op"), 12],
            [sym("=="), sym("op"), 21],
            [sym("=="), sym("op"), 16],
            [sym("=="), sym("op"), 17],
            [sym("=="), sym("op"), 18]
        ],
        [
            sym("$x14"),
            [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
            [sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        [
            sym("$x8"),
            [
                sym("cnt"),
                [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0],
                sym("p0"),
                [sym("+"), sym("cur"), 4],
                sym("eb"),
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 12], [sym("=="), sym("op"), 21]],
                    8,
                    [sym("if"), [sym("=="), sym("op"), 18], 1, 4]
                ],
                sym("maxc"),
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 12], [sym("=="), sym("op"), 21]],
                    33554430,
                    [sym("if"), [sym("=="), sym("op"), 18], 268435456, 134217724]
                ],
                sym("sub"),
                [
                    sym("if"),
                    [sym("=="), sym("op"), 12],
                    136,
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 21],
                        56,
                        [sym("if"), [sym("=="), sym("op"), 16], 88, [sym("if"), [sym("=="), sym("op"), 17], 184, 248]]
                    ]
                ],
                sym("dbytes"),
                [sym("*"), sym("cnt"), sym("eb")]
            ],
            [
                sym("$x14"),
                [
                    sym("or"),
                    [sym("u>"), sym("cnt"), sym("maxc")],
                    [sym("u>"), [sym("+"), sym("p0"), sym("dbytes")], sym("end")]
                ],
                [sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p0"), sym("dbytes")]],
            [
                sym("$x8"),
                [
                    sym("totb"),
                    [sym("and"), [sym("+"), [sym("+"), 16, sym("dbytes")], 7], -8],
                    sym("p"),
                    [sym("call"), "rt_alloc", sym("totb")]
                ],
                [
                    sym("$x3"),
                    [sym("i64->ptr"), sym("p")],
                    0,
                    [sym("or"), [sym("shl"), sym("totb"), 8], sym("sub")],
                    8,
                    sym("cnt")
                ],
                [
                    sym("if"),
                    [sym(">"), sym("totb"), 16],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("totb")]], -8, 0]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("dbytes"), 0],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("p"), 16]],
                        [sym("i64->ptr"), sym("p0")],
                        sym("dbytes")
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ]
    ]

# Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.5).
# local
def xa_air_rt_w2p_lock_g_14_s5():
    return [
        sym("$x11"),
        [sym("or"), [sym("=="), sym("op"), 13], [sym("=="), sym("op"), 14]],
        [
            sym("$x14"),
            [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
            [sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        [
            sym("$x9"),
            [
                sym("nf"),
                [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0],
                sym("sub"),
                [sym("if"), [sym("=="), sym("op"), 13], 120, 152]
            ],
            [sym("$x14"), [sym("u>"), sym("nf"), 33554432], [sym("call"), "rt_w2p_dec_fail", sym("cst")]],
            [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 4]],
            [
                sym("let"),
                [[sym("tval"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                [sym("$x13"), [sym("$x6"), sym("cst"), 16], [sym("ret"), [None]]],
                [
                    sym("$x14"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("tval")], 7], 3],
                    [sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                [
                    sym("$x8"),
                    [
                        sym("c2"),
                        [sym("$x6"), sym("cst"), 0],
                        sym("e2"),
                        [sym("$x6"), sym("cst"), 8],
                        sym("dbytes"),
                        [sym("shl"), sym("nf"), 3]
                    ],
                    [
                        sym("$x14"),
                        [sym("u>"), [sym("+"), sym("c2"), sym("dbytes")], sym("e2")],
                        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("c2"), sym("dbytes")]],
                    [
                        sym("$x8"),
                        [sym("totb"), [sym("+"), 16, sym("dbytes")], sym("p"), [sym("call"), "rt_alloc", sym("totb")]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("p")],
                            0,
                            [sym("or"), [sym("shl"), sym("totb"), 8], sym("sub")]
                        ],
                        [sym("store"), sym("val"), [sym("i64->ptr"), sym("p")], 8, sym("tval")],
                        [
                            sym("if"),
                            [sym(">"), sym("dbytes"), 0],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("p"), 16]],
                                [sym("i64->ptr"), sym("c2")],
                                sym("dbytes")
                            ]
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ]
    ]

# Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.6).
# local
def xa_air_rt_w2p_lock_g_14_s6():
    return [
        sym("$x11"),
        [sym("=="), sym("op"), 20],
        [
            sym("$x14"),
            [sym("or"), [sym("!="), sym("is_rem"), 0], [sym("u>"), [sym("+"), sym("cur"), 20], sym("end")]],
            [sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        [
            sym("$x9"),
            [
                sym("fn_p"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0],
                sym("ar"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8],
                sym("nenv"),
                [sym("$x29"), [sym("i64->ptr"), sym("cur")], 16],
                sym("p0"),
                [sym("+"), sym("cur"), 20]
            ],
            [
                sym("$x14"),
                [
                    sym("or"),
                    [sym("u>"), sym("nenv"), 65536],
                    [sym("u>"), sym("nenv"), [sym("-"), sym("end"), sym("p0")]]
                ],
                [sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            [sym("store"), sym("i64"), sym("cp"), 0, sym("p0")],
            [
                sym("let"),
                [[sym("sv"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                [sym("$x13"), [sym("$x6"), sym("cst"), 16], [sym("ret"), [None]]],
                [
                    sym("let"),
                    [
                        [
                            sym("clo"),
                            sym("val"),
                            [sym("call"), "rt_alloc_clo", sym("fn_p"), sym("ar"), sym("nenv"), sym("sv")]
                        ],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("nenv")],
                        [
                            sym("let"),
                            [[sym("ev"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                            [sym("$x13"), [sym("$x6"), sym("cst"), 16], [sym("ret"), [None]]],
                            [
                                sym("$x9"),
                                [
                                    sym("cobj"),
                                    [sym("-"), [sym("val->i64"), sym("clo")], 4],
                                    sym("ns"),
                                    [sym("tc-load"), sym("nursery-start")],
                                    sym("ne"),
                                    [sym("tc-load"), sym("nursery-end")]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("u>="), sym("cobj"), sym("ns")], [sym("u<"), sym("cobj"), sym("ne")]],
                                    [sym("storex"), sym("val"), [sym("i64->ptr"), sym("cobj")], sym("i"), 8, 40, sym("ev")],
                                    [
                                        sym("call-void"),
                                        "rt_rem_slot",
                                        [sym("+"), sym("cobj"), [sym("+"), 40, [sym("shl"), sym("i"), 3]]],
                                        [sym("val->i64"), sym("ev")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("ret"), sym("clo")]
                ]
            ]
        ]
    ]

# Compact Wave 2 parallel lock, channel, and codec routines (part 14).
# local
def xa_air_rt_w2p_lock_g_14():
    return [append([
        sym("routine"),
        "rt_w2p_dec_val",
        [[sym("$x7"), sym("cst"), sym("depth")]],
        sym("->"),
        [sym("val")]
    ], [[sym("$x14"), [sym(">"), sym("depth"), 256], [sym("call"), "rt_w2p_dec_fail", sym("cst")]], [sym("if"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], [sym("call-void"), "rt_w1s_sb_tick"]], [sym("let*"), [
        [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]],
        [
            sym("$x2"),
            sym("cur"),
            [sym("load"), sym("i64"), sym("cp"), 0],
            sym("end"),
            [sym("load"), sym("i64"), sym("cp"), 8],
            sym("is_rem"),
            [sym("load"), sym("i64"), sym("cp"), 24]
        ]
    ], [sym("$x14"), [sym("u>="), sym("cur"), sym("end")], [sym("call"), "rt_w2p_dec_fail", sym("cst")]], [
        sym("$x9"),
        [sym("op"), [sym("$x5"), [sym("i64->ptr"), sym("cur")], 0]],
        [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1]],
        [sym("store"), sym("i64"), sym("cp"), 0, sym("cur")],
        [
            sym("$x11"),
            [sym("=="), sym("op"), 1],
            [
                sym("$x14"),
                [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")],
                [sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            [
                sym("$x9"),
                [sym("xv"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 8]],
                [
                    sym("$x14"),
                    [sym("!="), [sym("sar"), [sym("shl"), sym("xv"), 3], 3], sym("xv")],
                    [sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("xv"), 3]]]
            ]
        ],
        [sym("if"), [sym("=="), sym("op"), 0], [sym("ret"), [None]]],
        xa_air_rt_w2p_lock_g_14_s1(),
        [
            sym("$x11"),
            [sym("=="), sym("op"), 3],
            [
                sym("$x14"),
                [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
                [sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            [
                sym("$x9"),
                [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0], sym("p0"), [sym("+"), sym("cur"), 4]],
                [
                    sym("$x14"),
                    [
                        sym("or"),
                        [sym("u>"), sym("slen"), 67108864],
                        [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
                    ],
                    [sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p0"), sym("slen")]],
                [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]]
            ]
        ],
        [
            sym("$x11"),
            [sym("=="), sym("op"), 4],
            [
                sym("$x14"),
                [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
                [sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            [
                sym("$x9"),
                [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0], sym("p0"), [sym("+"), sym("cur"), 4]],
                [
                    sym("$x14"),
                    [
                        sym("or"),
                        [sym("u>"), sym("slen"), 4096],
                        [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
                    ],
                    [sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p0"), sym("slen")]],
                [sym("ret"), [sym("call"), "rt_intern_buf_ptr", sym("p0"), sym("slen")]]
            ]
        ],
        xa_air_rt_w2p_lock_g_14_s3(),
        xa_air_rt_w2p_lock_g_14_s2(),
        [
            sym("$x11"),
            [sym("=="), sym("op"), 10],
            [
                sym("$x14"),
                [sym("or"), [sym("!="), sym("is_rem"), 0], [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")]],
                [sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            [
                sym("$x8"),
                [
                    sym("sv"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0],
                    sym("m"),
                    [sym("-"), [sym("-"), sym("sv"), 2], 16],
                    sym("sb"),
                    [sym("tc-load"), sym("sandbox")]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 8]],
                [
                    sym("$x14"),
                    [
                        sym("or"),
                        [sym("=="), sym("sb"), 1],
                        [sym("=="), sym("sb"), 2],
                        [sym(">"), [sym("call"), "rt_w1s_max_heap_cap"], 0]
                    ],
                    [
                        sym("call"),
                        "rt_w1s_str_from_buf",
                        [sym("+"), sym("m"), 32],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 24]
                    ]
                ],
                [
                    sym("$x13"),
                    [sym("call"), "rt_w2p_sbin_register", sym("m")],
                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("m"), 16], 2]]]
            ]
        ],
        [
            sym("$x11"),
            [sym("or"), [sym("=="), sym("op"), 8], [sym("=="), sym("op"), 11]],
            [
                sym("$x14"),
                [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")],
                [sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            [
                sym("$x8"),
                [
                    sym("raw0"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0],
                    sym("hdr"),
                    [sym("if"), [sym("=="), sym("op"), 8], 4168, 4312],
                    sym("raw_v"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("op"), 8],
                            [sym("!="), sym("is_rem"), 0],
                            [sym("=="), [sym("shr"), sym("raw0"), 32], 0]
                        ],
                        [sym("or"), sym("raw0"), -4294967296],
                        sym("raw0")
                    ]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 8]],
                [
                    sym("let"),
                    [[sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16]]],
                    [sym("$x3"), [sym("i64->ptr"), sym("p")], 0, sym("hdr"), 8, sym("raw_v")],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        [
            sym("$x11"),
            [sym("=="), sym("op"), 2],
            [
                sym("$x14"),
                [sym("u>"), [sym("+"), sym("cur"), 12], sym("end")],
                [sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            [
                sym("$x8"),
                [
                    sym("sign"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0],
                    sym("nl"),
                    [sym("$x29"), [sym("i64->ptr"), sym("cur")], 8],
                    sym("p0"),
                    [sym("+"), sym("cur"), 12],
                    sym("lbytes"),
                    [sym("shl"), sym("nl"), 2]
                ],
                [
                    sym("$x14"),
                    [
                        sym("or"),
                        [sym("and"), [sym("!="), sym("sign"), 1], [sym("!="), sym("sign"), -1]],
                        [sym("=="), sym("nl"), 0],
                        [sym("u>"), sym("nl"), 65536],
                        [sym("u>"), [sym("+"), sym("p0"), sym("lbytes")], sym("end")]
                    ],
                    [sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                [
                    sym("$x13"),
                    [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("p0")], [sym("-"), sym("nl"), 1], 4, 0],
                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p0"), sym("lbytes")]],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("totb"),
                            [sym("and"), [sym("$x40"), 24, sym("lbytes"), 7], -8],
                            sym("p"),
                            [sym("call"), "rt_alloc", sym("totb")]
                        ],
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                    ],
                    [
                        sym("$x3"),
                        sym("pp"),
                        0,
                        [sym("or"), [sym("shl"), sym("totb"), 8], 48],
                        8,
                        sym("sign"),
                        16,
                        sym("nl")
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("totb"), 24],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("totb")]], -8, 0]
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("p"), 24]],
                        [sym("i64->ptr"), sym("p0")],
                        sym("lbytes")
                    ],
                    [sym("ret"), [sym("call"), "rt_big_norm", [sym("i64->val"), [sym("or"), sym("p"), 6]]]]
                ]
            ]
        ],
        xa_air_rt_w2p_lock_g_14_s4(),
        xa_air_rt_w2p_lock_g_14_s5(),
        [
            sym("$x11"),
            [sym("=="), sym("op"), 15],
            [
                sym("$x14"),
                [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
                [sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            [
                sym("$x9"),
                [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0], sym("p0"), [sym("+"), sym("cur"), 4]],
                [
                    sym("$x14"),
                    [
                        sym("or"),
                        [sym("u>"), sym("slen"), 67108864],
                        [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
                    ],
                    [sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p0"), sym("slen")]],
                [
                    sym("let*"),
                    [
                        [sym("bstr"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]],
                        [sym("sp"), sym("i64"), [sym("call"), "rt_alloc", 32]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0, 8392],
                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("sp")], 8, sym("bstr")],
                    [sym("$x3"), [sym("i64->ptr"), sym("sp")], 16, 0, 24, sym("slen")],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("sp"), 5]]]
                ]
            ]
        ],
        [
            sym("$x11"),
            [sym("=="), sym("op"), 19],
            [
                sym("$x14"),
                [sym("or"), [sym("!="), sym("is_rem"), 0], [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")]],
                [sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            [
                sym("$x9"),
                [sym("pend"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 8]],
                [
                    sym("let"),
                    [[sym("fslot"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                    [sym("$x13"), [sym("$x6"), sym("cst"), 16], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0, 6320],
                        [sym("store"), sym("val"), [sym("i64->ptr"), sym("fp")], 8, sym("fslot")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16, sym("pend")],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("pend"), 0], [sym("!="), sym("pend"), 1], [sym("!="), sym("pend"), 2]],
                            [
                                sym("$x13"),
                                [sym("call"), "rt_w1s_fut_weak_reg", sym("fp"), sym("pend"), 0],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56]], 0, 1]
                            ]
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5]]]
                    ]
                ]
            ]
        ],
        xa_air_rt_w2p_lock_g_14_s6(),
        [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
    ]]])]

# Compact Wave 2 parallel lock, channel, and codec routines (part 15).
# local
def xa_air_rt_w2p_lock_g_15():
    return [
        [
            sym("routine"),
            "rt_wire_decode",
            [[sym("msg"), sym("i64")]],
            sym("->"),
            [sym("val"), sym("i64")],
            [
                sym("let*"),
                [
                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
                    [
                        sym("$x2"),
                        sym("fl"),
                        [sym("load"), sym("i64"), sym("mp"), 16],
                        sym("is_rem"),
                        [sym("and"), [sym("shr"), sym("fl"), 62], 1],
                        sym("plen"),
                        [sym("and"), sym("fl"), 4294967295],
                        sym("beg"),
                        [sym("+"), sym("msg"), 24],
                        sym("end"),
                        [sym("+"), sym("beg"), sym("plen")],
                        sym("cst"),
                        [sym("ptr->i64"), [sym("alloca"), 32]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("is_rem"), 0],
                        [sym("!="), [sym("and"), sym("fl"), [sym("shl"), 1, 60]], 0]
                    ],
                    [sym("call-void"), "rt_w2p_hold_gc_pressure"]
                ],
                [
                    sym("let"),
                    [[sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]]],
                    [sym("$x3"), sym("cp"), 0, sym("beg"), 8, sym("end"), 16, 1, 24, sym("is_rem")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("v"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), 0]],
                        [sym("cp2"), sym("ptr"), [sym("i64->ptr"), sym("cst")]],
                        [sym("ok"), sym("i64"), [sym("load"), sym("i64"), sym("cp2"), 16]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("ok"), 0],
                            [sym("!="), sym("is_rem"), 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("cp2"), 0], [sym("load"), sym("i64"), sym("cp2"), 8]]
                        ],
                        [sym("set!"), sym("ok"), 0]
                    ],
                    [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0], sym("v"), [None]], sym("ok")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_xheap_copy",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x9"),
                [
                    sym("msg"),
                    [sym("call"), "rt_wire_encode", sym("v"), 0],
                    sym("one"),
                    [sym("ptr->i64"), [sym("alloca"), 8]],
                    sym("tcr"),
                    [sym("tc-load"), sym("base")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("one")], 0, [sym("or"), sym("msg"), 1]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69656]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69664]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69672]], 0, sym("one")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69680]], 0, 1],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69688]], 0, 0],
                [
                    sym("let-mv"),
                    [[sym("out"), sym("val")], [sym("ok"), sym("i64")]],
                    [sym("call"), "rt_wire_decode", sym("msg")],
                    [sym("call"), "rt_w2p_pool_rec_clear"],
                    [sym("call-void"), "rt_w2p_msg_free", sym("msg")],
                    [
                        sym("if"),
                        [sym("=="), sym("ok"), 0],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ]
    ]

# Raw compact lock, channel, and codec routine group for w2_par_lock.
# local
def xa_air_rt_w2p_lock_raw():
    return append(
        xa_air_rt_w2p_lock_g_1(),
        append(
            xa_air_rt_w2p_lock_g_2(),
            append(
                xa_air_rt_w2p_lock_g_3(),
                append(
                    xa_air_rt_w2p_lock_g_4(),
                    append(
                        xa_air_rt_w2p_lock_g_5(),
                        append(
                            xa_air_rt_w2p_lock_g_6(),
                            append(
                                xa_air_rt_w2p_lock_g_7(),
                                append(
                                    xa_air_rt_w2p_lock_g_8(),
                                    append(
                                        xa_air_rt_w2p_lock_g_9(),
                                        append(
                                            xa_air_rt_w2p_lock_g_10(),
                                            append(
                                                xa_air_rt_w2p_lock_g_11(),
                                                append(
                                                    xa_air_rt_w2p_lock_g_12(),
                                                    append(xa_air_rt_w2p_lock_g_13(), append(xa_air_rt_w2p_lock_g_14(), xa_air_rt_w2p_lock_g_15()))
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Public export returning Wave 2 parallel lock, channel, and codec Alien-S v2 routines (eagerly expanded).
def xa_air_rt_w2p_lock_codec_routines():
    return xa_air_rt_w1n_expand_list(xa_air_rt_w2p_lock_raw(), None, xa_air_rt_w1n_stmpl(), None)

# Lazy lock, channel, and codec routines expanded on demand only when reachable.
def xa_air_rt_w2p_lock_codec_routines_lazy():
    return xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_lock_raw(), sym("w2p"), None, None)

