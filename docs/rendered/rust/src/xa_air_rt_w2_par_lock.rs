// [Alien pure view (rust) | 26 fns, 0 structs | 0 effectful]

/// Compact Wave 2 parallel lock, channel, and codec routines (part 1).
// local
fn xa_air_rt_w2p_lock_g_1() -> Val {
    vec![vec![
        sym("routine"),
        "rt_spin_lock",
        vec![vec![sym("lock_ptr"), sym("i64")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![
            sym("let"),
            vec![vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), sym("lock_ptr")]]],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("xchg"), sym("i64"), sym("lp"), 0, 1], 0],
                vec![sym("ret")]
            ],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("while"),
                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), sym("lp"), 0], 0],
                    vec![sym("spin-hint")]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("xchg"), sym("i64"), sym("lp"), 0, 1], 0],
                    vec![sym("ret")]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_spin_unlock",
        vec![vec![sym("lock_ptr"), sym("i64")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("lock_ptr")], 0, 0]
    ], vec![
        sym("routine"),
        "rt_w2p_tc_lock_set",
        vec![vec![sym("bit"), sym("i64")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("lp"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 432]]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("lp"),
                0,
                vec![sym("or"), vec![sym("load"), sym("i64"), sym("lp"), 0], sym("bit")]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_tc_lock_clr",
        vec![vec![sym("bit"), sym("i64")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("lp"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 432]]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("lp"),
                0,
                vec![sym("and"), vec![sym("load"), sym("i64"), sym("lp"), 0], vec![sym("xor"), -1, sym("bit")]]
            ]
        ]
    ], vec![sym("routine"), "rt_perm_alloc_try", vec![vec![sym("nbytes"), sym("i64")]], sym("i64"), vec![sym("if"), vec![sym("u>"), sym("nbytes"), 536870912], vec![sym("ret"), 0]], vec![
        sym("$x8"),
        vec![
            sym("sz"),
            vec![
                sym("if"),
                vec![sym("<="), sym("nbytes"), 0],
                8,
                vec![sym("and"), vec![sym("+"), sym("nbytes"), 7], -8]
            ],
            sym("tc"),
            vec![sym("tc-load"), sym("base")],
            sym("sb"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0]
        ],
        vec![
            sym("if"),
            vec![sym("and"), vec![sym("!="), sym("sb"), 2], vec![sym("u<="), sym("sz"), 4096]],
            vec![
                sym("$x9"),
                vec![
                    sym("tp"),
                    vec![sym("$x6"), vec![sym("+"), sym("tc"), 69936], 0],
                    sym("te"),
                    vec![sym("$x6"), vec![sym("+"), sym("tc"), 69944], 0]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("and"),
                        vec![sym("u<="), sym("tp"), sym("te")],
                        vec![sym("u<="), sym("sz"), vec![sym("-"), sym("te"), sym("tp")]]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69936]],
                        0,
                        vec![sym("+"), sym("tp"), sym("sz")]
                    ],
                    vec![sym("ret"), sym("tp")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("laddr"), sym("i64"), vec![sym("sym-addr"), "rt_perm_lock"]],
                        vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), sym("laddr")]],
                        vec![sym("tlp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 432]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("lp"), 0, 1], 0],
                        vec![sym("call-void"), "rt_spin_lock", sym("laddr")]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        sym("tlp"),
                        0,
                        vec![sym("or"), vec![sym("load"), sym("i64"), sym("tlp"), 0], 1]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("pp_addr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_ptr"]]],
                            vec![sym("pe_addr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_end"]]],
                            vec![
                                sym("$x2"),
                                sym("p"),
                                vec![sym("load"), sym("i64"), sym("pp_addr"), 0],
                                sym("pend"),
                                vec![sym("load"), sym("i64"), sym("pe_addr"), 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>"), vec![sym("+"), sym("p"), 32768], sym("pend")],
                            vec![
                                sym("let"),
                                vec![vec![sym("hp_i"), sym("i64"), 0], vec![sym("slab_sz"), sym("i64"), 8388608]],
                                vec![
                                    sym("impl"),
                                    vec![sym("static"), vec![sym("progn")]],
                                    vec![
                                        sym("portable"),
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("hp_i"), vec![sym("sym-addr"), "rt_perm_chunk_head"]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hp_i")], 0], 0],
                                                vec![sym("set!"), sym("slab_sz"), 65536]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![sym("m"), vec![sym("sys"), sym("mmap"), 0, sym("slab_sz"), 3, 34, -1, 0]],
                                    vec![
                                        sym("$x11"),
                                        vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            sym("tlp"),
                                            0,
                                            vec![sym("and"), vec![sym("load"), sym("i64"), sym("tlp"), 0], -2]
                                        ],
                                        vec![sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                                        vec![sym("ret"), 0]
                                    ],
                                    vec![
                                        sym("impl"),
                                        vec![
                                            sym("static"),
                                            vec![sym("$x10"), sym("p"), sym("m"), sym("pend"), vec![sym("+"), sym("m"), sym("slab_sz")]],
                                            vec![sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                                        ],
                                        vec![
                                            sym("portable"),
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("hp_addr"), sym("ptr"), vec![sym("i64->ptr"), sym("hp_i")]]],
                                                vec![
                                                    sym("$x3"),
                                                    vec![sym("i64->ptr"), sym("m")],
                                                    0,
                                                    vec![sym("load"), sym("i64"), sym("hp_addr"), 0],
                                                    8,
                                                    sym("slab_sz")
                                                ],
                                                vec![sym("store"), sym("i64"), sym("hp_addr"), 0, sym("m")]
                                            ],
                                            vec![
                                                sym("$x10"),
                                                sym("p"),
                                                vec![sym("+"), sym("m"), 16],
                                                sym("pend"),
                                                vec![sym("+"), sym("m"), sym("slab_sz")]
                                            ],
                                            vec![sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp_addr"), 0, vec![sym("+"), sym("p"), 32768]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("tlp"),
                            0,
                            vec![sym("and"), vec![sym("load"), sym("i64"), sym("tlp"), 0], -2]
                        ],
                        vec![sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69936]],
                            0,
                            vec![sym("+"), sym("p"), sym("sz")]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69944]],
                            0,
                            vec![sym("+"), sym("p"), 32768]
                        ],
                        vec![sym("ret"), sym("p")]
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("sb"), 2],
            vec![
                sym("$x8"),
                vec![
                    sym("cur_hp"),
                    vec![sym("hp-get")],
                    sym("sbhp"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0],
                    sym("used"),
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("cur_hp"), sym("sbhp")],
                        vec![sym("-"), sym("cur_hp"), sym("sbhp")],
                        0
                    ],
                    sym("mlft"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u>"), sym("used"), sym("mlft")],
                        vec![sym("u>"), sym("sz"), vec![sym("-"), sym("mlft"), sym("used")]]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_sandbox_mem_err"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("nrem"),
                        vec![sym("-"), vec![sym("-"), sym("mlft"), sym("used")], sym("sz")],
                        sym("orig_hl"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]], 0],
                        sym("avail"),
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("orig_hl"), sym("cur_hp")],
                            vec![sym("-"), sym("orig_hl"), sym("cur_hp")],
                            0
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]],
                        0,
                        sym("nrem")
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]],
                        0,
                        sym("cur_hp")
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 416]],
                        0,
                        sym("cur_hp")
                    ],
                    vec![
                        sym("hl-set"),
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("nrem"), sym("avail")],
                            vec![sym("+"), sym("cur_hp"), sym("nrem")],
                            sym("orig_hl")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("laddr"), sym("i64"), vec![sym("sym-addr"), "rt_perm_lock"]],
                vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), sym("laddr")]],
                vec![sym("tlp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 432]]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("lp"), 0, 1], 0],
                vec![sym("call-void"), "rt_spin_lock", sym("laddr")]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("tlp"),
                0,
                vec![sym("or"), vec![sym("load"), sym("i64"), sym("tlp"), 0], 1]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("pp_addr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_ptr"]]],
                    vec![sym("pe_addr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_end"]]],
                    vec![
                        sym("$x2"),
                        sym("p"),
                        vec![sym("load"), sym("i64"), sym("pp_addr"), 0],
                        sym("pend"),
                        vec![sym("load"), sym("i64"), sym("pe_addr"), 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), vec![sym("+"), sym("p"), sym("sz")], sym("pend")],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("need"),
                            vec![sym("+"), sym("sz"), 16],
                            sym("chunk"),
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("need"), 8388608],
                                8388608,
                                vec![sym("and"), vec![sym("+"), sym("need"), 4095], -4096]
                            ],
                            sym("m"),
                            vec![sym("sys"), sym("mmap"), 0, sym("chunk"), 3, 34, -1, 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("tlp"),
                                0,
                                vec![sym("and"), vec![sym("load"), sym("i64"), sym("tlp"), 0], -2]
                            ],
                            vec![sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("static"),
                                vec![sym("set!"), sym("p"), sym("m")],
                                vec![sym("set!"), sym("pend"), vec![sym("+"), sym("m"), sym("chunk")]],
                                vec![sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("let"),
                                    vec![vec![sym("hp_addr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_chunk_head"]]]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("m")],
                                        0,
                                        vec![sym("load"), sym("i64"), sym("hp_addr"), 0]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 8, sym("chunk")],
                                    vec![sym("store"), sym("i64"), sym("hp_addr"), 0, sym("m")]
                                ],
                                vec![sym("set!"), sym("p"), vec![sym("+"), sym("m"), 16]],
                                vec![sym("set!"), sym("pend"), vec![sym("+"), sym("m"), sym("chunk")]],
                                vec![sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                            ]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("pp_addr"), 0, vec![sym("+"), sym("p"), sym("sz")]],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("tlp"),
                    0,
                    vec![sym("and"), vec![sym("load"), sym("i64"), sym("tlp"), 0], -2]
                ],
                vec![sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                vec![sym("ret"), sym("p")]
            ]
        ]
    ]], vec![
        sym("routine"),
        "rt_perm_alloc",
        vec![vec![sym("nbytes"), sym("i64")]],
        sym("i64"),
        vec![
            sym("if"),
            vec![sym("u>"), sym("nbytes"), 536870912],
            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
        ],
        vec![
            sym("$x9"),
            vec![sym("p"), vec![sym("call"), "rt_perm_alloc_try", sym("nbytes")]],
            vec![
                sym("if"),
                vec![sym("=="), sym("p"), 0],
                vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), 0]]
            ],
            vec![sym("ret"), sym("p")]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_alloc_local_id",
        None,
        sym("i64"),
        vec![
            sym("let"),
            vec![vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_next_local_id"]]]],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("$x8"),
                    vec![
                        sym("cur"),
                        vec![sym("load-acq"), sym("i64"), sym("ap"), 0],
                        sym("base"),
                        vec![sym("if"), vec![sym("<"), sym("cur"), 2], 2, sym("cur")],
                        sym("nxt"),
                        vec![sym("+"), sym("base"), 1]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                        vec![sym("cas"), sym("i64"), sym("ap"), 0, sym("cur"), sym("nxt")],
                        vec![sym("if"), sym("ok"), vec![sym("ret"), sym("base")]]
                    ]
                ]
            ],
            vec![sym("ret"), 0]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_semi_sz",
        None,
        sym("i64"),
        vec![
            sym("$x9"),
            vec![
                sym("s"),
                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_semi_size"]], 0]
            ],
            vec![sym("ret"), vec![sym("if"), vec![sym("<="), sym("s"), 0], 33554432, sym("s")]]
        ]
    ]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 2).
// local
fn xa_air_rt_w2p_lock_g_2() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_sym_find_range",
            vec![
                vec![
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
            vec![
                sym("$x9"),
                vec![
                    sym("m80"),
                    -9187201950435737472,
                    sym("c3f"),
                    4557430888798830399,
                    sym("c25"),
                    2676586395008836901,
                    sym("cur"),
                    sym("cur_in")
                ],
                vec![
                    sym("while"),
                    vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("!="), sym("cur"), sym("stop")]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], sym("h")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("nv"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("cur")], 8]],
                                vec![
                                    sym("$x2"),
                                    sym("no"),
                                    vec![sym("-"), vec![sym("val->i64"), sym("nv")], 2],
                                    sym("nl"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("no")], 8]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("nl"), sym("slen")],
                                vec![
                                    sym("$x9"),
                                    vec![sym("sb"), vec![sym("+"), sym("no"), 16], sym("k"), 0, sym("ok"), 1],
                                    vec![
                                        sym("while"),
                                        vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("slen")],
                                        vec![
                                            sym("$x9"),
                                            vec![
                                                sym("q1"),
                                                vec![sym("$x6"), vec![sym("+"), sym("src_bytes"), sym("k")], 0],
                                                sym("q2"),
                                                vec![sym("$x6"), vec![sym("+"), sym("sb"), sym("k")], 0]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("q1"), sym("q2")],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("!="), sym("downcase_src"), 0],
                                                        vec![sym("=="), vec![sym("and"), sym("q1"), sym("m80")], 0]
                                                    ],
                                                    vec![
                                                        sym("$x9"),
                                                        vec![
                                                            sym("up"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("xor"), vec![sym("+"), sym("q1"), sym("c3f")], vec![sym("+"), sym("q1"), sym("c25")]],
                                                                sym("m80")
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), vec![sym("or"), sym("q1"), vec![sym("shr"), sym("up"), 2]], sym("q2")],
                                                            vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("$x13"),
                                                        sym("downcase_src"),
                                                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]],
                                                        vec![sym("break")]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                    ],
                                    vec![
                                        sym("$x12"),
                                        sym("ok"),
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("slen")],
                                            vec![
                                                sym("$x9"),
                                                vec![
                                                    sym("c1"),
                                                    vec![sym("$x5"), vec![sym("i64->ptr"), sym("src_bytes")], sym("k")],
                                                    sym("c2"),
                                                    vec![sym("$x5"), vec![sym("i64->ptr"), sym("sb")], sym("k")]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("c1"), sym("c2")],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("=="), sym("downcase_src"), 0],
                                                            vec![sym("u>="), vec![sym("-"), sym("c1"), 65], 26],
                                                            vec![sym("!="), vec![sym("+"), sym("c1"), 32], sym("c2")]
                                                        ],
                                                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("ok"), 0],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 3]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]
                    ]
                ],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sym_find_bucket",
            vec![vec![sym("$x7"), sym("bkt"), sym("src_bytes"), sym("slen"), sym("h"), sym("downcase_src")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![
                    sym("bkts"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                    sym("cur"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("bkt"), 3]]],
                        0
                    ]
                ],
                vec![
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
        vec![
            sym("routine"),
            "rt_w2p_copy_lower",
            vec![vec![sym("$x7"), sym("dst"), sym("buf"), sym("slen")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![
                    sym("m80"),
                    -9187201950435737472,
                    sym("c3f"),
                    4557430888798830399,
                    sym("c25"),
                    2676586395008836901,
                    sym("j"),
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("+"), sym("j"), 8], sym("slen")],
                    vec![
                        sym("$x9"),
                        vec![sym("w"), vec![sym("$x6"), vec![sym("+"), sym("buf"), sym("j")], 0]],
                        vec![
                            sym("$x13"),
                            vec![sym("and"), sym("w"), sym("m80")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("up"),
                                        sym("i64"),
                                        vec![
                                            sym("and"),
                                            vec![sym("xor"), vec![sym("+"), sym("w"), sym("c3f")], vec![sym("+"), sym("w"), sym("c25")]],
                                            sym("m80")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("j")]],
                                    0,
                                    vec![sym("or"), sym("w"), vec![sym("shr"), sym("up"), 2]]
                                ]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("e8"), vec![sym("+"), sym("j"), 8], sym("k"), sym("j")],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), sym("e8")],
                                    vec![
                                        sym("$x9"),
                                        vec![
                                            sym("c"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("k")]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), vec![sym("-"), sym("c"), 65], 26],
                                            vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 32]]
                                        ],
                                        vec![sym("$x4"), vec![sym("i64->ptr"), sym("dst")], sym("k"), sym("c")],
                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("slen")],
                    vec![
                        sym("$x9"),
                        vec![sym("c"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("buf")], sym("j")]],
                        vec![
                            sym("if"),
                            vec![sym("u<"), vec![sym("-"), sym("c"), 65], 26],
                            vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 32]]
                        ],
                        vec![sym("$x4"), vec![sym("i64->ptr"), sym("dst")], sym("j"), sym("c")],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_perm_sym_str_ptr",
            vec![vec![sym("$x7"), sym("buf"), sym("slen")]],
            sym("i64"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("stot"),
                        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("slen")], 8], -8],
                        sym("sp"),
                        vec![sym("call"), "rt_perm_alloc", sym("stot")]
                    ],
                    vec![sym("spp"), sym("ptr"), vec![sym("i64->ptr"), sym("sp")]]
                ],
                vec![sym("if"), vec![sym("=="), sym("sp"), 0], vec![sym("ret"), 0]],
                vec![sym("$x3"), sym("spp"), 0, vec![sym("$x28"), sym("stot"), 8, 16], 8, sym("slen")],
                vec![sym("call-void"), "rt_w2p_copy_lower", vec![sym("+"), sym("sp"), 16], sym("buf"), sym("slen")],
                vec![sym("$x4"), vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), 16]], sym("slen"), 0],
                vec![sym("ret"), sym("sp")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_perm_sym_str",
            vec![vec![sym("s"), sym("val")], vec![sym("slen"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("os3"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                vec![sym("tailcall"), "rt_w2p_perm_sym_str_ptr", vec![sym("+"), sym("os3"), 16], sym("slen")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_perm_alloc_sym",
            vec![vec![sym("tot"), sym("i64")]],
            sym("i64"),
            vec![
                sym("if"),
                vec![sym("u<="), sym("tot"), 64],
                vec![
                    sym("$x8"),
                    vec![
                        sym("tc"),
                        vec![sym("tc-load"), sym("base")],
                        sym("sb"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("sb"), 2],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("tp"),
                                vec![sym("$x6"), vec![sym("+"), sym("tc"), 69936], 0],
                                sym("te"),
                                vec![sym("$x6"), vec![sym("+"), sym("tc"), 69944], 0],
                                sym("ap"),
                                vec![sym("and"), vec![sym("+"), sym("tp"), 63], -64]
                            ],
                            vec![
                                sym("$x11"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("ap"), sym("tp")],
                                    vec![sym("u<="), vec![sym("+"), sym("ap"), 64], sym("te")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69936]],
                                    0,
                                    vec![sym("+"), sym("ap"), 64]
                                ],
                                vec![sym("ret"), sym("ap")]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("tailcall"), "rt_perm_alloc", sym("tot")]
        ]
    ]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 3).
// local
fn xa_air_rt_w2p_lock_g_3() -> Val {
    vec![vec![
        sym("routine"),
        "rt_intern_buf_miss",
        vec![vec![sym("$x7"), sym("buf"), sym("n"), sym("bkt"), sym("h")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("$x12"),
            vec![
                sym("load-acq"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                0
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("bkts"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                    sym("slot_a"),
                    vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("bkt"), 3]],
                    sym("head0"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0]
                ],
                vec![
                    sym("$x12"),
                    sym("head0"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("found"),
                                sym("val"),
                                vec![sym("call"), "rt_w2p_sym_find_range", sym("head0"), 0, sym("buf"), sym("n"), sym("h"), 1]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("val->i64"), sym("found")], 7],
                            vec![sym("ret"), sym("found")]
                        ]
                    ]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("stot"),
                        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 8], -8],
                        sym("np"),
                        vec![sym("call"), "rt_w2p_perm_alloc_sym", vec![sym("+"), 32, sym("stot")]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("np"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("$x9"),
                        vec![sym("sp"), vec![sym("+"), sym("np"), 32]],
                        vec![
                            sym("$x3"),
                            vec![sym("i64->ptr"), sym("sp")],
                            0,
                            vec![sym("$x28"), sym("stot"), 8, 16],
                            8,
                            sym("n")
                        ],
                        vec![sym("call-void"), "rt_w2p_copy_lower", vec![sym("+"), sym("sp"), 16], sym("buf"), sym("n")],
                        vec![sym("$x4"), vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), 16]], sym("n"), 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("np")], 0, 8216],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), sym("np")],
                            8,
                            vec![sym("i64->val"), vec![sym("or"), sym("sp"), 2]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("np")], 16, sym("h")],
                        vec![
                            sym("$x9"),
                            vec![sym("head"), sym("head0"), sym("checked"), sym("head0")],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("head"), sym("checked")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("f2"),
                                                sym("val"),
                                                vec![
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
                                        vec![sym("$x14"), vec![sym("!="), vec![sym("val->i64"), sym("f2")], 7], sym("f2")],
                                        vec![sym("set!"), sym("checked"), sym("head")]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("np")], 24, sym("head")],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0, sym("head"), sym("np")],
                                    vec![sym("$x14"), sym("ok"), vec![sym("i64->val"), vec![sym("or"), sym("np"), 3]]],
                                    vec![sym("set!"), sym("head"), sym("old")]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![None]]
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym(">"), vec![sym("tc-load"), sym("arena-depth")], 0],
            vec![
                sym("$x8"),
                vec![
                    sym("stot"),
                    vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 8], -8],
                    sym("np"),
                    vec![sym("call"), "rt_w2p_perm_alloc_sym", vec![sym("+"), 32, sym("stot")]]
                ],
                vec![sym("if"), vec![sym("=="), sym("np"), 0], vec![sym("ret"), vec![None]]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("sp"), sym("i64"), vec![sym("+"), sym("np"), 32]],
                        vec![sym("spp"), sym("ptr"), vec![sym("i64->ptr"), sym("sp")]],
                        vec![sym("npp"), sym("ptr"), vec![sym("i64->ptr"), sym("np")]],
                        vec![
                            sym("$x2"),
                            sym("bkts"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                            sym("slot_a"),
                            vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("bkt"), 3]],
                            sym("head"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0]
                        ]
                    ],
                    vec![sym("$x3"), sym("spp"), 0, vec![sym("$x28"), sym("stot"), 8, 16], 8, sym("n")],
                    vec![sym("call-void"), "rt_w2p_copy_lower", vec![sym("+"), sym("sp"), 16], sym("buf"), sym("n")],
                    vec![sym("$x4"), vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), 16]], sym("n"), 0],
                    vec![sym("store"), sym("i64"), sym("npp"), 0, 8216],
                    vec![sym("store"), sym("val"), sym("npp"), 8, vec![sym("i64->val"), vec![sym("or"), sym("sp"), 2]]],
                    vec![sym("$x3"), sym("npp"), 16, sym("h"), 24, sym("head")],
                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0, sym("np")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("np"), 3]]]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![vec![sym("nm"), sym("val"), vec![sym("data"), "rt_d_empty"]]],
            vec![
                sym("if"),
                vec![sym(">"), sym("n"), 0],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("n"), 512],
                    vec![
                        sym("let"),
                        vec![vec![sym("tmp_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 512]]]],
                        vec![sym("call-void"), "rt_w2p_copy_lower", sym("tmp_i"), sym("buf"), sym("n")],
                        vec![sym("set!"), sym("nm"), vec![sym("call"), "rt_str_alloc", sym("n")]],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nm")], 2], 16]],
                            vec![sym("i64->ptr"), sym("tmp_i")],
                            sym("n")
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("$x9"),
                            vec![
                                sym("ns"),
                                vec![sym("tc-load"), sym("nursery-start")],
                                sym("ne"),
                                vec![sym("tc-load"), sym("nursery-end")],
                                sym("os"),
                                vec![sym("tc-load"), sym("old-start")],
                                sym("oe"),
                                vec![sym("tc-load"), sym("old-end")]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("ns"), 0],
                                        vec![sym("u>="), sym("buf"), sym("ns")],
                                        vec![sym("u<"), sym("buf"), sym("ne")]
                                    ],
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("os"), 0],
                                        vec![sym("u>="), sym("buf"), sym("os")],
                                        vec![sym("u<"), sym("buf"), sym("oe")]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_intern_heap"]]
                            ]
                        ],
                        vec![sym("set!"), sym("nm"), vec![sym("call"), "rt_str_alloc", sym("n")]],
                        vec![
                            sym("call-void"),
                            "rt_w2p_copy_lower",
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nm")], 2], 16],
                            sym("buf"),
                            sym("n")
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 32]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![
                        sym("$x2"),
                        sym("slot_a"),
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                            vec![sym("shl"), sym("bkt"), 3]
                        ],
                        sym("head"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, 8216],
                vec![sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                vec![sym("$x3"), sym("pp"), 16, sym("h"), 24, sym("head")],
                vec![sym("call-void"), "rt_rem_slot", vec![sym("+"), sym("p"), 8], vec![sym("val->i64"), sym("nm")]],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0, sym("p")],
                vec![sym("call-void"), "rt_w2p_sym_young", sym("bkt")],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 3]]]
            ]
        ]
    ]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 4).
// local
fn xa_air_rt_w2p_lock_g_4() -> Val {
    vec![vec![sym("routine"), "rt_w2p_enter_multicore", None, sym("->"), None, vec![
        sym("if"),
        vec![
            sym("!="),
            vec![
                sym("load-acq"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                0
            ],
            0
        ],
        vec![sym("ret")]
    ], vec![sym("$x9"), vec![
        sym("slk"),
        vec![sym("sym-addr"), "rt_sym_lock"],
        sym("sb_mc"),
        vec![sym("call"), "rt_w2s_freeze_enter"]
    ], vec![sym("call-void"), "rt_spin_lock", sym("slk")], vec![sym("call-void"), "rt_w2p_tc_lock_set", 2], vec![
        sym("$x11"),
        vec![
            sym("!="),
            vec![
                sym("load-acq"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                0
            ],
            0
        ],
        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 2],
        vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
        vec![sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), 0]
    ], vec![
        sym("$x11"),
        vec![
            sym("and"),
            vec![sym("=="), vec![sym("tc-load"), sym("weak-sym-dirty")], 0],
            vec![sym("=="), vec![sym("tc-load"), sym("weak-sym-head")], 0]
        ],
        vec![
            sym("$x9"),
            vec![
                sym("bkts0"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                sym("poff"),
                0
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("poff"), 131072],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bkts0"), sym("poff")]]]],
                    vec![sym("store"), sym("i64"), sym("p"), 0, vec![sym("load"), sym("i64"), sym("p"), 0]]
                ],
                vec![sym("$x23"), sym("poff"), 4096]
            ]
        ],
        vec![
            sym("store-rel"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
            0,
            1
        ],
        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 2],
        vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
        vec![
            sym("tailcall"),
            "rt_w2s_freeze_leave",
            sym("sb_mc"),
            vec![sym("call"), "rt_w2s_freeze_chain_gc"]
        ]
    ], vec![
        sym("$x9"),
        vec![
            sym("bkts"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
            sym("ns"),
            vec![sym("tc-load"), sym("nursery-start")],
            sym("ne"),
            vec![sym("tc-load"), sym("nursery-end")],
            sym("os"),
            vec![sym("tc-load"), sym("old-start")],
            sym("oe"),
            vec![sym("tc-load"), sym("old-end")],
            sym("need_gc"),
            0,
            sym("bkt"),
            0
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("bkt"), 16384],
            vec![
                sym("$x8"),
                vec![
                    sym("pa"),
                    vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("bkt"), 3]],
                    sym("cur"),
                    vec![sym("$x6"), sym("pa"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("$x2"),
                                sym("nxt"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24],
                                sym("h"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]
                            ],
                            vec![
                                sym("in_n"),
                                sym("b1"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("ns"), 0],
                                    vec![sym("u>="), sym("cur"), sym("ns")],
                                    vec![sym("u<"), sym("cur"), sym("ne")]
                                ]
                            ],
                            vec![
                                sym("in_o"),
                                sym("b1"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("os"), 0],
                                    vec![sym("u>="), sym("cur"), sym("os")],
                                    vec![sym("u<"), sym("cur"), sym("oe")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), sym("in_n"), sym("in_o")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("$x2"),
                                        sym("nv"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8],
                                        sym("fnv"),
                                        vec![sym("call"), "rt_w1s_freeze_val", sym("nv")],
                                        sym("np"),
                                        vec![sym("call"), "rt_perm_alloc", 32]
                                    ],
                                    vec![sym("npp"), sym("ptr"), vec![sym("i64->ptr"), sym("np")]]
                                ],
                                vec![
                                    sym("$x12"),
                                    sym("np"),
                                    vec![
                                        sym("progn"),
                                        vec![sym("$x3"), sym("npp"), 0, 8216, 8, sym("fnv"), 16, sym("h"), 24, sym("nxt")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pa")], 0, sym("np")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, vec![sym("or"), sym("np"), 1]],
                                        vec![sym("$x10"), sym("pa"), vec![sym("+"), sym("np"), 24], sym("need_gc"), 1]
                                    ],
                                    vec![sym("set!"), sym("pa"), vec![sym("+"), sym("cur"), 24]]
                                ]
                            ],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("nv"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8],
                                    sym("fnv"),
                                    vec![sym("call"), "rt_w1s_freeze_val", sym("nv")]
                                ],
                                vec![
                                    sym("$x11"),
                                    vec![sym("!="), sym("fnv"), sym("nv")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8, sym("fnv")],
                                    vec![sym("set!"), sym("need_gc"), 1]
                                ],
                                vec![sym("set!"), sym("pa"), vec![sym("+"), sym("cur"), 24]]
                            ]
                        ],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ],
            vec![sym("$x23"), sym("bkt"), 1]
        ],
        vec![
            sym("$x9"),
            vec![sym("wcur"), vec![sym("tc-load"), sym("weak-sym-head")]],
            vec![
                sym("while"),
                vec![sym("!="), sym("wcur"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("nxt"),
                            vec![sym("$x6"), sym("wcur"), 24],
                            sym("h"),
                            vec![sym("$x6"), sym("wcur"), 16],
                            sym("wbkt"),
                            vec![sym("and"), sym("h"), 16383]
                        ],
                        vec![
                            sym("in_n"),
                            sym("b1"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("ns"), 0],
                                vec![sym("u>="), sym("wcur"), sym("ns")],
                                vec![sym("u<"), sym("wcur"), sym("ne")]
                            ]
                        ],
                        vec![
                            sym("in_o"),
                            sym("b1"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("os"), 0],
                                vec![sym("u>="), sym("wcur"), sym("os")],
                                vec![sym("u<"), sym("wcur"), sym("oe")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), sym("in_n"), sym("in_o")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("$x2"),
                                    sym("nv"),
                                    vec![sym("$x6"), sym("wcur"), 8],
                                    sym("fnv"),
                                    vec![sym("call"), "rt_w1s_freeze_val", sym("nv")],
                                    sym("np"),
                                    vec![sym("call"), "rt_perm_alloc", 32]
                                ],
                                vec![sym("npp"), sym("ptr"), vec![sym("i64->ptr"), sym("np")]],
                                vec![
                                    sym("head"),
                                    sym("i64"),
                                    vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0]
                                ]
                            ],
                            vec![
                                sym("$x12"),
                                sym("np"),
                                vec![
                                    sym("progn"),
                                    vec![sym("$x3"), sym("npp"), 0, 8216, 8, sym("fnv"), 16, sym("h"), 24, sym("head")],
                                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0, sym("np")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wcur")], 0, vec![sym("or"), sym("np"), 1]],
                                    vec![sym("set!"), sym("need_gc"), 1]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("nv"),
                                vec![sym("$x6"), sym("wcur"), 8],
                                sym("fnv"),
                                vec![sym("call"), "rt_w1s_freeze_val", sym("nv")],
                                sym("head"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0]
                            ],
                            vec![sym("$x15"), vec![sym("!="), sym("fnv"), sym("nv")], sym("need_gc"), 1],
                            vec![sym("$x3"), vec![sym("i64->ptr"), sym("wcur")], 8, sym("fnv"), 24, sym("head")],
                            vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0, sym("wcur")]
                        ]
                    ],
                    vec![sym("set!"), sym("wcur"), sym("nxt")]
                ]
            ],
            vec![sym("tc-store"), sym("weak-sym-head"), 0],
            vec![sym("call-void"), "rt_w2p_sym_young_clear"]
        ],
        vec![
            sym("$x9"),
            vec![sym("poff"), 0],
            vec![
                sym("while"),
                vec![sym("<"), sym("poff"), 131072],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bkts"), sym("poff")]]]],
                    vec![sym("store"), sym("i64"), sym("p"), 0, vec![sym("load"), sym("i64"), sym("p"), 0]]
                ],
                vec![sym("$x23"), sym("poff"), 4096]
            ]
        ],
        vec![
            sym("$x9"),
            vec![sym("tc_mc"), vec![sym("tc-load"), sym("base")]],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc_mc"), 73712]], 0, -1],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc_mc"), 73720]], 0, -1]
        ],
        vec![
            sym("store-rel"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
            0,
            1
        ],
        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 2],
        vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
        vec![
            sym("$x9"),
            vec![sym("gc_mc"), vec![sym("or"), vec![sym("call"), "rt_w2s_freeze_chain_roots"], sym("need_gc")]],
            vec![
                sym("$x12"),
                sym("gc_mc"),
                vec![sym("progn"), vec![sym("tc-store"), sym("is-major"), 1], vec![sym("call-void"), "rt_gc_entry"]]
            ],
            vec![sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), sym("gc_mc")]
        ]
    ]]]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 5).
// local
fn xa_air_rt_w2p_lock_g_5() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_alloc_thread_tc",
            vec![
                vec![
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
            vec![
                sym("$x9"),
                vec![sym("tc"), vec![sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("tc"), 0], vec![sym("u>"), sym("tc"), -4096]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("$x9"),
                    vec![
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
                    vec![
                        sym("$x11"),
                        vec![sym(">"), sym("nursery_sz"), 0],
                        vec![sym("set!"), sym("ns"), vec![sym("sys"), sym("mmap"), 0, sym("nursery_sz"), 3, 34, -1, 0]],
                        vec![
                            sym("$x11"),
                            vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                            vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                            vec![sym("ret"), 0]
                        ],
                        vec![sym("set!"), sym("ne"), vec![sym("+"), sym("ns"), sym("nursery_sz")]],
                        vec![
                            sym("$x9"),
                            vec![sym("rbytes"), vec![sym("if"), vec![sym("=="), sym("kind"), 2], 16384, 4096]],
                            vec![
                                sym("$x10"),
                                sym("rcap"),
                                vec![sym("shr"), sym("rbytes"), 3],
                                sym("rb"),
                                vec![sym("sys"), sym("mmap"), 0, sym("rbytes"), 3, 34, -1, 0]
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("or"), vec![sym("<="), sym("rb"), 0], vec![sym("u>"), sym("rb"), -4096]],
                                vec![sym("sys-void"), sym("munmap"), sym("ns"), sym("nursery_sz")],
                                vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                vec![sym("ret"), 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tc")]],
                            vec![
                                sym("nid"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                            ]
                        ],
                        vec![
                            sym("$x3"),
                            sym("tp"),
                            0,
                            sym("tc"),
                            8,
                            vec![sym("or"), vec![sym("shl"), sym("nid"), 32], vec![sym("and"), sym("local_id"), 4294967295]],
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
                        vec![
                            sym("$x9"),
                            vec![sym("fb_nsz"), sym("nursery_sz")],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("fb_nsz"), 0],
                                vec![
                                    sym("$x9"),
                                    vec![sym("s"), vec![sym("call"), "rt_w2p_semi_sz"]],
                                    vec![
                                        sym("set!"),
                                        sym("fb_nsz"),
                                        vec![sym("if"), vec![sym("u>"), sym("s"), 2097152], 2097152, sym("s")]
                                    ]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), sym("tp"), 80, sym("fb_nsz")]
                        ],
                        vec![sym("$x3"), sym("tp"), 120, sym("rb"), 136, sym("rcap")],
                        vec![sym("store"), sym("val"), sym("tp"), 232, vec![None]],
                        vec![sym("store"), sym("val"), sym("tp"), 240, vec![None]],
                        vec![sym("store"), sym("val"), sym("tp"), 248, vec![None]],
                        vec![sym("store"), sym("val"), sym("tp"), 256, vec![None]],
                        vec![sym("$x3"), sym("tp"), 272, sym("kind"), 504, sym("stack_guard")],
                        vec![sym("store"), sym("val"), sym("tp"), 65480, vec![None]],
                        vec![sym("store"), sym("i64"), sym("tp"), 69648, 0],
                        vec![sym("ret"), sym("tc")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_dead_push",
            vec![vec![sym("$x7"), sym("sbase"), sym("ssz"), sym("tc"), sym("tid")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("node"), vec![sym("call"), "rt_perm_alloc_try", 40]],
                vec![
                    sym("$x12"),
                    sym("node"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("np"), sym("ptr"), vec![sym("i64->ptr"), sym("node")]],
                            vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "rt_dead_thr_lock"]],
                            vec![sym("hd_addr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        vec![sym("$x3"), sym("np"), 0, sym("sbase"), 8, sym("ssz"), 16, sym("tc"), 24, sym("tid")],
                        vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                        vec![sym("store"), sym("i64"), sym("np"), 32, vec![sym("load"), sym("i64"), sym("hd_addr"), 0]],
                        vec![sym("store"), sym("i64"), sym("hd_addr"), 0, sym("node")],
                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                    ]
                ]
            ],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("xadd"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                        0,
                        -1
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("tid"), 0],
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                            0,
                            -1
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("tid"), 0],
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                            0,
                            -1
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_tid_dead_p",
            vec![vec![sym("tid"), sym("i64")]],
            sym("i64"),
            vec![sym("$x13"), sym("tid"), vec![sym("ret"), 0]],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("progn")]],
                vec![sym("linux"), vec![sym("ret"), vec![sym("call"), "rt_pal_thread_tryjoin", sym("tid")]]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("pbuf"), sym("ptr"), vec![sym("alloca"), 64]],
                    vec![
                        sym("pfx"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w2p_proc_task"]]]
                    ]
                ],
                vec![sym("memcpy"), sym("pbuf"), sym("pfx"), 16],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 32]],
                        vec![sym("$x2"), sym("u"), sym("tid"), sym("len_d"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("u"), 0],
                        vec![sym("$x4"), sym("tmp"), sym("len_d"), vec![sym("+"), vec![sym("urem"), sym("u"), 10], 48]],
                        vec![sym("set!"), sym("u"), vec![sym("udiv"), sym("u"), 10]],
                        vec![sym("$x23"), sym("len_d"), 1]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("i"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("len_d")],
                            vec![
                                sym("store"),
                                sym("i8"),
                                sym("pbuf"),
                                vec![sym("+"), 16, sym("i")],
                                vec![sym("load"), sym("i8"), sym("tmp"), vec![sym("-"), vec![sym("-"), sym("len_d"), 1], sym("i")]]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("$x4"), sym("pbuf"), vec![sym("+"), 16, sym("len_d")], 0],
                    vec![
                        sym("$x9"),
                        vec![sym("fd"), vec![sym("sys"), sym("openat"), -100, vec![sym("ptr->i64"), sym("pbuf")], 0, 0]],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("fd"), 0],
                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("fd"), -2],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("dfd"),
                                    vec![
                                        sym("sys"),
                                        sym("openat"),
                                        -100,
                                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w2p_proc_task"]],
                                        0,
                                        0
                                    ]
                                ],
                                vec![
                                    sym("$x11"),
                                    vec![sym(">="), sym("dfd"), 0],
                                    vec![sym("sys-void"), sym("close"), sym("dfd")],
                                    vec![sym("ret"), 1]
                                ]
                            ]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 6).
// local
fn xa_air_rt_w2p_lock_g_6() -> Val {
    vec![vec![sym("routine"), "rt_w2p_reap_dead_threads", None, sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![
        sym("impl"),
        vec![sym("static"), vec![sym("progn")]],
        vec![sym("portable"), vec![sym("call-void"), "rt_lib_drain_orphans"]]
    ], vec![sym("let"), vec![
        vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "rt_dead_thr_lock"]],
        vec![sym("hd_addr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_head"]]]
    ], vec![sym("$x13"), vec![sym("load-acq"), sym("i64"), sym("hd_addr"), 0], vec![sym("ret")]], vec![sym("call-void"), "rt_spin_lock", sym("lk")], vec![
        sym("$x9"),
        vec![sym("list"), vec![sym("load"), sym("i64"), sym("hd_addr"), 0]],
        vec![sym("store"), sym("i64"), sym("hd_addr"), 0, 0],
        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
        vec![
            sym("$x9"),
            vec![sym("keep"), 0, sym("cur"), sym("list")],
            vec![
                sym("while"),
                vec![sym("!="), sym("cur"), 0],
                vec![
                    sym("$x9"),
                    vec![
                        sym("nxt"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32],
                        sym("tid"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]
                    ],
                    vec![
                        sym("impl"),
                        vec![
                            sym("apple"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![
                                            sym("i64->ptr"),
                                            vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], 192]
                                        ],
                                        0
                                    ],
                                    0
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![
                                        sym("sb"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0],
                                        sym("ssz"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8],
                                        sym("tc"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]
                                    ],
                                    vec![sym("call-void"), "rt_pal_thread_join", sym("tid")],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("ssz"), 0]],
                                        vec![sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("tc"), 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072]
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32, sym("keep")],
                                    vec![sym("set!"), sym("keep"), sym("cur")]
                                ]
                            ]
                        ],
                        vec![
                            sym("android"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![
                                            sym("i64->ptr"),
                                            vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], 192]
                                        ],
                                        0
                                    ],
                                    0
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![
                                        sym("sb"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0],
                                        sym("ssz"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8],
                                        sym("tc"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("tid"), 0],
                                        vec![sym("call-void"), "rt_pal_thread_join", sym("tid")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("ssz"), 0]],
                                        vec![sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("tc"), 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072]
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32, sym("keep")],
                                    vec![sym("set!"), sym("keep"), sym("cur")]
                                ]
                            ]
                        ],
                        vec![
                            sym("portable"),
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("call"), "rt_w2p_tid_dead_p", sym("tid")], 0],
                                vec![
                                    sym("$x9"),
                                    vec![
                                        sym("sb"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0],
                                        sym("ssz"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8],
                                        sym("tc"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("ssz"), 0]],
                                        vec![sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("tc"), 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072]
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32, sym("keep")],
                                    vec![sym("set!"), sym("keep"), sym("cur")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), sym("nxt")]
                ]
            ],
            vec![
                sym("$x12"),
                sym("keep"),
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("$x9"),
                        vec![sym("tail"), sym("keep")],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("$x6"), sym("tail"), 32], 0],
                            vec![sym("set!"), sym("tail"), vec![sym("$x6"), sym("tail"), 32]]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("tail")],
                            32,
                            vec![sym("load"), sym("i64"), sym("hd_addr"), 0]
                        ],
                        vec![sym("store"), sym("i64"), sym("hd_addr"), 0, sym("keep")]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ]
    ]]], vec![
        sym("routine"),
        "rt_w2p_msg_alloc",
        vec![vec![sym("cap_hint"), sym("i64")]],
        sym("i64"),
        vec![
            sym("if"),
            vec![sym("u>"), sym("cap_hint"), 67108864],
            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
        ],
        vec![
            sym("$x9"),
            vec![
                sym("need"),
                vec![sym("and"), vec![sym("$x40"), sym("cap_hint"), 24, 4095], -4096],
                sym("nsz"),
                vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096],
                sym("nsh"),
                vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 14, 12],
                sym("ncap"),
                vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 64, 256]
            ],
            vec![
                sym("if"),
                vec![sym("<="), sym("need"), sym("nsz")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "rt_msg_slab_lock"]],
                        vec![sym("lkp"), sym("ptr"), vec![sym("i64->ptr"), sym("lk")]],
                        vec![sym("hd_a"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_msg_slab_head"]]],
                        vec![sym("cnt_a"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_msg_slab_cnt"]]]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("xchg"), sym("i64"), sym("lkp"), 0, 1],
                        vec![sym("call-void"), "rt_spin_lock", sym("lk")]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("n"), vec![sym("load"), sym("i64"), sym("hd_a"), 0]],
                        vec![
                            sym("$x12"),
                            sym("n"),
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("hd_a"),
                                    0,
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 0]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("cnt_a"),
                                    0,
                                    vec![sym("-"), vec![sym("load"), sym("i64"), sym("cnt_a"), 0], 1]
                                ],
                                vec![sym("store-rel"), sym("i64"), sym("lkp"), 0, 0],
                                vec![sym("$x3"), vec![sym("i64->ptr"), sym("n")], 0, 0, 8, sym("nsz"), 16, 0],
                                vec![sym("ret"), sym("n")]
                            ]
                        ]
                    ],
                    vec![sym("store-rel"), sym("i64"), sym("lkp"), 0, 0],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("bm"),
                            vec![sym("sys"), sym("mmap"), 0, 65536, 3, 34, -1, 0],
                            sym("nper"),
                            vec![sym("shr"), 65536, sym("nsh")]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("and"), vec![sym(">"), sym("bm"), 0], vec![sym("u<="), sym("bm"), -4096]],
                            vec![
                                sym("let"),
                                vec![vec![sym("k"), sym("i64"), 1]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), vec![sym("-"), sym("nper"), 1]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("bm"), vec![sym("shl"), sym("k"), sym("nsh")]]],
                                        0,
                                        vec![sym("+"), sym("bm"), vec![sym("shl"), vec![sym("+"), sym("k"), 1], sym("nsh")]]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                ]
                            ],
                            vec![
                                sym("$x12"),
                                vec![sym("xchg"), sym("i64"), sym("lkp"), 0, 1],
                                vec![sym("call-void"), "rt_spin_lock", sym("lk")]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("cnt"), vec![sym("load"), sym("i64"), sym("cnt_a"), 0]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), vec![sym("+"), sym("cnt"), vec![sym("-"), sym("nper"), 1]], sym("ncap")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("bm"), vec![sym("-"), 65536, sym("nsz")]]],
                                            0,
                                            vec![sym("load"), sym("i64"), sym("hd_a"), 0]
                                        ],
                                        vec![sym("store"), sym("i64"), sym("hd_a"), 0, vec![sym("+"), sym("bm"), sym("nsz")]],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            sym("cnt_a"),
                                            0,
                                            vec![sym("+"), sym("cnt"), vec![sym("-"), sym("nper"), 1]]
                                        ],
                                        vec![sym("store-rel"), sym("i64"), sym("lkp"), 0, 0]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store-rel"), sym("i64"), sym("lkp"), 0, 0],
                                        vec![
                                            sym("sys-void"),
                                            sym("munmap"),
                                            vec![sym("+"), sym("bm"), sym("nsz")],
                                            vec![sym("-"), 65536, sym("nsz")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("$x3"), vec![sym("i64->ptr"), sym("bm")], 0, 0, 8, sym("nsz"), 16, 0],
                            vec![sym("ret"), sym("bm")]
                        ]
                    ],
                    vec![sym("set!"), sym("need"), sym("nsz")]
                ]
            ],
            vec![
                sym("$x9"),
                vec![sym("m"), vec![sym("sys"), sym("mmap"), 0, sym("need"), 3, 34, -1, 0]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                    vec![sym("ret"), 0]
                ],
                vec![sym("$x3"), vec![sym("i64->ptr"), sym("m")], 0, 0, 8, sym("need"), 16, 0],
                vec![sym("ret"), sym("m")]
            ]
        ]
    ]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 7).
// local
fn xa_air_rt_w2p_lock_g_7() -> Val {
    vec![vec![sym("routine"), "rt_w2p_msg_free_sbins", vec![vec![sym("$x7"), sym("cur_in"), sym("end"), sym("depth")]], sym("i64"), vec![
        sym("if"),
        vec![sym("or"), vec![sym(">="), sym("depth"), 260], vec![sym("u>="), sym("cur_in"), sym("end")]],
        vec![sym("ret"), 0]
    ], vec![
        sym("$x9"),
        vec![
            sym("op"),
            vec![sym("$x5"), vec![sym("i64->ptr"), sym("cur_in")], 0],
            sym("cur"),
            vec![sym("+"), sym("cur_in"), 1]
        ],
        vec![sym("if"), vec![sym("=="), sym("op"), 0], vec![sym("ret"), sym("cur")]],
        vec![
            sym("$x14"),
            vec![
                sym("or"),
                vec![sym("=="), sym("op"), 1],
                vec![sym("=="), sym("op"), 8],
                vec![sym("=="), sym("op"), 11]
            ],
            vec![
                sym("if"),
                vec![sym("u>"), vec![sym("+"), sym("cur"), 8], sym("end")],
                0,
                vec![sym("+"), sym("cur"), 8]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 10],
            vec![sym("if"), vec![sym("u>"), vec![sym("+"), sym("cur"), 8], sym("end")], vec![sym("ret"), 0]],
            vec![
                sym("$x8"),
                vec![
                    sym("sv"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("m"),
                    vec![sym("-"), vec![sym("-"), sym("sv"), 2], 16]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 8, -1], 1],
                    vec![
                        sym("sys-void"),
                        sym("munmap"),
                        sym("m"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 0]
                    ]
                ]
            ],
            vec![sym("ret"), vec![sym("+"), sym("cur"), 8]]
        ],
        vec![
            sym("$x11"),
            vec![
                sym("or"),
                vec![sym("=="), sym("op"), 3],
                vec![sym("=="), sym("op"), 4],
                vec![sym("=="), sym("op"), 15]
            ],
            vec![sym("if"), vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")], vec![sym("ret"), 0]],
            vec![
                sym("$x9"),
                vec![
                    sym("n"),
                    vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("p0"),
                    vec![sym("+"), sym("cur"), 4]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("n"), vec![sym("-"), sym("end"), sym("p0")]],
                        0,
                        vec![sym("+"), sym("p0"), sym("n")]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 2],
            vec![sym("if"), vec![sym("u>"), vec![sym("+"), sym("cur"), 12], sym("end")], vec![sym("ret"), 0]],
            vec![
                sym("$x8"),
                vec![
                    sym("nl"),
                    vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 8],
                    sym("p0"),
                    vec![sym("+"), sym("cur"), 12],
                    sym("lb"),
                    vec![sym("shl"), sym("nl"), 2]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("lb"), vec![sym("-"), sym("end"), sym("p0")]],
                        0,
                        vec![sym("+"), sym("p0"), sym("lb")]
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("op"), 5],
            vec![
                sym("let"),
                vec![vec![sym("c"), sym("i64"), sym("cur")]],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("set!"),
                        sym("c"),
                        vec![sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), vec![sym("+"), sym("depth"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("c"), 0], vec![sym("u>="), sym("c"), sym("end")]],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("$x5"), vec![sym("i64->ptr"), sym("c")], 0], 5],
                        vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]],
                        vec![
                            sym("ret"),
                            vec![sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), vec![sym("+"), sym("depth"), 1]]
                        ]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("or"), vec![sym("=="), sym("op"), 6], vec![sym("=="), sym("op"), 7]],
            vec![sym("if"), vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")], vec![sym("ret"), 0]],
            vec![
                sym("$x9"),
                vec![
                    sym("cnt"),
                    vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("c"),
                    vec![sym("+"), sym("cur"), 4],
                    sym("i"),
                    0
                ],
                vec![sym("$x15"), vec![sym("=="), sym("op"), 7], sym("cnt"), vec![sym("shl"), sym("cnt"), 1]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("cnt")],
                    vec![
                        sym("set!"),
                        sym("c"),
                        vec![sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), vec![sym("+"), sym("depth"), 1]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("c"), 0], vec![sym("ret"), 0]],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("c")]
            ]
        ],
        vec![
            sym("$x11"),
            vec![
                sym("or"),
                vec![sym("=="), sym("op"), 12],
                vec![sym("=="), sym("op"), 21],
                vec![sym("=="), sym("op"), 16],
                vec![sym("=="), sym("op"), 17],
                vec![sym("=="), sym("op"), 18]
            ],
            vec![sym("if"), vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")], vec![sym("ret"), 0]],
            vec![
                sym("$x8"),
                vec![
                    sym("cnt"),
                    vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("p0"),
                    vec![sym("+"), sym("cur"), 4],
                    sym("eb"),
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("op"), 12], vec![sym("=="), sym("op"), 21]],
                        8,
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("op"), 16], vec![sym("=="), sym("op"), 17]],
                            4,
                            1
                        ]
                    ],
                    sym("db"),
                    vec![sym("*"), sym("cnt"), sym("eb")]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("db"), vec![sym("-"), sym("end"), sym("p0")]],
                        0,
                        vec![sym("+"), sym("p0"), sym("db")]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("or"), vec![sym("=="), sym("op"), 13], vec![sym("=="), sym("op"), 14]],
            vec![sym("if"), vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")], vec![sym("ret"), 0]],
            vec![
                sym("$x8"),
                vec![
                    sym("nf"),
                    vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("c"),
                    vec![
                        sym("call"),
                        "rt_w2p_msg_free_sbins",
                        vec![sym("+"), sym("cur"), 4],
                        sym("end"),
                        vec![sym("+"), sym("depth"), 1]
                    ],
                    sym("db"),
                    vec![sym("shl"), sym("nf"), 3]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("c"), 0],
                            vec![sym("u>"), sym("db"), vec![sym("-"), sym("end"), sym("c")]]
                        ],
                        0,
                        vec![sym("+"), sym("c"), sym("db")]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 19],
            vec![sym("if"), vec![sym("u>"), vec![sym("+"), sym("cur"), 8], sym("end")], vec![sym("ret"), 0]],
            vec![
                sym("$x9"),
                vec![sym("pend"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("pend"), 0],
                        vec![sym("!="), sym("pend"), 1],
                        vec![sym("!="), sym("pend"), 2]
                    ],
                    vec![sym("call-void"), "rt_w2p_fut_release_blk", sym("pend")]
                ]
            ],
            vec![
                sym("ret"),
                vec![
                    sym("call"),
                    "rt_w2p_msg_free_sbins",
                    vec![sym("+"), sym("cur"), 8],
                    sym("end"),
                    vec![sym("+"), sym("depth"), 1]
                ]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 20],
            vec![sym("if"), vec![sym("u>"), vec![sym("+"), sym("cur"), 20], sym("end")], vec![sym("ret"), 0]],
            vec![
                sym("$x9"),
                vec![
                    sym("cnt"),
                    vec![sym("+"), vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 16], 1],
                    sym("c"),
                    vec![sym("+"), sym("cur"), 20],
                    sym("i"),
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("cnt")],
                    vec![
                        sym("set!"),
                        sym("c"),
                        vec![sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), vec![sym("+"), sym("depth"), 1]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("c"), 0], vec![sym("ret"), 0]],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("c")]
            ]
        ],
        vec![sym("ret"), 0]
    ]], vec![sym("routine"), "rt_w2p_msg_free", vec![vec![sym("msg"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("if"), vec![sym("=="), sym("msg"), 0], vec![sym("ret")]], vec![
        sym("let*"),
        vec![
            vec![sym("mp"), sym("ptr"), vec![sym("i64->ptr"), sym("msg")]],
            vec![
                sym("$x2"),
                sym("fl"),
                vec![sym("load"), sym("i64"), sym("mp"), 16],
                sym("ab"),
                vec![sym("load"), sym("i64"), sym("mp"), 8]
            ]
        ],
        vec![
            sym("$x12"),
            vec![sym("and"), sym("fl"), 3746994889972252672],
            vec![
                sym("progn"),
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("shr"), sym("fl"), 58], 1], 0],
                    vec![
                        sym("call-void"),
                        "rt_w2p_xf_release_refs",
                        vec![sym("+"), vec![sym("+"), sym("msg"), 48], vec![sym("load"), sym("i64"), sym("mp"), 32]],
                        vec![sym("load"), sym("i64"), sym("mp"), 40]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), vec![sym("shr"), sym("fl"), 62], 1], 0],
                        vec![sym("!="), vec![sym("and"), vec![sym("shr"), sym("fl"), 60], 1], 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("plen"), sym("i64"), vec![sym("and"), sym("fl"), 4294967295]]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("plen"), 0],
                            vec![
                                sym("call"),
                                "rt_w2p_msg_free_sbins",
                                vec![sym("+"), sym("msg"), 24],
                                vec![sym("+"), vec![sym("+"), sym("msg"), 24], sym("plen")],
                                0
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("and"), vec![sym("shr"), sym("fl"), 61], 1],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("tok"),
                            vec![sym("and"), vec![sym("shr"), sym("fl"), 32], 2097151],
                            sym("gen"),
                            0,
                            sym("idx"),
                            0
                        ],
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_remote_pend"]],
                            0,
                            vec![sym("-"), 0, sym("ab")]
                        ],
                        vec![
                            sym("$x10"),
                            sym("gen"),
                            vec![sym("shr"), sym("tok"), 8],
                            sym("idx"),
                            vec![sym("and"), sym("tok"), 255]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("slot_p"),
                                    sym("ptr"),
                                    vec![
                                        sym("i64->ptr"),
                                        vec![sym("+"), vec![sym("sym-addr"), "rt_conn_pend"], vec![sym("shl"), sym("idx"), 3]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("cur"),
                                        vec![sym("load-acq"), sym("i64"), sym("slot_p"), 0],
                                        sym("cgen"),
                                        vec![sym("and"), vec![sym("shr"), sym("cur"), 48], 8191],
                                        sym("cnt"),
                                        vec![sym("and"), sym("cur"), 1099511627775]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("!="), sym("cgen"), sym("gen")], vec![sym("u<"), sym("cnt"), sym("ab")]],
                                        vec![sym("break")]
                                    ],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                        vec![sym("cas"), sym("i64"), sym("slot_p"), 0, sym("cur"), vec![sym("-"), sym("cur"), sym("ab")]],
                                        vec![sym("if"), sym("ok"), vec![sym("break")]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x16"),
            vec![sym("=="), sym("ab"), 1],
            "rt_w2p_poa_unref",
            vec![sym("load"), sym("i64"), sym("mp"), 0]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("ab"), 256],
            vec![
                sym("$x9"),
                vec![
                    sym("sc"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                        0
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("sc"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("slk"), sym("i64"), vec![sym("+"), sym("sc"), 2128]],
                            vec![sym("slkp"), sym("ptr"), vec![sym("i64->ptr"), sym("slk")]],
                            vec![sym("shd_a"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2136]]]
                        ],
                        vec![
                            sym("$x12"),
                            vec![sym("xchg"), sym("i64"), sym("slkp"), 0, 1],
                            vec![sym("call-void"), "rt_spin_lock", sym("slk")]
                        ],
                        vec![sym("store"), sym("i64"), sym("mp"), 0, vec![sym("load"), sym("i64"), sym("shd_a"), 0]],
                        vec![sym("store"), sym("i64"), sym("shd_a"), 0, sym("msg")],
                        vec![sym("store-rel"), sym("i64"), sym("slkp"), 0, 0],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("ab"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "rt_msg_slab_lock"]],
                    vec![sym("lkp"), sym("ptr"), vec![sym("i64->ptr"), sym("lk")]],
                    vec![sym("hd_a"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_msg_slab_head"]]],
                    vec![sym("cnt_a"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_msg_slab_cnt"]]]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("xchg"), sym("i64"), sym("lkp"), 0, 1],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("cnt"), vec![sym("load"), sym("i64"), sym("cnt_a"), 0]],
                    vec![
                        sym("$x11"),
                        vec![sym("<"), sym("cnt"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 64, 256]],
                        vec![sym("store"), sym("i64"), sym("mp"), 0, vec![sym("load"), sym("i64"), sym("hd_a"), 0]],
                        vec![sym("store"), sym("i64"), sym("hd_a"), 0, sym("msg")],
                        vec![sym("store"), sym("i64"), sym("cnt_a"), 0, vec![sym("+"), sym("cnt"), 1]],
                        vec![sym("store-rel"), sym("i64"), sym("lkp"), 0, 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("store-rel"), sym("i64"), sym("lkp"), 0, 0]
            ]
        ],
        vec![sym("tailcall"), "rt_w2p_xf_blk_release", sym("msg"), sym("ab")]
    ]]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 8).
// local
fn xa_air_rt_w2p_lock_g_8() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_fut_drain_dead",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tab"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret")]],
                vec![
                    sym("$x9"),
                    vec![sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 16]],
                    vec![sym("if"), vec![sym("=="), sym("cur"), 0], vec![sym("ret")]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 16, 0],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("nxt"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0],
                                sym("enc"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 40]], 0]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), vec![sym("and"), sym("enc"), 7], 0],
                                    vec![sym("!="), sym("enc"), 7]
                                ],
                                vec![sym("call-void"), "rt_w2p_msg_free", vec![sym("and"), sym("enc"), -8]]
                            ],
                            vec![
                                sym("$x3"),
                                vec![sym("i64->ptr"), sym("cur")],
                                8,
                                vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096],
                                16,
                                0
                            ],
                            vec![sym("call-void"), "rt_w2p_msg_free", sym("cur")],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sbin_drop",
            vec![vec![sym("m"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1s_slab_drop_tc", vec![sym("tc-load"), sym("base")], sym("m")]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sbin_grow",
            vec![vec![sym("$x7"), sym("tc"), sym("tab")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("cap"),
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tab"), 0],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 0]
                    ],
                    sym("len"),
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tab"), 0],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8]
                    ],
                    sym("ncap"),
                    vec![sym("if"), vec![sym("=="), sym("cap"), 0], 128, vec![sym("shl"), sym("cap"), 1]],
                    sym("sz"),
                    vec![sym("call"), "rt_w1s_sbin_bytes", sym("ncap")],
                    sym("ntab"),
                    vec![sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("ntab"), 0], vec![sym("u>"), sym("ntab"), -4096]],
                    vec![sym("ret"), 0]
                ],
                vec![sym("$x3"), vec![sym("i64->ptr"), sym("ntab")], 0, sym("ncap"), 8, sym("len")],
                vec![
                    sym("$x11"),
                    vec![sym("!="), sym("tab"), 0],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("ntab"), 16]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 16]],
                        vec![sym("shl"), sym("len"), 3]
                    ],
                    vec![sym("call-void"), "rt_w1s_sbin_reindex", sym("ntab"), sym("len")],
                    vec![sym("sys-void"), sym("munmap"), sym("tab"), vec![sym("call"), "rt_w1s_sbin_bytes", sym("cap")]]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]],
                    0,
                    sym("ntab")
                ],
                vec![sym("ret"), sym("ntab")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sbin_register_tc",
            vec![vec![sym("$x7"), sym("tc"), sym("m")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("tab"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]], 0],
                    sym("slot"),
                    0,
                    sym("len"),
                    0
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), sym("tab"), 0],
                    vec![sym("set!"), sym("slot"), vec![sym("call"), "rt_w1s_sbin_slot", sym("tab"), sym("m")]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0], 0],
                        vec![sym("ret"), 1]
                    ],
                    vec![sym("set!"), sym("len"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8]]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("tab"), 0],
                        vec![sym(">="), sym("len"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 0]]
                    ],
                    vec![sym("set!"), sym("tab"), vec![sym("call"), "rt_w2p_sbin_grow", sym("tc"), sym("tab")]],
                    vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret"), 0]],
                    vec![sym("set!"), sym("slot"), vec![sym("call"), "rt_w1s_sbin_slot", sym("tab"), sym("m")]]
                ],
                vec![
                    sym("storex"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 16]],
                    sym("len"),
                    8,
                    0,
                    sym("m")
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0, vec![sym("+"), sym("len"), 1]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8, vec![sym("+"), sym("len"), 1]],
                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 8, 1],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69968]]],
                        vec![
                            sym("$x2"),
                            sym("mbytes"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 0],
                            sym("x"),
                            vec![sym("+"), vec![sym("load"), sym("i64"), sym("p"), 24], sym("mbytes")],
                            sym("y"),
                            vec![sym("+"), vec![sym("$x6"), vec![sym("+"), sym("tc"), 168], 0], sym("x")]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69704]],
                        0,
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69704]], 0],
                            sym("mbytes")
                        ]
                    ],
                    vec![sym("store"), sym("i64"), sym("p"), 24, sym("x")],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("x"), vec![sym("load"), sym("i64"), sym("p"), 8]],
                        vec![sym("store"), sym("i64"), sym("p"), 8, sym("x")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("y"), vec![sym("load"), sym("i64"), sym("p"), 0]],
                        vec![sym("store"), sym("i64"), sym("p"), 0, sym("y")]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69712]],
                        0,
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69712]], 0],
                            1
                        ]
                    ]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sbin_register",
            vec![vec![sym("m"), sym("i64")]],
            sym("i64"),
            vec![sym("tailcall"), "rt_w2p_sbin_register_tc", vec![sym("tc-load"), sym("base")], sym("m")]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sbin_release_all_tc",
            vec![vec![sym("$x7"), sym("tc"), sym("unmap_tab")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69704]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69712]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69992]], 0, 0],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tab"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("len"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8],
                            sym("cap"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 0],
                            sym("ep"),
                            vec![sym("+"), sym("tab"), 16]
                        ],
                        vec![
                            sym("direct"),
                            sym("b1"),
                            vec![
                                sym("or"),
                                vec![sym("!="), sym("unmap_tab"), 0],
                                vec![
                                    sym("!="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0],
                                    0
                                ]
                            ]
                        ],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("len")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("m"),
                                    sym("i64"),
                                    vec![
                                        sym("and"),
                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], sym("i"), 8, 0],
                                        -2
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                sym("direct"),
                                vec![sym("call-void"), "rt_w1s_los_drop", sym("m")],
                                vec![sym("call-void"), "rt_w1s_slab_drop_tc", sym("tc"), sym("m")]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8, 0],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("unmap_tab"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("bytes"), sym("i64"), vec![sym("call"), "rt_w1s_sbin_bytes", sym("cap")]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]], 0, 0],
                            vec![
                                sym("impl"),
                                vec![sym("apple"), vec![sym("call-void"), "rt_pal_munmap_raw", sym("tab"), sym("bytes")]],
                                vec![sym("portable"), vec![sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("len"), 0],
                            vec![sym("call-void"), "rt_w1s_sbin_reindex", sym("tab"), 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_sbin_release_all",
            vec![vec![sym("unmap_tab"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w2p_sbin_release_all_tc",
                vec![sym("tc-load"), sym("base")],
                sym("unmap_tab")
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_enc_abort",
            vec![vec![sym("$x7"), sym("est"), sym("err_kind")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                    vec![
                        sym("$x2"),
                        sym("m"),
                        vec![sym("load"), sym("i64"), sym("ep"), 0],
                        sym("used"),
                        vec![sym("load"), sym("i64"), sym("ep"), 8],
                        sym("no_throw"),
                        vec![sym("load"), sym("i64"), sym("ep"), 32]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("ep"), 40, sym("err_kind")],
                vec![
                    sym("$x12"),
                    sym("m"),
                    vec![
                        sym("$x9"),
                        vec![sym("old_fl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 16]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("m")],
                            16,
                            vec![sym("or"), vec![sym("and"), sym("old_fl"), vec![sym("shl"), 1, 60]], sym("used")]
                        ],
                        vec![sym("store"), sym("i64"), sym("ep"), 0, 0],
                        vec![sym("call-void"), "rt_w2p_msg_free", sym("m")]
                    ]
                ],
                vec![sym("$x12"), sym("no_throw"), vec![sym("ret")]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("err_kind"), 1],
                    vec![sym("call-void"), "rt_prim_oob"],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("err_kind"), 2],
                        vec![sym("call-void"), "rt_gc_oom"],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("err_kind"), 3],
                            vec![sym("call-void"), "rt_sb_stack_err"],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("err_kind"), 4],
                                vec![sym("call-void"), "rt_sandbox_fuel_err"],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_unser"]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 9).
// local
fn xa_air_rt_w2p_lock_g_9() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_enc_reserve",
            vec![vec![sym("$x7"), sym("est"), sym("need")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                    vec![sym("old_msg"), sym("i64"), vec![sym("load"), sym("i64"), sym("ep"), 0]]
                ],
                vec![sym("$x13"), sym("old_msg"), vec![sym("ret")]],
                vec![
                    sym("$x8"),
                    vec![
                        sym("used"),
                        vec![sym("load"), sym("i64"), sym("ep"), 8],
                        sym("cap"),
                        vec![sym("load"), sym("i64"), sym("ep"), 16],
                        sym("rem"),
                        vec![sym("-"), sym("cap"), sym("used")]
                    ],
                    vec![sym("if"), vec![sym("u>="), sym("rem"), sym("need")], vec![sym("ret")]],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("is_rem"),
                            vec![sym("load"), sym("i64"), sym("ep"), 24],
                            sym("lim"),
                            vec![sym("if"), vec![sym("=="), sym("is_rem"), 1], 16781312, 67108864],
                            sym("old_ab"),
                            vec![sym("$x6"), sym("old_msg"), 8],
                            sym("req"),
                            vec![sym("+"), vec![sym("+"), 24, sym("used")], sym("need")],
                            sym("new_ab"),
                            vec![sym("shl"), sym("old_ab"), 1]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("u<"), sym("new_ab"), sym("req")],
                            vec![sym("set!"), sym("new_ab"), vec![sym("shl"), sym("new_ab"), 1]]
                        ],
                        vec![sym("set!"), sym("new_ab"), vec![sym("and"), vec![sym("+"), sym("new_ab"), 4095], -4096]],
                        vec![
                            sym("$x11"),
                            vec![sym("u>"), sym("new_ab"), sym("lim")],
                            vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("nm"), vec![sym("call"), "rt_w2p_msg_alloc", vec![sym("-"), sym("new_ab"), 24]]],
                            vec![
                                sym("$x11"),
                                vec![sym("=="), sym("nm"), 0],
                                vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 2],
                                vec![sym("ret")]
                            ],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), sym("nm")],
                                vec![sym("i64->ptr"), sym("old_msg")],
                                vec![sym("+"), 24, sym("used")]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nm")], 8, sym("new_ab")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("old_msg")], 16, 0],
                            vec![sym("call-void"), "rt_w2p_msg_free", sym("old_msg")],
                            vec![
                                sym("let"),
                                vec![vec![sym("ep2"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]]],
                                vec![sym("$x3"), sym("ep2"), 0, sym("nm"), 16, vec![sym("-"), sym("new_ab"), 24]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_enc_u8",
            vec![vec![sym("$x7"), sym("est"), sym("b")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("m"), vec![sym("$x6"), sym("est"), 0], sym("u"), vec![sym("$x6"), sym("est"), 8]],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("m"), 0],
                        vec![sym("u>="), sym("u"), vec![sym("$x6"), sym("est"), 16]]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 1],
                    vec![sym("set!"), sym("m"), vec![sym("$x6"), sym("est"), 0]],
                    vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]]
                ],
                vec![sym("$x4"), vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 24]], sym("u"), sym("b")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("est")], 8, vec![sym("+"), sym("u"), 1]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_enc_u32",
            vec![vec![sym("$x7"), sym("est"), sym("v")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("m"), vec![sym("$x6"), sym("est"), 0], sym("u"), vec![sym("$x6"), sym("est"), 8]],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("m"), 0],
                        vec![sym("u>"), vec![sym("+"), sym("u"), 4], vec![sym("$x6"), sym("est"), 16]]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 4],
                    vec![sym("set!"), sym("m"), vec![sym("$x6"), sym("est"), 0]],
                    vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 24]],
                    sym("u"),
                    vec![sym("trunc"), sym("i32"), sym("v")]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("est")], 8, vec![sym("+"), sym("u"), 4]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_enc_u64",
            vec![vec![sym("$x7"), sym("est"), sym("v")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("m"), vec![sym("$x6"), sym("est"), 0], sym("u"), vec![sym("$x6"), sym("est"), 8]],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("m"), 0],
                        vec![sym("u>"), vec![sym("+"), sym("u"), 8], vec![sym("$x6"), sym("est"), 16]]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 8],
                    vec![sym("set!"), sym("m"), vec![sym("$x6"), sym("est"), 0]],
                    vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 24]],
                    sym("u"),
                    sym("v")
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("est")], 8, vec![sym("+"), sym("u"), 8]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_enc_bytes",
            vec![vec![sym("$x7"), sym("est"), sym("src"), sym("n")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("ret")]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                    vec![
                        sym("$x2"),
                        sym("m"),
                        vec![sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        vec![sym("load"), sym("i64"), sym("ep"), 8]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("m"), 0],
                        vec![sym("u>"), vec![sym("+"), sym("u"), sym("n")], vec![sym("load"), sym("i64"), sym("ep"), 16]]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("n")],
                    vec![sym("set!"), sym("m"), vec![sym("$x6"), sym("est"), 0]],
                    vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("dst"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("n"), 64],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("dst")]],
                                vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("src")]],
                                vec![sym("k"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("n")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("dp"),
                                    sym("k"),
                                    vec![sym("load"), sym("i64"), sym("sp"), sym("k")]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("k"), sym("n")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    sym("dp"),
                                    sym("k"),
                                    vec![sym("load"), sym("i8"), sym("sp"), sym("k")]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                            ]
                        ],
                        vec![sym("memcpy"), vec![sym("i64->ptr"), sym("dst")], vec![sym("i64->ptr"), sym("src")], sym("n")]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("est")],
                    8,
                    vec![sym("+"), sym("u"), sym("n")]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 10).
// local
fn xa_air_rt_w2p_lock_g_10() -> Val {
    vec![vec![sym("routine"), "rt_w2p_enc_str", vec![vec![sym("est"), sym("i64")], vec![sym("s"), sym("val")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![
        sym("$x8"),
        vec![
            sym("w"),
            vec![sym("val->i64"), sym("s")],
            sym("obj"),
            vec![sym("-"), sym("w"), 2],
            sym("hdr"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0],
            sym("slen"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8],
            sym("is_rem"),
            vec![sym("$x6"), sym("est"), 24]
        ],
        vec![
            sym("$x11"),
            vec![sym("and"), vec![sym("=="), sym("is_rem"), 0], vec![sym("u>="), sym("slen"), 4096]],
            vec![
                sym("$x11"),
                vec![sym("=="), vec![sym("and"), sym("hdr"), 248], 144],
                vec![sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9],
                vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]],
                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("obj"), 16]], 8, 1],
                vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 10],
                vec![sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("w")],
                vec![
                    sym("$x9"),
                    vec![sym("m_cur"), vec![sym("$x6"), sym("est"), 0]],
                    vec![
                        sym("$x12"),
                        sym("m_cur"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("m_cur")],
                            16,
                            vec![sym("$x20"), vec![sym("$x6"), sym("m_cur"), 16], 1, 60]
                        ]
                    ]
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]],
                vec![
                    sym("$x11"),
                    vec![
                        sym("and"),
                        vec![sym("u>="), vec![sym("-"), sym("sb"), 1], 2],
                        vec![sym("=="), vec![sym("call"), "rt_w1s_max_heap_cap"], 0]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("u>"), sym("slen"), 67108864],
                        vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 1],
                        vec![sym("ret")]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9],
                    vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("mbytes"),
                            vec![sym("and"), vec![sym("+"), sym("slen"), 4128], -4096],
                            sym("m"),
                            vec![sym("sys"), sym("mmap"), 0, sym("mbytes"), 3, 34, -1, 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                            vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 2],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("mp"), sym("ptr"), vec![sym("i64->ptr"), sym("m")]],
                                vec![
                                    sym("$x2"),
                                    sym("atotb"),
                                    vec![sym("and"), vec![sym("+"), sym("slen"), 24], -8],
                                    sym("shdr"),
                                    vec![sym("$x28"), sym("atotb"), 8, 144],
                                    sym("obj2"),
                                    vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]
                                ]
                            ],
                            vec![sym("$x3"), sym("mp"), 0, sym("mbytes"), 8, 1, 16, sym("shdr"), 24, sym("slen")],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 32]],
                                vec![sym("i64->ptr"), vec![sym("+"), sym("obj2"), 16]],
                                sym("slen")
                            ],
                            vec![sym("$x4"), vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 32]], sym("slen"), 0],
                            vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 10],
                            vec![
                                sym("call-void"),
                                "rt_w2p_enc_u64",
                                sym("est"),
                                vec![sym("or"), vec![sym("+"), sym("m"), 16], 2]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("m_cur"), vec![sym("$x6"), sym("est"), 0]],
                                vec![
                                    sym("$x12"),
                                    sym("m_cur"),
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("m_cur")],
                                        16,
                                        vec![sym("$x20"), vec![sym("$x6"), sym("m_cur"), 16], 1, 60]
                                    ]
                                ]
                            ],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                vec![
                    sym("$x2"),
                    sym("m"),
                    vec![sym("load"), sym("i64"), sym("ep"), 0],
                    sym("u"),
                    vec![sym("load"), sym("i64"), sym("ep"), 8],
                    sym("need"),
                    vec![sym("+"), 5, sym("slen")]
                ]
            ],
            vec![
                sym("$x11"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("m"), 0],
                    vec![sym("u>"), vec![sym("+"), sym("u"), sym("need")], vec![sym("load"), sym("i64"), sym("ep"), 16]]
                ],
                vec![sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
                vec![sym("set!"), sym("m"), vec![sym("$x6"), sym("est"), 0]],
                vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("bp"),
                    vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")],
                    sym("src"),
                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]
                ],
                vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp")], 0, 3],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), sym("bp")],
                    1,
                    vec![sym("trunc"), sym("i32"), sym("slen")]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("slen"), 64],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 5]]],
                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("src")]],
                            vec![sym("k"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("slen")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("dp"),
                                sym("k"),
                                vec![sym("load"), sym("i64"), sym("sp"), sym("k")]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("slen")],
                            vec![
                                sym("store"),
                                sym("i8"),
                                sym("dp"),
                                sym("k"),
                                vec![sym("load"), sym("i8"), sym("sp"), sym("k")]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ]
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 5]],
                        vec![sym("i64->ptr"), sym("src")],
                        sym("slen")
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("est")],
                    8,
                    vec![sym("+"), sym("u"), sym("need")]
                ]
            ]
        ]
    ]]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 11).
// local
fn xa_air_rt_w2p_lock_g_11() -> Val {
    vec![vec![sym("routine"), "rt_w2p_enc_hnode", vec![vec![sym("est"), sym("i64")], vec![sym("hn"), sym("val")], vec![sym("depth"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("$x9"), vec![sym("w"), vec![sym("val->i64"), sym("hn")]], vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret")]], vec![sym("let"), vec![
        vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]],
        vec![
            sym("sb_fast"),
            sym("b1"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("<="), sym("depth"), 256]
            ]
        ]
    ], vec![
        sym("if"),
        vec![sym("=="), sym("tg"), 1],
        vec![
            sym("let*"),
            vec![
                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 1]]],
                vec![sym("pk"), sym("val"), vec![sym("load"), sym("val"), sym("pp"), 8]],
                vec![sym("pv"), sym("val"), vec![sym("load"), sym("val"), sym("pp"), 16]]
            ],
            vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pk"), sym("depth")],
            vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]],
            vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pv"), sym("depth")],
            vec![sym("ret")]
        ]
    ], vec![sym("if"), vec![sym("!="), sym("tg"), 5], vec![sym("ret")]], vec![sym("$x8"), vec![
        sym("totb"),
        vec![
            sym("shr"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
            8
        ],
        sym("off"),
        16
    ], vec![sym("while"), vec![sym("u<"), sym("off"), sym("totb")], vec![sym("let*"), vec![
        vec![
            sym("el"),
            sym("val"),
            vec![
                sym("load"),
                sym("val"),
                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("hn")], 5]],
                sym("off")
            ]
        ],
        vec![sym("ew"), sym("i64"), vec![sym("val->i64"), sym("el")]]
    ], vec![sym("if"), vec![sym("=="), vec![sym("and"), sym("ew"), 7], 1], vec![
        sym("let*"),
        vec![
            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("ew"), 1]]],
            vec![sym("pk"), sym("val"), vec![sym("load"), sym("val"), sym("pp"), 8]],
            vec![sym("pv"), sym("val"), vec![sym("load"), sym("val"), sym("pp"), 16]],
            vec![sym("$x2"), sym("pkw"), vec![sym("val->i64"), sym("pk")], sym("kdone"), 0]
        ],
        vec![
            sym("if"),
            sym("sb_fast"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                    vec![
                        sym("$x2"),
                        sym("m"),
                        vec![sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        vec![sym("load"), sym("i64"), sym("ep"), 8],
                        sym("cap"),
                        vec![sym("load"), sym("i64"), sym("ep"), 16]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), sym("pkw"), 7], 3],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("ns"),
                                sym("val"),
                                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("pkw"), 3]], 8]
                            ],
                            vec![
                                sym("$x2"),
                                sym("no"),
                                vec![sym("-"), vec![sym("val->i64"), sym("ns")], 2],
                                sym("nl"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("no")], 8]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("u<="), sym("nl"), 56],
                                vec![sym("u<="), vec![sym("$x40"), sym("u"), 13, sym("nl")], sym("cap")]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("bp"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]],
                                vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp")], 0, 4],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("bp")],
                                    1,
                                    vec![sym("trunc"), sym("i32"), sym("nl")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 5]]], vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("no"), 16]]], vec![sym("k"), sym("i64"), 0]],
                                    vec![sym("while"), vec![sym("<"), sym("k"), sym("nl")], vec![sym("store"), sym("i64"), sym("dp"), sym("k"), vec![sym("load"), sym("i64"), sym("sp"), sym("k")]], vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]]
                                ],
                                vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("$x40"), sym("u"), 5, sym("nl")]],
                                vec![sym("set!"), sym("kdone"), 1]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), vec![sym("and"), sym("pkw"), 7], 0],
                            vec![sym("u<="), vec![sym("+"), sym("u"), 9], sym("cap")]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("bp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]]
                                ]
                            ],
                            vec![sym("$x4"), sym("bp"), 0, 1],
                            vec![sym("store"), sym("i64"), sym("bp"), 1, vec![sym("sar"), sym("pkw"), 3]],
                            vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 9]],
                            vec![sym("set!"), sym("kdone"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x13"),
            sym("kdone"),
            vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pk"), sym("depth")]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                vec![sym("$x2"), sym("m"), vec![sym("load"), sym("i64"), sym("ep"), 0], sym("vdone"), 0]
            ],
            vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]],
            vec![
                sym("if"),
                sym("sb_fast"),
                vec![
                    sym("$x9"),
                    vec![
                        sym("pvw"),
                        vec![sym("val->i64"), sym("pv")],
                        sym("u"),
                        vec![sym("load"), sym("i64"), sym("ep"), 8],
                        sym("cap"),
                        vec![sym("load"), sym("i64"), sym("ep"), 16]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), vec![sym("and"), sym("pvw"), 7], 0],
                            vec![sym("u<="), vec![sym("+"), sym("u"), 9], sym("cap")]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("bp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]]
                                ]
                            ],
                            vec![sym("$x4"), sym("bp"), 0, 1],
                            vec![sym("store"), sym("i64"), sym("bp"), 1, vec![sym("sar"), sym("pvw"), 3]],
                            vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 9]],
                            vec![sym("set!"), sym("vdone"), 1]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("=="), sym("pvw"), 7], vec![sym("u<"), sym("u"), sym("cap")]],
                            vec![
                                sym("progn"),
                                vec![sym("$x4"), vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 24]], sym("u"), 0],
                                vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 1]],
                                vec![sym("set!"), sym("vdone"), 1]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("pvw"), 7], 2],
                                vec![
                                    sym("$x8"),
                                    vec![sym("so"), vec![sym("-"), sym("pvw"), 2], sym("sl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]],
                                    vec![sym("if"), vec![sym("and"), vec![sym("u<="), sym("sl"), 56], vec![sym("u<="), vec![sym("$x40"), sym("u"), 13, sym("sl")], sym("cap")]], vec![sym("$x9"), vec![sym("bp"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]], vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp")], 0, 3], vec![sym("store"), sym("i32"), vec![sym("i64->ptr"), sym("bp")], 1, vec![sym("trunc"), sym("i32"), sym("sl")]], vec![sym("let"), vec![vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 5]]], vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("so"), 16]]], vec![sym("k"), sym("i64"), 0]], vec![sym("while"), vec![sym("<"), sym("k"), sym("sl")], vec![sym("store"), sym("i64"), sym("dp"), sym("k"), vec![sym("load"), sym("i64"), sym("sp"), sym("k")]], vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]]], vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("$x40"), sym("u"), 5, sym("sl")]], vec![sym("set!"), sym("vdone"), 1]]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("and"), sym("pvw"), 7], 3],
                                    vec![sym("let*"), vec![vec![sym("ns"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("pvw"), 3]], 8]], vec![sym("$x2"), sym("no"), vec![sym("-"), vec![sym("val->i64"), sym("ns")], 2], sym("nl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("no")], 8]]], vec![sym("if"), vec![sym("and"), vec![sym("u<="), sym("nl"), 56], vec![sym("u<="), vec![sym("$x40"), sym("u"), 13, sym("nl")], sym("cap")]], vec![sym("$x9"), vec![sym("bp"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]], vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp")], 0, 4], vec![sym("store"), sym("i32"), vec![sym("i64->ptr"), sym("bp")], 1, vec![sym("trunc"), sym("i32"), sym("nl")]], vec![sym("let"), vec![vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 5]]], vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("no"), 16]]], vec![sym("k"), sym("i64"), 0]], vec![sym("while"), vec![sym("<"), sym("k"), sym("nl")], vec![sym("store"), sym("i64"), sym("dp"), sym("k"), vec![sym("load"), sym("i64"), sym("sp"), sym("k")]], vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]]], vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("$x40"), sym("u"), 5, sym("nl")]], vec![sym("set!"), sym("vdone"), 1]]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("$x13"),
                sym("vdone"),
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pv"), sym("depth")],
                    vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]]
                ]
            ]
        ]
    ], vec![
        sym("$x11"),
        vec![sym("=="), vec![sym("and"), sym("ew"), 7], 5],
        vec![sym("call-void"), "rt_w2p_enc_hnode", sym("est"), sym("el"), sym("depth")],
        vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]]
    ]]], vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]]]]]]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (sub-part 12.1).
// local
fn xa_air_rt_w2p_lock_g_12_s1() -> Val {
    vec![sym("if"), vec![sym("=="), sym("tg"), 5], vec![sym("$x8"), vec![
        sym("hdr"),
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
        sym("sub"),
        vec![sym("and"), sym("hdr"), 248]
    ], vec![sym("if"), vec![sym("=="), sym("sub"), 104], vec![sym("let*"), vec![
        vec![
            sym("n"),
            sym("i64"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
        ],
        vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
        vec![
            sym("$x2"),
            sym("m"),
            vec![sym("load"), sym("i64"), sym("ep"), 0],
            sym("u"),
            vec![sym("load"), sym("i64"), sym("ep"), 8]
        ],
        vec![
            sym("sb_fast"),
            sym("b1"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("<"), sym("depth"), 256]
            ]
        ],
        vec![sym("i"), sym("i64"), 0]
    ], vec![
        sym("if"),
        vec![sym("u<="), vec![sym("+"), sym("u"), 5], vec![sym("load"), sym("i64"), sym("ep"), 16]],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("bp"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]]
                ]
            ],
            vec![sym("$x4"), sym("bp"), 0, 6],
            vec![sym("store"), sym("i32"), sym("bp"), 1, vec![sym("trunc"), sym("i32"), sym("n")]],
            vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 5]]
        ],
        vec![
            sym("progn"),
            vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 6],
            vec![sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
            vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]]
        ]
    ], vec![sym("while"), vec![sym("<"), sym("i"), sym("n")], vec![
        sym("let*"),
        vec![
            vec![
                sym("el"),
                sym("val"),
                vec![
                    sym("loadx"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                    sym("i"),
                    8,
                    16
                ]
            ],
            vec![
                sym("$x2"),
                sym("ew"),
                vec![sym("val->i64"), sym("el")],
                sym("etg"),
                vec![sym("and"), sym("ew"), 7]
            ],
            vec![sym("ep2"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
            vec![
                sym("$x2"),
                sym("m2"),
                vec![sym("load"), sym("i64"), sym("ep2"), 0],
                sym("u2"),
                vec![sym("load"), sym("i64"), sym("ep2"), 8],
                sym("cap2"),
                vec![sym("load"), sym("i64"), sym("ep2"), 16],
                sym("done"),
                0
            ]
        ],
        vec![sym("$x13"), sym("m2"), vec![sym("ret")]],
        vec![
            sym("if"),
            sym("sb_fast"),
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), sym("etg"), 0],
                    vec![sym("u<="), vec![sym("+"), sym("u2"), 9], sym("cap2")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("bp2"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("$x40"), sym("m2"), 24, sym("u2")]]]],
                    vec![sym("$x4"), sym("bp2"), 0, 1],
                    vec![sym("store"), sym("i64"), sym("bp2"), 1, vec![sym("sar"), sym("ew"), 3]],
                    vec![sym("store"), sym("i64"), sym("ep2"), 8, vec![sym("+"), sym("u2"), 9]],
                    vec![sym("set!"), sym("done"), 1]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("=="), sym("ew"), 7], vec![sym("u<"), sym("u2"), sym("cap2")]],
                    vec![
                        sym("progn"),
                        vec![sym("$x4"), vec![sym("i64->ptr"), vec![sym("+"), sym("m2"), 24]], sym("u2"), 0],
                        vec![sym("store"), sym("i64"), sym("ep2"), 8, vec![sym("+"), sym("u2"), 1]],
                        vec![sym("set!"), sym("done"), 1]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("etg"), 3],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("ns"),
                                    sym("val"),
                                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("ew"), 3]], 8]
                                ],
                                vec![
                                    sym("$x2"),
                                    sym("no"),
                                    vec![sym("-"), vec![sym("val->i64"), sym("ns")], 2],
                                    sym("nl"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("no")], 8]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("u<="), sym("nl"), 56],
                                    vec![sym("u<="), vec![sym("$x40"), sym("u2"), 13, sym("nl")], sym("cap2")]
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![sym("bp2"), vec![sym("$x40"), sym("m2"), 24, sym("u2")]],
                                    vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp2")], 0, 4],
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("bp2")],
                                        1,
                                        vec![sym("trunc"), sym("i32"), sym("nl")]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp2"), 5]]],
                                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("no"), 16]]],
                                            vec![sym("k"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("nl")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                sym("dp"),
                                                sym("k"),
                                                vec![sym("load"), sym("i64"), sym("sp"), sym("k")]
                                            ],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("ep2"), 8, vec![sym("$x40"), sym("u2"), 5, sym("nl")]],
                                    vec![sym("set!"), sym("done"), 1]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("etg"), 2],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("so"),
                                    vec![sym("-"), sym("ew"), 2],
                                    sym("sl"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("u<="), sym("sl"), 56],
                                        vec![sym("u<="), vec![sym("$x40"), sym("u2"), 13, sym("sl")], sym("cap2")]
                                    ],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("bp2"), vec![sym("$x40"), sym("m2"), 24, sym("u2")]],
                                        vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp2")], 0, 3],
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("bp2")],
                                            1,
                                            vec![sym("trunc"), sym("i32"), sym("sl")]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp2"), 5]]],
                                                vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("so"), 16]]],
                                                vec![sym("k"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("k"), sym("sl")],
                                                vec![sym("store"), sym("i64"), sym("dp"), sym("k"), vec![sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i64"), sym("ep2"), 8, vec![sym("$x40"), sym("u2"), 5, sym("sl")]],
                                        vec![sym("set!"), sym("done"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x13"),
            sym("done"),
            vec![
                sym("progn"),
                vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("el"), vec![sym("+"), sym("depth"), 1]],
                vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]]
            ]
        ]
    ], vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]], vec![sym("ret")]]], vec![
        sym("if"),
        vec![sym("=="), sym("sub"), 168],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("cnt"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                ],
                vec![
                    sym("root"),
                    sym("val"),
                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 16]
                ],
                vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                vec![
                    sym("$x2"),
                    sym("m"),
                    vec![sym("load"), sym("i64"), sym("ep"), 0],
                    sym("u"),
                    vec![sym("load"), sym("i64"), sym("ep"), 8]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("u<="), vec![sym("+"), sym("u"), 5], vec![sym("load"), sym("i64"), sym("ep"), 16]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("bp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]]
                        ]
                    ],
                    vec![sym("$x4"), sym("bp"), 0, 7],
                    vec![sym("store"), sym("i32"), sym("bp"), 1, vec![sym("trunc"), sym("i32"), sym("cnt")]],
                    vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 5]]
                ],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 7],
                    vec![sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("cnt")],
                    vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]]
                ]
            ],
            vec![sym("call-void"), "rt_w2p_enc_hnode", sym("est"), sym("root"), vec![sym("+"), sym("depth"), 1]],
            vec![sym("ret")]
        ]
    ], vec![
        sym("if"),
        vec![sym("or"), vec![sym("=="), sym("sub"), 72], vec![sym("=="), sym("sub"), 216]],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("raw0"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8],
                    sym("op"),
                    vec![sym("if"), vec![sym("=="), sym("sub"), 72], 8, 11]
                ],
                vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                vec![
                    sym("$x2"),
                    sym("raw_v"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("sub"), 72],
                            vec![sym("=="), vec![sym("load"), sym("i64"), sym("ep"), 24], 1],
                            vec![sym("=="), vec![sym("shr"), sym("raw0"), 32], 0]
                        ],
                        vec![
                            sym("$x20"),
                            sym("raw0"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0],
                            32
                        ],
                        sym("raw0")
                    ],
                    sym("m"),
                    vec![sym("load"), sym("i64"), sym("ep"), 0],
                    sym("u"),
                    vec![sym("load"), sym("i64"), sym("ep"), 8]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("u<="), vec![sym("+"), sym("u"), 9], vec![sym("load"), sym("i64"), sym("ep"), 16]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("bp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]]
                        ]
                    ],
                    vec![sym("$x4"), sym("bp"), 0, sym("op")],
                    vec![sym("store"), sym("i64"), sym("bp"), 1, sym("raw_v")],
                    vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 9]],
                    vec![sym("ret")]
                ]
            ],
            vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), sym("op")],
            vec![sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("raw_v")],
            vec![sym("ret")]
        ]
    ], vec![
        sym("if"),
        vec![sym("or"), vec![sym("=="), sym("sub"), 136], vec![sym("=="), sym("sub"), 56]],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("n"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                ]
            ],
            vec![
                sym("call-void"),
                "rt_w2p_enc_u8",
                sym("est"),
                vec![sym("if"), vec![sym("=="), sym("sub"), 136], 12, 21]
            ],
            vec![sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
            vec![
                sym("call-void"),
                "rt_w2p_enc_bytes",
                sym("est"),
                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5], 16],
                vec![sym("shl"), sym("n"), 3]
            ],
            vec![sym("ret")]
        ]
    ], vec![
        sym("if"),
        vec![sym("or"), vec![sym("=="), sym("sub"), 88], vec![sym("=="), sym("sub"), 184]],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("n"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                ]
            ],
            vec![
                sym("call-void"),
                "rt_w2p_enc_u8",
                sym("est"),
                vec![sym("if"), vec![sym("=="), sym("sub"), 88], 16, 17]
            ],
            vec![sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
            vec![
                sym("call-void"),
                "rt_w2p_enc_bytes",
                sym("est"),
                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5], 16],
                vec![sym("shl"), sym("n"), 2]
            ],
            vec![sym("ret")]
        ]
    ], vec![
        sym("if"),
        vec![sym("=="), sym("sub"), 248],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("n"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                ]
            ],
            vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 18],
            vec![sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
            vec![
                sym("call-void"),
                "rt_w2p_enc_bytes",
                sym("est"),
                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5], 16],
                sym("n")
            ],
            vec![sym("ret")]
        ]
    ], vec![
        sym("if"),
        vec![sym("or"), vec![sym("=="), sym("sub"), 120], vec![sym("=="), sym("sub"), 152]],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("nf"),
                    sym("i64"),
                    vec![sym("shr"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 16], 3]
                ],
                vec![
                    sym("tval"),
                    sym("val"),
                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                ]
            ],
            vec![
                sym("call-void"),
                "rt_w2p_enc_u8",
                sym("est"),
                vec![sym("if"), vec![sym("=="), sym("sub"), 120], 13, 14]
            ],
            vec![sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nf")],
            vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]],
            vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("tval"), vec![sym("+"), sym("depth"), 1]],
            vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]],
            vec![
                sym("call-void"),
                "rt_w2p_enc_bytes",
                sym("est"),
                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5], 16],
                vec![sym("shl"), sym("nf"), 3]
            ],
            vec![sym("ret")]
        ]
    ], vec![
        sym("$x11"),
        vec![sym("=="), sym("sub"), 64],
        vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0],
        vec![sym("ret")]
    ], vec![
        sym("if"),
        vec![sym("=="), sym("sub"), 200],
        vec![
            sym("let*"),
            vec![
                vec![sym("op2"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]],
                vec![sym("bstr"), sym("val"), vec![sym("load"), sym("val"), sym("op2"), 8]],
                vec![
                    sym("$x2"),
                    sym("off"),
                    vec![sym("load"), sym("i64"), sym("op2"), 16],
                    sym("slen"),
                    vec![sym("load"), sym("i64"), sym("op2"), 24]
                ]
            ],
            vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 15],
            vec![sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("slen")],
            vec![
                sym("call-void"),
                "rt_w2p_enc_bytes",
                sym("est"),
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("bstr")], 2], 16],
                    sym("off")
                ],
                sym("slen")
            ],
            vec![sym("ret")]
        ]
    ], vec![
        sym("if"),
        vec![sym("=="), sym("sub"), 176],
        vec![
            sym("$x9"),
            vec![sym("is_rem"), vec![sym("$x6"), sym("est"), 24]],
            vec![
                sym("$x11"),
                vec![sym("=="), sym("is_rem"), 1],
                vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0],
                vec![sym("ret")]
            ],
            vec![sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9],
            vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]],
            vec![
                sym("$x9"),
                vec![
                    sym("pend"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 16]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("pend"), 0],
                        vec![sym("!="), sym("pend"), 1],
                        vec![sym("!="), sym("pend"), 2]
                    ],
                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("pend"), 64]], 0, 1],
                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("pend"), 56]], 0, 1],
                    vec![
                        sym("$x9"),
                        vec![sym("m_cur"), vec![sym("$x6"), sym("est"), 0]],
                        vec![
                            sym("$x12"),
                            sym("m_cur"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("m_cur")],
                                16,
                                vec![sym("$x20"), vec![sym("$x6"), sym("m_cur"), 16], 1, 60]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("fslot"),
                            sym("val"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 19],
                    vec![sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("pend")],
                    vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]],
                    vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("fslot"), vec![sym("+"), sym("depth"), 1]],
                    vec![sym("ret")]
                ]
            ]
        ]
    ]]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (sub-part 12.2).
// local
fn xa_air_rt_w2p_lock_g_12_s2() -> Val {
    vec![sym("if"), vec![sym("=="), sym("tg"), 1], vec![sym("let"), vec![
        vec![sym("cur"), sym("val"), sym("v")],
        vec![
            sym("sb_fast"),
            sym("b1"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("<"), sym("depth"), 256]
            ]
        ]
    ], vec![sym("while"), vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1], vec![
        sym("let*"),
        vec![
            vec![
                sym("cp"),
                sym("ptr"),
                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]]
            ],
            vec![sym("hd"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 8]],
            vec![sym("tl"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 16]],
            vec![
                sym("$x2"),
                sym("hw"),
                vec![sym("val->i64"), sym("hd")],
                sym("htg"),
                vec![sym("and"), sym("hw"), 7]
            ],
            vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
            vec![
                sym("$x2"),
                sym("m"),
                vec![sym("load"), sym("i64"), sym("ep"), 0],
                sym("u"),
                vec![sym("load"), sym("i64"), sym("ep"), 8],
                sym("cap"),
                vec![sym("load"), sym("i64"), sym("ep"), 16],
                sym("done"),
                0
            ]
        ],
        vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]],
        vec![
            sym("if"),
            sym("sb_fast"),
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), sym("htg"), 0],
                    vec![sym("u<="), vec![sym("+"), sym("u"), 10], sym("cap")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("bp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]]
                        ]
                    ],
                    vec![sym("$x4"), sym("bp"), 0, 5],
                    vec![sym("$x4"), sym("bp"), 1, 1],
                    vec![sym("store"), sym("i64"), sym("bp"), 2, vec![sym("sar"), sym("hw"), 3]],
                    vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 10]],
                    vec![sym("set!"), sym("done"), 1]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("hw"), 7],
                        vec![sym("u<="), vec![sym("+"), sym("u"), 2], sym("cap")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("bp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]]
                            ]
                        ],
                        vec![sym("$x4"), sym("bp"), 0, 5],
                        vec![sym("$x4"), sym("bp"), 1, 0],
                        vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 2]],
                        vec![sym("set!"), sym("done"), 1]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("htg"), 3],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("ns"),
                                    sym("val"),
                                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("hw"), 3]], 8]
                                ],
                                vec![
                                    sym("$x2"),
                                    sym("no"),
                                    vec![sym("-"), vec![sym("val->i64"), sym("ns")], 2],
                                    sym("nl"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("no")], 8]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("u<="), sym("nl"), 56],
                                    vec![sym("u<="), vec![sym("$x40"), sym("u"), 14, sym("nl")], sym("cap")]
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![sym("bp"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]],
                                    vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp")], 0, 5],
                                    vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp")], 1, 4],
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("bp")],
                                        2,
                                        vec![sym("trunc"), sym("i32"), sym("nl")]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 6]]],
                                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("no"), 16]]],
                                            vec![sym("k"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("nl")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                sym("dp"),
                                                sym("k"),
                                                vec![sym("load"), sym("i64"), sym("sp"), sym("k")]
                                            ],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("$x40"), sym("u"), 6, sym("nl")]],
                                    vec![sym("set!"), sym("done"), 1]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("htg"), 2],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("so"),
                                    vec![sym("-"), sym("hw"), 2],
                                    sym("sl"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("u<="), sym("sl"), 56],
                                        vec![sym("u<="), vec![sym("$x40"), sym("u"), 14, sym("sl")], sym("cap")]
                                    ],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("bp"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]],
                                        vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp")], 0, 5],
                                        vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp")], 1, 3],
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("bp")],
                                            2,
                                            vec![sym("trunc"), sym("i32"), sym("sl")]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 6]]],
                                                vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("so"), 16]]],
                                                vec![sym("k"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("k"), sym("sl")],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    sym("dp"),
                                                    sym("k"),
                                                    vec![sym("load"), sym("i64"), sym("sp"), sym("k")]
                                                ],
                                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("$x40"), sym("u"), 6, sym("sl")]],
                                        vec![sym("set!"), sym("done"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x13"),
            sym("done"),
            vec![
                sym("progn"),
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("u"), sym("cap")],
                    vec![
                        sym("progn"),
                        vec![sym("$x4"), vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 24]], sym("u"), 5],
                        vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 1]]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 5],
                        vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("hd"), vec![sym("+"), sym("depth"), 1]],
                vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]]
            ]
        ],
        vec![sym("set!"), sym("cur"), sym("tl")]
    ]], vec![
        sym("let*"),
        vec![
            vec![sym("cw"), sym("i64"), vec![sym("val->i64"), sym("cur")]],
            vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
            vec![
                sym("$x2"),
                sym("m"),
                vec![sym("load"), sym("i64"), sym("ep"), 0],
                sym("u"),
                vec![sym("load"), sym("i64"), sym("ep"), 8]
            ]
        ],
        vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                sym("sb_fast"),
                vec![sym("=="), sym("cw"), 7],
                vec![sym("u<"), sym("u"), vec![sym("load"), sym("i64"), sym("ep"), 16]]
            ],
            vec![sym("$x4"), vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 24]], sym("u"), 0],
            vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 1]],
            vec![sym("ret")]
        ]
    ], vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("cur"), vec![sym("+"), sym("depth"), 1]], vec![sym("ret")]]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 12).
// local
fn xa_air_rt_w2p_lock_g_12() -> Val {
    vec![append(vec![
        sym("routine"),
        "rt_w2p_enc_val",
        vec![vec![sym("est"), sym("i64")], vec![sym("v"), sym("val")], vec![sym("depth"), sym("i64")]],
        sym("->"),
        None
    ], vec![vec![sym("attrs"), sym("noguard")], vec![
        sym("$x9"),
        vec![
            sym("tc"),
            vec![sym("tc-load"), sym("base")],
            sym("slim"),
            vec![sym("tc-load"), sym("stack-limit")]
        ],
        vec![
            sym("if"),
            vec![
                sym("=="),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0],
                2
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("f"),
                    vec![
                        sym("-"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0],
                        1
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0, sym("f")],
                vec![
                    sym("$x11"),
                    vec![sym("<"), sym("f"), 0],
                    vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 4],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                vec![sym("!="), sym("slim"), 0],
                vec![sym("u<="), vec![sym("fp-get")], sym("slim")]
            ],
            vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 3],
            vec![sym("ret")]
        ]
    ], vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]], vec![
        sym("$x11"),
        vec![sym(">"), sym("depth"), 256],
        vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0],
        vec![sym("ret")]
    ], vec![
        sym("$x8"),
        vec![sym("w"), vec![sym("val->i64"), sym("v")], sym("tg"), vec![sym("and"), sym("w"), 7]],
        vec![
            sym("$x13"),
            sym("tg"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                    vec![
                        sym("$x2"),
                        sym("m"),
                        vec![sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        vec![sym("load"), sym("i64"), sym("ep"), 8]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<="), vec![sym("+"), sym("u"), 9], vec![sym("load"), sym("i64"), sym("ep"), 16]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("bp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")]]
                            ]
                        ],
                        vec![sym("$x4"), sym("bp"), 0, 1],
                        vec![sym("store"), sym("i64"), sym("bp"), 1, vec![sym("sar"), sym("w"), 3]],
                        vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 9]],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 1],
                vec![sym("call-void"), "rt_w2p_enc_u64", sym("est"), vec![sym("sar"), sym("w"), 3]],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("w"), 7],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                    vec![
                        sym("$x2"),
                        sym("m"),
                        vec![sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        vec![sym("load"), sym("i64"), sym("ep"), 8]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("u<"), sym("u"), vec![sym("load"), sym("i64"), sym("ep"), 16]],
                    vec![sym("$x4"), vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 24]], sym("u"), 0],
                    vec![sym("store"), sym("i64"), sym("ep"), 8, vec![sym("+"), sym("u"), 1]],
                    vec![sym("ret")]
                ],
                vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 0],
                vec![sym("ret")]
            ]
        ],
        xa_air_rt_w2p_lock_g_12_s2(),
        vec![
            sym("if"),
            vec![sym("=="), sym("tg"), 3],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("ns"),
                        sym("val"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 3]], 8]
                    ],
                    vec![
                        sym("$x2"),
                        sym("no"),
                        vec![sym("-"), vec![sym("val->i64"), sym("ns")], 2],
                        sym("nl"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("no")], 8]
                    ],
                    vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                    vec![
                        sym("$x2"),
                        sym("m"),
                        vec![sym("load"), sym("i64"), sym("ep"), 0],
                        sym("u"),
                        vec![sym("load"), sym("i64"), sym("ep"), 8],
                        sym("need"),
                        vec![sym("+"), 5, sym("nl")]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("m"), 0],
                        vec![sym("u>"), vec![sym("+"), sym("u"), sym("need")], vec![sym("load"), sym("i64"), sym("ep"), 16]]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
                    vec![sym("set!"), sym("m"), vec![sym("$x6"), sym("est"), 0]],
                    vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("bp"),
                        vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")],
                        sym("cap2"),
                        vec![sym("$x6"), sym("est"), 16]
                    ],
                    vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp")], 0, 4],
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![sym("i64->ptr"), sym("bp")],
                        1,
                        vec![sym("trunc"), sym("i32"), sym("nl")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("<"), sym("nl"), 64],
                            vec![sym("u<="), vec![sym("+"), vec![sym("+"), sym("u"), sym("need")], 8], sym("cap2")]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 5]]],
                                vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("no"), 16]]],
                                vec![sym("k"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("k"), sym("nl")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("dp"),
                                    sym("k"),
                                    vec![sym("load"), sym("i64"), sym("sp"), sym("k")]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                            ]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 5]],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("no"), 16]],
                            sym("nl")
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("est")],
                        8,
                        vec![sym("+"), sym("u"), sym("need")]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("tg"), 2],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("obj"),
                        vec![sym("-"), sym("w"), 2],
                        sym("slen"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]
                    ],
                    vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("ep"), 24], 0],
                        vec![sym("u>="), sym("slen"), 4096]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_str", sym("est"), sym("v")],
                    vec![sym("ret")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("m"),
                            vec![sym("load"), sym("i64"), sym("ep"), 0],
                            sym("u"),
                            vec![sym("load"), sym("i64"), sym("ep"), 8],
                            sym("need"),
                            vec![sym("+"), 5, sym("slen")]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("m"), 0],
                            vec![sym("u>"), vec![sym("+"), sym("u"), sym("need")], vec![sym("load"), sym("i64"), sym("ep"), 16]]
                        ],
                        vec![sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
                        vec![sym("set!"), sym("m"), vec![sym("$x6"), sym("est"), 0]],
                        vec![sym("if"), vec![sym("=="), sym("m"), 0], vec![sym("ret")]]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("bp"),
                            vec![sym("+"), vec![sym("+"), sym("m"), 24], sym("u")],
                            sym("src"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 2], 16],
                            sym("cap2"),
                            vec![sym("$x6"), sym("est"), 16]
                        ],
                        vec![sym("$x4"), vec![sym("i64->ptr"), sym("bp")], 0, 3],
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("bp")],
                            1,
                            vec![sym("trunc"), sym("i32"), sym("slen")]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("<"), sym("slen"), 64],
                                vec![sym("u<="), vec![sym("+"), vec![sym("+"), sym("u"), sym("need")], 8], sym("cap2")]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 5]]],
                                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("src")]],
                                    vec![sym("k"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), sym("slen")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("dp"),
                                        sym("k"),
                                        vec![sym("load"), sym("i64"), sym("sp"), sym("k")]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                ]
                            ],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), 5]],
                                vec![sym("i64->ptr"), sym("src")],
                                sym("slen")
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("est")],
                            8,
                            vec![sym("+"), sym("u"), sym("need")]
                        ],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        xa_air_rt_w2p_lock_g_12_s1(),
        vec![
            sym("if"),
            vec![sym("=="), sym("tg"), 6],
            vec![
                sym("let*"),
                vec![
                    vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 6]]],
                    vec![
                        sym("$x2"),
                        sym("sign"),
                        vec![sym("load"), sym("i64"), sym("op"), 8],
                        sym("nl"),
                        vec![sym("load"), sym("i64"), sym("op"), 16]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 2],
                vec![sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("sign")],
                vec![sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nl")],
                vec![
                    sym("call-void"),
                    "rt_w2p_enc_bytes",
                    sym("est"),
                    vec![sym("+"), vec![sym("-"), sym("w"), 6], 24],
                    vec![sym("shl"), sym("nl"), 2]
                ],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("tg"), 4],
            vec![
                sym("$x9"),
                vec![sym("is_rem"), vec![sym("$x6"), sym("est"), 24]],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("is_rem"), 1],
                        vec![sym("!="), vec![sym("$x6"), sym("est"), 48], 0]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0],
                    vec![sym("ret")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 4]]],
                        vec![
                            sym("$x2"),
                            sym("fn_p"),
                            vec![sym("load"), sym("i64"), sym("cp"), 8],
                            sym("ar"),
                            vec![sym("load"), sym("i64"), sym("cp"), 16],
                            sym("nenv"),
                            vec![sym("load"), sym("i64"), sym("cp"), 24]
                        ],
                        vec![sym("sv"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 32]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_u8", sym("est"), 20],
                    vec![sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("fn_p")],
                    vec![sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("ar")],
                    vec![sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nenv")],
                    vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]],
                    vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("sv"), vec![sym("+"), sym("depth"), 1]],
                    vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("nenv")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ev"),
                                    sym("val"),
                                    vec![
                                        sym("loadx"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 4]],
                                        sym("i"),
                                        8,
                                        40
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("ev"), vec![sym("+"), sym("depth"), 1]],
                            vec![sym("$x13"), vec![sym("$x6"), sym("est"), 0], vec![sym("ret")]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0]
    ]])]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 13).
// local
fn xa_air_rt_w2p_lock_g_13() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_encode_impl",
            vec![vec![sym("v"), sym("val")], vec![sym("is_remote"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_ext_bytes_prescan_no_host_chk", vec![sym("val->i64"), sym("v")]],
                    0
                ],
                vec![sym("ret"), 0, 1]
            ],
            vec![
                sym("$x9"),
                vec![sym("msg"), vec![sym("call"), "rt_w2p_msg_alloc", 0]],
                vec![sym("if"), vec![sym("=="), sym("msg"), 0], vec![sym("ret"), 0, 2]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("est"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 56]]],
                        vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]]
                    ],
                    vec![
                        sym("$x3"),
                        sym("ep"),
                        0,
                        sym("msg"),
                        8,
                        0,
                        16,
                        vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 8], 24],
                        24,
                        vec![sym("and"), sym("is_remote"), 255],
                        32,
                        1,
                        40,
                        0,
                        48,
                        vec![sym("shr"), sym("is_remote"), 8]
                    ],
                    vec![sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("v"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ep2"), sym("ptr"), vec![sym("i64->ptr"), sym("est")]],
                            vec![
                                sym("$x2"),
                                sym("fmsg"),
                                vec![sym("load"), sym("i64"), sym("ep2"), 0],
                                sym("used"),
                                vec![sym("load"), sym("i64"), sym("ep2"), 8],
                                sym("ek"),
                                vec![sym("load"), sym("i64"), sym("ep2"), 40]
                            ]
                        ],
                        vec![sym("$x13"), sym("fmsg"), vec![sym("ret"), 0, sym("ek")]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("old_fl"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fmsg")], 16]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("fmsg")],
                                16,
                                vec![sym("or"), vec![sym("and"), sym("old_fl"), vec![sym("shl"), 1, 60]], sym("used")]
                            ],
                            vec![sym("ret"), sym("fmsg"), 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wire_encode_status",
            vec![vec![sym("v"), sym("val")], vec![sym("is_remote"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let-mv"),
                vec![vec![sym("fmsg"), sym("i64")], vec![sym("ek"), sym("i64")]],
                vec![sym("call"), "rt_w2p_encode_impl", sym("v"), sym("is_remote")],
                vec![sym("ret"), sym("fmsg"), vec![sym("if"), vec![sym("!="), sym("fmsg"), 0], 1, 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wire_encode",
            vec![vec![sym("v"), sym("val")], vec![sym("is_remote"), sym("i64")]],
            sym("i64"),
            vec![
                sym("let-mv"),
                vec![vec![sym("fmsg"), sym("i64")], vec![sym("ek"), sym("i64")]],
                vec![sym("call"), "rt_w2p_encode_impl", sym("v"), sym("is_remote")],
                vec![sym("if"), vec![sym("!="), sym("fmsg"), 0], vec![sym("ret"), sym("fmsg")]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ek"), 1],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_eb_escape"]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("ek"), 2],
                        vec![sym("call-void"), "rt_gc_oom"],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("ek"), 3],
                            vec![sym("call-void"), "rt_sb_stack_err"],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("ek"), 4],
                                vec![sym("call-void"), "rt_sandbox_fuel_err"],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_unser"]]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_dec_fail",
            vec![vec![sym("cst"), sym("i64")]],
            sym("val"),
            vec![
                sym("let"),
                vec![vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("cst")]]],
                vec![sym("store"), sym("i64"), sym("cp"), 16, 0],
                vec![
                    sym("$x13"),
                    vec![sym("load"), sym("i64"), sym("cp"), 24],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_msg_err"]]
                ],
                vec![sym("ret"), vec![None]]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.1).
// local
fn xa_air_rt_w2p_lock_g_14_s1() -> Val {
    vec![sym("if"), vec![sym("=="), sym("op"), 5], vec![sym("let"), vec![
        vec![sym("rlst"), sym("val"), vec![None]],
        vec![sym("cont"), sym("i64"), 1],
        vec![
            sym("sb_fast"),
            sym("b1"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("<"), sym("depth"), 256]
            ]
        ]
    ], vec![
        sym("while"),
        vec![sym("!="), sym("cont"), 0],
        vec![
            sym("let"),
            vec![
                vec![sym("el"), sym("val"), vec![None]],
                vec![
                    sym("$x2"),
                    sym("c0"),
                    vec![sym("$x6"), sym("cst"), 0],
                    sym("e0"),
                    vec![sym("$x6"), sym("cst"), 8],
                    sym("fast"),
                    0
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), sym("sb_fast"), vec![sym("u<"), sym("c0"), sym("e0")]],
                vec![
                    sym("$x9"),
                    vec![sym("eop"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("c0")], 0]],
                    vec![
                        sym("$x13"),
                        sym("eop"),
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cst")], 0, vec![sym("+"), sym("c0"), 1]],
                            vec![sym("set!"), sym("fast"), 1]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("eop"), 1],
                                vec![sym("u<="), vec![sym("+"), sym("c0"), 9], sym("e0")]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("xv"), vec![sym("$x6"), sym("c0"), 1]],
                                vec![
                                    sym("$x11"),
                                    vec![sym("=="), vec![sym("sar"), vec![sym("shl"), sym("xv"), 3], 3], sym("xv")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cst")], 0, vec![sym("+"), sym("c0"), 9]],
                                    vec![sym("$x10"), sym("el"), vec![sym("fix-word"), vec![sym("shl"), sym("xv"), 3]], sym("fast"), 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("eop"), 4],
                                    vec![sym("u<="), vec![sym("+"), sym("c0"), 5], sym("e0")]
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![
                                        sym("slen"),
                                        vec![sym("$x29"), vec![sym("i64->ptr"), sym("c0")], 1],
                                        sym("p0"),
                                        vec![sym("+"), sym("c0"), 5]
                                    ],
                                    vec![
                                        sym("$x11"),
                                        vec![
                                            sym("and"),
                                            vec![sym("u<="), sym("slen"), 4096],
                                            vec![sym("u<="), vec![sym("+"), sym("p0"), sym("slen")], sym("e0")]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("cst")],
                                            0,
                                            vec![sym("+"), sym("p0"), sym("slen")]
                                        ],
                                        vec![
                                            sym("$x10"),
                                            sym("el"),
                                            vec![sym("call"), "rt_intern_buf_ptr", sym("p0"), sym("slen")],
                                            sym("fast"),
                                            1
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), sym("eop"), 3],
                                        vec![sym("u<="), vec![sym("+"), sym("c0"), 5], sym("e0")]
                                    ],
                                    vec![
                                        sym("$x9"),
                                        vec![
                                            sym("slen"),
                                            vec![sym("$x29"), vec![sym("i64->ptr"), sym("c0")], 1],
                                            sym("p0"),
                                            vec![sym("+"), sym("c0"), 5]
                                        ],
                                        vec![
                                            sym("$x11"),
                                            vec![
                                                sym("and"),
                                                vec![sym("u<="), sym("slen"), 67108864],
                                                vec![sym("u<="), vec![sym("+"), sym("p0"), sym("slen")], sym("e0")]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("cst")],
                                                0,
                                                vec![sym("+"), sym("p0"), sym("slen")]
                                            ],
                                            vec![
                                                sym("$x10"),
                                                sym("el"),
                                                vec![sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")],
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
            vec![
                sym("$x13"),
                sym("fast"),
                vec![
                    sym("progn"),
                    vec![
                        sym("set!"),
                        sym("el"),
                        vec![sym("call"), "rt_w2p_dec_val", sym("cst"), vec![sym("+"), sym("depth"), 1]]
                    ],
                    vec![sym("$x13"), vec![sym("$x6"), sym("cst"), 16], vec![sym("ret"), vec![None]]]
                ]
            ],
            vec![
                sym("$x8"),
                vec![sym("hp0"), vec![sym("hp-get")], sym("nxt"), vec![sym("+"), sym("hp0"), 24]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("u>="), sym("nxt"), sym("hp0")],
                        vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]]],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, 6152],
                        vec![sym("store"), sym("val"), sym("pp"), 8, sym("el")],
                        vec![sym("store"), sym("val"), sym("pp"), 16, sym("rlst")],
                        vec![sym("set!"), sym("rlst"), vec![sym("i64->val"), vec![sym("or"), sym("hp0"), 1]]]
                    ],
                    vec![sym("set!"), sym("rlst"), vec![sym("call"), "rt_b_cons", sym("el"), sym("rlst")]]
                ]
            ]
        ],
        vec![
            sym("$x9"),
            vec![sym("nc"), vec![sym("$x6"), sym("cst"), 0], sym("ne"), vec![sym("$x6"), sym("cst"), 8]],
            vec![
                sym("$x14"),
                vec![sym("u>="), sym("nc"), sym("ne")],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("$x5"), vec![sym("i64->ptr"), sym("nc")], 0], 5],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cst")], 0, vec![sym("+"), sym("nc"), 1]],
                vec![sym("set!"), sym("cont"), 0]
            ]
        ]
    ], vec![
        sym("let"),
        vec![
            vec![sym("tl"), sym("val"), vec![None]],
            vec![
                sym("$x2"),
                sym("c1"),
                vec![sym("$x6"), sym("cst"), 0],
                sym("e1"),
                vec![sym("$x6"), sym("cst"), 8]
            ]
        ],
        vec![
            sym("if"),
            vec![
                sym("and"),
                sym("sb_fast"),
                vec![sym("u<"), sym("c1"), sym("e1")],
                vec![sym("=="), vec![sym("$x5"), vec![sym("i64->ptr"), sym("c1")], 0], 0]
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cst")], 0, vec![sym("+"), sym("c1"), 1]],
            vec![
                sym("progn"),
                vec![
                    sym("set!"),
                    sym("tl"),
                    vec![sym("call"), "rt_w2p_dec_val", sym("cst"), vec![sym("+"), sym("depth"), 1]]
                ],
                vec![sym("$x13"), vec![sym("$x6"), sym("cst"), 16], vec![sym("ret"), vec![None]]]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("acc"), sym("val"), sym("tl")],
                vec![sym("rc"), sym("val"), sym("rlst")],
                vec![
                    sym("$x2"),
                    sym("ns"),
                    vec![sym("tc-load"), sym("nursery-start")],
                    sym("ne"),
                    vec![sym("tc-load"), sym("nursery-end")]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("rc")], 7], 1],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("rc")], 1]],
                        vec![sym("nx"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("obj")], 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("u>="), sym("obj"), sym("ns")], vec![sym("u<"), sym("obj"), sym("ne")]],
                        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("obj")], 16, sym("acc")],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![sym("+"), sym("obj"), 16],
                            vec![sym("val->i64"), sym("acc")]
                        ]
                    ],
                    vec![sym("$x10"), sym("acc"), sym("rc"), sym("rc"), sym("nx")]
                ]
            ],
            vec![sym("ret"), sym("acc")]
        ]
    ]]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.2).
// local
fn xa_air_rt_w2p_lock_g_14_s2() -> Val {
    vec![sym("$x11"), vec![sym("=="), sym("op"), 7], vec![
        sym("$x14"),
        vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")],
        vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ], vec![sym("$x9"), vec![
        sym("cnt"),
        vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
        sym("p0"),
        vec![sym("+"), sym("cur"), 4]
    ], vec![
        sym("$x14"),
        vec![
            sym("or"),
            vec![sym("u>"), sym("cnt"), 16777216],
            vec![sym("u>"), vec![sym("shl"), sym("cnt"), 1], vec![sym("-"), sym("end"), sym("p0")]]
        ],
        vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ], vec![sym("store"), sym("i64"), sym("cp"), 0, sym("p0")], vec![sym("let"), vec![
        vec![sym("m"), sym("val"), vec![sym("call"), "rt_b_make_map"]],
        vec![
            sym("sb_fast"),
            sym("b1"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("<"), sym("depth"), 256]
            ]
        ],
        vec![sym("i"), sym("i64"), 0]
    ], vec![sym("while"), vec![sym("<"), sym("i"), sym("cnt")], vec![
        sym("let"),
        vec![
            vec![sym("mk"), sym("val"), vec![None]],
            vec![
                sym("$x2"),
                sym("c0"),
                vec![sym("$x6"), sym("cst"), 0],
                sym("e0"),
                vec![sym("$x6"), sym("cst"), 8],
                sym("kfast"),
                0
            ]
        ],
        vec![
            sym("if"),
            vec![sym("and"), sym("sb_fast"), vec![sym("u<"), sym("c0"), sym("e0")]],
            vec![
                sym("$x9"),
                vec![sym("kop"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("c0")], 0]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("kop"), 4],
                        vec![sym("u<="), vec![sym("+"), sym("c0"), 5], sym("e0")]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("slen"),
                            vec![sym("$x29"), vec![sym("i64->ptr"), sym("c0")], 1],
                            sym("kp0"),
                            vec![sym("+"), sym("c0"), 5]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("and"),
                                vec![sym("u<="), sym("slen"), 4096],
                                vec![sym("u<="), vec![sym("+"), sym("kp0"), sym("slen")], sym("e0")]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("cst")],
                                0,
                                vec![sym("+"), sym("kp0"), sym("slen")]
                            ],
                            vec![
                                sym("$x10"),
                                sym("mk"),
                                vec![sym("call"), "rt_intern_buf_ptr", sym("kp0"), sym("slen")],
                                sym("kfast"),
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("kop"), 1],
                            vec![sym("u<="), vec![sym("+"), sym("c0"), 9], sym("e0")]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("xv"), vec![sym("$x6"), sym("c0"), 1]],
                            vec![
                                sym("$x11"),
                                vec![sym("=="), vec![sym("sar"), vec![sym("shl"), sym("xv"), 3], 3], sym("xv")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cst")], 0, vec![sym("+"), sym("c0"), 9]],
                                vec![sym("$x10"), sym("mk"), vec![sym("fix-word"), vec![sym("shl"), sym("xv"), 3]], sym("kfast"), 1]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x13"),
            sym("kfast"),
            vec![
                sym("progn"),
                vec![
                    sym("set!"),
                    sym("mk"),
                    vec![sym("call"), "rt_w2p_dec_val", sym("cst"), vec![sym("+"), sym("depth"), 1]]
                ],
                vec![sym("$x13"), vec![sym("$x6"), sym("cst"), 16], vec![sym("ret"), vec![None]]]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("mv"), sym("val"), vec![None]],
                vec![
                    sym("$x2"),
                    sym("c1"),
                    vec![sym("$x6"), sym("cst"), 0],
                    sym("e1"),
                    vec![sym("$x6"), sym("cst"), 8],
                    sym("vfast"),
                    0
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), sym("sb_fast"), vec![sym("u<"), sym("c1"), sym("e1")]],
                vec![
                    sym("$x9"),
                    vec![sym("vop"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("c1")], 0]],
                    vec![
                        sym("$x13"),
                        sym("vop"),
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cst")], 0, vec![sym("+"), sym("c1"), 1]],
                            vec![sym("set!"), sym("vfast"), 1]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("vop"), 1],
                                vec![sym("u<="), vec![sym("+"), sym("c1"), 9], sym("e1")]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("xv"), vec![sym("$x6"), sym("c1"), 1]],
                                vec![
                                    sym("$x11"),
                                    vec![sym("=="), vec![sym("sar"), vec![sym("shl"), sym("xv"), 3], 3], sym("xv")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cst")], 0, vec![sym("+"), sym("c1"), 9]],
                                    vec![sym("$x10"), sym("mv"), vec![sym("fix-word"), vec![sym("shl"), sym("xv"), 3]], sym("vfast"), 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("vop"), 3],
                                    vec![sym("u<="), vec![sym("+"), sym("c1"), 5], sym("e1")]
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![
                                        sym("slen"),
                                        vec![sym("$x29"), vec![sym("i64->ptr"), sym("c1")], 1],
                                        sym("vp0"),
                                        vec![sym("+"), sym("c1"), 5]
                                    ],
                                    vec![
                                        sym("$x11"),
                                        vec![
                                            sym("and"),
                                            vec![sym("u<="), sym("slen"), 67108864],
                                            vec![sym("u<="), vec![sym("+"), sym("vp0"), sym("slen")], sym("e1")]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("cst")],
                                            0,
                                            vec![sym("+"), sym("vp0"), sym("slen")]
                                        ],
                                        vec![
                                            sym("$x10"),
                                            sym("mv"),
                                            vec![sym("call"), "rt_w1s_str_from_buf", sym("vp0"), sym("slen")],
                                            sym("vfast"),
                                            1
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), sym("vop"), 4],
                                        vec![sym("u<="), vec![sym("+"), sym("c1"), 5], sym("e1")]
                                    ],
                                    vec![
                                        sym("$x9"),
                                        vec![
                                            sym("slen"),
                                            vec![sym("$x29"), vec![sym("i64->ptr"), sym("c1")], 1],
                                            sym("vp0"),
                                            vec![sym("+"), sym("c1"), 5]
                                        ],
                                        vec![
                                            sym("$x11"),
                                            vec![
                                                sym("and"),
                                                vec![sym("u<="), sym("slen"), 4096],
                                                vec![sym("u<="), vec![sym("+"), sym("vp0"), sym("slen")], sym("e1")]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("cst")],
                                                0,
                                                vec![sym("+"), sym("vp0"), sym("slen")]
                                            ],
                                            vec![
                                                sym("$x10"),
                                                sym("mv"),
                                                vec![sym("call"), "rt_intern_buf_ptr", sym("vp0"), sym("slen")],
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
            vec![
                sym("$x13"),
                sym("vfast"),
                vec![
                    sym("progn"),
                    vec![
                        sym("set!"),
                        sym("mv"),
                        vec![sym("call"), "rt_w2p_dec_val", sym("cst"), vec![sym("+"), sym("depth"), 1]]
                    ],
                    vec![sym("$x13"), vec![sym("$x6"), sym("cst"), 16], vec![sym("ret"), vec![None]]]
                ]
            ],
            vec![sym("set!"), sym("m"), vec![sym("call"), "rt_fbip_map_put", sym("m"), sym("mk"), sym("mv")]]
        ]
    ], vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]], vec![sym("ret"), sym("m")]]]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.3).
// local
fn xa_air_rt_w2p_lock_g_14_s3() -> Val {
    vec![sym("$x11"), vec![sym("=="), sym("op"), 6], vec![
        sym("$x14"),
        vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")],
        vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ], vec![sym("$x9"), vec![
        sym("cnt"),
        vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
        sym("p0"),
        vec![sym("+"), sym("cur"), 4]
    ], vec![
        sym("$x14"),
        vec![
            sym("or"),
            vec![sym("u>"), sym("cnt"), 33554432],
            vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("end"), sym("p0")]]
        ],
        vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ], vec![sym("store"), sym("i64"), sym("cp"), 0, sym("p0")], vec![sym("let"), vec![
        vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("cnt")]],
        vec![
            sym("sb_fast"),
            sym("b1"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("<"), sym("depth"), 256]
            ]
        ],
        vec![sym("i"), sym("i64"), 0]
    ], vec![
        sym("while"),
        vec![sym("<"), sym("i"), sym("cnt")],
        vec![
            sym("let"),
            vec![
                vec![sym("el"), sym("val"), vec![None]],
                vec![
                    sym("$x2"),
                    sym("c0"),
                    vec![sym("$x6"), sym("cst"), 0],
                    sym("e0"),
                    vec![sym("$x6"), sym("cst"), 8],
                    sym("fast"),
                    0
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), sym("sb_fast"), vec![sym("u<"), sym("c0"), sym("e0")]],
                vec![
                    sym("$x9"),
                    vec![sym("eop"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("c0")], 0]],
                    vec![
                        sym("$x13"),
                        sym("eop"),
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cst")], 0, vec![sym("+"), sym("c0"), 1]],
                            vec![sym("set!"), sym("fast"), 1]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("eop"), 1],
                                vec![sym("u<="), vec![sym("+"), sym("c0"), 9], sym("e0")]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("xv"), vec![sym("$x6"), sym("c0"), 1]],
                                vec![
                                    sym("$x11"),
                                    vec![sym("=="), vec![sym("sar"), vec![sym("shl"), sym("xv"), 3], 3], sym("xv")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cst")], 0, vec![sym("+"), sym("c0"), 9]],
                                    vec![sym("$x10"), sym("el"), vec![sym("fix-word"), vec![sym("shl"), sym("xv"), 3]], sym("fast"), 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("eop"), 4],
                                    vec![sym("u<="), vec![sym("+"), sym("c0"), 5], sym("e0")]
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![
                                        sym("slen"),
                                        vec![sym("$x29"), vec![sym("i64->ptr"), sym("c0")], 1],
                                        sym("sp0"),
                                        vec![sym("+"), sym("c0"), 5]
                                    ],
                                    vec![
                                        sym("$x11"),
                                        vec![
                                            sym("and"),
                                            vec![sym("u<="), sym("slen"), 4096],
                                            vec![sym("u<="), vec![sym("+"), sym("sp0"), sym("slen")], sym("e0")]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("cst")],
                                            0,
                                            vec![sym("+"), sym("sp0"), sym("slen")]
                                        ],
                                        vec![
                                            sym("$x10"),
                                            sym("el"),
                                            vec![sym("call"), "rt_intern_buf_ptr", sym("sp0"), sym("slen")],
                                            sym("fast"),
                                            2
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), sym("eop"), 3],
                                        vec![sym("u<="), vec![sym("+"), sym("c0"), 5], sym("e0")]
                                    ],
                                    vec![
                                        sym("$x9"),
                                        vec![
                                            sym("slen"),
                                            vec![sym("$x29"), vec![sym("i64->ptr"), sym("c0")], 1],
                                            sym("sp0"),
                                            vec![sym("+"), sym("c0"), 5]
                                        ],
                                        vec![
                                            sym("$x11"),
                                            vec![
                                                sym("and"),
                                                vec![sym("u<="), sym("slen"), 67108864],
                                                vec![sym("u<="), vec![sym("+"), sym("sp0"), sym("slen")], sym("e0")]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("cst")],
                                                0,
                                                vec![sym("+"), sym("sp0"), sym("slen")]
                                            ],
                                            vec![
                                                sym("$x10"),
                                                sym("el"),
                                                vec![sym("call"), "rt_w1s_str_from_buf", sym("sp0"), sym("slen")],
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
            vec![
                sym("if"),
                vec![sym("=="), sym("fast"), 1],
                vec![
                    sym("storex"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 5]],
                    sym("i"),
                    8,
                    16,
                    sym("el")
                ],
                vec![
                    sym("progn"),
                    vec![
                        sym("$x13"),
                        sym("fast"),
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("el"),
                                vec![sym("call"), "rt_w2p_dec_val", sym("cst"), vec![sym("+"), sym("depth"), 1]]
                            ],
                            vec![sym("$x13"), vec![sym("$x6"), sym("cst"), 16], vec![sym("ret"), vec![None]]]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("vobj"),
                            vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                            sym("ns"),
                            vec![sym("tc-load"), sym("nursery-start")],
                            sym("ne"),
                            vec![sym("tc-load"), sym("nursery-end")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("u>="), sym("vobj"), sym("ns")], vec![sym("u<"), sym("vobj"), sym("ne")]],
                            vec![sym("storex"), sym("val"), vec![sym("i64->ptr"), sym("vobj")], sym("i"), 8, 16, sym("el")],
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![sym("+"), sym("vobj"), vec![sym("+"), 16, vec![sym("shl"), sym("i"), 3]]],
                                vec![sym("val->i64"), sym("el")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
    ], vec![sym("ret"), sym("out")]]]]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.4).
// local
fn xa_air_rt_w2p_lock_g_14_s4() -> Val {
    vec![
        sym("$x11"),
        vec![
            sym("or"),
            vec![sym("=="), sym("op"), 12],
            vec![sym("=="), sym("op"), 21],
            vec![sym("=="), sym("op"), 16],
            vec![sym("=="), sym("op"), 17],
            vec![sym("=="), sym("op"), 18]
        ],
        vec![
            sym("$x14"),
            vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")],
            vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        vec![
            sym("$x8"),
            vec![
                sym("cnt"),
                vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
                sym("p0"),
                vec![sym("+"), sym("cur"), 4],
                sym("eb"),
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("op"), 12], vec![sym("=="), sym("op"), 21]],
                    8,
                    vec![sym("if"), vec![sym("=="), sym("op"), 18], 1, 4]
                ],
                sym("maxc"),
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("op"), 12], vec![sym("=="), sym("op"), 21]],
                    33554430,
                    vec![sym("if"), vec![sym("=="), sym("op"), 18], 268435456, 134217724]
                ],
                sym("sub"),
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 12],
                    136,
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("op"), 21],
                        56,
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("op"), 16],
                            88,
                            vec![sym("if"), vec![sym("=="), sym("op"), 17], 184, 248]
                        ]
                    ]
                ],
                sym("dbytes"),
                vec![sym("*"), sym("cnt"), sym("eb")]
            ],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("u>"), sym("cnt"), sym("maxc")],
                    vec![sym("u>"), vec![sym("+"), sym("p0"), sym("dbytes")], sym("end")]
                ],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("+"), sym("p0"), sym("dbytes")]],
            vec![
                sym("$x8"),
                vec![
                    sym("totb"),
                    vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("dbytes")], 7], -8],
                    sym("p"),
                    vec![sym("call"), "rt_alloc", sym("totb")]
                ],
                vec![
                    sym("$x3"),
                    vec![sym("i64->ptr"), sym("p")],
                    0,
                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("sub")],
                    8,
                    sym("cnt")
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("totb"), 16],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("totb")]], -8, 0]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("dbytes"), 0],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]],
                        vec![sym("i64->ptr"), sym("p0")],
                        sym("dbytes")
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.5).
// local
fn xa_air_rt_w2p_lock_g_14_s5() -> Val {
    vec![
        sym("$x11"),
        vec![sym("or"), vec![sym("=="), sym("op"), 13], vec![sym("=="), sym("op"), 14]],
        vec![
            sym("$x14"),
            vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")],
            vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        vec![
            sym("$x9"),
            vec![
                sym("nf"),
                vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
                sym("sub"),
                vec![sym("if"), vec![sym("=="), sym("op"), 13], 120, 152]
            ],
            vec![
                sym("$x14"),
                vec![sym("u>"), sym("nf"), 33554432],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("+"), sym("cur"), 4]],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tval"),
                        sym("val"),
                        vec![sym("call"), "rt_w2p_dec_val", sym("cst"), vec![sym("+"), sym("depth"), 1]]
                    ]
                ],
                vec![sym("$x13"), vec![sym("$x6"), sym("cst"), 16], vec![sym("ret"), vec![None]]],
                vec![
                    sym("$x14"),
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("tval")], 7], 3],
                    vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("c2"),
                        vec![sym("$x6"), sym("cst"), 0],
                        sym("e2"),
                        vec![sym("$x6"), sym("cst"), 8],
                        sym("dbytes"),
                        vec![sym("shl"), sym("nf"), 3]
                    ],
                    vec![
                        sym("$x14"),
                        vec![sym("u>"), vec![sym("+"), sym("c2"), sym("dbytes")], sym("e2")],
                        vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("cst")],
                        0,
                        vec![sym("+"), sym("c2"), sym("dbytes")]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("totb"),
                            vec![sym("+"), 16, sym("dbytes")],
                            sym("p"),
                            vec![sym("call"), "rt_alloc", sym("totb")]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("p")],
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("sub")]
                        ],
                        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("p")], 8, sym("tval")],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("dbytes"), 0],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]],
                                vec![sym("i64->ptr"), sym("c2")],
                                sym("dbytes")
                            ]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.6).
// local
fn xa_air_rt_w2p_lock_g_14_s6() -> Val {
    vec![
        sym("$x11"),
        vec![sym("=="), sym("op"), 20],
        vec![
            sym("$x14"),
            vec![
                sym("or"),
                vec![sym("!="), sym("is_rem"), 0],
                vec![sym("u>"), vec![sym("+"), sym("cur"), 20], sym("end")]
            ],
            vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        vec![
            sym("$x9"),
            vec![
                sym("fn_p"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0],
                sym("ar"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8],
                sym("nenv"),
                vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 16],
                sym("p0"),
                vec![sym("+"), sym("cur"), 20]
            ],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("u>"), sym("nenv"), 65536],
                    vec![sym("u>"), sym("nenv"), vec![sym("-"), sym("end"), sym("p0")]]
                ],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![sym("store"), sym("i64"), sym("cp"), 0, sym("p0")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("sv"),
                        sym("val"),
                        vec![sym("call"), "rt_w2p_dec_val", sym("cst"), vec![sym("+"), sym("depth"), 1]]
                    ]
                ],
                vec![sym("$x13"), vec![sym("$x6"), sym("cst"), 16], vec![sym("ret"), vec![None]]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("clo"),
                            sym("val"),
                            vec![sym("call"), "rt_alloc_clo", sym("fn_p"), sym("ar"), sym("nenv"), sym("sv")]
                        ],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("nenv")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ev"),
                                    sym("val"),
                                    vec![sym("call"), "rt_w2p_dec_val", sym("cst"), vec![sym("+"), sym("depth"), 1]]
                                ]
                            ],
                            vec![sym("$x13"), vec![sym("$x6"), sym("cst"), 16], vec![sym("ret"), vec![None]]],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("cobj"),
                                    vec![sym("-"), vec![sym("val->i64"), sym("clo")], 4],
                                    sym("ns"),
                                    vec![sym("tc-load"), sym("nursery-start")],
                                    sym("ne"),
                                    vec![sym("tc-load"), sym("nursery-end")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("u>="), sym("cobj"), sym("ns")], vec![sym("u<"), sym("cobj"), sym("ne")]],
                                    vec![sym("storex"), sym("val"), vec![sym("i64->ptr"), sym("cobj")], sym("i"), 8, 40, sym("ev")],
                                    vec![
                                        sym("call-void"),
                                        "rt_rem_slot",
                                        vec![sym("+"), sym("cobj"), vec![sym("+"), 40, vec![sym("shl"), sym("i"), 3]]],
                                        vec![sym("val->i64"), sym("ev")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("ret"), sym("clo")]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 14).
// local
fn xa_air_rt_w2p_lock_g_14() -> Val {
    vec![append(vec![
        sym("routine"),
        "rt_w2p_dec_val",
        vec![vec![sym("$x7"), sym("cst"), sym("depth")]],
        sym("->"),
        vec![sym("val")]
    ], vec![vec![
        sym("$x14"),
        vec![sym(">"), sym("depth"), 256],
        vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ], vec![
        sym("if"),
        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
        vec![sym("call-void"), "rt_w1s_sb_tick"]
    ], vec![sym("let*"), vec![
        vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("cst")]],
        vec![
            sym("$x2"),
            sym("cur"),
            vec![sym("load"), sym("i64"), sym("cp"), 0],
            sym("end"),
            vec![sym("load"), sym("i64"), sym("cp"), 8],
            sym("is_rem"),
            vec![sym("load"), sym("i64"), sym("cp"), 24]
        ]
    ], vec![
        sym("$x14"),
        vec![sym("u>="), sym("cur"), sym("end")],
        vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ], vec![
        sym("$x9"),
        vec![sym("op"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("cur")], 0]],
        vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 1]],
        vec![sym("store"), sym("i64"), sym("cp"), 0, sym("cur")],
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 1],
            vec![
                sym("$x14"),
                vec![sym("u>"), vec![sym("+"), sym("cur"), 8], sym("end")],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![
                sym("$x9"),
                vec![sym("xv"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("+"), sym("cur"), 8]],
                vec![
                    sym("$x14"),
                    vec![sym("!="), vec![sym("sar"), vec![sym("shl"), sym("xv"), 3], 3], sym("xv")],
                    vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("xv"), 3]]]
            ]
        ],
        vec![sym("if"), vec![sym("=="), sym("op"), 0], vec![sym("ret"), vec![None]]],
        xa_air_rt_w2p_lock_g_14_s1(),
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 3],
            vec![
                sym("$x14"),
                vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("slen"),
                    vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("p0"),
                    vec![sym("+"), sym("cur"), 4]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("or"),
                        vec![sym("u>"), sym("slen"), 67108864],
                        vec![sym("u>"), vec![sym("+"), sym("p0"), sym("slen")], sym("end")]
                    ],
                    vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("+"), sym("p0"), sym("slen")]],
                vec![sym("ret"), vec![sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 4],
            vec![
                sym("$x14"),
                vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("slen"),
                    vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("p0"),
                    vec![sym("+"), sym("cur"), 4]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("or"),
                        vec![sym("u>"), sym("slen"), 4096],
                        vec![sym("u>"), vec![sym("+"), sym("p0"), sym("slen")], sym("end")]
                    ],
                    vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("+"), sym("p0"), sym("slen")]],
                vec![sym("ret"), vec![sym("call"), "rt_intern_buf_ptr", sym("p0"), sym("slen")]]
            ]
        ],
        xa_air_rt_w2p_lock_g_14_s3(),
        xa_air_rt_w2p_lock_g_14_s2(),
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 10],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("!="), sym("is_rem"), 0],
                    vec![sym("u>"), vec![sym("+"), sym("cur"), 8], sym("end")]
                ],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("sv"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("m"),
                    vec![sym("-"), vec![sym("-"), sym("sv"), 2], 16],
                    sym("sb"),
                    vec![sym("tc-load"), sym("sandbox")]
                ],
                vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("+"), sym("cur"), 8]],
                vec![
                    sym("$x14"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("sb"), 1],
                        vec![sym("=="), sym("sb"), 2],
                        vec![sym(">"), vec![sym("call"), "rt_w1s_max_heap_cap"], 0]
                    ],
                    vec![
                        sym("call"),
                        "rt_w1s_str_from_buf",
                        vec![sym("+"), sym("m"), 32],
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 24]
                    ]
                ],
                vec![
                    sym("$x13"),
                    vec![sym("call"), "rt_w2p_sbin_register", sym("m")],
                    vec![sym("ret"), vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), vec![sym("+"), sym("m"), 16], 2]]]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("or"), vec![sym("=="), sym("op"), 8], vec![sym("=="), sym("op"), 11]],
            vec![
                sym("$x14"),
                vec![sym("u>"), vec![sym("+"), sym("cur"), 8], sym("end")],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("raw0"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("hdr"),
                    vec![sym("if"), vec![sym("=="), sym("op"), 8], 4168, 4312],
                    sym("raw_v"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("op"), 8],
                            vec![sym("!="), sym("is_rem"), 0],
                            vec![sym("=="), vec![sym("shr"), sym("raw0"), 32], 0]
                        ],
                        vec![sym("or"), sym("raw0"), -4294967296],
                        sym("raw0")
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("+"), sym("cur"), 8]],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 16]]],
                    vec![sym("$x3"), vec![sym("i64->ptr"), sym("p")], 0, sym("hdr"), 8, sym("raw_v")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 2],
            vec![
                sym("$x14"),
                vec![sym("u>"), vec![sym("+"), sym("cur"), 12], sym("end")],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("sign"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("nl"),
                    vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 8],
                    sym("p0"),
                    vec![sym("+"), sym("cur"), 12],
                    sym("lbytes"),
                    vec![sym("shl"), sym("nl"), 2]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("or"),
                        vec![sym("and"), vec![sym("!="), sym("sign"), 1], vec![sym("!="), sym("sign"), -1]],
                        vec![sym("=="), sym("nl"), 0],
                        vec![sym("u>"), sym("nl"), 65536],
                        vec![sym("u>"), vec![sym("+"), sym("p0"), sym("lbytes")], sym("end")]
                    ],
                    vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                vec![
                    sym("$x13"),
                    vec![sym("loadx"), sym("i32"), vec![sym("i64->ptr"), sym("p0")], vec![sym("-"), sym("nl"), 1], 4, 0],
                    vec![sym("ret"), vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("+"), sym("p0"), sym("lbytes")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("totb"),
                            vec![sym("and"), vec![sym("$x40"), 24, sym("lbytes"), 7], -8],
                            sym("p"),
                            vec![sym("call"), "rt_alloc", sym("totb")]
                        ],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                    ],
                    vec![
                        sym("$x3"),
                        sym("pp"),
                        0,
                        vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 48],
                        8,
                        sym("sign"),
                        16,
                        sym("nl")
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("totb"), 24],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("totb")]], -8, 0]
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 24]],
                        vec![sym("i64->ptr"), sym("p0")],
                        sym("lbytes")
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("call"), "rt_big_norm", vec![sym("i64->val"), vec![sym("or"), sym("p"), 6]]]
                    ]
                ]
            ]
        ],
        xa_air_rt_w2p_lock_g_14_s4(),
        xa_air_rt_w2p_lock_g_14_s5(),
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 15],
            vec![
                sym("$x14"),
                vec![sym("u>"), vec![sym("+"), sym("cur"), 4], sym("end")],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("slen"),
                    vec![sym("$x29"), vec![sym("i64->ptr"), sym("cur")], 0],
                    sym("p0"),
                    vec![sym("+"), sym("cur"), 4]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("or"),
                        vec![sym("u>"), sym("slen"), 67108864],
                        vec![sym("u>"), vec![sym("+"), sym("p0"), sym("slen")], sym("end")]
                    ],
                    vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
                ],
                vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("+"), sym("p0"), sym("slen")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("bstr"), sym("val"), vec![sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]],
                        vec![sym("sp"), sym("i64"), vec![sym("call"), "rt_alloc", 32]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0, 8392],
                    vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("sp")], 8, sym("bstr")],
                    vec![sym("$x3"), vec![sym("i64->ptr"), sym("sp")], 16, 0, 24, sym("slen")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("sp"), 5]]]
                ]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("=="), sym("op"), 19],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("!="), sym("is_rem"), 0],
                    vec![sym("u>"), vec![sym("+"), sym("cur"), 8], sym("end")]
                ],
                vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]
            ],
            vec![
                sym("$x9"),
                vec![sym("pend"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("+"), sym("cur"), 8]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("fslot"),
                            sym("val"),
                            vec![sym("call"), "rt_w2p_dec_val", sym("cst"), vec![sym("+"), sym("depth"), 1]]
                        ]
                    ],
                    vec![sym("$x13"), vec![sym("$x6"), sym("cst"), 16], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![vec![sym("fp"), sym("i64"), vec![sym("call"), "rt_alloc", 24]]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0, 6320],
                        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("fp")], 8, sym("fslot")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 16, sym("pend")],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("pend"), 0],
                                vec![sym("!="), sym("pend"), 1],
                                vec![sym("!="), sym("pend"), 2]
                            ],
                            vec![
                                sym("$x13"),
                                vec![sym("call"), "rt_w1s_fut_weak_reg", sym("fp"), sym("pend"), 0],
                                vec![sym("ret"), vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]],
                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("pend"), 56]], 0, 1]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("fp"), 5]]]
                    ]
                ]
            ]
        ],
        xa_air_rt_w2p_lock_g_14_s6(),
        vec![sym("ret"), vec![sym("call"), "rt_w2p_dec_fail", sym("cst")]]
    ]]])]
}

/// Compact Wave 2 parallel lock, channel, and codec routines (part 15).
// local
fn xa_air_rt_w2p_lock_g_15() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_wire_decode",
            vec![vec![sym("msg"), sym("i64")]],
            sym("->"),
            vec![sym("val"), sym("i64")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("mp"), sym("ptr"), vec![sym("i64->ptr"), sym("msg")]],
                    vec![
                        sym("$x2"),
                        sym("fl"),
                        vec![sym("load"), sym("i64"), sym("mp"), 16],
                        sym("is_rem"),
                        vec![sym("and"), vec![sym("shr"), sym("fl"), 62], 1],
                        sym("plen"),
                        vec![sym("and"), sym("fl"), 4294967295],
                        sym("beg"),
                        vec![sym("+"), sym("msg"), 24],
                        sym("end"),
                        vec![sym("+"), sym("beg"), sym("plen")],
                        sym("cst"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 32]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("is_rem"), 0],
                        vec![sym("!="), vec![sym("and"), sym("fl"), vec![sym("shl"), 1, 60]], 0]
                    ],
                    vec![sym("call-void"), "rt_w2p_hold_gc_pressure"]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("cst")]]],
                    vec![sym("$x3"), sym("cp"), 0, sym("beg"), 8, sym("end"), 16, 1, 24, sym("is_rem")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("v"), sym("val"), vec![sym("call"), "rt_w2p_dec_val", sym("cst"), 0]],
                        vec![sym("cp2"), sym("ptr"), vec![sym("i64->ptr"), sym("cst")]],
                        vec![sym("ok"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp2"), 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("ok"), 0],
                            vec![sym("!="), sym("is_rem"), 0],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), sym("cp2"), 0],
                                vec![sym("load"), sym("i64"), sym("cp2"), 8]
                            ]
                        ],
                        vec![sym("set!"), sym("ok"), 0]
                    ],
                    vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("ok"), 0], sym("v"), vec![None]], sym("ok")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_xheap_copy",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x9"),
                vec![
                    sym("msg"),
                    vec![sym("call"), "rt_wire_encode", sym("v"), 0],
                    sym("one"),
                    vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
                    sym("tcr"),
                    vec![sym("tc-load"), sym("base")]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("one")], 0, vec![sym("or"), sym("msg"), 1]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69656]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69664]], 0, 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69672]],
                    0,
                    sym("one")
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69680]], 0, 1],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69688]], 0, 0],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("out"), sym("val")], vec![sym("ok"), sym("i64")]],
                    vec![sym("call"), "rt_wire_decode", sym("msg")],
                    vec![sym("call"), "rt_w2p_pool_rec_clear"],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("msg")],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("ok"), 0],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_msg_err"]]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ]
    ]
}

/// Raw compact lock, channel, and codec routine group for w2_par_lock.
// local
fn xa_air_rt_w2p_lock_raw() -> Val {
    append(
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
}

/// Public export returning Wave 2 parallel lock, channel, and codec Alien-S v2 routines (eagerly expanded).
pub fn xa_air_rt_w2p_lock_codec_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_lock_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Lazy lock, channel, and codec routines expanded on demand only when reachable.
pub fn xa_air_rt_w2p_lock_codec_routines_lazy() -> Val {
    xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_lock_raw(), sym("w2p"), None, None)
}

