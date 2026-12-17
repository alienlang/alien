// [Alien pure view (rust) | 31 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default

/// Typed Alien-S raw byte-scan leaf (`rt_w1d_find_byte_raw`, flattened slice + start + target -> i64, noguard).
/// Scans from `max(0, start)` 8 bytes at a time (SWAR zero-byte test of `word xor target*0x01..01`: borrows
/// only mark lanes above a match, so the lowest marked lane is the first match), then byte by byte; a target
/// outside 0..255 can never match a byte, so it returns -1 at once. All reads are checked and proven in bounds.
pub fn xa_air_rt_w1d_find_byte_raw_routine() -> Val {
    xa_air_rt_s_expand(
        vec![
            sym("def"),
            sym("rt_w1d_find_byte_raw"),
            vec![
                vec![sym("bytes"), vec![sym("slice"), sym("u8")]],
                vec![sym("start"), sym("i64")],
                vec![sym("target"), sym("i64")]
            ],
            sym("->"),
            sym("i64"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("n"), sym("i64"), vec![sym("len"), sym("bytes")]],
                    vec![sym("i"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("start"), 0], 0, sym("start")]]
                ],
                vec![sym("if"), vec![sym("u>"), sym("target"), 255], vec![sym("return"), -1]],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("n"), 8],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("last"), sym("i64"), vec![sym("-"), sym("n"), 8]],
                            vec![sym("ones"), sym("i64"), 72340172838076673],
                            vec![sym("highs"), sym("i64"), -9187201950435737472],
                            vec![sym("pat"), sym("i64"), vec![sym("*"), sym("target"), sym("ones")]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), sym("i"), sym("last")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("x"),
                                        sym("i64"),
                                        vec![sym("bit-xor"), vec![sym("load-u64"), sym("bytes"), sym("i")], sym("pat")]
                                    ],
                                    vec![
                                        sym("hit"),
                                        sym("i64"),
                                        vec![
                                            sym("bit-and"),
                                            vec![sym("bit-and"), vec![sym("-"), sym("x"), sym("ones")], vec![sym("bit-xor"), sym("x"), -1]],
                                            sym("highs")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("hit"), 0],
                                    vec![sym("return"), vec![sym("+"), sym("i"), vec![sym("shr"), vec![sym("ctz"), sym("hit")], 3]]]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("if"),
                        vec![sym("="), vec![sym("at"), sym("bytes"), sym("i")], sym("target")],
                        vec![sym("return"), sym("i")]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("return"), -1]
            ]
        ]
    )
}

/// Static quoted AIR routine template tables (Part A and Part B) expanded by xa-air-rt-w1d-pvec-expand.
// local
fn xa_air_rt_w1d_pvec_tmpls_a() -> Val {
    vec![
        vec![
            sym("vecp"),
            vec![sym("__name__"), sym("__sub__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                    vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 5], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("ret"),
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                    248
                                ],
                                sym("__sub__")
                            ],
                            vec![sym("true")],
                            vec![None]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("len"),
            vec![sym("__name__"), sym("__sub__"), sym("__err__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![sym("tailcall"), sym("__err__"), sym("w")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("vp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("vp"), 0], 248], sym("__sub__")],
                            vec![sym("tailcall"), sym("__err__"), sym("w")]
                        ],
                        vec![
                            sym("ret"),
                            vec![sym("fix-word"), vec![sym("shl"), vec![sym("load"), sym("i64"), sym("vp"), 8], 3]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("from-list"),
            vec![
                sym("__name__"),
                sym("__max__"),
                sym("__totb__"),
                sym("__sub__"),
                sym("__ev__"),
                sym("__et__"),
                sym("__ee__"),
                sym("__sc__")
            ],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("lst"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("let"),
                    vec![vec![sym("cur"), sym("val"), sym("lst")], vec![sym("n"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("call-void"), "rt_w1d_sb_charge", 1]
                        ],
                        vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("n"), sym("__max__")],
                            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                16
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("totb"), sym("i64"), sym("__totb__")],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                            vec![sym("c2"), sym("val"), sym("lst")],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("pp"),
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("__sub__")]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("cp"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]]
                                    ],
                                    vec![sym("el"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 8]],
                                    vec![sym("tl"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 16]],
                                    vec![sym("__ev__"), sym("__et__"), sym("__ee__")]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("__et__"),
                                    vec![sym("i64->ptr"), sym("p")],
                                    sym("i"),
                                    sym("__sc__"),
                                    16,
                                    sym("__ev__")
                                ],
                                vec![sym("set!"), sym("c2"), sym("tl")],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("from-list-z"),
            vec![
                sym("__name__"),
                sym("__max__"),
                sym("__totb__"),
                sym("__sub__"),
                sym("__ev__"),
                sym("__et__"),
                sym("__ee__"),
                sym("__sc__")
            ],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("lst"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("let"),
                    vec![vec![sym("cur"), sym("val"), sym("lst")], vec![sym("n"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("call-void"), "rt_w1d_sb_charge", 1]
                        ],
                        vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("n"), sym("__max__")],
                            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                16
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("totb"), sym("i64"), sym("__totb__")],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                            vec![sym("c2"), sym("val"), sym("lst")],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("pp"),
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("__sub__")]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("n"), 0],
                            vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("cp"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]]
                                    ],
                                    vec![sym("el"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 8]],
                                    vec![sym("tl"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 16]],
                                    vec![sym("__ev__"), sym("__et__"), sym("__ee__")]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("__et__"),
                                    vec![sym("i64->ptr"), sym("p")],
                                    sym("i"),
                                    sym("__sc__"),
                                    16,
                                    sym("__ev__")
                                ],
                                vec![sym("set!"), sym("c2"), sym("tl")],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("ref"),
            vec![sym("__name__"), sym("__err__"), sym("__sub__"), sym("__tail__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![sym("tailcall"), sym("__err__"), sym("w")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ov"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("ov"), -5], 248], sym("__sub__")],
                            vec![sym("tailcall"), sym("__err__"), sym("w")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                                vec![sym("tailcall"), "rt_prim_oob_val"]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("ov"), 3]],
                                    vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u>="), sym("i"), sym("n")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("i"), 0],
                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                        ],
                                        vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]]
                                    ]
                                ],
                                sym("__tail__")
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("set-slow"),
            vec![
                sym("__name__"),
                sym("__p3__"),
                sym("__let__"),
                sym("__binds__"),
                sym("__totb__"),
                sym("__sub__"),
                sym("__st__"),
                sym("__sc__"),
                sym("__sv__")
            ],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], sym("__p3__")],
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("__let__"),
                    sym("__binds__"),
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 6], 1]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("totb"), sym("i64"), sym("__totb__")],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("ov"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 8]],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 8]],
                            vec![sym("-"), sym("totb"), 8]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("p")],
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("__sub__")]
                        ],
                        vec![
                            sym("storex"),
                            sym("__st__"),
                            vec![sym("i64->ptr"), sym("p")],
                            sym("i"),
                            sym("__sc__"),
                            16,
                            sym("__sv__")
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("set"),
            vec![sym("__name__"), sym("__err__"), sym("__sub__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![sym("tailcall"), sym("__err__"), sym("w")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                                sym("__sub__")
                            ],
                            vec![sym("tailcall"), sym("__err__"), sym("w")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                                vec![sym("tailcall"), "rt_prim_oob_val"]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]],
                                    vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u>="), sym("i"), sym("n")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("i"), 0],
                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                        ],
                                        vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]]
                                    ]
                                ],
                                sym("__body__")
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("set-int"),
            vec![
                sym("__name__"),
                sym("__err__"),
                sym("__sub__"),
                sym("__rng__"),
                sym("__v__"),
                sym("__chk__"),
                sym("__totb__"),
                sym("__st__"),
                sym("__sc__"),
                sym("__slow__")
            ],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![sym("tailcall"), sym("__err__"), sym("w")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                                sym("__sub__")
                            ],
                            vec![sym("tailcall"), sym("__err__"), sym("w")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                                vec![sym("tailcall"), "rt_prim_oob_val"]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]],
                                    vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u>="), sym("i"), sym("n")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("i"), 0],
                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                        ],
                                        vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("wv"), 7], 0],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("wv"), 7], 6],
                                            vec![sym("tailcall"), sym("__rng__")],
                                            vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("__v__"), sym("i64"), vec![sym("sar"), sym("wv"), 3]]],
                                        vec![sym("if"), sym("__chk__"), vec![sym("tailcall"), sym("__rng__")]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("totb"), sym("i64"), sym("__totb__")],
                                                    vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                                                    vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                                                    vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym("u>="), sym("nxt"), sym("cur")], vec![sym("u<="), sym("nxt"), sym("lim")]],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("hp-set"), sym("nxt")],
                                                        vec![
                                                            sym("memcpy"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 8]],
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 8]],
                                                            vec![sym("-"), sym("totb"), 8]
                                                        ],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), sym("cur")],
                                                            0,
                                                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("__sub__")]
                                                        ],
                                                        vec![
                                                            sym("storex"),
                                                            sym("__st__"),
                                                            vec![sym("i64->ptr"), sym("cur")],
                                                            sym("i"),
                                                            sym("__sc__"),
                                                            16,
                                                            vec![sym("trunc"), sym("__st__"), sym("__v__")]
                                                        ],
                                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("tailcall"),
                                            sym("__slow__"),
                                            sym("v"),
                                            sym("i"),
                                            vec![sym("trunc"), sym("__st__"), sym("__v__")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

// local
fn xa_air_rt_w1d_pvec_tmpls_b() -> Val {
    vec![
        vec![
            sym("fbip-slow"),
            vec![sym("__name__"), sym("__v__"), sym("__t__"), sym("__fn__"), sym("__sc__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], vec![sym("val_v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("let"),
                    vec![vec![sym("__v__"), sym("__t__"), vec![sym("call"), sym("__fn__"), sym("val_v")]]],
                    vec![
                        sym("storex"),
                        sym("__t__"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                        sym("i"),
                        sym("__sc__"),
                        16,
                        sym("__v__")
                    ],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            sym("fbip"),
            vec![sym("__name__"), sym("__bset__"), sym("__err__"), sym("__sub__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("tailcall"), sym("__bset__"), sym("v"), sym("idx"), sym("val_v")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![sym("tailcall"), sym("__err__"), sym("w")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                                sym("__sub__")
                            ],
                            vec![sym("tailcall"), sym("__err__"), sym("w")]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                                vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]],
                                vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                                vec![
                                    sym("lo"),
                                    sym("i64"),
                                    vec![sym("select"), vec![sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("or"), vec![sym("u<"), sym("ov"), sym("lo")], vec![sym("u>="), sym("ov"), sym("ne")]],
                                    vec![
                                        sym("or"),
                                        vec![sym("!="), sym("ab"), 0],
                                        vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 0],
                                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 3]
                                        ],
                                        vec![sym("u<"), sym("ov"), vec![sym("tc-load"), sym("old-start")]],
                                        vec![sym("u>="), sym("ov"), vec![sym("tc-load"), sym("old-bump")]]
                                    ]
                                ],
                                vec![sym("tailcall"), sym("__bset__"), sym("v"), sym("idx"), sym("val_v")]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                                    vec![sym("tailcall"), "rt_prim_oob_val"]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]],
                                        vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>="), sym("i"), sym("n")],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("<"), sym("i"), 0],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                            ],
                                            vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]]
                                        ]
                                    ],
                                    sym("__body__")
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("fbip-int"),
            vec![
                sym("__name__"),
                sym("__bset__"),
                sym("__err__"),
                sym("__sub__"),
                sym("__rng__"),
                sym("__v__"),
                sym("__chk__"),
                sym("__st__"),
                sym("__sc__")
            ],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("tailcall"), sym("__bset__"), sym("v"), sym("idx"), sym("val_v")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![sym("tailcall"), sym("__err__"), sym("w")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                                sym("__sub__")
                            ],
                            vec![sym("tailcall"), sym("__err__"), sym("w")]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                                vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]],
                                vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                                vec![
                                    sym("lo"),
                                    sym("i64"),
                                    vec![sym("select"), vec![sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("or"), vec![sym("u<"), sym("ov"), sym("lo")], vec![sym("u>="), sym("ov"), sym("ne")]],
                                    vec![
                                        sym("or"),
                                        vec![sym("!="), sym("ab"), 0],
                                        vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 0],
                                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 3]
                                        ],
                                        vec![sym("u<"), sym("ov"), vec![sym("tc-load"), sym("old-start")]],
                                        vec![sym("u>="), sym("ov"), vec![sym("tc-load"), sym("old-bump")]]
                                    ]
                                ],
                                vec![sym("tailcall"), sym("__bset__"), sym("v"), sym("idx"), sym("val_v")]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                                    vec![sym("tailcall"), "rt_prim_oob_val"]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]],
                                        vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>="), sym("i"), sym("n")],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("<"), sym("i"), 0],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                            ],
                                            vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("wv"), 7], 0],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("and"), sym("wv"), 7], 6],
                                                vec![sym("tailcall"), sym("__rng__")],
                                                vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("__v__"), sym("i64"), vec![sym("sar"), sym("wv"), 3]]],
                                            vec![sym("if"), sym("__chk__"), vec![sym("tailcall"), sym("__rng__")]],
                                            vec![
                                                sym("storex"),
                                                sym("__st__"),
                                                vec![sym("i64->ptr"), sym("ov")],
                                                sym("i"),
                                                sym("__sc__"),
                                                16,
                                                vec![sym("trunc"), sym("__st__"), sym("__v__")]
                                            ],
                                            vec![sym("ret"), sym("v")]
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
            sym("ew-lanes"),
            vec![
                sym("__name__"),
                sym("__sse__"),
                sym("__avx__"),
                sym("__ty__"),
                sym("__op__"),
                sym("__s1__"),
                sym("__s2__"),
                sym("__s3__"),
                sym("__s4__")
            ],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![
                    vec![sym("dp"), sym("i64")],
                    vec![sym("pa"), sym("i64")],
                    vec![sym("pb"), sym("i64")],
                    vec![sym("n"), sym("i64")],
                    vec![sym("res"), sym("val")]
                ],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("impl"),
                    vec![
                        sym("x86-64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ],
                            vec![sym("tailcall"), sym("__sse__"), sym("dp"), sym("pa"), sym("pb"), sym("n"), sym("res")]
                        ],
                        vec![sym("tailcall"), sym("__avx__"), sym("dp"), sym("pa"), sym("pb"), sym("n"), sym("res")]
                    ],
                    vec![
                        sym("aarch64"),
                        vec![sym("tailcall"), sym("__sse__"), sym("dp"), sym("pa"), sym("pb"), sym("n"), sym("res")]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                                vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("pa")]],
                                vec![sym("y"), sym("ptr"), vec![sym("i64->ptr"), sym("pb")]],
                                vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 2]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym(">"), sym("k"), 0],
                                vec![
                                    sym("store"),
                                    sym("__ty__"),
                                    sym("d"),
                                    0,
                                    vec![
                                        sym("__op__"),
                                        vec![sym("load"), sym("__ty__"), sym("x"), 0],
                                        vec![sym("load"), sym("__ty__"), sym("y"), 0]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("__ty__"),
                                    sym("d"),
                                    sym("__s1__"),
                                    vec![
                                        sym("__op__"),
                                        vec![sym("load"), sym("__ty__"), sym("x"), sym("__s1__")],
                                        vec![sym("load"), sym("__ty__"), sym("y"), sym("__s1__")]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("__ty__"),
                                    sym("d"),
                                    sym("__s2__"),
                                    vec![
                                        sym("__op__"),
                                        vec![sym("load"), sym("__ty__"), sym("x"), sym("__s2__")],
                                        vec![sym("load"), sym("__ty__"), sym("y"), sym("__s2__")]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("__ty__"),
                                    sym("d"),
                                    sym("__s3__"),
                                    vec![
                                        sym("__op__"),
                                        vec![sym("load"), sym("__ty__"), sym("x"), sym("__s3__")],
                                        vec![sym("load"), sym("__ty__"), sym("y"), sym("__s3__")]
                                    ]
                                ],
                                vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), sym("__s4__")]],
                                vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), sym("__s4__")]],
                                vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), sym("__s4__")]],
                                vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("and"), sym("n"), 3]],
                            vec![
                                sym("while"),
                                vec![sym(">"), sym("k"), 0],
                                vec![
                                    sym("store"),
                                    sym("__ty__"),
                                    sym("d"),
                                    0,
                                    vec![
                                        sym("__op__"),
                                        vec![sym("load"), sym("__ty__"), sym("x"), 0],
                                        vec![sym("load"), sym("__ty__"), sym("y"), 0]
                                    ]
                                ],
                                vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), sym("__s1__")]],
                                vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), sym("__s1__")]],
                                vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), sym("__s1__")]],
                                vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                            ],
                            vec![sym("ret"), sym("res")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("add32-slow"),
            vec![sym("__name__"), sym("__lerr__"), sym("__sub__"), sym("__lanes__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("na"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("a")]], 3]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            sym("na"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("b")]], 3]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), sym("__lerr__")], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("na"), 1]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("totb"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("na"), 2]], 7], -8]
                            ],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("pp"),
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("__sub__")]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("na")],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("na"), 0],
                            vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0]
                        ],
                        vec![
                            sym("tailcall"),
                            sym("__lanes__"),
                            vec![sym("+"), sym("p"), 16],
                            vec![sym("+"), vec![sym("val->i64"), sym("a")], 11],
                            vec![sym("+"), vec![sym("val->i64"), sym("b")], 11],
                            sym("na"),
                            vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("ew-fast-32"),
            vec![sym("__name__"), sym("__sub__"), sym("__err__"), sym("__slow__"), sym("__lanes__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                        vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], -5], 248],
                                sym("__sub__")
                            ]
                        ],
                        vec![sym("tailcall"), sym("__err__"), sym("wa")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], -5], 248],
                                sym("__sub__")
                            ]
                        ],
                        vec![sym("tailcall"), sym("__err__"), sym("wb")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("na"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 3]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("!="), sym("na"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 3]],
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                            ],
                            vec![sym("tailcall"), sym("__slow__"), sym("a"), sym("b")]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("totb"),
                                    sym("i64"),
                                    vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("na"), 2]], 7], -8]
                                ],
                                vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                                vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("u<"), sym("nxt"), sym("cur")],
                                    vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                                ],
                                vec![sym("tailcall"), sym("__slow__"), sym("a"), sym("b")]
                            ],
                            vec![sym("hp-set"), sym("nxt")],
                            vec![
                                sym("let"),
                                vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("pp"),
                                    0,
                                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("__sub__")]
                                ],
                                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("na")],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("na"), 0],
                                    vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0]
                                ]
                            ],
                            vec![
                                sym("tailcall"),
                                sym("__lanes__"),
                                vec![sym("+"), sym("cur"), 16],
                                vec![sym("+"), sym("wa"), 11],
                                vec![sym("+"), sym("wb"), 11],
                                sym("na"),
                                vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("ew-fast-64"),
            vec![sym("__name__"), sym("__sub__"), sym("__err__"), sym("__slow__"), sym("__lanes__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                        vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], -5], 248],
                                sym("__sub__")
                            ]
                        ],
                        vec![sym("tailcall"), sym("__err__"), sym("wa")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], -5], 248],
                                sym("__sub__")
                            ]
                        ],
                        vec![sym("tailcall"), sym("__err__"), sym("wb")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("na"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 3]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("na"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 3]],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("tailcall"), "rt_w1d_f64_ew_slow", sym("a"), sym("b"), sym("na"), sym("__slow__")]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("na"), 3]]],
                                vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                                vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("u<"), sym("nxt"), sym("cur")],
                                    vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                                ],
                                vec![sym("tailcall"), "rt_w1d_f64_ew_slow", sym("a"), sym("b"), sym("na"), sym("__slow__")]
                            ],
                            vec![sym("hp-set"), sym("nxt")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("cur")],
                                0,
                                vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8, sym("na")],
                            vec![
                                sym("tailcall"),
                                sym("__lanes__"),
                                vec![sym("+"), sym("cur"), 16],
                                vec![sym("+"), sym("wa"), 11],
                                vec![sym("+"), sym("wb"), 11],
                                sym("na"),
                                vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("make32-slow"),
            vec![sym("__name__"), sym("__u32__"), sym("__sub__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("n"), sym("i64")], vec![sym("init"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("n"), 1]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("u32"), sym("i64"), sym("__u32__")],
                        vec![
                            sym("totb"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8]
                        ],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                        vec![sym("nw"), sym("i64"), vec![sym("shr"), sym("n"), 1]]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        sym("pp"),
                        0,
                        vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("__sub__")]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("n"), 1], 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("pp"),
                            vec![sym("+"), 16, vec![sym("shl"), sym("nw"), 3]],
                            sym("u32")
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1x_fill64",
                        vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]],
                        sym("nw"),
                        vec![sym("or"), sym("u32"), vec![sym("shl"), sym("u32"), 32]],
                        vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]
                    ]
                ]
            ]
        ],
        vec![
            sym("sum-sb"),
            vec![sym("__name__"), sym("__chg__"), sym("__lanes__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("n"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("v")]], 3]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w1d_sb_charge", sym("__chg__")],
                    vec![
                        sym("tailcall"),
                        sym("__lanes__"),
                        vec![sym("+"), vec![sym("val->i64"), sym("v")], 11],
                        sym("n")
                    ]
                ]
            ]
        ],
        vec![
            sym("vec-sum-fast"),
            vec![sym("__name__"), sym("__sub__"), sym("__err__"), sym("__sb__"), sym("__lanes__")],
            vec![
                sym("routine"),
                sym("__name__"),
                vec![vec![sym("v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                                sym("__sub__")
                            ]
                        ],
                        vec![sym("tailcall"), sym("__err__"), sym("w")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("tailcall"), sym("__sb__"), sym("v")]
                    ],
                    vec![
                        sym("tailcall"),
                        sym("__lanes__"),
                        vec![sym("+"), sym("w"), 11],
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 3]
                    ]
                ]
            ]
        ]
    ]
}

/// Linear symbol-key lookup in the static quoted pvec template table.
// local
fn xa_air_rt_w1d_pvec_find(k: Val, ts: Val) -> Val {
    if ts.is_none() {
        panic!("{}", "xa-air-rt-w1d-pvec-find: unknown template");
    } else if al_eq(head(head(ts)), k) {
        head(ts)
    } else {
        xa_air_rt_w1d_pvec_find(k, tail(ts))
    }
}

/// Expand a list of static quoted pvec part lists into verbatim AIR routines in a single pass.
/// Items with `->` at index 3 are verbatim `(routine ...)` forms; other items are `(routine name kind args...)`.
// local
fn xa_air_rt_w1d_pvec_expand(parts: Val, items: Val, tmpls: Val, acc: Val) -> Val {
    if (!items.is_none()) {
        let it = head(items);
        let r = if al_eq(nth(3, it), sym("->")) {
            it
        } else {
            {
                let e = xa_air_rt_w1d_pvec_find(nth(2, it), tmpls);
                head(xa_air_rt_sub_rows(nth(2, e), nth(1, e), vec![cons(nth(1, it), tail(tail(tail(it))))], None))
            }
        };
        xa_air_rt_w1d_pvec_expand(parts, tail(items), tmpls, cons(r, acc))
    } else if parts.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_w1d_pvec_expand(tail(parts), head(parts), tmpls, acc)
    }
}

/// Part 1 of Group D packed vector routines: `rt_b_i64_vecp` .. `rt_w1d_f64_vec_set_slow` (18 routines).
// local
fn xa_air_rt_w1d_pvec_p01() -> Val {
    vec![
        vec![sym("routine"), "rt_b_i64_vecp", sym("vecp"), 136],
        vec![sym("routine"), "rt_b_i64_vec_len", sym("len"), 136, "rt_w1d_err_not_i64v_val"],
        vec![
            sym("routine"),
            "rt_w1d_i64_vec_make_slow",
            vec![vec![sym("n"), sym("i64")], vec![sym("init"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 6], 1]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("iv"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_i64", sym("init")]],
                    vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 136]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                vec![
                    sym("tailcall"),
                    "rt_w1x_fill64",
                    vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]],
                    sym("n"),
                    sym("iv"),
                    vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i64_vec_make",
            vec![vec![sym("n_v"), sym("val")], vec![sym("init"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("n_v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wn"), 7], 0],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("n"), sym("i64"), vec![sym("sar"), sym("wn"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("n"), 33554432],
                        vec![sym("tailcall"), "rt_w1d_err_vsz_val", 33554432]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("init")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                            ],
                            vec![sym("tailcall"), "rt_w1d_i64_vec_make_slow", sym("n"), sym("init")]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                                vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                                vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                                vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("u<"), sym("nxt"), sym("cur")], vec![sym("u>"), sym("nxt"), sym("lim")]],
                                vec![sym("tailcall"), "rt_w1d_i64_vec_make_slow", sym("n"), sym("init")]
                            ],
                            vec![sym("hp-set"), sym("nxt")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                                    vec![sym("iv"), sym("i64"), vec![sym("sar"), sym("wi"), 3]],
                                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]]
                                ],
                                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 136]],
                                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("n"), 24],
                                    vec![
                                        sym("tailcall"),
                                        "rt_w1x_fill64",
                                        sym("dp"),
                                        sym("n"),
                                        sym("iv"),
                                        vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("k"), sym("i64"), sym("n")]],
                                    vec![
                                        sym("while"),
                                        vec![sym(">="), sym("k"), 8],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("iv")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 8, sym("iv")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 16, sym("iv")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 24, sym("iv")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 32, sym("iv")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 40, sym("iv")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 48, sym("iv")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 56, sym("iv")],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 64]],
                                        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 8]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("k"), 4],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), sym("dp"), 0, sym("iv")],
                                            vec![sym("store"), sym("i64"), sym("dp"), 8, sym("iv")],
                                            vec![sym("store"), sym("i64"), sym("dp"), 16, sym("iv")],
                                            vec![sym("store"), sym("i64"), sym("dp"), 24, sym("iv")],
                                            vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 4]]
                                        ]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym(">"), sym("k"), 0],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("iv")],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 8]],
                                        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i64_vec_from_list",
            sym("from-list"),
            33554432,
            vec![sym("+"), 16, vec![sym("*"), sym("n"), 8]],
            136,
            sym("ev"),
            sym("i64"),
            vec![sym("call"), "rt_w1d_val_to_i64", sym("el")],
            8
        ],
        vec![
            sym("routine"),
            "rt_b_i64_vec_ref",
            sym("ref"),
            "rt_w1d_err_not_i64v_val",
            136,
            vec![
                sym("let*"),
                vec![
                    vec![sym("x"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("ov"), sym("i"), 8, 11]],
                    vec![sym("sx"), sym("i64"), vec![sym("shl"), sym("x"), 3]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("sar"), sym("sx"), 3], sym("x")],
                    vec![sym("ret"), vec![sym("fix-word"), sym("sx")]]
                ],
                vec![sym("tailcall"), "rt_w1d_i64_to_val", sym("x")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i64_vec_set_slow",
            sym("set-slow"),
            vec![sym("val_v"), sym("val")],
            sym("let*"),
            vec![
                vec![
                    sym("n"),
                    sym("i64"),
                    vec![
                        sym("load"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                        8
                    ]
                ],
                vec![sym("nv"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_i64", sym("val_v")]]
            ],
            vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]],
            136,
            sym("i64"),
            8,
            sym("nv")
        ],
        vec![
            sym("routine"),
            "rt_b_i64_vec_set",
            sym("set"),
            "rt_w1d_err_not_i64v_val",
            136,
            vec![
                sym("let"),
                vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), sym("wv"), 7], 0],
                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                            vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                            vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("u>="), sym("nxt"), sym("cur")],
                                vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("hp-set"), sym("nxt")],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 8]],
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 8]],
                                    vec![sym("-"), sym("totb"), 8]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("cur")],
                                    0,
                                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 136]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("cur")],
                                    sym("i"),
                                    8,
                                    16,
                                    vec![sym("sar"), sym("wv"), 3]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                            ]
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_w1d_i64_vec_set_slow", sym("v"), sym("i"), sym("val_v")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_fbip_i64_vec_set_slow",
            sym("fbip-slow"),
            sym("nv"),
            sym("i64"),
            "rt_w1d_val_to_i64",
            8
        ],
        vec![
            sym("routine"),
            "rt_fbip_i64_vec_set",
            sym("fbip"),
            "rt_b_i64_vec_set",
            "rt_w1d_err_not_i64v_val",
            136,
            vec![
                sym("let"),
                vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), sym("wv"), 7], 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("storex"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("ov")],
                            sym("i"),
                            8,
                            16,
                            vec![sym("sar"), sym("wv"), 3]
                        ],
                        vec![sym("ret"), sym("v")]
                    ]
                ],
                vec![sym("tailcall"), "rt_w1d_fbip_i64_vec_set_slow", sym("v"), sym("i"), sym("val_v")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i64_sum_lanes",
            vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">="), sym("n"), 8],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1x_i64_sum_avx", sym("p"), sym("n")]
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("n"), 8],
                        vec![sym("tailcall"), "rt_w1x_i64_sum_avx", sym("p"), sym("n")]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("c"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 2]],
                    vec![sym("sh"), sym("i64"), 0],
                    vec![sym("sl"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("set!"),
                        sym("sl"),
                        vec![
                            sym("+"),
                            sym("sl"),
                            vec![
                                sym("+"),
                                vec![
                                    sym("+"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 0]],
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 8]]
                                ],
                                vec![
                                    sym("+"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 16]],
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 24]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("sh"),
                        vec![
                            sym("+"),
                            sym("sh"),
                            vec![
                                sym("+"),
                                vec![
                                    sym("+"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 4]],
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 12]]
                                ],
                                vec![
                                    sym("+"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 20]],
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 28]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 32]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![sym("set!"), sym("k"), vec![sym("and"), sym("n"), 3]],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("set!"),
                        sym("sl"),
                        vec![sym("+"), sym("sl"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 0]]]
                    ],
                    vec![
                        sym("set!"),
                        sym("sh"),
                        vec![sym("+"), sym("sh"), vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 4]]]
                    ],
                    vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 8]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("l1"), sym("i64"), vec![sym("shl"), sym("sh"), 32]],
                        vec![sym("lo"), sym("i64"), vec![sym("+"), sym("l1"), sym("sl")]],
                        vec![
                            sym("hi"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![sym("sar"), sym("sh"), 32],
                                vec![sym("if"), vec![sym("u<"), sym("lo"), sym("l1")], 1, 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("hi"), vec![sym("sar"), sym("lo"), 63]],
                        vec![
                            sym("let"),
                            vec![vec![sym("sx"), sym("i64"), vec![sym("shl"), sym("lo"), 3]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("sar"), sym("sx"), 3], sym("lo")],
                                vec![sym("ret"), vec![sym("fix-word"), sym("sx")]]
                            ]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1d_i128_to_val", sym("lo"), sym("hi")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i64_vec_sum_sb",
            sym("sum-sb"),
            vec![sym("+"), sym("n"), 1],
            "rt_w1d_i64_sum_lanes"
        ],
        vec![
            sym("routine"),
            "rt_b_i64_vec_sum",
            sym("vec-sum-fast"),
            136,
            "rt_w1d_err_not_i64v_val",
            "rt_w1d_i64_vec_sum_sb",
            "rt_w1d_i64_sum_lanes"
        ],
        vec![sym("routine"), "rt_b_f64_vecp", sym("vecp"), 56],
        vec![sym("routine"), "rt_b_f64_vec_len", sym("len"), 56, "rt_w1d_err_not_f64v_val"],
        vec![
            sym("routine"),
            "rt_b_f64_vec_from_list",
            sym("from-list"),
            33554432,
            vec![sym("+"), 16, vec![sym("*"), sym("n"), 8]],
            56,
            sym("fv"),
            sym("f64"),
            vec![sym("call"), "rt_w1d_val_to_f64", sym("el")],
            8
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_ref",
            sym("ref"),
            "rt_w1d_err_not_f64v_val",
            56,
            vec![sym("tailcall"), "rt_f64_box", vec![sym("loadx"), sym("f64"), sym("ov"), sym("i"), 8, 11]]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64_vec_set_slow",
            sym("set-slow"),
            vec![sym("val_v"), sym("val")],
            sym("let*"),
            vec![
                vec![
                    sym("n"),
                    sym("i64"),
                    vec![
                        sym("load"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                        8
                    ]
                ],
                vec![sym("fv"), sym("f64"), vec![sym("call"), "rt_w1d_val_to_f64", sym("val_v")]]
            ],
            vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]],
            56,
            sym("f64"),
            8,
            sym("fv")
        ]
    ]
}

/// Part 2 of Group D packed vector routines: `rt_b_f64_vec_set` .. `rt_fbip_f64_vec_set` (3 routines).
// local
fn xa_air_rt_w1d_pvec_p02() -> Val {
    vec![vec![
        sym("routine"),
        "rt_b_f64_vec_set",
        vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                        56
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]],
                            vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("i"), sym("n")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("i"), 0],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                ],
                                vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]],
                                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("wv"), 7]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("tg"), 0],
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), sym("tg"), 5],
                                            vec![
                                                sym("=="),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 0],
                                                    248
                                                ],
                                                216
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("fv"),
                                                sym("f64"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("tg"), 0],
                                                    vec![sym("i64->f64"), vec![sym("sar"), sym("wv"), 3]],
                                                    vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 8]
                                                ]
                                            ],
                                            vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                                            vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                                            vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                                            vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("u>="), sym("nxt"), sym("cur")], vec![sym("u<="), sym("nxt"), sym("lim")]],
                                            vec![
                                                sym("progn"),
                                                vec![sym("hp-set"), sym("nxt")],
                                                vec![
                                                    sym("memcpy"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 8]],
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 8]],
                                                    vec![sym("-"), sym("totb"), 8]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("cur")],
                                                    0,
                                                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]
                                                ],
                                                vec![sym("storex"), sym("f64"), vec![sym("i64->ptr"), sym("cur")], sym("i"), 8, 16, sym("fv")],
                                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1d_f64_vec_set_slow", sym("v"), sym("i"), sym("val_v")]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_fbip_f64_vec_set_slow",
        sym("fbip-slow"),
        sym("fv"),
        sym("f64"),
        "rt_w1d_val_to_f64",
        8
    ], vec![
        sym("routine"),
        "rt_fbip_f64_vec_set",
        vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("tailcall"), "rt_b_f64_vec_set", sym("v"), sym("idx"), sym("val_v")]
        ],
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                        56
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("oh"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0]],
                        vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                        vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]],
                        vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                        vec![
                            sym("lo"),
                            sym("i64"),
                            vec![sym("select"), vec![sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("or"), vec![sym("u<"), sym("ov"), sym("lo")], vec![sym("u>="), sym("ov"), sym("ne")]],
                            vec![
                                sym("or"),
                                vec![sym("!="), sym("ab"), 0],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![
                                    sym("and"),
                                    vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 0],
                                    vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 3]
                                ],
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("or"),
                                        vec![sym("u<"), sym("ov"), vec![sym("tc-load"), sym("old-start")]],
                                        vec![sym("u>="), sym("ov"), vec![sym("tc-load"), sym("old-bump")]]
                                    ],
                                    vec![
                                        sym("not"),
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), vec![sym("and"), sym("ov"), 4095], 16],
                                            vec![sym("!="), vec![sym("and"), sym("oh"), 4], 0],
                                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], -8], 1],
                                            vec![
                                                sym("=="),
                                                vec![
                                                    sym("load"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), vec![sym("shr"), sym("oh"), 8]]],
                                                    0
                                                ],
                                                0
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_b_f64_vec_set", sym("v"), sym("idx"), sym("val_v")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]],
                                vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>="), sym("i"), sym("n")],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("i"), 0],
                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                    ],
                                    vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]]
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]],
                                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("wv"), 7]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), sym("tg"), 5],
                                        vec![
                                            sym("=="),
                                            vec![
                                                sym("and"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 0],
                                                248
                                            ],
                                            216
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("storex"),
                                            sym("f64"),
                                            vec![sym("i64->ptr"), sym("ov")],
                                            sym("i"),
                                            8,
                                            16,
                                            vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 8]
                                        ],
                                        vec![sym("ret"), sym("v")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("tg"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("storex"),
                                            sym("f64"),
                                            vec![sym("i64->ptr"), sym("ov")],
                                            sym("i"),
                                            8,
                                            16,
                                            vec![sym("i64->f64"), vec![sym("sar"), sym("wv"), 3]]
                                        ],
                                        vec![sym("ret"), sym("v")]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_w1d_fbip_f64_vec_set_slow", sym("v"), sym("i"), sym("val_v")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]]
}

/// Part 3 of Group D packed vector routines: `rt_w1d_f64_sum_chunk` .. `rt_w1d_f64_sum_chunk` (1 routines).
// local
fn xa_air_rt_w1d_pvec_p03() -> Val {
    vec![vec![sym("routine"), "rt_w1d_f64_sum_chunk", vec![
        vec![sym("v"), sym("val")],
        vec![sym("start"), sym("i64")],
        vec![sym("m"), sym("i64")],
        vec![sym("has_avx"), sym("i64")]
    ], sym("->"), vec![sym("f64")], vec![sym("attrs"), sym("noguard")], vec![sym("impl"), vec![
        sym("x86-64"),
        vec![
            sym("let"),
            vec![
                vec![
                    sym("cur"),
                    sym("ptr"),
                    vec![
                        sym("i64->ptr"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5], 16],
                            vec![sym("shl"), sym("start"), 3]
                        ]
                    ]
                ],
                vec![
                    sym("avx"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("!="), sym("avx"), 0], vec![sym(">="), sym("m"), 4]],
                vec![sym("tailcall"), "rt_w1x_f64_sum_avx", sym("cur"), sym("m")]
            ],
            vec![sym("tailcall"), "rt_w1x_f64_sum_sse", sym("cur"), sym("m")]
        ]
    ], vec![
        sym("aarch64"),
        vec![
            sym("let"),
            vec![
                vec![
                    sym("cur"),
                    sym("ptr"),
                    vec![
                        sym("i64->ptr"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5], 16],
                            vec![sym("shl"), sym("start"), 3]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("has_avx"), 0], vec![sym("<"), sym("m"), 4]],
                vec![sym("tailcall"), "rt_w1x_f64_sum_sse", sym("cur"), sym("m")]
            ],
            vec![sym("tailcall"), "rt_w1x_f64_sum_avx", sym("cur"), sym("m")]
        ]
    ], vec![sym("portable"), vec![sym("let"), vec![
        vec![
            sym("cur"),
            sym("ptr"),
            vec![
                sym("i64->ptr"),
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5], 16],
                    vec![sym("shl"), sym("start"), 3]
                ]
            ]
        ],
        vec![sym("k"), sym("i64"), 0],
        vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
    ], vec![
        sym("if"),
        vec![sym(">="), sym("m"), 4],
        vec![
            sym("let"),
            vec![
                vec![sym("y00"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y01"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y02"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y03"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y10"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y11"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y12"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y13"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y20"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y21"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y22"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y23"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y30"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y31"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y32"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("y33"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("lim16"), sym("i64"), vec![sym("and"), sym("m"), -16]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), sym("lim16")],
                vec![
                    sym("set!"),
                    sym("y00"),
                    vec![sym("fadd"), sym("y00"), vec![sym("load"), sym("f64"), sym("cur"), 0]]
                ],
                vec![
                    sym("set!"),
                    sym("y01"),
                    vec![sym("fadd"), sym("y01"), vec![sym("load"), sym("f64"), sym("cur"), 8]]
                ],
                vec![
                    sym("set!"),
                    sym("y02"),
                    vec![sym("fadd"), sym("y02"), vec![sym("load"), sym("f64"), sym("cur"), 16]]
                ],
                vec![
                    sym("set!"),
                    sym("y03"),
                    vec![sym("fadd"), sym("y03"), vec![sym("load"), sym("f64"), sym("cur"), 24]]
                ],
                vec![
                    sym("set!"),
                    sym("y10"),
                    vec![sym("fadd"), sym("y10"), vec![sym("load"), sym("f64"), sym("cur"), 32]]
                ],
                vec![
                    sym("set!"),
                    sym("y11"),
                    vec![sym("fadd"), sym("y11"), vec![sym("load"), sym("f64"), sym("cur"), 40]]
                ],
                vec![
                    sym("set!"),
                    sym("y12"),
                    vec![sym("fadd"), sym("y12"), vec![sym("load"), sym("f64"), sym("cur"), 48]]
                ],
                vec![
                    sym("set!"),
                    sym("y13"),
                    vec![sym("fadd"), sym("y13"), vec![sym("load"), sym("f64"), sym("cur"), 56]]
                ],
                vec![
                    sym("set!"),
                    sym("y20"),
                    vec![sym("fadd"), sym("y20"), vec![sym("load"), sym("f64"), sym("cur"), 64]]
                ],
                vec![
                    sym("set!"),
                    sym("y21"),
                    vec![sym("fadd"), sym("y21"), vec![sym("load"), sym("f64"), sym("cur"), 72]]
                ],
                vec![
                    sym("set!"),
                    sym("y22"),
                    vec![sym("fadd"), sym("y22"), vec![sym("load"), sym("f64"), sym("cur"), 80]]
                ],
                vec![
                    sym("set!"),
                    sym("y23"),
                    vec![sym("fadd"), sym("y23"), vec![sym("load"), sym("f64"), sym("cur"), 88]]
                ],
                vec![
                    sym("set!"),
                    sym("y30"),
                    vec![sym("fadd"), sym("y30"), vec![sym("load"), sym("f64"), sym("cur"), 96]]
                ],
                vec![
                    sym("set!"),
                    sym("y31"),
                    vec![sym("fadd"), sym("y31"), vec![sym("load"), sym("f64"), sym("cur"), 104]]
                ],
                vec![
                    sym("set!"),
                    sym("y32"),
                    vec![sym("fadd"), sym("y32"), vec![sym("load"), sym("f64"), sym("cur"), 112]]
                ],
                vec![
                    sym("set!"),
                    sym("y33"),
                    vec![sym("fadd"), sym("y33"), vec![sym("load"), sym("f64"), sym("cur"), 120]]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 128]],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
            ],
            vec![sym("set!"), sym("y00"), vec![sym("fadd"), sym("y00"), sym("y10")]],
            vec![sym("set!"), sym("y01"), vec![sym("fadd"), sym("y01"), sym("y11")]],
            vec![sym("set!"), sym("y02"), vec![sym("fadd"), sym("y02"), sym("y12")]],
            vec![sym("set!"), sym("y03"), vec![sym("fadd"), sym("y03"), sym("y13")]],
            vec![sym("set!"), sym("y20"), vec![sym("fadd"), sym("y20"), sym("y30")]],
            vec![sym("set!"), sym("y21"), vec![sym("fadd"), sym("y21"), sym("y31")]],
            vec![sym("set!"), sym("y22"), vec![sym("fadd"), sym("y22"), sym("y32")]],
            vec![sym("set!"), sym("y23"), vec![sym("fadd"), sym("y23"), sym("y33")]],
            vec![sym("set!"), sym("y00"), vec![sym("fadd"), sym("y00"), sym("y20")]],
            vec![sym("set!"), sym("y01"), vec![sym("fadd"), sym("y01"), sym("y21")]],
            vec![sym("set!"), sym("y02"), vec![sym("fadd"), sym("y02"), sym("y22")]],
            vec![sym("set!"), sym("y03"), vec![sym("fadd"), sym("y03"), sym("y23")]],
            vec![
                sym("while"),
                vec![sym("<="), vec![sym("+"), sym("k"), 4], sym("m")],
                vec![
                    sym("set!"),
                    sym("y00"),
                    vec![sym("fadd"), sym("y00"), vec![sym("load"), sym("f64"), sym("cur"), 0]]
                ],
                vec![
                    sym("set!"),
                    sym("y01"),
                    vec![sym("fadd"), sym("y01"), vec![sym("load"), sym("f64"), sym("cur"), 8]]
                ],
                vec![
                    sym("set!"),
                    sym("y02"),
                    vec![sym("fadd"), sym("y02"), vec![sym("load"), sym("f64"), sym("cur"), 16]]
                ],
                vec![
                    sym("set!"),
                    sym("y03"),
                    vec![sym("fadd"), sym("y03"), vec![sym("load"), sym("f64"), sym("cur"), 24]]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 32]],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("x0"), sym("f64"), vec![sym("fadd"), sym("y00"), sym("y02")]],
                    vec![sym("x1"), sym("f64"), vec![sym("fadd"), sym("y01"), sym("y03")]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                    vec![
                        sym("set!"),
                        sym("x0"),
                        vec![sym("fadd"), sym("x0"), vec![sym("load"), sym("f64"), sym("cur"), 0]]
                    ],
                    vec![
                        sym("set!"),
                        sym("x1"),
                        vec![sym("fadd"), sym("x1"), vec![sym("load"), sym("f64"), sym("cur"), 8]]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 16]],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                ],
                vec![sym("set!"), sym("res"), vec![sym("fadd"), sym("x0"), sym("x1")]],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("k"), sym("m")],
                    vec![
                        sym("set!"),
                        sym("res"),
                        vec![sym("fadd"), sym("res"), vec![sym("load"), sym("f64"), sym("cur"), 0]]
                    ]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("x00"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("x01"), sym("f64"), vec![sym("f"), 0.0]]
            ],
            vec![
                sym("while"),
                vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                vec![
                    sym("set!"),
                    sym("x00"),
                    vec![sym("fadd"), sym("x00"), vec![sym("load"), sym("f64"), sym("cur"), 0]]
                ],
                vec![
                    sym("set!"),
                    sym("x01"),
                    vec![sym("fadd"), sym("x01"), vec![sym("load"), sym("f64"), sym("cur"), 8]]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 16]],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
            ],
            vec![sym("set!"), sym("res"), vec![sym("fadd"), sym("x00"), sym("x01")]],
            vec![
                sym("if"),
                vec![sym("<"), sym("k"), sym("m")],
                vec![
                    sym("set!"),
                    sym("res"),
                    vec![sym("fadd"), sym("res"), vec![sym("load"), sym("f64"), sym("cur"), 0]]
                ]
            ]
        ]
    ], vec![sym("ret"), sym("res")]]]]]]
}

/// Part 4 of Group D packed vector routines: `rt_w1d_f64_dot_chunk` .. `rt_w1d_f64_scale_lanes` (8 routines).
// local
fn xa_air_rt_w1d_pvec_p04() -> Val {
    vec![vec![sym("routine"), "rt_w1d_f64_dot_chunk", vec![
        vec![sym("a"), sym("val")],
        vec![sym("b"), sym("val")],
        vec![sym("start"), sym("i64")],
        vec![sym("m"), sym("i64")],
        vec![sym("has_avx"), sym("i64")]
    ], sym("->"), vec![sym("f64")], vec![sym("attrs"), sym("noguard")], vec![sym("impl"), vec![
        sym("x86-64"),
        vec![
            sym("let"),
            vec![
                vec![
                    sym("ca"),
                    sym("ptr"),
                    vec![
                        sym("i64->ptr"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 5], 16],
                            vec![sym("shl"), sym("start"), 3]
                        ]
                    ]
                ],
                vec![
                    sym("cb"),
                    sym("ptr"),
                    vec![
                        sym("i64->ptr"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 5], 16],
                            vec![sym("shl"), sym("start"), 3]
                        ]
                    ]
                ],
                vec![
                    sym("avx"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("avx"), 0],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("m"), 4],
                    vec![sym("tailcall"), "rt_w1x_f64_dot_avx", sym("ca"), sym("cb"), sym("m")]
                ]
            ],
            vec![sym("tailcall"), "rt_w1x_f64_dot_sse", sym("ca"), sym("cb"), sym("m")]
        ]
    ], vec![
        sym("aarch64"),
        vec![
            sym("let"),
            vec![
                vec![
                    sym("ca"),
                    sym("ptr"),
                    vec![
                        sym("i64->ptr"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 5], 16],
                            vec![sym("shl"), sym("start"), 3]
                        ]
                    ]
                ],
                vec![
                    sym("cb"),
                    sym("ptr"),
                    vec![
                        sym("i64->ptr"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 5], 16],
                            vec![sym("shl"), sym("start"), 3]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("has_avx"), 0], vec![sym("<"), sym("m"), 4]],
                vec![sym("tailcall"), "rt_w1x_f64_dot_sse", sym("ca"), sym("cb"), sym("m")]
            ],
            vec![sym("tailcall"), "rt_w1x_f64_dot_avx", sym("ca"), sym("cb"), sym("m")]
        ]
    ], vec![sym("portable"), vec![sym("let"), vec![
        vec![
            sym("ca"),
            sym("ptr"),
            vec![
                sym("i64->ptr"),
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 5], 16],
                    vec![sym("shl"), sym("start"), 3]
                ]
            ]
        ],
        vec![
            sym("cb"),
            sym("ptr"),
            vec![
                sym("i64->ptr"),
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 5], 16],
                    vec![sym("shl"), sym("start"), 3]
                ]
            ]
        ],
        vec![sym("k"), sym("i64"), 0],
        vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
    ], vec![sym("if"), vec![sym(">="), sym("m"), 4], vec![
        sym("let"),
        vec![
            vec![sym("y00"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y01"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y02"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y03"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y10"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y11"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y12"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y13"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y20"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y21"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y22"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y23"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y30"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y31"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y32"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("y33"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("lim16"), sym("i64"), vec![sym("and"), sym("m"), -16]]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("k"), sym("lim16")],
            vec![
                sym("set!"),
                sym("y00"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 0],
                    vec![sym("load"), sym("f64"), sym("cb"), 0],
                    sym("y00")
                ]
            ],
            vec![
                sym("set!"),
                sym("y01"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 8],
                    vec![sym("load"), sym("f64"), sym("cb"), 8],
                    sym("y01")
                ]
            ],
            vec![
                sym("set!"),
                sym("y02"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 16],
                    vec![sym("load"), sym("f64"), sym("cb"), 16],
                    sym("y02")
                ]
            ],
            vec![
                sym("set!"),
                sym("y03"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 24],
                    vec![sym("load"), sym("f64"), sym("cb"), 24],
                    sym("y03")
                ]
            ],
            vec![
                sym("set!"),
                sym("y10"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 32],
                    vec![sym("load"), sym("f64"), sym("cb"), 32],
                    sym("y10")
                ]
            ],
            vec![
                sym("set!"),
                sym("y11"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 40],
                    vec![sym("load"), sym("f64"), sym("cb"), 40],
                    sym("y11")
                ]
            ],
            vec![
                sym("set!"),
                sym("y12"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 48],
                    vec![sym("load"), sym("f64"), sym("cb"), 48],
                    sym("y12")
                ]
            ],
            vec![
                sym("set!"),
                sym("y13"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 56],
                    vec![sym("load"), sym("f64"), sym("cb"), 56],
                    sym("y13")
                ]
            ],
            vec![
                sym("set!"),
                sym("y20"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 64],
                    vec![sym("load"), sym("f64"), sym("cb"), 64],
                    sym("y20")
                ]
            ],
            vec![
                sym("set!"),
                sym("y21"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 72],
                    vec![sym("load"), sym("f64"), sym("cb"), 72],
                    sym("y21")
                ]
            ],
            vec![
                sym("set!"),
                sym("y22"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 80],
                    vec![sym("load"), sym("f64"), sym("cb"), 80],
                    sym("y22")
                ]
            ],
            vec![
                sym("set!"),
                sym("y23"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 88],
                    vec![sym("load"), sym("f64"), sym("cb"), 88],
                    sym("y23")
                ]
            ],
            vec![
                sym("set!"),
                sym("y30"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 96],
                    vec![sym("load"), sym("f64"), sym("cb"), 96],
                    sym("y30")
                ]
            ],
            vec![
                sym("set!"),
                sym("y31"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 104],
                    vec![sym("load"), sym("f64"), sym("cb"), 104],
                    sym("y31")
                ]
            ],
            vec![
                sym("set!"),
                sym("y32"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 112],
                    vec![sym("load"), sym("f64"), sym("cb"), 112],
                    sym("y32")
                ]
            ],
            vec![
                sym("set!"),
                sym("y33"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 120],
                    vec![sym("load"), sym("f64"), sym("cb"), 120],
                    sym("y33")
                ]
            ],
            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 128]],
            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 128]],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
        ],
        vec![sym("set!"), sym("y00"), vec![sym("fadd"), sym("y00"), sym("y10")]],
        vec![sym("set!"), sym("y01"), vec![sym("fadd"), sym("y01"), sym("y11")]],
        vec![sym("set!"), sym("y02"), vec![sym("fadd"), sym("y02"), sym("y12")]],
        vec![sym("set!"), sym("y03"), vec![sym("fadd"), sym("y03"), sym("y13")]],
        vec![sym("set!"), sym("y20"), vec![sym("fadd"), sym("y20"), sym("y30")]],
        vec![sym("set!"), sym("y21"), vec![sym("fadd"), sym("y21"), sym("y31")]],
        vec![sym("set!"), sym("y22"), vec![sym("fadd"), sym("y22"), sym("y32")]],
        vec![sym("set!"), sym("y23"), vec![sym("fadd"), sym("y23"), sym("y33")]],
        vec![sym("set!"), sym("y00"), vec![sym("fadd"), sym("y00"), sym("y20")]],
        vec![sym("set!"), sym("y01"), vec![sym("fadd"), sym("y01"), sym("y21")]],
        vec![sym("set!"), sym("y02"), vec![sym("fadd"), sym("y02"), sym("y22")]],
        vec![sym("set!"), sym("y03"), vec![sym("fadd"), sym("y03"), sym("y23")]],
        vec![
            sym("while"),
            vec![sym("<="), vec![sym("+"), sym("k"), 4], sym("m")],
            vec![
                sym("set!"),
                sym("y00"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 0],
                    vec![sym("load"), sym("f64"), sym("cb"), 0],
                    sym("y00")
                ]
            ],
            vec![
                sym("set!"),
                sym("y01"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 8],
                    vec![sym("load"), sym("f64"), sym("cb"), 8],
                    sym("y01")
                ]
            ],
            vec![
                sym("set!"),
                sym("y02"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 16],
                    vec![sym("load"), sym("f64"), sym("cb"), 16],
                    sym("y02")
                ]
            ],
            vec![
                sym("set!"),
                sym("y03"),
                vec![
                    sym("fma"),
                    vec![sym("load"), sym("f64"), sym("ca"), 24],
                    vec![sym("load"), sym("f64"), sym("cb"), 24],
                    sym("y03")
                ]
            ],
            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 32]],
            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 32]],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("x0"), sym("f64"), vec![sym("fadd"), sym("y00"), sym("y02")]],
                vec![sym("x1"), sym("f64"), vec![sym("fadd"), sym("y01"), sym("y03")]]
            ],
            vec![
                sym("while"),
                vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                vec![
                    sym("set!"),
                    sym("x0"),
                    vec![
                        sym("fadd"),
                        sym("x0"),
                        vec![
                            sym("fmul"),
                            vec![sym("load"), sym("f64"), sym("ca"), 0],
                            vec![sym("load"), sym("f64"), sym("cb"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("x1"),
                    vec![
                        sym("fadd"),
                        sym("x1"),
                        vec![
                            sym("fmul"),
                            vec![sym("load"), sym("f64"), sym("ca"), 8],
                            vec![sym("load"), sym("f64"), sym("cb"), 8]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 16]],
                vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 16]],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
            ],
            vec![sym("set!"), sym("res"), vec![sym("fadd"), sym("x0"), sym("x1")]],
            vec![
                sym("if"),
                vec![sym("<"), sym("k"), sym("m")],
                vec![
                    sym("set!"),
                    sym("res"),
                    vec![
                        sym("fadd"),
                        sym("res"),
                        vec![
                            sym("fmul"),
                            vec![sym("load"), sym("f64"), sym("ca"), 0],
                            vec![sym("load"), sym("f64"), sym("cb"), 0]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("let"),
        vec![
            vec![sym("x00"), sym("f64"), vec![sym("f"), 0.0]],
            vec![sym("x01"), sym("f64"), vec![sym("f"), 0.0]]
        ],
        vec![
            sym("while"),
            vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
            vec![
                sym("set!"),
                sym("x00"),
                vec![
                    sym("fadd"),
                    sym("x00"),
                    vec![
                        sym("fmul"),
                        vec![sym("load"), sym("f64"), sym("ca"), 0],
                        vec![sym("load"), sym("f64"), sym("cb"), 0]
                    ]
                ]
            ],
            vec![
                sym("set!"),
                sym("x01"),
                vec![
                    sym("fadd"),
                    sym("x01"),
                    vec![
                        sym("fmul"),
                        vec![sym("load"), sym("f64"), sym("ca"), 8],
                        vec![sym("load"), sym("f64"), sym("cb"), 8]
                    ]
                ]
            ],
            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 16]],
            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 16]],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
        ],
        vec![sym("set!"), sym("res"), vec![sym("fadd"), sym("x00"), sym("x01")]],
        vec![
            sym("if"),
            vec![sym("<"), sym("k"), sym("m")],
            vec![
                sym("set!"),
                sym("res"),
                vec![
                    sym("fadd"),
                    sym("res"),
                    vec![
                        sym("fmul"),
                        vec![sym("load"), sym("f64"), sym("ca"), 0],
                        vec![sym("load"), sym("f64"), sym("cb"), 0]
                    ]
                ]
            ]
        ]
    ]], vec![sym("ret"), sym("res")]]]]], vec![
        sym("routine"),
        "rt_b_f64_vec_sum",
        vec![vec![sym("v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("s"), sym("f64"), vec![sym("call"), "rt_b_f64_vec_sum_u", sym("v")]]],
            vec![sym("tailcall"), "rt_f64_box", sym("s")]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_f64_add_lanes",
        sym("ew-lanes"),
        "rt_w1x_f64_add_sse",
        "rt_w1x_f64_add_avx",
        sym("f64"),
        sym("fadd"),
        8,
        16,
        24,
        32
    ], vec![
        sym("routine"),
        "rt_w1d_f64_ew_slow",
        vec![
            vec![sym("a"), sym("val")],
            vec![sym("b"), sym("val")],
            vec![sym("na"), sym("i64")],
            vec![sym("is_mul"), sym("i64")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("na"), 1]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("na"), 3]]],
                vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
            ],
            vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]],
            vec![sym("store"), sym("i64"), sym("pp"), 8, sym("na")],
            vec![
                sym("if"),
                vec![sym("=="), sym("is_mul"), 0],
                vec![
                    sym("tailcall"),
                    "rt_w1d_f64_add_lanes",
                    vec![sym("+"), sym("p"), 16],
                    vec![sym("+"), vec![sym("val->i64"), sym("a")], 11],
                    vec![sym("+"), vec![sym("val->i64"), sym("b")], 11],
                    sym("na"),
                    vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1d_f64_mul_lanes",
                    vec![sym("+"), sym("p"), 16],
                    vec![sym("+"), vec![sym("val->i64"), sym("a")], 11],
                    vec![sym("+"), vec![sym("val->i64"), sym("b")], 11],
                    sym("na"),
                    vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_f64_vec_add",
        sym("ew-fast-64"),
        56,
        "rt_w1d_err_not_f64v_val",
        0,
        "rt_w1d_f64_add_lanes"
    ], vec![
        sym("routine"),
        "rt_w1d_f64_mul_lanes",
        sym("ew-lanes"),
        "rt_w1x_f64_mul_sse",
        "rt_w1x_f64_mul_avx",
        sym("f64"),
        sym("fmul"),
        8,
        16,
        24,
        32
    ], vec![
        sym("routine"),
        "rt_b_f64_vec_mul",
        sym("ew-fast-64"),
        56,
        "rt_w1d_err_not_f64v_val",
        1,
        "rt_w1d_f64_mul_lanes"
    ], vec![
        sym("routine"),
        "rt_w1d_f64_scale_lanes",
        vec![
            vec![sym("dp"), sym("i64")],
            vec![sym("pv"), sym("i64")],
            vec![sym("n"), sym("i64")],
            vec![sym("sc"), sym("f64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                        0
                    ],
                    vec![sym("tailcall"), "rt_w1x_f64_scale_sse", sym("dp"), sym("pv"), sym("n"), sym("sc")]
                ],
                vec![sym("tailcall"), "rt_w1x_f64_scale_avx", sym("dp"), sym("pv"), sym("n"), sym("sc")]
            ],
            vec![
                sym("aarch64"),
                vec![sym("tailcall"), "rt_w1x_f64_scale_sse", sym("dp"), sym("pv"), sym("n"), sym("sc")]
            ],
            vec![
                sym("portable"),
                vec![
                    sym("let"),
                    vec![
                        vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                        vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("pv")]],
                        vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 2]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("k"), 0],
                        vec![
                            sym("store"),
                            sym("f64"),
                            sym("d"),
                            0,
                            vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 0], sym("sc")]
                        ],
                        vec![
                            sym("store"),
                            sym("f64"),
                            sym("d"),
                            8,
                            vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 8], sym("sc")]
                        ],
                        vec![
                            sym("store"),
                            sym("f64"),
                            sym("d"),
                            16,
                            vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 16], sym("sc")]
                        ],
                        vec![
                            sym("store"),
                            sym("f64"),
                            sym("d"),
                            24,
                            vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 24], sym("sc")]
                        ],
                        vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 32]],
                        vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 32]],
                        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("and"), sym("n"), 3]],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("k"), 0],
                        vec![
                            sym("store"),
                            sym("f64"),
                            sym("d"),
                            0,
                            vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 0], sym("sc")]
                        ],
                        vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 8]],
                        vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 8]],
                        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ]
    ]]
}

/// Part 5 of Group D packed vector routines: `rt_b_f64_vec_scale` .. `rt_w1d_f64_vec_make_slow` (11 routines).
// local
fn xa_air_rt_w1d_pvec_p05() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_f64_vec_scale",
            vec![vec![sym("v"), sym("val")], vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 0],
                                248
                            ],
                            56
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wv")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]], 0],
                                248
                            ],
                            216
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1n_err_not_f64_val", sym("ws")]
                ],
                vec![
                    sym("tailcall"),
                    "rt_b_f64_vec_scale_u",
                    sym("v"),
                    vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]], 8]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_dot",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("s"), sym("f64"), vec![sym("call"), "rt_b_f64_vec_dot_u", sym("a"), sym("b")]]],
                vec![sym("tailcall"), "rt_f64_box", sym("s")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64_axpy_lanes",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("px"), sym("i64")],
                vec![sym("py"), sym("i64")],
                vec![sym("nf"), sym("i64")],
                vec![sym("nu"), sym("i64")],
                vec![sym("sc"), sym("f64")],
                vec![sym("res"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("nf"), 0],
                            vec![
                                sym("tailcall"),
                                "rt_w1x_f64_axpy_avx",
                                sym("dp"),
                                sym("px"),
                                sym("py"),
                                sym("nf"),
                                sym("nu"),
                                sym("sc"),
                                sym("res")
                            ]
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1x_f64_axpy_sse",
                        sym("dp"),
                        sym("px"),
                        sym("py"),
                        vec![sym("+"), vec![sym("shl"), sym("nf"), 2], sym("nu")],
                        sym("sc"),
                        sym("res")
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("nf"), 0],
                        vec![
                            sym("tailcall"),
                            "rt_w1x_f64_axpy_avx",
                            sym("dp"),
                            sym("px"),
                            sym("py"),
                            sym("nf"),
                            sym("nu"),
                            sym("sc"),
                            sym("res")
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1x_f64_axpy_sse",
                        sym("dp"),
                        sym("px"),
                        sym("py"),
                        sym("nu"),
                        sym("sc"),
                        sym("res")
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                            vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("px")]],
                            vec![sym("y"), sym("ptr"), vec![sym("i64->ptr"), sym("py")]],
                            vec![sym("tot"), sym("i64"), vec![sym("+"), vec![sym("shl"), sym("nf"), 2], sym("nu")]],
                            vec![sym("k"), sym("i64"), vec![sym("shr"), sym("tot"), 2]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym(">"), sym("k"), 0],
                            vec![
                                sym("store"),
                                sym("f64"),
                                sym("d"),
                                0,
                                vec![
                                    sym("fma"),
                                    sym("sc"),
                                    vec![sym("load"), sym("f64"), sym("x"), 0],
                                    vec![sym("load"), sym("f64"), sym("y"), 0]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("f64"),
                                sym("d"),
                                8,
                                vec![
                                    sym("fma"),
                                    sym("sc"),
                                    vec![sym("load"), sym("f64"), sym("x"), 8],
                                    vec![sym("load"), sym("f64"), sym("y"), 8]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("f64"),
                                sym("d"),
                                16,
                                vec![
                                    sym("fma"),
                                    sym("sc"),
                                    vec![sym("load"), sym("f64"), sym("x"), 16],
                                    vec![sym("load"), sym("f64"), sym("y"), 16]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("f64"),
                                sym("d"),
                                24,
                                vec![
                                    sym("fma"),
                                    sym("sc"),
                                    vec![sym("load"), sym("f64"), sym("x"), 24],
                                    vec![sym("load"), sym("f64"), sym("y"), 24]
                                ]
                            ],
                            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 32]],
                            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 32]],
                            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 32]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("and"), sym("tot"), 3]],
                        vec![
                            sym("while"),
                            vec![sym(">"), sym("k"), 0],
                            vec![
                                sym("store"),
                                sym("f64"),
                                sym("d"),
                                0,
                                vec![
                                    sym("fadd"),
                                    vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 0], sym("sc")],
                                    vec![sym("load"), sym("f64"), sym("y"), 0]
                                ]
                            ],
                            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 8]],
                            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 8]],
                            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 8]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_axpy",
            vec![vec![sym("a"), sym("val")], vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 0],
                                248
                            ],
                            216
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1n_err_not_f64_val", sym("wa")]
                ],
                vec![
                    sym("tailcall"),
                    "rt_b_f64_vec_axpy_u",
                    vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 8],
                    sym("x"),
                    sym("y")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_f64_vec_axpy",
            vec![vec![sym("a"), sym("val")], vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 0],
                                248
                            ],
                            216
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1n_err_not_f64_val", sym("wa")]
                ],
                vec![
                    sym("tailcall"),
                    "rt_fbip_f64_vec_axpy_u",
                    vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 8],
                    sym("x"),
                    sym("y")
                ]
            ]
        ],
        vec![sym("routine"), "rt_b_f32_vecp", sym("vecp"), 88],
        vec![sym("routine"), "rt_b_f32_vec_len", sym("len"), 88, "rt_w1d_err_not_f32v_val"],
        vec![
            sym("routine"),
            "rt_w1d_f32_vec_make_slow",
            sym("make32-slow"),
            vec![sym("zext"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_f32_bits", sym("init")]],
            88
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vec_make",
            vec![vec![sym("n_v"), sym("val")], vec![sym("init"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("n_v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wn"), 7], 0],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("n"), sym("i64"), vec![sym("sar"), sym("wn"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("n"), 134217724],
                        vec![sym("tailcall"), "rt_w1d_err_vsz_val", 134217724]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("tailcall"), "rt_w1d_f32_vec_make_slow", sym("n"), sym("init")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("init")]],
                            vec![sym("tg"), sym("i64"), vec![sym("and"), sym("wi"), 7]],
                            vec![sym("u32"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("tg"), 5],
                                vec![
                                    sym("=="),
                                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], -5], 248],
                                    216
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("u32"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("f32->bits"),
                                        vec![sym("f64->f32"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("wi")], 3]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("tg"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("iv"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>"), vec![sym("+"), sym("iv"), 16777216], 33554432],
                                        vec![sym("tailcall"), "rt_w1d_f32_vec_make_slow", sym("n"), vec![sym("i64->val"), sym("wi")]]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("u32"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("f32->bits"), vec![sym("f64->f32"), vec![sym("i64->f64"), sym("iv")]]]
                                        ]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_w1d_f32_vec_make_slow", sym("n"), vec![sym("i64->val"), sym("wi")]]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("totb"),
                                    sym("i64"),
                                    vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8]
                                ],
                                vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                                vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                                vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("u<"), sym("nxt"), sym("cur")], vec![sym("u>"), sym("nxt"), sym("lim")]],
                                vec![sym("tailcall"), "rt_w1d_f32_vec_make_slow", sym("n"), vec![sym("i64->val"), sym("wi")]]
                            ],
                            vec![sym("hp-set"), sym("nxt")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                                    vec![sym("w64"), sym("i64"), vec![sym("or"), sym("u32"), vec![sym("shl"), sym("u32"), 32]]],
                                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]],
                                    vec![sym("nw"), sym("i64"), vec![sym("shr"), sym("n"), 1]]
                                ],
                                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 88]],
                                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("n"), 1], 0],
                                    vec![sym("store"), sym("i64"), sym("dp"), vec![sym("shl"), sym("nw"), 3], sym("u32")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("nw"), 24],
                                    vec![
                                        sym("tailcall"),
                                        "rt_w1x_fill64",
                                        sym("dp"),
                                        sym("nw"),
                                        sym("w64"),
                                        vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("q"), sym("i64"), sym("nw")]],
                                    vec![
                                        sym("while"),
                                        vec![sym(">="), sym("q"), 4],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 8, sym("w64")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 16, sym("w64")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 24, sym("w64")],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                                        vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 4]]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym(">"), sym("q"), 0],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 8]],
                                        vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vec_from_list",
            sym("from-list-z"),
            134217724,
            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 4]], 7], -8],
            88,
            sym("fb"),
            sym("i32"),
            vec![sym("call"), "rt_w1d_val_to_f32_bits", sym("el")],
            4
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64_vec_make_slow",
            vec![vec![sym("n"), sym("i64")], vec![sym("init"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 6], 1]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("bits"),
                        sym("i64"),
                        vec![sym("f64->bits"), vec![sym("call"), "rt_w1d_val_to_f64", sym("init")]]
                    ],
                    vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("bits"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("memset"), sym("dp"), vec![sym("trunc"), sym("i8"), 0], vec![sym("shl"), sym("n"), 3]],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1x_fill64",
                    sym("dp"),
                    sym("n"),
                    sym("bits"),
                    vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]
                ]
            ]
        ]
    ]
}

/// Part 6 of Group D packed vector routines: `rt_b_f64_vec_make` .. `rt_w1d_f32_dot4_lanes` (8 routines).
// local
fn xa_air_rt_w1d_pvec_p06() -> Val {
    vec![vec![
        sym("routine"),
        "rt_b_f64_vec_make",
        vec![vec![sym("n_v"), sym("val")], vec![sym("init"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("n_v")]]],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("wn"), 7], 0],
                vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("n"), sym("i64"), vec![sym("sar"), sym("wn"), 3]]],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("n"), 33554432],
                    vec![sym("tailcall"), "rt_w1d_err_vsz_val", 33554432]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("tailcall"), "rt_w1d_f64_vec_make_slow", sym("n"), sym("init")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("init")]],
                        vec![sym("tg"), sym("i64"), vec![sym("and"), sym("wi"), 7]],
                        vec![sym("bits"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("tg"), 5],
                            vec![
                                sym("=="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], -5], 248],
                                216
                            ]
                        ],
                        vec![sym("set!"), sym("bits"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], 3]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tg"), 0],
                            vec![
                                sym("set!"),
                                sym("bits"),
                                vec![sym("f64->bits"), vec![sym("i64->f64"), vec![sym("sar"), sym("wi"), 3]]]
                            ],
                            vec![sym("tailcall"), "rt_w1d_f64_vec_make_slow", sym("n"), vec![sym("i64->val"), sym("wi")]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("u>="), sym("totb"), 1048576],
                                vec![sym("=="), vec![sym("tc-load"), sym("non-main")], 2]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("sp"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_w1s_worker_slab_alloc", sym("totb"), 56, sym("n")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("sp"), 0],
                                    vec![
                                        sym("tailcall"),
                                        "rt_w1x_fill64",
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), 16]],
                                        sym("n"),
                                        sym("bits"),
                                        vec![sym("i64->val"), vec![sym("or"), sym("sp"), 5]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                                vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("u<"), sym("nxt"), sym("cur")],
                                    vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                                ],
                                vec![sym("tailcall"), "rt_w1d_f64_vec_make_slow", sym("n"), vec![sym("i64->val"), sym("wi")]]
                            ],
                            vec![sym("hp-set"), sym("nxt")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]]
                                ],
                                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]],
                                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("n"), 24],
                                    vec![
                                        sym("tailcall"),
                                        "rt_w1x_fill64",
                                        sym("dp"),
                                        sym("n"),
                                        sym("bits"),
                                        vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("k"), sym("i64"), sym("n")]],
                                    vec![
                                        sym("while"),
                                        vec![sym(">="), sym("k"), 8],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("bits")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 8, sym("bits")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 16, sym("bits")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 24, sym("bits")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 32, sym("bits")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 40, sym("bits")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 48, sym("bits")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 56, sym("bits")],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 64]],
                                        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 8]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("k"), 4],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), sym("dp"), 0, sym("bits")],
                                            vec![sym("store"), sym("i64"), sym("dp"), 8, sym("bits")],
                                            vec![sym("store"), sym("i64"), sym("dp"), 16, sym("bits")],
                                            vec![sym("store"), sym("i64"), sym("dp"), 24, sym("bits")],
                                            vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 4]]
                                        ]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym(">"), sym("k"), 0],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("bits")],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 8]],
                                        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_f32_vec_ref",
        sym("ref"),
        "rt_w1d_err_not_f32v_val",
        88,
        vec![
            sym("tailcall"),
            "rt_f64_box",
            vec![sym("f32->f64"), vec![sym("loadx"), sym("f32"), sym("ov"), sym("i"), 4, 11]]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_f32_vec_set_slow",
        sym("set-slow"),
        vec![sym("val_v"), sym("val")],
        sym("let*"),
        vec![
            vec![
                sym("n"),
                sym("i64"),
                vec![
                    sym("load"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                    8
                ]
            ],
            vec![sym("fb"), sym("i32"), vec![sym("call"), "rt_w1d_val_to_f32_bits", sym("val_v")]]
        ],
        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8],
        88,
        sym("i32"),
        4,
        sym("fb")
    ], vec![
        sym("routine"),
        "rt_b_f32_vec_set",
        sym("set"),
        "rt_w1d_err_not_f32v_val",
        88,
        vec![
            sym("let"),
            vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("=="), vec![sym("and"), sym("wv"), 7], 5],
                    vec![
                        sym("=="),
                        vec![
                            sym("and"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 0],
                            248
                        ],
                        216
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("fb"),
                            sym("i32"),
                            vec![
                                sym("f32->bits"),
                                vec![
                                    sym("f64->f32"),
                                    vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 8]
                                ]
                            ]
                        ],
                        vec![
                            sym("totb"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8]
                        ],
                        vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                        vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                        vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("u>="), sym("nxt"), sym("cur")], vec![sym("u<="), sym("nxt"), sym("lim")]],
                        vec![
                            sym("progn"),
                            vec![sym("hp-set"), sym("nxt")],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 8]],
                                vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 8]],
                                vec![sym("-"), sym("totb"), 8]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("cur")],
                                0,
                                vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 88]
                            ],
                            vec![sym("storex"), sym("i32"), vec![sym("i64->ptr"), sym("cur")], sym("i"), 4, 16, sym("fb")],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                        ]
                    ]
                ]
            ],
            vec![sym("tailcall"), "rt_w1d_f32_vec_set_slow", sym("v"), sym("i"), sym("val_v")]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_fbip_f32_vec_set_slow",
        sym("fbip-slow"),
        sym("fb"),
        sym("i32"),
        "rt_w1d_val_to_f32_bits",
        4
    ], vec![
        sym("routine"),
        "rt_fbip_f32_vec_set",
        sym("fbip"),
        "rt_b_f32_vec_set",
        "rt_w1d_err_not_f32v_val",
        88,
        vec![
            sym("let"),
            vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), vec![sym("and"), sym("wv"), 7], 5],
                    vec![
                        sym("=="),
                        vec![
                            sym("and"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 0],
                            248
                        ],
                        216
                    ]
                ],
                vec![
                    sym("progn"),
                    vec![
                        sym("storex"),
                        sym("i32"),
                        vec![sym("i64->ptr"), sym("ov")],
                        sym("i"),
                        4,
                        16,
                        vec![
                            sym("f32->bits"),
                            vec![
                                sym("f64->f32"),
                                vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 8]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("v")]
                ]
            ],
            vec![sym("tailcall"), "rt_w1d_fbip_f32_vec_set_slow", sym("v"), sym("i"), sym("val_v")]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_f32_sum4_lanes",
        vec![vec![sym("p"), sym("i64")], vec![sym("nb"), sym("i64")], vec![sym("out"), sym("i64")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("c"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                vec![sym("k"), sym("i64"), sym("nb")],
                vec![sym("s0"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("out")], 0]],
                vec![sym("s1"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("out")], 8]],
                vec![sym("s2"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("out")], 16]],
                vec![sym("s3"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("out")], 24]]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("k"), 0],
                vec![
                    sym("set!"),
                    sym("s0"),
                    vec![sym("fadd"), sym("s0"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("c"), 0]]]
                ],
                vec![
                    sym("set!"),
                    sym("s1"),
                    vec![sym("fadd"), sym("s1"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("c"), 4]]]
                ],
                vec![
                    sym("set!"),
                    sym("s2"),
                    vec![sym("fadd"), sym("s2"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("c"), 8]]]
                ],
                vec![
                    sym("set!"),
                    sym("s3"),
                    vec![sym("fadd"), sym("s3"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("c"), 12]]]
                ],
                vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 64]],
                vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("o"), sym("ptr"), vec![sym("i64->ptr"), sym("out")]]],
                vec![sym("store"), sym("f64"), sym("o"), 0, sym("s0")],
                vec![sym("store"), sym("f64"), sym("o"), 8, sym("s1")],
                vec![sym("store"), sym("f64"), sym("o"), 16, sym("s2")],
                vec![sym("store"), sym("f64"), sym("o"), 24, sym("s3")]
            ],
            vec![sym("ret")]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_f32_dot4_lanes",
        vec![
            vec![sym("pa"), sym("i64")],
            vec![sym("pb"), sym("i64")],
            vec![sym("nb"), sym("i64")],
            vec![sym("out"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("ca"), sym("ptr"), vec![sym("i64->ptr"), sym("pa")]],
                vec![sym("cb"), sym("ptr"), vec![sym("i64->ptr"), sym("pb")]],
                vec![sym("k"), sym("i64"), sym("nb")],
                vec![sym("s0"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("out")], 0]],
                vec![sym("s1"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("out")], 8]],
                vec![sym("s2"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("out")], 16]],
                vec![sym("s3"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("out")], 24]]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("k"), 0],
                vec![
                    sym("set!"),
                    sym("s0"),
                    vec![
                        sym("fma"),
                        vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("ca"), 0]],
                        vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("cb"), 0]],
                        sym("s0")
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("s1"),
                    vec![
                        sym("fma"),
                        vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("ca"), 4]],
                        vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("cb"), 4]],
                        sym("s1")
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("s2"),
                    vec![
                        sym("fma"),
                        vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("ca"), 8]],
                        vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("cb"), 8]],
                        sym("s2")
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("s3"),
                    vec![
                        sym("fma"),
                        vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("ca"), 12]],
                        vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("cb"), 12]],
                        sym("s3")
                    ]
                ],
                vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 64]],
                vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 64]],
                vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("o"), sym("ptr"), vec![sym("i64->ptr"), sym("out")]]],
                vec![sym("store"), sym("f64"), sym("o"), 0, sym("s0")],
                vec![sym("store"), sym("f64"), sym("o"), 8, sym("s1")],
                vec![sym("store"), sym("f64"), sym("o"), 16, sym("s2")],
                vec![sym("store"), sym("f64"), sym("o"), 24, sym("s3")]
            ],
            vec![sym("ret")]
        ]
    ]]
}

/// Part 7 of Group D packed vector routines: `rt_w1d_f32_red_tiled` .. `rt_w1d_f32_red_chunk` (2 routines).
// local
fn xa_air_rt_w1d_pvec_p07() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w1d_f32_red_tiled",
        vec![
            vec![sym("ca"), sym("i64")],
            vec![sym("cb"), sym("i64")],
            vec![sym("nb"), sym("i64")],
            vec![sym("dot"), sym("i64")],
            vec![sym("yi"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("y"), sym("ptr"), vec![sym("i64->ptr"), sym("yi")]],
                vec![sym("j"), sym("i64"), 0],
                vec![true, sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("j"), 16],
                vec![sym("storex"), sym("i64"), sym("y"), sym("j"), 8, 0, 0],
                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), true, sym("nb")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("tb"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("-"), sym("nb"), true], 128],
                                vec![sym("-"), sym("nb"), true],
                                128
                            ]
                        ],
                        vec![sym("off"), sym("i64"), vec![sym("shl"), true, 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("dot"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_w1d_f32_dot4_lanes",
                                vec![sym("+"), sym("ca"), sym("off")],
                                vec![sym("+"), sym("cb"), sym("off")],
                                sym("tb"),
                                sym("yi")
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_f32_dot4_lanes",
                                vec![sym("+"), sym("ca"), vec![sym("+"), sym("off"), 16]],
                                vec![sym("+"), sym("cb"), vec![sym("+"), sym("off"), 16]],
                                sym("tb"),
                                vec![sym("+"), sym("yi"), 32]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_f32_dot4_lanes",
                                vec![sym("+"), sym("ca"), vec![sym("+"), sym("off"), 32]],
                                vec![sym("+"), sym("cb"), vec![sym("+"), sym("off"), 32]],
                                sym("tb"),
                                vec![sym("+"), sym("yi"), 64]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_f32_dot4_lanes",
                                vec![sym("+"), sym("ca"), vec![sym("+"), sym("off"), 48]],
                                vec![sym("+"), sym("cb"), vec![sym("+"), sym("off"), 48]],
                                sym("tb"),
                                vec![sym("+"), sym("yi"), 96]
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_w1d_f32_sum4_lanes",
                                vec![sym("+"), sym("ca"), sym("off")],
                                sym("tb"),
                                sym("yi")
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_f32_sum4_lanes",
                                vec![sym("+"), sym("ca"), vec![sym("+"), sym("off"), 16]],
                                sym("tb"),
                                vec![sym("+"), sym("yi"), 32]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_f32_sum4_lanes",
                                vec![sym("+"), sym("ca"), vec![sym("+"), sym("off"), 32]],
                                sym("tb"),
                                vec![sym("+"), sym("yi"), 64]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_f32_sum4_lanes",
                                vec![sym("+"), sym("ca"), vec![sym("+"), sym("off"), 48]],
                                sym("tb"),
                                vec![sym("+"), sym("yi"), 96]
                            ]
                        ]
                    ],
                    vec![sym("set!"), true, vec![sym("+"), true, sym("tb")]]
                ]
            ],
            vec![sym("ret")]
        ]
    ], vec![sym("routine"), "rt_w1d_f32_red_chunk", vec![
        vec![sym("a"), sym("val")],
        vec![sym("b"), sym("val")],
        vec![sym("start"), sym("i64")],
        vec![sym("m"), sym("i64")],
        vec![sym("has_avx"), sym("i64")],
        vec![sym("dot"), sym("i64")]
    ], sym("->"), vec![sym("f64")], vec![sym("attrs"), sym("noguard")], vec![sym("impl"), vec![
        sym("x86-64"),
        vec![
            sym("let"),
            vec![
                vec![
                    sym("ca"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 5], 16],
                        vec![sym("shl"), sym("start"), 2]
                    ]
                ],
                vec![
                    sym("cb"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 5], 16],
                        vec![sym("shl"), sym("start"), 2]
                    ]
                ],
                vec![
                    sym("avx"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("avx"), 0],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("m"), 8],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("dot"), 0],
                            vec![sym("tailcall"), "rt_w1x_f32_dot_avx", sym("ca"), sym("cb"), sym("m")]
                        ],
                        vec![sym("tailcall"), "rt_w1x_f32_sum_avx", sym("ca"), sym("m")]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("pa"), sym("ptr"), vec![sym("i64->ptr"), sym("ca")]],
                    vec![sym("pb"), sym("ptr"), vec![sym("i64->ptr"), sym("cb")]],
                    vec![sym("k"), sym("i64"), 0],
                    vec![sym("acc"), sym("f64"), vec![sym("f"), 0.0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("dot"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("m")],
                        vec![
                            sym("set!"),
                            sym("acc"),
                            vec![
                                sym("fadd"),
                                sym("acc"),
                                vec![
                                    sym("fmul"),
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 0]],
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pb"), 0]]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 4]],
                        vec![sym("set!"), sym("pb"), vec![sym("ptr+"), sym("pb"), 4]],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("m")],
                        vec![
                            sym("set!"),
                            sym("acc"),
                            vec![sym("fadd"), sym("acc"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 0]]]
                        ],
                        vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 4]],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ]
    ], vec![
        sym("aarch64"),
        vec![
            sym("let"),
            vec![
                vec![
                    sym("ca"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 5], 16],
                        vec![sym("shl"), sym("start"), 2]
                    ]
                ],
                vec![
                    sym("cb"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 5], 16],
                        vec![sym("shl"), sym("start"), 2]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("!="), sym("has_avx"), 0], vec![sym(">="), sym("m"), 8]],
                vec![
                    sym("progn"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("dot"), 0],
                        vec![sym("tailcall"), "rt_w1x_f32_dot_avx", sym("ca"), sym("cb"), sym("m")]
                    ],
                    vec![sym("tailcall"), "rt_w1x_f32_sum_avx", sym("ca"), sym("m")]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("pa"), sym("ptr"), vec![sym("i64->ptr"), sym("ca")]],
                    vec![sym("pb"), sym("ptr"), vec![sym("i64->ptr"), sym("cb")]],
                    vec![sym("k"), sym("i64"), 0],
                    vec![sym("acc"), sym("f64"), vec![sym("f"), 0.0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("dot"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("m")],
                        vec![
                            sym("set!"),
                            sym("acc"),
                            vec![
                                sym("fadd"),
                                sym("acc"),
                                vec![
                                    sym("fmul"),
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 0]],
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pb"), 0]]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 4]],
                        vec![sym("set!"), sym("pb"), vec![sym("ptr+"), sym("pb"), 4]],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("m")],
                        vec![
                            sym("set!"),
                            sym("acc"),
                            vec![sym("fadd"), sym("acc"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 0]]]
                        ],
                        vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 4]],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ]
    ], vec![sym("portable"), vec![
        sym("let"),
        vec![
            vec![
                sym("ca"),
                sym("i64"),
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 5], 16],
                    vec![sym("shl"), sym("start"), 2]
                ]
            ],
            vec![
                sym("cb"),
                sym("i64"),
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 5], 16],
                    vec![sym("shl"), sym("start"), 2]
                ]
            ],
            vec![sym("k"), sym("i64"), 0],
            vec![sym("acc"), sym("f64"), vec![sym("f"), 0.0]]
        ],
        vec![
            sym("if"),
            vec![sym("and"), vec![sym("!="), sym("has_avx"), 0], vec![sym(">="), sym("m"), 8]],
            vec![
                sym("let"),
                vec![
                    vec![sym("ys"), sym("ptr"), vec![sym("alloca"), 128]],
                    vec![sym("nb"), sym("i64"), vec![sym("shr"), sym("m"), 4]]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_f32_red_tiled",
                    sym("ca"),
                    sym("cb"),
                    sym("nb"),
                    sym("dot"),
                    vec![sym("ptr->i64"), sym("ys")]
                ],
                vec![sym("set!"), sym("k"), vec![sym("and"), sym("m"), -16]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("pa"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("ca"), vec![sym("shl"), sym("k"), 2]]]
                        ],
                        vec![
                            sym("pb"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("cb"), vec![sym("shl"), sym("k"), 2]]]
                        ],
                        vec![
                            sym("y0"),
                            sym("f64"),
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("ys"), 0],
                                vec![sym("load"), sym("f64"), sym("ys"), 32]
                            ]
                        ],
                        vec![
                            sym("y1"),
                            sym("f64"),
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("ys"), 8],
                                vec![sym("load"), sym("f64"), sym("ys"), 40]
                            ]
                        ],
                        vec![
                            sym("y2"),
                            sym("f64"),
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("ys"), 16],
                                vec![sym("load"), sym("f64"), sym("ys"), 48]
                            ]
                        ],
                        vec![
                            sym("y3"),
                            sym("f64"),
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("ys"), 24],
                                vec![sym("load"), sym("f64"), sym("ys"), 56]
                            ]
                        ],
                        vec![
                            sym("z0"),
                            sym("f64"),
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("ys"), 64],
                                vec![sym("load"), sym("f64"), sym("ys"), 96]
                            ]
                        ],
                        vec![
                            sym("z1"),
                            sym("f64"),
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("ys"), 72],
                                vec![sym("load"), sym("f64"), sym("ys"), 104]
                            ]
                        ],
                        vec![
                            sym("z2"),
                            sym("f64"),
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("ys"), 80],
                                vec![sym("load"), sym("f64"), sym("ys"), 112]
                            ]
                        ],
                        vec![
                            sym("z3"),
                            sym("f64"),
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("ys"), 88],
                                vec![sym("load"), sym("f64"), sym("ys"), 120]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("y0"), vec![sym("fadd"), sym("y0"), sym("z0")]],
                    vec![sym("set!"), sym("y1"), vec![sym("fadd"), sym("y1"), sym("z1")]],
                    vec![sym("set!"), sym("y2"), vec![sym("fadd"), sym("y2"), sym("z2")]],
                    vec![sym("set!"), sym("y3"), vec![sym("fadd"), sym("y3"), sym("z3")]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("dot"), 0],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 4], sym("m")],
                            vec![
                                sym("set!"),
                                sym("y0"),
                                vec![
                                    sym("fma"),
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 0]],
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pb"), 0]],
                                    sym("y0")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("y1"),
                                vec![
                                    sym("fma"),
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 4]],
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pb"), 4]],
                                    sym("y1")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("y2"),
                                vec![
                                    sym("fma"),
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 8]],
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pb"), 8]],
                                    sym("y2")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("y3"),
                                vec![
                                    sym("fma"),
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 12]],
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pb"), 12]],
                                    sym("y3")
                                ]
                            ],
                            vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 16]],
                            vec![sym("set!"), sym("pb"), vec![sym("ptr+"), sym("pb"), 16]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("k"), 4], sym("m")],
                            vec![
                                sym("set!"),
                                sym("y0"),
                                vec![sym("fadd"), sym("y0"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 0]]]
                            ],
                            vec![
                                sym("set!"),
                                sym("y1"),
                                vec![sym("fadd"), sym("y1"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 4]]]
                            ],
                            vec![
                                sym("set!"),
                                sym("y2"),
                                vec![sym("fadd"), sym("y2"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 8]]]
                            ],
                            vec![
                                sym("set!"),
                                sym("y3"),
                                vec![sym("fadd"), sym("y3"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 12]]]
                            ],
                            vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 16]],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("acc"),
                        vec![
                            sym("fadd"),
                            vec![sym("fadd"), vec![sym("fadd"), vec![sym("fadd"), sym("acc"), sym("y0")], sym("y1")], sym("y2")],
                            sym("y3")
                        ]
                    ],
                    vec![sym("set!"), sym("ca"), vec![sym("ptr->i64"), sym("pa")]],
                    vec![sym("set!"), sym("cb"), vec![sym("ptr->i64"), sym("pb")]]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("pa"), sym("ptr"), vec![sym("i64->ptr"), sym("ca")]],
                vec![sym("pb"), sym("ptr"), vec![sym("i64->ptr"), sym("cb")]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("dot"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("m")],
                    vec![
                        sym("set!"),
                        sym("acc"),
                        vec![
                            sym("fadd"),
                            sym("acc"),
                            vec![
                                sym("fmul"),
                                vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 0]],
                                vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pb"), 0]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 4]],
                    vec![sym("set!"), sym("pb"), vec![sym("ptr+"), sym("pb"), 4]],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("m")],
                    vec![
                        sym("set!"),
                        sym("acc"),
                        vec![sym("fadd"), sym("acc"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 0]]]
                    ],
                    vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 4]],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ]
            ]
        ],
        vec![sym("ret"), sym("acc")]
    ]]]]]
}

/// Part 8 of Group D packed vector routines: `rt_b_f32_vec_sum` .. `rt_w1d_i32_vec_make_slow` (11 routines).
// local
fn xa_air_rt_w1d_pvec_p08() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_f32_vec_sum",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                            88
                        ],
                        vec![sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("w")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]],
                            vec![sym("acc"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("n"), 1]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("has_avx"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("n"), 32768],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ch"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("n"), 2], -16]],
                                        vec![
                                            sym("c0"),
                                            sym("f64"),
                                            vec![sym("call"), "rt_w1d_f32_red_chunk", sym("v"), sym("v"), 0, sym("ch"), sym("has_avx"), 0]
                                        ],
                                        vec![
                                            sym("c1"),
                                            sym("f64"),
                                            vec![
                                                sym("call"),
                                                "rt_w1d_f32_red_chunk",
                                                sym("v"),
                                                sym("v"),
                                                sym("ch"),
                                                sym("ch"),
                                                sym("has_avx"),
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("c2"),
                                            sym("f64"),
                                            vec![
                                                sym("call"),
                                                "rt_w1d_f32_red_chunk",
                                                sym("v"),
                                                sym("v"),
                                                vec![sym("*"), sym("ch"), 2],
                                                sym("ch"),
                                                sym("has_avx"),
                                                0
                                            ]
                                        ],
                                        vec![sym("s3"), sym("i64"), vec![sym("*"), sym("ch"), 3]],
                                        vec![
                                            sym("c3"),
                                            sym("f64"),
                                            vec![
                                                sym("call"),
                                                "rt_w1d_f32_red_chunk",
                                                sym("v"),
                                                sym("v"),
                                                sym("s3"),
                                                vec![sym("-"), sym("n"), sym("s3")],
                                                sym("has_avx"),
                                                0
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("acc"),
                                        vec![sym("fadd"), vec![sym("fadd"), sym("c0"), sym("c1")], vec![sym("fadd"), sym("c2"), sym("c3")]]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("acc"),
                                    vec![sym("call"), "rt_w1d_f32_red_chunk", sym("v"), sym("v"), 0, sym("n"), sym("has_avx"), 0]
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_f64_box", sym("acc")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f32_add_lanes",
            sym("ew-lanes"),
            "rt_w1x_f32_add_sse",
            "rt_w1x_f32_add_avx",
            sym("f32"),
            sym("f32-add"),
            4,
            8,
            12,
            16
        ],
        vec![
            sym("routine"),
            "rt_w1d_f32_vec_add_slow",
            sym("add32-slow"),
            "rt_err_f32add_len",
            88,
            "rt_w1d_f32_add_lanes"
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vec_add",
            sym("ew-fast-32"),
            88,
            "rt_w1d_err_not_f32v_val",
            "rt_w1d_f32_vec_add_slow",
            "rt_w1d_f32_add_lanes"
        ],
        vec![
            sym("routine"),
            "rt_w1d_f32_scale_lanes",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("pv"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("sc64"), sym("f64")],
                vec![sym("res"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1x_f32_scale_sse",
                            sym("dp"),
                            sym("pv"),
                            sym("n"),
                            sym("sc64"),
                            sym("res")
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1x_f32_scale_avx",
                        sym("dp"),
                        sym("pv"),
                        sym("n"),
                        sym("sc64"),
                        sym("res")
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("tailcall"),
                        "rt_w1x_f32_scale_sse",
                        sym("dp"),
                        sym("pv"),
                        sym("n"),
                        sym("sc64"),
                        sym("res")
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                            vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("pv")]],
                            vec![sym("sc"), sym("f32"), vec![sym("f64->f32"), sym("sc64")]],
                            vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 2]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym(">"), sym("k"), 0],
                            vec![
                                sym("store"),
                                sym("f32"),
                                sym("d"),
                                0,
                                vec![sym("f32-mul"), vec![sym("load"), sym("f32"), sym("x"), 0], sym("sc")]
                            ],
                            vec![
                                sym("store"),
                                sym("f32"),
                                sym("d"),
                                4,
                                vec![sym("f32-mul"), vec![sym("load"), sym("f32"), sym("x"), 4], sym("sc")]
                            ],
                            vec![
                                sym("store"),
                                sym("f32"),
                                sym("d"),
                                8,
                                vec![sym("f32-mul"), vec![sym("load"), sym("f32"), sym("x"), 8], sym("sc")]
                            ],
                            vec![
                                sym("store"),
                                sym("f32"),
                                sym("d"),
                                12,
                                vec![sym("f32-mul"), vec![sym("load"), sym("f32"), sym("x"), 12], sym("sc")]
                            ],
                            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 16]],
                            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 16]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("and"), sym("n"), 3]],
                        vec![
                            sym("while"),
                            vec![sym(">"), sym("k"), 0],
                            vec![
                                sym("store"),
                                sym("f32"),
                                sym("d"),
                                0,
                                vec![sym("f32-mul"), vec![sym("load"), sym("f32"), sym("x"), 0], sym("sc")]
                            ],
                            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 4]],
                            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 4]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f32_vec_scale_slow",
            vec![vec![sym("v"), sym("val")], vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("sc"),
                        sym("f32"),
                        vec![sym("bits->f32"), vec![sym("call"), "rt_w1d_val_to_f32_bits", sym("s")]]
                    ],
                    vec![
                        sym("n"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("v")]], 3]
                    ],
                    vec![
                        sym("totb"),
                        sym("i64"),
                        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("n"), 1]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 88]],
                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("n"), 0],
                        vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_f32_scale_lanes",
                        vec![sym("+"), sym("p"), 16],
                        vec![sym("+"), vec![sym("val->i64"), sym("v")], 11],
                        sym("n"),
                        vec![sym("f32->f64"), sym("sc")],
                        vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vec_scale",
            vec![vec![sym("v"), sym("val")], vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], -5], 248],
                            88
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("wv")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], -5], 248],
                            216
                        ],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![sym("tailcall"), "rt_w1d_f32_vec_scale_slow", sym("v"), sym("s")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], 3]],
                        vec![
                            sym("totb"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8]
                        ],
                        vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                        vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u<"), sym("nxt"), sym("cur")],
                            vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                        ],
                        vec![sym("tailcall"), "rt_w1d_f32_vec_scale_slow", sym("v"), sym("s")]
                    ],
                    vec![sym("hp-set"), sym("nxt")],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                            vec![
                                sym("sc64"),
                                sym("f64"),
                                vec![
                                    sym("f32->f64"),
                                    vec![sym("f64->f32"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("ws")], 3]]
                                ]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 88]],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("n"), 0],
                            vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_f32_scale_lanes",
                            vec![sym("+"), sym("cur"), 16],
                            vec![sym("+"), sym("wv"), 11],
                            sym("n"),
                            sym("sc64"),
                            vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vec_dot",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 0],
                                248
                            ],
                            88
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("wa")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 5]], 0],
                                248
                            ],
                            88
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("wb")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("na"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 8]
                        ],
                        vec![
                            sym("nb"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 5]], 8]
                        ]
                    ],
                    vec![sym("if"), vec![sym("!="), sym("na"), sym("nb")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("na"), 1]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("has_avx"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                            ],
                            vec![sym("acc"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("na"), 32768],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("ch"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("na"), 2], -16]],
                                    vec![
                                        sym("c0"),
                                        sym("f64"),
                                        vec![sym("call"), "rt_w1d_f32_red_chunk", sym("a"), sym("b"), 0, sym("ch"), sym("has_avx"), 1]
                                    ],
                                    vec![
                                        sym("c1"),
                                        sym("f64"),
                                        vec![
                                            sym("call"),
                                            "rt_w1d_f32_red_chunk",
                                            sym("a"),
                                            sym("b"),
                                            sym("ch"),
                                            sym("ch"),
                                            sym("has_avx"),
                                            1
                                        ]
                                    ],
                                    vec![
                                        sym("c2"),
                                        sym("f64"),
                                        vec![
                                            sym("call"),
                                            "rt_w1d_f32_red_chunk",
                                            sym("a"),
                                            sym("b"),
                                            vec![sym("*"), sym("ch"), 2],
                                            sym("ch"),
                                            sym("has_avx"),
                                            1
                                        ]
                                    ],
                                    vec![sym("s3"), sym("i64"), vec![sym("*"), sym("ch"), 3]],
                                    vec![
                                        sym("c3"),
                                        sym("f64"),
                                        vec![
                                            sym("call"),
                                            "rt_w1d_f32_red_chunk",
                                            sym("a"),
                                            sym("b"),
                                            sym("s3"),
                                            vec![sym("-"), sym("na"), sym("s3")],
                                            sym("has_avx"),
                                            1
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("acc"),
                                    vec![sym("fadd"), vec![sym("fadd"), sym("c0"), sym("c1")], vec![sym("fadd"), sym("c2"), sym("c3")]]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("acc"),
                                vec![sym("call"), "rt_w1d_f32_red_chunk", sym("a"), sym("b"), 0, sym("na"), sym("has_avx"), 1]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_f64_box", sym("acc")]
                    ]
                ]
            ]
        ],
        vec![sym("routine"), "rt_b_i32_vecp", sym("vecp"), 184],
        vec![sym("routine"), "rt_b_i32_vec_len", sym("len"), 184, "rt_w1d_err_not_i32v_val"],
        vec![
            sym("routine"),
            "rt_w1d_i32_vec_make_slow",
            sym("make32-slow"),
            vec![sym("and"), vec![sym("call"), "rt_w1d_val_to_i32", sym("init")], 4294967295],
            184
        ]
    ]
}

/// Part 9 of Group D packed vector routines: `rt_b_i32_vec_make` .. `rt_b_i32_vec_add` (11 routines).
// local
fn xa_air_rt_w1d_pvec_p09() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_i32_vec_make",
            vec![vec![sym("n_v"), sym("val")], vec![sym("init"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("n_v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wn"), 7], 0],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("n"), sym("i64"), vec![sym("sar"), sym("wn"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("n"), 134217724],
                        vec![sym("tailcall"), "rt_w1d_err_vsz_val", 134217724]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("init")]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("tailcall"), "rt_w1d_i32_vec_make_slow", sym("n"), vec![sym("i64->val"), sym("wi")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("wi"), 7], 6],
                                vec![sym("tailcall"), "rt_w1d_err_i32_rng_val"],
                                vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("iv"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<"), sym("iv"), -2147483648], vec![sym(">"), sym("iv"), 2147483647]],
                                vec![sym("tailcall"), "rt_w1d_err_i32_rng_val"]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("totb"),
                                        sym("i64"),
                                        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8]
                                    ],
                                    vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                                    vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                                    vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("u<"), sym("nxt"), sym("cur")], vec![sym("u>"), sym("nxt"), sym("lim")]],
                                    vec![sym("tailcall"), "rt_w1d_i32_vec_make_slow", sym("n"), vec![sym("i64->val"), sym("wi")]]
                                ],
                                vec![sym("hp-set"), sym("nxt")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                                        vec![sym("u32"), sym("i64"), vec![sym("and"), sym("iv"), 4294967295]],
                                        vec![sym("w64"), sym("i64"), vec![sym("or"), sym("u32"), vec![sym("shl"), sym("u32"), 32]]],
                                        vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]],
                                        vec![sym("nw"), sym("i64"), vec![sym("shr"), sym("n"), 1]]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184]],
                                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("n"), 1], 0],
                                        vec![sym("store"), sym("i64"), sym("dp"), vec![sym("shl"), sym("nw"), 3], sym("u32")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("nw"), 24],
                                        vec![
                                            sym("tailcall"),
                                            "rt_w1x_fill64",
                                            sym("dp"),
                                            sym("nw"),
                                            sym("w64"),
                                            vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("q"), sym("i64"), sym("nw")]],
                                        vec![
                                            sym("while"),
                                            vec![sym(">="), sym("q"), 4],
                                            vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                            vec![sym("store"), sym("i64"), sym("dp"), 8, sym("w64")],
                                            vec![sym("store"), sym("i64"), sym("dp"), 16, sym("w64")],
                                            vec![sym("store"), sym("i64"), sym("dp"), 24, sym("w64")],
                                            vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                                            vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 4]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym(">"), sym("q"), 0],
                                            vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                            vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 8]],
                                            vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                        ]
                                    ],
                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i32_vec_from_list",
            sym("from-list-z"),
            134217724,
            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 4]], 7], -8],
            184,
            sym("iv"),
            sym("i32"),
            vec![sym("trunc"), sym("i32"), vec![sym("call"), "rt_w1d_val_to_i32", sym("el")]],
            4
        ],
        vec![
            sym("routine"),
            "rt_b_i32_vec_ref",
            sym("ref"),
            "rt_w1d_err_not_i32v_val",
            184,
            vec![
                sym("ret"),
                vec![
                    sym("fix-word"),
                    vec![
                        sym("shl"),
                        vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ov"), sym("i"), 4, 11]],
                        3
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i32_vec_set_slow",
            sym("set-slow"),
            vec![sym("iv"), sym("i32")],
            sym("let"),
            vec![
                vec![
                    sym("n"),
                    sym("i64"),
                    vec![
                        sym("load"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                        8
                    ]
                ]
            ],
            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8],
            184,
            sym("i32"),
            4,
            sym("iv")
        ],
        vec![
            sym("routine"),
            "rt_b_i32_vec_set",
            sym("set-int"),
            "rt_w1d_err_not_i32v_val",
            184,
            "rt_w1d_err_i32_rng_val",
            sym("iv"),
            vec![sym("!="), vec![sym("sext"), sym("i64"), vec![sym("trunc"), sym("i32"), sym("iv")]], sym("iv")],
            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8],
            sym("i32"),
            4,
            "rt_w1d_i32_vec_set_slow"
        ],
        vec![
            sym("routine"),
            "rt_fbip_i32_vec_set",
            sym("fbip-int"),
            "rt_b_i32_vec_set",
            "rt_w1d_err_not_i32v_val",
            184,
            "rt_w1d_err_i32_rng_val",
            sym("iv"),
            vec![sym("!="), vec![sym("sext"), sym("i64"), vec![sym("trunc"), sym("i32"), sym("iv")]], sym("iv")],
            sym("i32"),
            4
        ],
        vec![
            sym("routine"),
            "rt_w1d_i32_sum_lanes",
            vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ],
                        vec![sym("tailcall"), "rt_w1x_i32_sum_avx", sym("p"), sym("n")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("c"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                            vec![sym("i"), sym("i64"), 0],
                            vec![sym("n4"), sym("i64"), vec![sym("and"), sym("n"), -4]],
                            vec![sym("s"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("n4")],
                            vec![
                                sym("set!"),
                                sym("s"),
                                vec![
                                    sym("+"),
                                    sym("s"),
                                    vec![
                                        sym("+"),
                                        vec![
                                            sym("+"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("c"), sym("i"), 4, 0]],
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("c"), sym("i"), 4, 4]]
                                        ],
                                        vec![
                                            sym("+"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("c"), sym("i"), 4, 8]],
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("c"), sym("i"), 4, 12]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 4]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![
                                sym("set!"),
                                sym("s"),
                                vec![
                                    sym("+"),
                                    sym("s"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("c"), sym("i"), 4, 0]]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![sym("ret"), sym("s")]
                    ]
                ],
                vec![sym("aarch64"), vec![sym("tailcall"), "rt_w1x_i32_sum_avx", sym("p"), sym("n")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("c"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                            vec![sym("i"), sym("i64"), 0],
                            vec![sym("n4"), sym("i64"), vec![sym("and"), sym("n"), -4]],
                            vec![sym("s"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("n4")],
                            vec![
                                sym("set!"),
                                sym("s"),
                                vec![
                                    sym("+"),
                                    sym("s"),
                                    vec![
                                        sym("+"),
                                        vec![
                                            sym("+"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("c"), sym("i"), 4, 0]],
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("c"), sym("i"), 4, 4]]
                                        ],
                                        vec![
                                            sym("+"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("c"), sym("i"), 4, 8]],
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("c"), sym("i"), 4, 12]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 4]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![
                                sym("set!"),
                                sym("s"),
                                vec![
                                    sym("+"),
                                    sym("s"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("c"), sym("i"), 4, 0]]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![sym("ret"), sym("s")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i32_vec_sum",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                            184
                        ],
                        vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("w")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("n"), 1]]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_i64_to_val",
                            vec![
                                sym("call"),
                                "rt_w1d_i32_sum_lanes",
                                vec![sym("+"), vec![sym("val->i64"), sym("v")], 11],
                                sym("n")
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i32_add_lanes",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("pa"), sym("i64")],
                vec![sym("pb"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("res"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ],
                        vec![sym("tailcall"), "rt_w1x_i32_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n"), sym("res")]
                    ],
                    vec![sym("tailcall"), "rt_w1x_i32_add_avx", sym("dp"), sym("pa"), sym("pb"), sym("n"), sym("res")]
                ],
                vec![
                    sym("aarch64"),
                    vec![sym("tailcall"), "rt_w1x_i32_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n"), sym("res")]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                            vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("pa")]],
                            vec![sym("y"), sym("ptr"), vec![sym("i64->ptr"), sym("pb")]],
                            vec![sym("i"), sym("i64"), 0],
                            vec![sym("n2"), sym("i64"), vec![sym("and"), sym("n"), -2]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("n2")],
                            vec![
                                sym("storex"),
                                sym("i32"),
                                sym("d"),
                                sym("i"),
                                4,
                                0,
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("+"),
                                        vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 0]],
                                        vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 0]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("storex"),
                                sym("i32"),
                                sym("d"),
                                sym("i"),
                                4,
                                4,
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("+"),
                                        vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 4]],
                                        vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 4]]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 2]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![
                                sym("storex"),
                                sym("i32"),
                                sym("d"),
                                sym("i"),
                                4,
                                0,
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("+"),
                                        vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 0]],
                                        vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 0]]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i32_vec_add_slow",
            sym("add32-slow"),
            "rt_err_i32add_len",
            184,
            "rt_w1d_i32_add_lanes"
        ],
        vec![
            sym("routine"),
            "rt_b_i32_vec_add",
            sym("ew-fast-32"),
            184,
            "rt_w1d_err_not_i32v_val",
            "rt_w1d_i32_vec_add_slow",
            "rt_w1d_i32_add_lanes"
        ]
    ]
}

/// Part 10 of Group D packed vector routines: `rt_w1d_i32_dot_lanes` .. `rt_w1d_u8_vec_set_slow` (9 routines).
// local
fn xa_air_rt_w1d_pvec_p10() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w1d_i32_dot_lanes",
        vec![vec![sym("pa"), sym("i64")], vec![sym("pb"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("i64"), sym("i64")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("pa")]],
                vec![sym("y"), sym("ptr"), vec![sym("i64->ptr"), sym("pb")]],
                vec![sym("i"), sym("i64"), 0],
                vec![sym("n8"), sym("i64"), vec![sym("and"), sym("n"), -8]],
                vec![sym("sh"), sym("i64"), 0],
                vec![sym("sl"), sym("i64"), 0],
                vec![sym("rsum"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("n8")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("q"), sym("i64"), 0],
                        vec![
                            sym("p"),
                            sym("i64"),
                            vec![
                                sym("*"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 0]],
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 0]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("sar"), sym("p"), 3]]],
                    vec![sym("set!"), sym("rsum"), vec![sym("+"), sym("rsum"), vec![sym("and"), sym("p"), 7]]],
                    vec![
                        sym("set!"),
                        sym("p"),
                        vec![
                            sym("*"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 4]],
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 4]]
                        ]
                    ],
                    vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("sar"), sym("p"), 3]]],
                    vec![sym("set!"), sym("rsum"), vec![sym("+"), sym("rsum"), vec![sym("and"), sym("p"), 7]]],
                    vec![
                        sym("set!"),
                        sym("p"),
                        vec![
                            sym("*"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 8]],
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 8]]
                        ]
                    ],
                    vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("sar"), sym("p"), 3]]],
                    vec![sym("set!"), sym("rsum"), vec![sym("+"), sym("rsum"), vec![sym("and"), sym("p"), 7]]],
                    vec![
                        sym("set!"),
                        sym("p"),
                        vec![
                            sym("*"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 12]],
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 12]]
                        ]
                    ],
                    vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("sar"), sym("p"), 3]]],
                    vec![sym("set!"), sym("rsum"), vec![sym("+"), sym("rsum"), vec![sym("and"), sym("p"), 7]]],
                    vec![
                        sym("set!"),
                        sym("p"),
                        vec![
                            sym("*"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 16]],
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 16]]
                        ]
                    ],
                    vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("sar"), sym("p"), 3]]],
                    vec![sym("set!"), sym("rsum"), vec![sym("+"), sym("rsum"), vec![sym("and"), sym("p"), 7]]],
                    vec![
                        sym("set!"),
                        sym("p"),
                        vec![
                            sym("*"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 20]],
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 20]]
                        ]
                    ],
                    vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("sar"), sym("p"), 3]]],
                    vec![sym("set!"), sym("rsum"), vec![sym("+"), sym("rsum"), vec![sym("and"), sym("p"), 7]]],
                    vec![
                        sym("set!"),
                        sym("p"),
                        vec![
                            sym("*"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 24]],
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 24]]
                        ]
                    ],
                    vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("sar"), sym("p"), 3]]],
                    vec![sym("set!"), sym("rsum"), vec![sym("+"), sym("rsum"), vec![sym("and"), sym("p"), 7]]],
                    vec![
                        sym("set!"),
                        sym("p"),
                        vec![
                            sym("*"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 28]],
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 28]]
                        ]
                    ],
                    vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("sar"), sym("p"), 3]]],
                    vec![sym("set!"), sym("rsum"), vec![sym("+"), sym("rsum"), vec![sym("and"), sym("p"), 7]]],
                    vec![sym("set!"), sym("sh"), vec![sym("+"), sym("sh"), vec![sym("sar"), sym("q"), 29]]],
                    vec![
                        sym("set!"),
                        sym("sl"),
                        vec![sym("+"), sym("sl"), vec![sym("shl"), vec![sym("and"), sym("q"), 536870911], 3]]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("qt"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("p"),
                                sym("i64"),
                                vec![
                                    sym("*"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("x"), sym("i"), 4, 0]],
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("y"), sym("i"), 4, 0]]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("qt"), vec![sym("+"), sym("qt"), vec![sym("sar"), sym("p"), 3]]],
                        vec![sym("set!"), sym("rsum"), vec![sym("+"), sym("rsum"), vec![sym("and"), sym("p"), 7]]]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("set!"), sym("sh"), vec![sym("+"), sym("sh"), vec![sym("sar"), sym("qt"), 29]]],
                vec![
                    sym("set!"),
                    sym("sl"),
                    vec![
                        sym("+"),
                        sym("sl"),
                        vec![sym("+"), vec![sym("shl"), vec![sym("and"), sym("qt"), 536870911], 3], sym("rsum")]
                    ]
                ]
            ],
            vec![sym("ret"), sym("sh"), sym("sl")]
        ]
    ], vec![
        sym("routine"),
        "rt_b_i32_vec_dot",
        vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 0],
                            248
                        ],
                        184
                    ]
                ],
                vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wa")]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 5]], 0],
                            248
                        ],
                        184
                    ]
                ],
                vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wb")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("na"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 5]], 8]
                    ],
                    vec![
                        sym("nb"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 5]], 8]
                    ]
                ],
                vec![sym("if"), vec![sym("!="), sym("na"), sym("nb")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("na"), 1]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("sh"), sym("i64")], vec![sym("sl"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_w1d_i32_dot_lanes",
                        vec![sym("+"), vec![sym("val->i64"), sym("a")], 11],
                        vec![sym("+"), vec![sym("val->i64"), sym("b")], 11],
                        sym("na")
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("lo"), sym("i64"), vec![sym("+"), vec![sym("shl"), sym("sh"), 32], sym("sl")]],
                            vec![
                                sym("hi"),
                                sym("i64"),
                                vec![
                                    sym("+"),
                                    vec![sym("sar"), sym("sh"), 32],
                                    vec![sym("if"), vec![sym("u<"), sym("lo"), sym("sl")], 1, 0]
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1d_i128_to_val", sym("lo"), sym("hi")]
                    ]
                ]
            ]
        ]
    ], vec![sym("routine"), "rt_b_u8_vecp", sym("vecp"), 248], vec![sym("routine"), "rt_b_u8_vec_len", sym("len"), 248, "rt_w1d_err_not_u8v_val"], vec![
        sym("routine"),
        "rt_w1d_u8_vec_make_slow",
        vec![vec![sym("n"), sym("i64")], vec![sym("init"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 3], 1]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("bv"),
                    sym("i8"),
                    vec![sym("trunc"), sym("i8"), vec![sym("call"), "rt_w1d_val_to_u8", sym("init")]]
                ],
                vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 7], -8]],
                vec![
                    sym("a64"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">="), sym("n"), 512],
                            vec![sym("<="), sym("n"), 65536],
                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                        ],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("ap"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">="), sym("n"), 256],
                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                        ],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("xtra"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("a64"), 0],
                        72,
                        vec![sym("if"), vec![sym("!="), sym("ap"), 0], 40, 0]
                    ]
                ],
                vec![sym("p0"), sym("i64"), vec![sym("call"), "rt_alloc", vec![sym("+"), sym("totb"), sym("xtra")]]],
                vec![sym("am"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("a64"), 0], 64, 32]],
                vec![
                    sym("rem"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("ap"), 0], vec![sym("=="), vec![sym("and"), sym("p0"), 7], 0]],
                        vec![sym("and"), vec![sym("+"), sym("p0"), 16], vec![sym("-"), sym("am"), 1]],
                        0
                    ]
                ],
                vec![
                    sym("pad"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("rem"), 0],
                        0,
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rem"), vec![sym("-"), sym("am"), 8]],
                            vec![sym("+"), sym("am"), 8],
                            vec![sym("-"), sym("am"), sym("rem")]
                        ]
                    ]
                ],
                vec![
                    sym("tail"),
                    sym("i64"),
                    vec![sym("if"), vec![sym("!="), sym("ap"), 0], vec![sym("-"), sym("xtra"), sym("pad")], 0]
                ],
                vec![sym("p"), sym("i64"), vec![sym("+"), sym("p0"), sym("pad")]],
                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("pad"), 0],
                vec![
                    sym("let"),
                    vec![vec![sym("fp"), sym("ptr"), vec![sym("i64->ptr"), sym("p0")]]],
                    vec![sym("store"), sym("i64"), sym("fp"), 0, vec![sym("or"), vec![sym("shl"), sym("pad"), 8], 248]],
                    vec![sym("store"), sym("i64"), sym("fp"), 8, 0]
                ]
            ],
            vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248]],
            vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
            vec![
                sym("if"),
                vec![sym("!="), sym("tail"), 0],
                vec![
                    sym("let"),
                    vec![vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("totb")]]]],
                    vec![sym("store"), sym("i64"), sym("tp"), 0, vec![sym("or"), vec![sym("shl"), sym("tail"), 8], 248]],
                    vec![sym("store"), sym("i64"), sym("tp"), 8, 0]
                ]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("n"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("w64"),
                            sym("i64"),
                            vec![sym("*"), vec![sym("zext"), sym("i64"), sym("bv")], 72340172838076673]
                        ],
                        vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]]],
                        vec![sym("nw"), sym("i64"), vec![sym("shr"), sym("n"), 3]],
                        vec![sym("rem"), sym("i64"), vec![sym("and"), sym("n"), 7]]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("rem"), 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("dp"),
                            vec![sym("shl"), sym("nw"), 3],
                            vec![
                                sym("and"),
                                sym("w64"),
                                vec![sym("-"), vec![sym("shl"), 1, vec![sym("shl"), sym("rem"), 3]], 1]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("nw"), 24],
                        vec![
                            sym("tailcall"),
                            "rt_w1x_fill64",
                            sym("dp"),
                            sym("nw"),
                            sym("w64"),
                            vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]
                        ]
                    ],
                    vec![sym("memset"), sym("dp"), sym("bv"), sym("n")]
                ]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
        ]
    ], vec![sym("routine"), "rt_b_u8_vec_make", vec![vec![sym("n_v"), sym("val")], vec![sym("init"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![sym("let"), vec![vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("n_v")]]], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), sym("wn"), 7], 0],
        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], vec![
        sym("let"),
        vec![vec![sym("n"), sym("i64"), vec![sym("sar"), sym("wn"), 3]]],
        vec![
            sym("if"),
            vec![sym("u>"), sym("n"), 268435456],
            vec![sym("tailcall"), "rt_w1d_err_vsz_val", 268435456]
        ],
        vec![
            sym("let"),
            vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("init")]]],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_w1d_u8_vec_make_slow", sym("n"), vec![sym("i64->val"), sym("wi")]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), sym("wi"), 7], 6],
                    vec![sym("tailcall"), "rt_w1d_err_u8_rng_val"],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("bv"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]],
                vec![sym("if"), vec![sym("u>"), sym("bv"), 255], vec![sym("tailcall"), "rt_w1d_err_u8_rng_val"]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 7], -8]],
                        vec![sym("cur0"), sym("i64"), vec![sym("hp-get")]],
                        vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                        vec![
                            sym("a64"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">="), sym("n"), 512], vec![sym("<="), sym("n"), 65536]],
                                1,
                                0
                            ]
                        ],
                        vec![sym("am"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("a64"), 0], 64, 32]],
                        vec![
                            sym("rem"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym(">="), sym("n"), 256],
                                    vec![sym("=="), vec![sym("and"), sym("cur0"), 7], 0]
                                ],
                                vec![sym("and"), vec![sym("+"), sym("cur0"), 16], vec![sym("-"), sym("am"), 1]],
                                0
                            ]
                        ],
                        vec![
                            sym("pad"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("rem"), 0],
                                0,
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("rem"), vec![sym("-"), sym("am"), 8]],
                                    vec![sym("+"), sym("am"), 8],
                                    vec![sym("-"), sym("am"), sym("rem")]
                                ]
                            ]
                        ],
                        vec![sym("cur"), sym("i64"), vec![sym("+"), sym("cur0"), sym("pad")]],
                        vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u<"), sym("cur"), sym("cur0")],
                            vec![sym("u<"), sym("nxt"), sym("cur")],
                            vec![sym("u>"), sym("nxt"), sym("lim")]
                        ],
                        vec![sym("tailcall"), "rt_w1d_u8_vec_make_slow", sym("n"), vec![sym("i64->val"), sym("wi")]]
                    ],
                    vec![sym("hp-set"), sym("nxt")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("pad"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("fp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur0")]]],
                            vec![sym("store"), sym("i64"), sym("fp"), 0, vec![sym("or"), vec![sym("shl"), sym("pad"), 8], 248]],
                            vec![sym("store"), sym("i64"), sym("fp"), 8, 0]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248]],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("n"), 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("w64"), sym("i64"), vec![sym("*"), sym("bv"), 72340172838076673]],
                                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]],
                                    vec![sym("nw"), sym("i64"), vec![sym("shr"), sym("n"), 3]],
                                    vec![sym("rem"), sym("i64"), vec![sym("and"), sym("n"), 7]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("rem"), 0],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("dp"),
                                        vec![sym("shl"), sym("nw"), 3],
                                        vec![
                                            sym("and"),
                                            sym("w64"),
                                            vec![sym("-"), vec![sym("shl"), 1, vec![sym("shl"), sym("rem"), 3]], 1]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("nw"), 24],
                                    vec![
                                        sym("tailcall"),
                                        "rt_w1x_fill64",
                                        sym("dp"),
                                        sym("nw"),
                                        sym("w64"),
                                        vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("q"), sym("i64"), sym("nw")]],
                                    vec![
                                        sym("while"),
                                        vec![sym(">="), sym("q"), 4],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 8, sym("w64")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 16, sym("w64")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 24, sym("w64")],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                                        vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 4]]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym(">"), sym("q"), 0],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 8]],
                                        vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                    ]
                ]
            ]
        ]
    ]]], vec![
        sym("routine"),
        "rt_b_u8_vec_from_list",
        sym("from-list-z"),
        268435456,
        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 7], -8],
        248,
        sym("bv"),
        sym("i8"),
        vec![sym("trunc"), sym("i8"), vec![sym("call"), "rt_w1d_val_to_u8", sym("el")]],
        1
    ], vec![
        sym("routine"),
        "rt_b_u8_vec_ref",
        sym("ref"),
        "rt_w1d_err_not_u8v_val",
        248,
        vec![
            sym("ret"),
            vec![
                sym("fix-word"),
                vec![
                    sym("shl"),
                    vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i8"), sym("ov"), sym("i"), 1, 11]],
                    3
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_u8_vec_set_slow",
        sym("set-slow"),
        vec![sym("bv"), sym("i8")],
        sym("let"),
        vec![
            vec![
                sym("n"),
                sym("i64"),
                vec![
                    sym("load"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                    8
                ]
            ]
        ],
        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 7], -8],
        248,
        sym("i8"),
        1,
        sym("bv")
    ]]
}

/// Part 11 of Group D packed vector routines: `rt_b_u8_vec_set` .. `rt_w1d_u8_vec_find_full` (11 routines).
// local
fn xa_air_rt_w1d_pvec_p11() -> Val {
    vec![vec![
        sym("routine"),
        "rt_b_u8_vec_set",
        sym("set-int"),
        "rt_w1d_err_not_u8v_val",
        248,
        "rt_w1d_err_u8_rng_val",
        sym("bv"),
        vec![sym("u>"), sym("bv"), 255],
        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 7], -8],
        sym("i8"),
        1,
        "rt_w1d_u8_vec_set_slow"
    ], vec![
        sym("routine"),
        "rt_fbip_u8_vec_set",
        sym("fbip-int"),
        "rt_b_u8_vec_set",
        "rt_w1d_err_not_u8v_val",
        248,
        "rt_w1d_err_u8_rng_val",
        sym("bv"),
        vec![sym("u>"), sym("bv"), 255],
        sym("i8"),
        1
    ], vec![
        sym("routine"),
        "rt_w1d_u8_copy_str_alloc",
        vec![
            vec![sym("v"), sym("val")],
            vec![sym("i"), sym("i64")],
            vec![sym("s"), sym("val")],
            vec![sym("n"), sym("i64")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("len"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("v")]], 3]
                ],
                vec![sym("total"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("len"), 23], -8]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("total"), 6]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("obj"), sym("i64"), vec![sym("call"), "rt_alloc", sym("total")]],
                    vec![sym("src"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]]
                ],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 8]],
                    vec![sym("i64->ptr"), vec![sym("+"), sym("src"), 8]],
                    vec![sym("-"), sym("total"), 8]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("obj")],
                    0,
                    vec![sym("or"), vec![sym("shl"), sym("total"), 8], 248]
                ],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("obj"), 16], sym("i")]],
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14]],
                    sym("n")
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("obj"), 5]]]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_u8_copy_str",
        vec![
            vec![sym("v"), sym("val")],
            vec![sym("off"), sym("val")],
            vec![sym("s"), sym("val")],
            vec![sym("affine"), sym("i64")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("vw"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("vw"), 7], 5],
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("vw")], -5], 248],
                        248
                    ]
                ],
                vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("vw")]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0],
                vec![sym("tailcall"), "rt_prim_oob_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                    vec![sym("len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("vw")], 3]],
                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u>"), sym("i"), sym("len")],
                        vec![sym("u>"), sym("n"), vec![sym("-"), sym("len"), sym("i")]]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret"), vec![sym("i64->val"), sym("vw")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("affine"), 0],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_u8_copy_str_alloc",
                        vec![sym("i64->val"), sym("vw")],
                        sym("i"),
                        vec![sym("i64->val"), sym("ws")],
                        sym("n")
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("-"), sym("vw"), 5]],
                        vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                        vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]],
                        vec![
                            sym("lo"),
                            sym("i64"),
                            vec![sym("select"), vec![sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![
                                sym("or"),
                                vec![sym("u<"), sym("obj"), sym("lo")],
                                vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("nursery-end")]]
                            ],
                            vec![
                                sym("or"),
                                vec![sym("!="), sym("ab"), 0],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![
                                    sym("and"),
                                    vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 0],
                                    vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 3]
                                ],
                                vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                                vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                            ]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_u8_copy_str_alloc",
                            vec![sym("i64->val"), sym("vw")],
                            sym("i"),
                            vec![sym("i64->val"), sym("ws")],
                            sym("n")
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("dp"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("vw"), 11], sym("i")]],
                        vec![sym("sp"), sym("i64"), vec![sym("+"), sym("ws"), 14]]
                    ],
                    vec![
                        sym("impl"),
                        vec![
                            sym("x86-64"),
                            vec![
                                sym("if"),
                                vec![sym("u<="), sym("n"), 64],
                                vec![
                                    sym("tailcall"),
                                    "rt_w1f_u8_copy_short",
                                    vec![sym("i64->val"), sym("vw")],
                                    sym("dp"),
                                    sym("sp"),
                                    sym("n")
                                ],
                                vec![
                                    sym("tailcall"),
                                    "rt_w1f_u8_copy_avx_ret",
                                    vec![sym("i64->val"), sym("vw")],
                                    sym("dp"),
                                    sym("sp"),
                                    sym("n")
                                ]
                            ]
                        ],
                        vec![
                            sym("aarch64"),
                            vec![
                                sym("if"),
                                vec![sym("u<="), sym("n"), 64],
                                vec![
                                    sym("tailcall"),
                                    "rt_w1f_u8_copy_short",
                                    vec![sym("i64->val"), sym("vw")],
                                    sym("dp"),
                                    sym("sp"),
                                    sym("n")
                                ],
                                vec![
                                    sym("tailcall"),
                                    "rt_w1f_u8_copy_avx_ret",
                                    vec![sym("i64->val"), sym("vw")],
                                    sym("dp"),
                                    sym("sp"),
                                    sym("n")
                                ]
                            ]
                        ],
                        vec![
                            sym("portable"),
                            vec![
                                sym("progn"),
                                vec![sym("memcpy"), vec![sym("i64->ptr"), sym("dp")], vec![sym("i64->ptr"), sym("sp")], sym("n")],
                                vec![sym("ret"), vec![sym("i64->val"), sym("vw")]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_u8_vec_copy_str",
        vec![vec![sym("v"), sym("val")], vec![sym("off"), sym("val")], vec![sym("s"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![sym("tailcall"), "rt_w1d_u8_copy_str", sym("v"), sym("off"), sym("s"), 0]
    ], vec![
        sym("routine"),
        "rt_fbip_u8_vec_copy_str",
        vec![vec![sym("v"), sym("val")], vec![sym("off"), sym("val")], vec![sym("s"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![sym("tailcall"), "rt_w1d_u8_copy_str", sym("v"), sym("off"), sym("s"), 1]
    ], vec![
        sym("routine"),
        "rt_w1d_u8_sum_lanes",
        vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("c"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                vec![sym("m0f"), sym("i64"), vec![sym("or"), 71777214294589695, vec![sym("and"), sym("n"), 0]]],
                vec![sym("nq"), sym("i64"), vec![sym("shr"), sym("n"), 5]],
                vec![sym("tot"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("nq"), 0],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("blk"), sym("i64"), vec![sym("if"), vec![sym("u<"), sym("nq"), 64], sym("nq"), 64]],
                        vec![sym("ln0"), sym("i64"), 0],
                        vec![sym("ln1"), sym("i64"), 0]
                    ],
                    vec![sym("set!"), sym("nq"), vec![sym("-"), sym("nq"), sym("blk")]],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("blk"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), sym("c"), 0]]],
                            vec![
                                sym("set!"),
                                sym("ln0"),
                                vec![
                                    sym("+"),
                                    sym("ln0"),
                                    vec![
                                        sym("+"),
                                        vec![sym("and"), sym("w"), sym("m0f")],
                                        vec![sym("and"), vec![sym("shr"), sym("w"), 8], sym("m0f")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), sym("c"), 8]]],
                            vec![
                                sym("set!"),
                                sym("ln0"),
                                vec![
                                    sym("+"),
                                    sym("ln0"),
                                    vec![
                                        sym("+"),
                                        vec![sym("and"), sym("w"), sym("m0f")],
                                        vec![sym("and"), vec![sym("shr"), sym("w"), 8], sym("m0f")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), sym("c"), 16]]],
                            vec![
                                sym("set!"),
                                sym("ln1"),
                                vec![
                                    sym("+"),
                                    sym("ln1"),
                                    vec![
                                        sym("+"),
                                        vec![sym("and"), sym("w"), sym("m0f")],
                                        vec![sym("and"), vec![sym("shr"), sym("w"), 8], sym("m0f")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), sym("c"), 24]]],
                            vec![
                                sym("set!"),
                                sym("ln1"),
                                vec![
                                    sym("+"),
                                    sym("ln1"),
                                    vec![
                                        sym("+"),
                                        vec![sym("and"), sym("w"), sym("m0f")],
                                        vec![sym("and"), vec![sym("shr"), sym("w"), 8], sym("m0f")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 32]],
                        vec![sym("set!"), sym("blk"), vec![sym("-"), sym("blk"), 1]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("a0"),
                                sym("i64"),
                                vec![
                                    sym("+"),
                                    vec![sym("and"), sym("ln0"), 281470681808895],
                                    vec![sym("and"), vec![sym("shr"), sym("ln0"), 16], 281470681808895]
                                ]
                            ],
                            vec![
                                sym("a1"),
                                sym("i64"),
                                vec![
                                    sym("+"),
                                    vec![sym("and"), sym("ln1"), 281470681808895],
                                    vec![sym("and"), vec![sym("shr"), sym("ln1"), 16], 281470681808895]
                                ]
                            ],
                            vec![sym("aa"), sym("i64"), vec![sym("+"), sym("a0"), sym("a1")]]
                        ],
                        vec![
                            sym("set!"),
                            sym("tot"),
                            vec![
                                sym("+"),
                                sym("tot"),
                                vec![sym("+"), vec![sym("and"), sym("aa"), 4294967295], vec![sym("shr"), sym("aa"), 32]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("nw"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("n"), 3], 3]],
                    vec![sym("ln"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("nw"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), sym("c"), 0]]],
                        vec![
                            sym("set!"),
                            sym("ln"),
                            vec![
                                sym("+"),
                                sym("ln"),
                                vec![
                                    sym("+"),
                                    vec![sym("and"), sym("w"), sym("m0f")],
                                    vec![sym("and"), vec![sym("shr"), sym("w"), 8], sym("m0f")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 8]],
                    vec![sym("set!"), sym("nw"), vec![sym("-"), sym("nw"), 1]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("l2"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![sym("and"), sym("ln"), 281470681808895],
                                vec![sym("and"), vec![sym("shr"), sym("ln"), 16], 281470681808895]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("tot"),
                        vec![
                            sym("+"),
                            sym("tot"),
                            vec![sym("+"), vec![sym("and"), sym("l2"), 4294967295], vec![sym("shr"), sym("l2"), 32]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("r"), sym("i64"), vec![sym("and"), sym("n"), 7]]],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("r"), 0],
                    vec![
                        sym("set!"),
                        sym("tot"),
                        vec![sym("+"), sym("tot"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("c"), 0]]]
                    ],
                    vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 1]],
                    vec![sym("set!"), sym("r"), vec![sym("-"), sym("r"), 1]]
                ]
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("tot"), 3]]]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_u8_vec_sum_sb",
        sym("sum-sb"),
        vec![sym("+"), vec![sym("shr"), sym("n"), 3], 1],
        "rt_w1d_u8_sum_lanes"
    ], vec![
        sym("routine"),
        "rt_b_u8_vec_sum",
        sym("vec-sum-fast"),
        248,
        "rt_w1d_err_not_u8v_val",
        "rt_w1d_u8_vec_sum_sb",
        "rt_w1d_u8_sum_lanes"
    ], vec![
        sym("routine"),
        "rt_b_u8_vec_find",
        vec![vec![sym("v"), sym("val")], vec![sym("bv"), sym("val")], vec![sym("start"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("bv")]],
                vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("start")]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("!="), vec![sym("and"), sym("wb"), 7], 0],
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 0],
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                ],
                vec![sym("tailcall"), "rt_w1d_u8_vec_find_full", sym("v"), sym("bv"), sym("start")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]],
                    vec![sym("target"), sym("i64"), vec![sym("sar"), sym("wb"), 3]],
                    vec![sym("si"), sym("i64"), vec![sym("sar"), sym("ws"), 3]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                            248
                        ],
                        vec![sym("u>"), sym("target"), 255]
                    ],
                    vec![sym("tailcall"), "rt_w1d_u8_vec_find_full", sym("v"), sym("bv"), sym("start")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("si"), 0], vec![sym(">"), sym("si"), sym("n")]],
                        vec![sym("tailcall"), "rt_w1d_u8_vec_find_full", sym("v"), sym("bv"), sym("start")]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_find_byte_words",
                        vec![sym("i64->ptr"), vec![sym("+"), sym("ov"), 16]],
                        sym("si"),
                        sym("n"),
                        sym("target")
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_u8_vec_find_full",
        vec![vec![sym("v"), sym("val")], vec![sym("bv"), sym("val")], vec![sym("start"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_u8v", sym("w")], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                        248
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_u8v", sym("w")], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("target"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_u8", sym("bv")]],
                        vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("start")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("n"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                    8
                                ]
                            ],
                            vec![sym("si"), sym("i64"), vec![sym("sar"), sym("ws"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("si"), 0], vec![sym(">"), sym("si"), sym("n")]],
                            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![
                                sym("call-void"),
                                "rt_w1d_sb_charge",
                                vec![sym("+"), vec![sym("shr"), vec![sym("-"), sym("n"), sym("si")], 3], 1]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("idx"),
                                    sym("i64"),
                                    vec![
                                        sym("call"),
                                        "rt_w1d_find_byte_raw",
                                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5], 16],
                                        sym("n"),
                                        sym("si"),
                                        sym("target")
                                    ]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("idx"), 3]]]
                        ]
                    ]
                ]
            ]
        ]
    ]]
}

/// Part 12 of Group D packed vector routines: `rt_w1d_i32_filter_write` .. `rt_b_i32_vec_filter_range` (3 routines).
// local
fn xa_air_rt_w1d_pvec_p12() -> Val {
    vec![vec![sym("routine"), "rt_w1d_i32_filter_write", vec![
        vec![sym("vp"), sym("ptr")],
        vec![sym("dst"), sym("ptr")],
        vec![sym("lo"), sym("i64")],
        vec![sym("hi"), sym("i64")],
        vec![sym("min_v"), sym("i64")],
        vec![sym("span"), sym("i64")],
        vec![sym("k_lim"), sym("i64")]
    ], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard")], vec![
        sym("impl"),
        vec![
            sym("x86-64"),
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                    0
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1x_i32_filter_write_avx",
                    sym("vp"),
                    sym("dst"),
                    sym("lo"),
                    sym("hi"),
                    sym("min_v"),
                    vec![sym("+"), sym("min_v"), sym("span")],
                    sym("k_lim")
                ]
            ]
        ],
        vec![
            sym("aarch64"),
            vec![
                sym("tailcall"),
                "rt_w1x_i32_filter_write_avx",
                sym("vp"),
                sym("dst"),
                sym("lo"),
                sym("hi"),
                sym("min_v"),
                vec![sym("+"), sym("min_v"), sym("span")],
                sym("k_lim")
            ]
        ]
    ], vec![
        sym("let"),
        vec![
            vec![sym("i"), sym("i64"), sym("lo")],
            vec![sym("lim4"), sym("i64"), vec![sym("-"), sym("hi"), 3]],
            vec![sym("k"), sym("i64"), 0]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("i"), sym("lim4")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("m0"),
                        sym("i64"),
                        vec![
                            sym("select"),
                            vec![
                                sym("u<="),
                                vec![
                                    sym("-"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 0]],
                                    sym("min_v")
                                ],
                                sym("span")
                            ],
                            1,
                            0
                        ]
                    ],
                    vec![
                        sym("m1"),
                        sym("i64"),
                        vec![
                            sym("select"),
                            vec![
                                sym("u<="),
                                vec![
                                    sym("-"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 4]],
                                    sym("min_v")
                                ],
                                sym("span")
                            ],
                            1,
                            0
                        ]
                    ],
                    vec![
                        sym("m2"),
                        sym("i64"),
                        vec![
                            sym("select"),
                            vec![
                                sym("u<="),
                                vec![
                                    sym("-"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 8]],
                                    sym("min_v")
                                ],
                                sym("span")
                            ],
                            1,
                            0
                        ]
                    ],
                    vec![
                        sym("m3"),
                        sym("i64"),
                        vec![
                            sym("select"),
                            vec![
                                sym("u<="),
                                vec![
                                    sym("-"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 12]],
                                    sym("min_v")
                                ],
                                sym("span")
                            ],
                            1,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<="), vec![sym("+"), sym("k"), 4], sym("k_lim")],
                    vec![
                        sym("progn"),
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("dst"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), sym("i")]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), sym("m0")]],
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("dst"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), sym("m1")]],
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("dst"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("i"), 2]]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), sym("m2")]],
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("dst"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("i"), 3]]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), sym("m3")]]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m0"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    0,
                                    vec![sym("trunc"), sym("i32"), sym("i")]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m1"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    0,
                                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("i"), 1]]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m2"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    0,
                                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("i"), 2]]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m3"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    0,
                                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("i"), 3]]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 4]]
            ]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("i"), sym("hi")],
            vec![
                sym("if"),
                vec![
                    sym("u<="),
                    vec![
                        sym("-"),
                        vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 0]],
                        sym("min_v")
                    ],
                    sym("span")
                ],
                vec![
                    sym("progn"),
                    vec![
                        sym("storex"),
                        sym("i32"),
                        sym("dst"),
                        sym("k"),
                        4,
                        0,
                        vec![sym("trunc"), sym("i32"), sym("i")]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ]
            ],
            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
        ],
        vec![sym("ret"), sym("k")]
    ]], vec![
        sym("routine"),
        "rt_w1d_i32_filter_count",
        vec![
            vec![sym("vp"), sym("ptr")],
            vec![sym("lo"), sym("i64")],
            vec![sym("hi"), sym("i64")],
            vec![sym("min_v"), sym("i64")],
            vec![sym("span"), sym("i64")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                        0
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1x_i32_filter_count_avx",
                        sym("vp"),
                        sym("lo"),
                        sym("hi"),
                        sym("min_v"),
                        vec![sym("+"), sym("min_v"), sym("span")]
                    ]
                ]
            ],
            vec![
                sym("aarch64"),
                vec![
                    sym("tailcall"),
                    "rt_w1x_i32_filter_count_avx",
                    sym("vp"),
                    sym("lo"),
                    sym("hi"),
                    sym("min_v"),
                    vec![sym("+"), sym("min_v"), sym("span")]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("i"), sym("i64"), sym("lo")],
                vec![sym("lim8"), sym("i64"), vec![sym("-"), sym("hi"), 7]],
                vec![sym("k"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("lim8")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("c0"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 0]],
                                            sym("min_v")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ],
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 4]],
                                            sym("min_v")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("c1"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 8]],
                                            sym("min_v")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ],
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 12]],
                                            sym("min_v")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("c2"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 16]],
                                            sym("min_v")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ],
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 20]],
                                            sym("min_v")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("c3"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 24]],
                                            sym("min_v")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ],
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 28]],
                                            sym("min_v")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("k"),
                        vec![
                            sym("+"),
                            sym("k"),
                            vec![sym("+"), vec![sym("+"), sym("c0"), sym("c1")], vec![sym("+"), sym("c2"), sym("c3")]]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("hi")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("d0"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 0]]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("k"),
                        vec![
                            sym("+"),
                            sym("k"),
                            vec![sym("select"), vec![sym("u<="), vec![sym("-"), sym("d0"), sym("min_v")], sym("span")], 1, 0]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ],
            vec![sym("ret"), sym("k")]
        ]
    ], vec![sym("routine"), "rt_b_i32_vec_filter_range", vec![
        vec![sym("v"), sym("val")],
        vec![sym("lo_v"), sym("val")],
        vec![sym("hi_v"), sym("val")],
        vec![sym("min_val"), sym("val")],
        vec![sym("max_val"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("let"), vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]]], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
        vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wv")]
    ], vec![
        sym("if"),
        vec![
            sym("!="),
            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], -5], 248],
            184
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wv")]
    ], vec![sym("let"), vec![
        vec![sym("wlo"), sym("i64"), vec![sym("val->i64"), sym("lo_v")]],
        vec![sym("whi"), sym("i64"), vec![sym("val->i64"), sym("hi_v")]],
        vec![sym("wmn"), sym("i64"), vec![sym("val->i64"), sym("min_val")]],
        vec![sym("wmx"), sym("i64"), vec![sym("val->i64"), sym("max_val")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wlo"), 7], 0],
            vec![sym("!="), vec![sym("and"), sym("whi"), 7], 0],
            vec![sym("!="), vec![sym("and"), sym("wmn"), 7], 0],
            vec![sym("!="), vec![sym("and"), sym("wmx"), 7], 0]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], vec![
        sym("let"),
        vec![
            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], 3]],
            vec![sym("lo"), sym("i64"), vec![sym("sar"), sym("wlo"), 3]],
            vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("whi"), 3]],
            vec![sym("mn"), sym("i64"), vec![sym("sar"), sym("wmn"), 3]],
            vec![sym("mx"), sym("i64"), vec![sym("sar"), sym("wmx"), 3]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("<"), sym("lo"), 0],
                vec![sym("<"), sym("hi"), sym("lo")],
                vec![sym(">"), sym("hi"), sym("n")]
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("<"), sym("mn"), -2147483648],
                vec![sym(">"), sym("mn"), 2147483647],
                vec![sym("<"), sym("mx"), -2147483648],
                vec![sym(">"), sym("mx"), 2147483647]
            ],
            vec![sym("tailcall"), "rt_w1d_err_i32_rng_val"]
        ],
        vec![
            sym("let"),
            vec![vec![sym("cnt"), sym("i64"), vec![sym("-"), sym("hi"), sym("lo")]]],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("cnt"), 5]]]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("cnt"), 0], vec![sym(">"), sym("mn"), sym("mx")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p0"), sym("i64"), vec![sym("call"), "rt_alloc", 16]],
                        vec![sym("pp0"), sym("ptr"), vec![sym("i64->ptr"), sym("p0")]]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp0"), 0, vec![sym("or"), vec![sym("shl"), 16, 8], 184]],
                    vec![sym("store"), sym("i64"), sym("pp0"), 8, 0],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p0"), 5]]]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("span"), sym("i64"), vec![sym("-"), sym("mx"), sym("mn")]]],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("cnt"), 4096],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("sbuf"), sym("ptr"), vec![sym("alloca"), 16416]],
                            vec![sym("sbuf_i"), sym("i64"), vec![sym("ptr->i64"), sym("sbuf")]],
                            vec![
                                sym("k"),
                                sym("i64"),
                                vec![
                                    sym("call"),
                                    "rt_w1d_i32_filter_write",
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("v")], 11]],
                                    sym("sbuf"),
                                    sym("lo"),
                                    sym("hi"),
                                    sym("mn"),
                                    sym("span"),
                                    4104
                                ]
                            ],
                            vec![sym("nb"), sym("i64"), vec![sym("shl"), sym("k"), 2]],
                            vec![
                                sym("totb"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("nb")], 7], -8]
                            ],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184]],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("k")],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("nb"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("p"), vec![sym("-"), sym("totb"), 8]]],
                                    0,
                                    0
                                ],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]],
                                    vec![sym("i64->ptr"), sym("sbuf_i")],
                                    sym("nb")
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("k"),
                                sym("i64"),
                                vec![
                                    sym("call"),
                                    "rt_w1d_i32_filter_count",
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("v")], 11]],
                                    sym("lo"),
                                    sym("hi"),
                                    sym("mn"),
                                    sym("span")
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("k"), 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("p0"), sym("i64"), vec![sym("call"), "rt_alloc", 16]],
                                    vec![sym("pp0"), sym("ptr"), vec![sym("i64->ptr"), sym("p0")]]
                                ],
                                vec![sym("store"), sym("i64"), sym("pp0"), 0, vec![sym("or"), vec![sym("shl"), 16, 8], 184]],
                                vec![sym("store"), sym("i64"), sym("pp0"), 8, 0],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p0"), 5]]]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("totb"),
                                    sym("i64"),
                                    vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("k"), 2]], 7], -8]
                                ],
                                vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                            ],
                            vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184]],
                            vec![sym("store"), sym("i64"), sym("pp"), 8, sym("k")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("p"), vec![sym("-"), sym("totb"), 8]]],
                                0,
                                0
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("_k2"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_w1d_i32_filter_write",
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("v")], 11]],
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]],
                                            sym("lo"),
                                            sym("hi"),
                                            sym("mn"),
                                            sym("span"),
                                            sym("k")
                                        ]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]]]]]
}

/// Part 13 of Group D packed vector routines: `rt_b_f64_vec_filter_sel` .. `rt_b_f64_vec_filter_sel` (1 routines).
// local
fn xa_air_rt_w1d_pvec_p13() -> Val {
    vec![vec![sym("routine"), "rt_b_f64_vec_filter_sel", vec![
        vec![sym("v"), sym("val")],
        vec![sym("sel"), sym("val")],
        vec![sym("op_v"), sym("val")],
        vec![sym("lo_v"), sym("val")],
        vec![sym("hi_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("let"), vec![
        vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]],
        vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("sel")]],
        vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("op_v")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], -5], 248],
                56
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wv")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], -5], 248],
                184
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("ws")]
    ], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0],
        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], vec![sym("let*"), vec![vec![sym("op"), sym("i64"), vec![sym("sar"), sym("wo"), 3]]], vec![
        sym("if"),
        vec![sym("or"), vec![sym("<"), sym("op"), 0], vec![sym(">"), sym("op"), 2]],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let*"), vec![
        vec![sym("lo"), sym("f64"), vec![sym("call"), "rt_w1d_val_to_f64", sym("lo_v")]],
        vec![sym("hi"), sym("f64"), vec![sym("call"), "rt_w1d_val_to_f64", sym("hi_v")]],
        vec![
            sym("vn"),
            sym("i64"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("v")]], 3]
        ],
        vec![
            sym("sn"),
            sym("i64"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("sel")]], 3]
        ]
    ], vec![
        sym("if"),
        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("sn"), 5]]]
    ], vec![
        sym("if"),
        vec![sym("=="), sym("sn"), 0],
        vec![
            sym("let*"),
            vec![
                vec![sym("p0"), sym("i64"), vec![sym("call"), "rt_alloc", 16]],
                vec![sym("pp0"), sym("ptr"), vec![sym("i64->ptr"), sym("p0")]]
            ],
            vec![sym("store"), sym("i64"), sym("pp0"), 0, vec![sym("or"), vec![sym("shl"), 16, 8], 184]],
            vec![sym("store"), sym("i64"), sym("pp0"), 8, 0],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p0"), 5]]]
        ]
    ], vec![sym("if"), vec![sym("<="), sym("sn"), 4096], vec![sym("let*"), vec![
        vec![sym("sbuf"), sym("ptr"), vec![sym("alloca"), 16388]],
        vec![sym("sbuf_i"), sym("i64"), vec![sym("ptr->i64"), sym("sbuf")]],
        vec![
            sym("vp"),
            sym("ptr"),
            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("v")], 11]]
        ],
        vec![
            sym("sp"),
            sym("ptr"),
            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("sel")], 11]]
        ],
        vec![sym("j"), sym("i64"), 0],
        vec![sym("lim4"), sym("i64"), vec![sym("-"), sym("sn"), 3]],
        vec![sym("k"), sym("i64"), 0]
    ], vec![
        sym("if"),
        vec![sym("=="), sym("op"), 0],
        vec![
            sym("progn"),
            vec![
                sym("while"),
                vec![sym("<"), sym("j"), sym("lim4")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("r0"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]]
                        ],
                        vec![
                            sym("r1"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 4]]
                        ],
                        vec![
                            sym("r2"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 8]]
                        ],
                        vec![
                            sym("r3"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 12]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>="), sym("r0"), sym("vn")],
                            vec![sym("u>="), sym("r1"), sym("vn")],
                            vec![sym("u>="), sym("r2"), sym("vn")],
                            vec![sym("u>="), sym("r3"), sym("vn")]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("x0"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r0"), 8, 0]],
                            vec![sym("x1"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r1"), 8, 0]],
                            vec![sym("x2"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r2"), 8, 0]],
                            vec![sym("x3"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r3"), 8, 0]]
                        ],
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("sbuf"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), sym("r0")]
                        ],
                        vec![
                            sym("set!"),
                            sym("k"),
                            vec![
                                sym("+"),
                                sym("k"),
                                vec![
                                    sym("and"),
                                    vec![sym("select"), vec![sym("f>="), sym("x0"), sym("lo")], 1, 0],
                                    vec![sym("select"), vec![sym("f<="), sym("x0"), sym("hi")], 1, 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("sbuf"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), sym("r1")]
                        ],
                        vec![
                            sym("set!"),
                            sym("k"),
                            vec![
                                sym("+"),
                                sym("k"),
                                vec![
                                    sym("and"),
                                    vec![sym("select"), vec![sym("f>="), sym("x1"), sym("lo")], 1, 0],
                                    vec![sym("select"), vec![sym("f<="), sym("x1"), sym("hi")], 1, 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("sbuf"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), sym("r2")]
                        ],
                        vec![
                            sym("set!"),
                            sym("k"),
                            vec![
                                sym("+"),
                                sym("k"),
                                vec![
                                    sym("and"),
                                    vec![sym("select"), vec![sym("f>="), sym("x2"), sym("lo")], 1, 0],
                                    vec![sym("select"), vec![sym("f<="), sym("x2"), sym("hi")], 1, 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("sbuf"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), sym("r3")]
                        ],
                        vec![
                            sym("set!"),
                            sym("k"),
                            vec![
                                sym("+"),
                                sym("k"),
                                vec![
                                    sym("and"),
                                    vec![sym("select"), vec![sym("f>="), sym("x3"), sym("lo")], 1, 0],
                                    vec![sym("select"), vec![sym("f<="), sym("x3"), sym("hi")], 1, 0]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 4]]
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("j"), sym("sn")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("r"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("u>="), sym("r"), sym("vn")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                    vec![
                        sym("let"),
                        vec![vec![sym("x"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r"), 8, 0]]],
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("sbuf"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), sym("r")]
                        ],
                        vec![
                            sym("set!"),
                            sym("k"),
                            vec![
                                sym("+"),
                                sym("k"),
                                vec![
                                    sym("and"),
                                    vec![sym("select"), vec![sym("f>="), sym("x"), sym("lo")], 1, 0],
                                    vec![sym("select"), vec![sym("f<="), sym("x"), sym("hi")], 1, 0]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("op"), 1],
            vec![
                sym("progn"),
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("lim4")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("r0"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]]
                            ],
                            vec![
                                sym("r1"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 4]]
                            ],
                            vec![
                                sym("r2"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 8]]
                            ],
                            vec![
                                sym("r3"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 12]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u>="), sym("r0"), sym("vn")],
                                vec![sym("u>="), sym("r1"), sym("vn")],
                                vec![sym("u>="), sym("r2"), sym("vn")],
                                vec![sym("u>="), sym("r3"), sym("vn")]
                            ],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("x0"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r0"), 8, 0]],
                                vec![sym("x1"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r1"), 8, 0]],
                                vec![sym("x2"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r2"), 8, 0]],
                                vec![sym("x3"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r3"), 8, 0]]
                            ],
                            vec![
                                sym("storex"),
                                sym("i32"),
                                sym("sbuf"),
                                sym("k"),
                                4,
                                0,
                                vec![sym("trunc"), sym("i32"), sym("r0")]
                            ],
                            vec![
                                sym("set!"),
                                sym("k"),
                                vec![sym("+"), sym("k"), vec![sym("select"), vec![sym("f<"), sym("x0"), sym("hi")], 1, 0]]
                            ],
                            vec![
                                sym("storex"),
                                sym("i32"),
                                sym("sbuf"),
                                sym("k"),
                                4,
                                0,
                                vec![sym("trunc"), sym("i32"), sym("r1")]
                            ],
                            vec![
                                sym("set!"),
                                sym("k"),
                                vec![sym("+"), sym("k"), vec![sym("select"), vec![sym("f<"), sym("x1"), sym("hi")], 1, 0]]
                            ],
                            vec![
                                sym("storex"),
                                sym("i32"),
                                sym("sbuf"),
                                sym("k"),
                                4,
                                0,
                                vec![sym("trunc"), sym("i32"), sym("r2")]
                            ],
                            vec![
                                sym("set!"),
                                sym("k"),
                                vec![sym("+"), sym("k"), vec![sym("select"), vec![sym("f<"), sym("x2"), sym("hi")], 1, 0]]
                            ],
                            vec![
                                sym("storex"),
                                sym("i32"),
                                sym("sbuf"),
                                sym("k"),
                                4,
                                0,
                                vec![sym("trunc"), sym("i32"), sym("r3")]
                            ],
                            vec![
                                sym("set!"),
                                sym("k"),
                                vec![sym("+"), sym("k"), vec![sym("select"), vec![sym("f<"), sym("x3"), sym("hi")], 1, 0]]
                            ],
                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 4]]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("sn")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("r"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]]
                            ]
                        ],
                        vec![sym("if"), vec![sym("u>="), sym("r"), sym("vn")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                        vec![
                            sym("let"),
                            vec![vec![sym("x"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r"), 8, 0]]],
                            vec![
                                sym("storex"),
                                sym("i32"),
                                sym("sbuf"),
                                sym("k"),
                                4,
                                0,
                                vec![sym("trunc"), sym("i32"), sym("r")]
                            ],
                            vec![
                                sym("set!"),
                                sym("k"),
                                vec![sym("+"), sym("k"), vec![sym("select"), vec![sym("f<"), sym("x"), sym("hi")], 1, 0]]
                            ],
                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("j"), sym("sn")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("r"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("u>="), sym("r"), sym("vn")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                    vec![
                        sym("let"),
                        vec![vec![sym("x"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r"), 8, 0]]],
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("sbuf"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), sym("r")]
                        ],
                        vec![
                            sym("set!"),
                            sym("k"),
                            vec![sym("+"), sym("k"), vec![sym("select"), vec![sym("f>"), sym("x"), sym("lo")], 1, 0]]
                        ],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("let*"),
        vec![
            vec![sym("nb"), sym("i64"), vec![sym("shl"), sym("k"), 2]],
            vec![
                sym("totb"),
                sym("i64"),
                vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("nb")], 7], -8]
            ],
            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
        ],
        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184]],
        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("k")],
        vec![
            sym("if"),
            vec![sym(">"), sym("nb"), 0],
            vec![
                sym("progn"),
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("p"), vec![sym("-"), sym("totb"), 8]]],
                    0,
                    0
                ],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]],
                    vec![sym("i64->ptr"), sym("sbuf_i")],
                    sym("nb")
                ]
            ]
        ],
        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
    ]]], vec![
        sym("let"),
        vec![
            vec![
                sym("vp0"),
                sym("ptr"),
                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("v")], 11]]
            ],
            vec![
                sym("sp0"),
                sym("ptr"),
                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("sel")], 11]]
            ],
            vec![sym("j"), sym("i64"), 0],
            vec![sym("k_tot"), sym("i64"), 0]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("j"), sym("sn")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("r"),
                        sym("i64"),
                        vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp0"), sym("j"), 4, 0]]
                    ]
                ],
                vec![sym("if"), vec![sym("u>="), sym("r"), sym("vn")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                vec![
                    sym("let"),
                    vec![vec![sym("x"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp0"), sym("r"), 8, 0]]],
                    vec![
                        sym("set!"),
                        sym("k_tot"),
                        vec![
                            sym("+"),
                            sym("k_tot"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("op"), 0],
                                vec![
                                    sym("and"),
                                    vec![sym("select"), vec![sym("f>="), sym("x"), sym("lo")], 1, 0],
                                    vec![sym("select"), vec![sym("f<="), sym("x"), sym("hi")], 1, 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("op"), 1],
                                    vec![sym("select"), vec![sym("f<"), sym("x"), sym("hi")], 1, 0],
                                    vec![sym("select"), vec![sym("f>"), sym("x"), sym("lo")], 1, 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("k_tot"), 0],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p0"), sym("i64"), vec![sym("call"), "rt_alloc", 16]],
                    vec![sym("pp0"), sym("ptr"), vec![sym("i64->ptr"), sym("p0")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp0"), 0, vec![sym("or"), vec![sym("shl"), 16, 8], 184]],
                vec![sym("store"), sym("i64"), sym("pp0"), 8, 0],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p0"), 5]]]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("totb"),
                    sym("i64"),
                    vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("k_tot"), 2]], 7], -8]
                ],
                vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                vec![
                    sym("vp"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("v")], 11]]
                ],
                vec![
                    sym("sp"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("sel")], 11]]
                ],
                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]]],
                vec![sym("k"), sym("i64"), 0]
            ],
            vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184]],
            vec![sym("store"), sym("i64"), sym("pp"), 8, sym("k_tot")],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("p"), vec![sym("-"), sym("totb"), 8]]],
                0,
                0
            ],
            vec![sym("set!"), sym("j"), 0],
            vec![
                sym("while"),
                vec![sym("<"), sym("j"), sym("sn")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("r"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]]
                        ],
                        vec![sym("x"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("r"), 8, 0]]
                    ],
                    vec![sym("storex"), sym("i32"), sym("dp"), sym("k"), 4, 0, vec![sym("trunc"), sym("i32"), sym("r")]],
                    vec![
                        sym("set!"),
                        sym("k"),
                        vec![
                            sym("+"),
                            sym("k"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("op"), 0],
                                vec![
                                    sym("and"),
                                    vec![sym("select"), vec![sym("f>="), sym("x"), sym("lo")], 1, 0],
                                    vec![sym("select"), vec![sym("f<="), sym("x"), sym("hi")], 1, 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("op"), 1],
                                    vec![sym("select"), vec![sym("f<"), sym("x"), sym("hi")], 1, 0],
                                    vec![sym("select"), vec![sym("f>"), sym("x"), sym("lo")], 1, 0]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("k"), sym("k_tot")], vec![sym("break")]]
                ],
                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
        ]
    ]]]]]]
}

/// Part 14 of Group D packed vector routines: `rt_b_i32_vec_hist` .. `rt_b_f64_vec_scatter_add` (2 routines).
// local
fn xa_air_rt_w1d_pvec_p14() -> Val {
    vec![vec![sym("routine"), "rt_b_i32_vec_hist", vec![
        vec![sym("idx"), sym("val")],
        vec![sym("lo_v"), sym("val")],
        vec![sym("hi_v"), sym("val")],
        vec![sym("nb_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![
        sym("let"),
        vec![
            vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]],
            vec![sym("wlo"), sym("i64"), vec![sym("val->i64"), sym("lo_v")]],
            vec![sym("whi"), sym("i64"), vec![sym("val->i64"), sym("hi_v")]],
            vec![sym("wnb"), sym("i64"), vec![sym("val->i64"), sym("nb_v")]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), sym("wi"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], -5], 248],
                    184
                ]
            ],
            vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wi")]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), sym("wlo"), 7], 0],
                vec![sym("!="), vec![sym("and"), sym("whi"), 7], 0],
                vec![sym("!="), vec![sym("and"), sym("wnb"), 7], 0]
            ],
            vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], 3]],
                vec![sym("lo"), sym("i64"), vec![sym("sar"), sym("wlo"), 3]],
                vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("whi"), 3]],
                vec![sym("nb"), sym("i64"), vec![sym("sar"), sym("wnb"), 3]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("<"), sym("lo"), 0],
                    vec![sym("<"), sym("hi"), sym("lo")],
                    vec![sym(">"), sym("hi"), sym("n")],
                    vec![sym("<"), sym("nb"), 0],
                    vec![sym(">"), sym("nb"), 1048576]
                ],
                vec![sym("tailcall"), "rt_prim_oob_val"]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    vec![
                        sym("+"),
                        vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("hi"), sym("lo")], 5]],
                        vec![sym("shr"), sym("nb"), 3]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("nb"), 3]]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 136]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("nb")],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("nb"), 0],
                    vec![sym("memset"), sym("dp"), vec![sym("trunc"), sym("i8"), 0], vec![sym("shl"), sym("nb"), 3]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("ip"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("idx")], 11]]
                        ],
                        vec![sym("i"), sym("i64"), sym("lo")],
                        vec![sym("lim4"), sym("i64"), vec![sym("-"), sym("hi"), 3]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("lim4")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("g0"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 0]]
                                ],
                                vec![
                                    sym("g1"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 4]]
                                ],
                                vec![
                                    sym("g2"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 8]]
                                ],
                                vec![
                                    sym("g3"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 12]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("g0"), sym("nb")],
                                vec![
                                    sym("storex"),
                                    sym("i64"),
                                    sym("dp"),
                                    sym("g0"),
                                    8,
                                    0,
                                    vec![sym("+"), vec![sym("loadx"), sym("i64"), sym("dp"), sym("g0"), 8, 0], 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("g1"), sym("nb")],
                                vec![
                                    sym("storex"),
                                    sym("i64"),
                                    sym("dp"),
                                    sym("g1"),
                                    8,
                                    0,
                                    vec![sym("+"), vec![sym("loadx"), sym("i64"), sym("dp"), sym("g1"), 8, 0], 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("g2"), sym("nb")],
                                vec![
                                    sym("storex"),
                                    sym("i64"),
                                    sym("dp"),
                                    sym("g2"),
                                    8,
                                    0,
                                    vec![sym("+"), vec![sym("loadx"), sym("i64"), sym("dp"), sym("g2"), 8, 0], 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("g3"), sym("nb")],
                                vec![
                                    sym("storex"),
                                    sym("i64"),
                                    sym("dp"),
                                    sym("g3"),
                                    8,
                                    0,
                                    vec![sym("+"), vec![sym("loadx"), sym("i64"), sym("dp"), sym("g3"), 8, 0], 1]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 4]]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("hi")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("g"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 0]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("g"), sym("nb")],
                                vec![
                                    sym("storex"),
                                    sym("i64"),
                                    sym("dp"),
                                    sym("g"),
                                    8,
                                    0,
                                    vec![sym("+"), vec![sym("loadx"), sym("i64"), sym("dp"), sym("g"), 8, 0], 1]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ]
    ]], vec![sym("routine"), "rt_b_f64_vec_scatter_add", vec![
        vec![sym("idx"), sym("val")],
        vec![sym("vals"), sym("val")],
        vec![sym("lo_v"), sym("val")],
        vec![sym("hi_v"), sym("val")],
        vec![sym("nb_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("let"), vec![
        vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]],
        vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("vals")]],
        vec![sym("wlo"), sym("i64"), vec![sym("val->i64"), sym("lo_v")]],
        vec![sym("whi"), sym("i64"), vec![sym("val->i64"), sym("hi_v")]],
        vec![sym("wnb"), sym("i64"), vec![sym("val->i64"), sym("nb_v")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wi"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], -5], 248],
                184
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wi")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], -5], 248],
                56
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wv")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wlo"), 7], 0],
            vec![sym("!="), vec![sym("and"), sym("whi"), 7], 0],
            vec![sym("!="), vec![sym("and"), sym("wnb"), 7], 0]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], vec![
        sym("let"),
        vec![
            vec![sym("ni"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], 3]],
            vec![sym("nv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], 3]],
            vec![sym("lo"), sym("i64"), vec![sym("sar"), sym("wlo"), 3]],
            vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("whi"), 3]],
            vec![sym("nb"), sym("i64"), vec![sym("sar"), sym("wnb"), 3]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("<"), sym("lo"), 0],
                vec![sym("<"), sym("hi"), sym("lo")],
                vec![sym(">"), sym("hi"), sym("ni")],
                vec![sym(">"), sym("hi"), sym("nv")],
                vec![sym("<"), sym("nb"), 0],
                vec![sym(">"), sym("nb"), 1048576]
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![
                sym("call-void"),
                "rt_w1d_sb_charge",
                vec![
                    sym("+"),
                    vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("hi"), sym("lo")], 5]],
                    vec![sym("shr"), sym("nb"), 3]
                ]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("nb"), 3]]],
                vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]]]
            ],
            vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]],
            vec![sym("store"), sym("i64"), sym("pp"), 8, sym("nb")],
            vec![
                sym("if"),
                vec![sym(">"), sym("nb"), 0],
                vec![sym("memset"), sym("dp"), vec![sym("trunc"), sym("i8"), 0], vec![sym("shl"), sym("nb"), 3]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("ip"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("idx")], 11]]
                    ],
                    vec![
                        sym("vp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("vals")], 11]]
                    ],
                    vec![sym("i"), sym("i64"), sym("lo")],
                    vec![sym("lim4"), sym("i64"), vec![sym("-"), sym("hi"), 3]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("lim4")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("g0"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 0]]
                            ],
                            vec![
                                sym("g1"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 4]]
                            ],
                            vec![
                                sym("g2"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 8]]
                            ],
                            vec![
                                sym("g3"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 12]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("g0"), sym("nb")],
                            vec![
                                sym("storex"),
                                sym("f64"),
                                sym("dp"),
                                sym("g0"),
                                8,
                                0,
                                vec![
                                    sym("fadd"),
                                    vec![sym("loadx"), sym("f64"), sym("dp"), sym("g0"), 8, 0],
                                    vec![sym("loadx"), sym("f64"), sym("vp"), sym("i"), 8, 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("g1"), sym("nb")],
                            vec![
                                sym("storex"),
                                sym("f64"),
                                sym("dp"),
                                sym("g1"),
                                8,
                                0,
                                vec![
                                    sym("fadd"),
                                    vec![sym("loadx"), sym("f64"), sym("dp"), sym("g1"), 8, 0],
                                    vec![sym("loadx"), sym("f64"), sym("vp"), sym("i"), 8, 8]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("g2"), sym("nb")],
                            vec![
                                sym("storex"),
                                sym("f64"),
                                sym("dp"),
                                sym("g2"),
                                8,
                                0,
                                vec![
                                    sym("fadd"),
                                    vec![sym("loadx"), sym("f64"), sym("dp"), sym("g2"), 8, 0],
                                    vec![sym("loadx"), sym("f64"), sym("vp"), sym("i"), 8, 16]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("g3"), sym("nb")],
                            vec![
                                sym("storex"),
                                sym("f64"),
                                sym("dp"),
                                sym("g3"),
                                8,
                                0,
                                vec![
                                    sym("fadd"),
                                    vec![sym("loadx"), sym("f64"), sym("dp"), sym("g3"), 8, 0],
                                    vec![sym("loadx"), sym("f64"), sym("vp"), sym("i"), 8, 24]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 4]]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("hi")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("g"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 0]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("g"), sym("nb")],
                            vec![
                                sym("storex"),
                                sym("f64"),
                                sym("dp"),
                                sym("g"),
                                8,
                                0,
                                vec![
                                    sym("fadd"),
                                    vec![sym("loadx"), sym("f64"), sym("dp"), sym("g"), 8, 0],
                                    vec![sym("loadx"), sym("f64"), sym("vp"), sym("i"), 8, 0]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
        ]
    ]]]]
}

/// Part 15 of Group D packed vector routines: `rt_b_i64_vec_radix_part8` .. `rt_b_i64_vec_radix_part8` (1 routines).
// local
fn xa_air_rt_w1d_pvec_p15() -> Val {
    vec![vec![sym("routine"), "rt_b_i64_vec_radix_part8", vec![
        vec![sym("keys"), sym("val")],
        vec![sym("vals"), sym("val")],
        vec![sym("lo_v"), sym("val")],
        vec![sym("hi_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("let"), vec![
        vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("keys")]],
        vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("vals")]],
        vec![sym("wlo"), sym("i64"), vec![sym("val->i64"), sym("lo_v")]],
        vec![sym("whi"), sym("i64"), vec![sym("val->i64"), sym("hi_v")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wk"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wk")], -5], 248],
                136
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("wk")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], -5], 248],
                56
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wv")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wlo"), 7], 0],
            vec![sym("!="), vec![sym("and"), sym("whi"), 7], 0]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], vec![sym("let"), vec![
        vec![sym("nk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wk")], 3]],
        vec![sym("nv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], 3]],
        vec![sym("lo"), sym("i64"), vec![sym("sar"), sym("wlo"), 3]],
        vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("whi"), 3]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("<"), sym("lo"), 0],
            vec![sym("<"), sym("hi"), sym("lo")],
            vec![sym(">"), sym("hi"), sym("nk")],
            vec![sym(">"), sym("hi"), sym("nv")],
            vec![sym(">"), vec![sym("-"), sym("hi"), sym("lo")], 8388608]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let"), vec![vec![sym("n"), sym("i64"), vec![sym("-"), sym("hi"), sym("lo")]]], vec![
        sym("if"),
        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("n"), 4]]]
    ], vec![sym("let"), vec![
        vec![sym("cnts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 64]]],
        vec![sym("cur_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 64]]]
    ], vec![sym("memset"), vec![sym("i64->ptr"), sym("cnts_i")], vec![sym("trunc"), sym("i8"), 0], 64], vec![
        sym("let"),
        vec![
            vec![
                sym("kp0"),
                sym("ptr"),
                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("keys")], 11]]
            ],
            vec![sym("cnts0"), sym("ptr"), vec![sym("i64->ptr"), sym("cnts_i")]],
            vec![sym("i"), sym("i64"), sym("lo")],
            vec![sym("lim2"), sym("i64"), vec![sym("-"), sym("hi"), 1]]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("i"), sym("lim2")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("k0"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("kp0"), sym("i"), 8, 0]],
                    vec![sym("k1"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("kp0"), sym("i"), 8, 8]],
                    vec![
                        sym("b0"),
                        sym("i64"),
                        vec![
                            sym("shr"),
                            vec![sym("*"), vec![sym("xor"), sym("k0"), vec![sym("shr"), sym("k0"), 32]], -7046029254386353131],
                            61
                        ]
                    ],
                    vec![
                        sym("b1"),
                        sym("i64"),
                        vec![
                            sym("shr"),
                            vec![sym("*"), vec![sym("xor"), sym("k1"), vec![sym("shr"), sym("k1"), 32]], -7046029254386353131],
                            61
                        ]
                    ]
                ],
                vec![
                    sym("storex"),
                    sym("i64"),
                    sym("cnts0"),
                    sym("b0"),
                    8,
                    0,
                    vec![sym("+"), vec![sym("loadx"), sym("i64"), sym("cnts0"), sym("b0"), 8, 0], 1]
                ],
                vec![
                    sym("storex"),
                    sym("i64"),
                    sym("cnts0"),
                    sym("b1"),
                    8,
                    0,
                    vec![sym("+"), vec![sym("loadx"), sym("i64"), sym("cnts0"), sym("b1"), 8, 0], 1]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 2]]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("i"), sym("hi")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("k"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("kp0"), sym("i"), 8, 0]],
                    vec![
                        sym("b"),
                        sym("i64"),
                        vec![
                            sym("shr"),
                            vec![sym("*"), vec![sym("xor"), sym("k"), vec![sym("shr"), sym("k"), 32]], -7046029254386353131],
                            61
                        ]
                    ]
                ],
                vec![
                    sym("storex"),
                    sym("i64"),
                    sym("cnts0"),
                    sym("b"),
                    8,
                    0,
                    vec![sym("+"), vec![sym("loadx"), sym("i64"), sym("cnts0"), sym("b"), 8, 0], 1]
                ]
            ]
        ]
    ], vec![sym("let*"), vec![
        vec![sym("po"), sym("i64"), vec![sym("call"), "rt_alloc", 88]],
        vec![sym("ppo"), sym("ptr"), vec![sym("i64->ptr"), sym("po")]]
    ], vec![sym("store"), sym("i64"), sym("ppo"), 0, vec![sym("or"), vec![sym("shl"), 88, 8], 136]], vec![sym("store"), sym("i64"), sym("ppo"), 8, 9], vec![
        sym("let"),
        vec![
            vec![sym("offs_v"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("po"), 5]]],
            vec![sym("tot_b"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("acc"), sym("i64"), 0],
                vec![sym("cnts1"), sym("ptr"), vec![sym("i64->ptr"), sym("cnts_i")]],
                vec![sym("cur1"), sym("ptr"), vec![sym("i64->ptr"), sym("cur_i")]],
                vec![sym("b"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("b"), 8],
                vec![
                    sym("storex"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("po"), 16]],
                    sym("b"),
                    8,
                    0,
                    sym("acc")
                ],
                vec![sym("storex"), sym("i64"), sym("cur1"), sym("b"), 8, 0, sym("acc")],
                vec![
                    sym("set!"),
                    sym("acc"),
                    vec![sym("+"), sym("acc"), vec![sym("loadx"), sym("i64"), sym("cnts1"), sym("b"), 8, 0]]
                ],
                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), 1]]
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("po"), 16]], 64, sym("acc")]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("pk"), sym("i64"), vec![sym("call"), "rt_alloc", sym("tot_b")]],
                vec![sym("ppk"), sym("ptr"), vec![sym("i64->ptr"), sym("pk")]]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("ppk"),
                0,
                vec![sym("or"), vec![sym("shl"), sym("tot_b"), 8], 136]
            ],
            vec![sym("store"), sym("i64"), sym("ppk"), 8, sym("n")],
            vec![
                sym("let"),
                vec![vec![sym("pks_v"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("pk"), 5]]]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("pv"), sym("i64"), vec![sym("call"), "rt_alloc", sym("tot_b")]],
                        vec![sym("ppv"), sym("ptr"), vec![sym("i64->ptr"), sym("pv")]]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        sym("ppv"),
                        0,
                        vec![sym("or"), vec![sym("shl"), sym("tot_b"), 8], 56]
                    ],
                    vec![sym("store"), sym("i64"), sym("ppv"), 8, sym("n")],
                    vec![
                        sym("let"),
                        vec![vec![sym("pvs_v"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("pv"), 5]]]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("kp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("keys")], 11]]
                                ],
                                vec![
                                    sym("vp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("vals")], 11]]
                                ],
                                vec![
                                    sym("dk"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("pks_v")], 11]]
                                ],
                                vec![
                                    sym("dv"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("pvs_v")], 11]]
                                ],
                                vec![sym("cur2"), sym("ptr"), vec![sym("i64->ptr"), sym("cur_i")]],
                                vec![sym("i"), sym("i64"), sym("lo")],
                                vec![sym("lim2"), sym("i64"), vec![sym("-"), sym("hi"), 1]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("lim2")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("k0"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("kp"), sym("i"), 8, 0]],
                                        vec![sym("k1"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("kp"), sym("i"), 8, 8]],
                                        vec![sym("v0"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("i"), 8, 0]],
                                        vec![sym("v1"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("i"), 8, 8]],
                                        vec![sym("b0"), sym("i64"), vec![sym("shr"), vec![sym("*"), vec![sym("xor"), sym("k0"), vec![sym("shr"), sym("k0"), 32]], -7046029254386353131], 61]],
                                        vec![sym("b1"), sym("i64"), vec![sym("shr"), vec![sym("*"), vec![sym("xor"), sym("k1"), vec![sym("shr"), sym("k1"), 32]], -7046029254386353131], 61]],
                                        vec![sym("p0"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("cur2"), sym("b0"), 8, 0]]
                                    ],
                                    vec![sym("storex"), sym("i64"), sym("cur2"), sym("b0"), 8, 0, vec![sym("+"), sym("p0"), 1]],
                                    vec![sym("storex"), sym("i64"), sym("dk"), sym("p0"), 8, 0, sym("k0")],
                                    vec![sym("storex"), sym("f64"), sym("dv"), sym("p0"), 8, 0, sym("v0")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("p1"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("cur2"), sym("b1"), 8, 0]]],
                                        vec![sym("storex"), sym("i64"), sym("cur2"), sym("b1"), 8, 0, vec![sym("+"), sym("p1"), 1]],
                                        vec![sym("storex"), sym("i64"), sym("dk"), sym("p1"), 8, 0, sym("k1")],
                                        vec![sym("storex"), sym("f64"), sym("dv"), sym("p1"), 8, 0, sym("v1")]
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 2]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("i"), sym("hi")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("k"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("kp"), sym("i"), 8, 0]],
                                        vec![sym("b"), sym("i64"), vec![sym("shr"), vec![sym("*"), vec![sym("xor"), sym("k"), vec![sym("shr"), sym("k"), 32]], -7046029254386353131], 61]],
                                        vec![sym("pos"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("cur2"), sym("b"), 8, 0]]
                                    ],
                                    vec![sym("storex"), sym("i64"), sym("cur2"), sym("b"), 8, 0, vec![sym("+"), sym("pos"), 1]],
                                    vec![sym("storex"), sym("i64"), sym("dk"), sym("pos"), 8, 0, sym("k")],
                                    vec![
                                        sym("storex"),
                                        sym("f64"),
                                        sym("dv"),
                                        sym("pos"),
                                        8,
                                        0,
                                        vec![sym("loadx"), sym("f64"), sym("vp"), sym("i"), 8, 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("tail_v"), sym("val"), vec![sym("call"), "rt_b_cons", sym("pks_v"), sym("pvs_v")]]],
                            vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("offs_v"), sym("tail_v")]]
                        ]
                    ]
                ]
            ]
        ]
    ]]]]]]]]
}

/// Part 16 of Group D packed vector routines: `rt_b_i32_vec_pack_cond` .. `rt_b_i64_vec_count_distinct_sel` (3 routines).
// local
fn xa_air_rt_w1d_pvec_p16() -> Val {
    vec![vec![sym("routine"), "rt_b_i32_vec_pack_cond", vec![
        vec![sym("a"), sym("val")],
        vec![sym("b"), sym("val")],
        vec![sym("sh_v"), sym("val")],
        vec![sym("cv"), sym("val")],
        vec![sym("lo_v"), sym("val")],
        vec![sym("hi_v"), sym("val")],
        vec![sym("disc_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![
        sym("let"),
        vec![
            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]],
            vec![sym("wc"), sym("i64"), vec![sym("val->i64"), sym("cv")]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], -5], 248],
                    184
                ],
                vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], -5], 248],
                    184
                ],
                vec![sym("!="), vec![sym("and"), sym("wc"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wc")], -5], 248],
                    184
                ]
            ],
            vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wa")]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("wsh"), sym("i64"), vec![sym("val->i64"), sym("sh_v")]],
                vec![sym("wlo"), sym("i64"), vec![sym("val->i64"), sym("lo_v")]],
                vec![sym("whi"), sym("i64"), vec![sym("val->i64"), sym("hi_v")]],
                vec![sym("wds"), sym("i64"), vec![sym("val->i64"), sym("disc_v")]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("wsh"), 7], 0],
                    vec![sym("!="), vec![sym("and"), sym("wlo"), 7], 0],
                    vec![sym("!="), vec![sym("and"), sym("whi"), 7], 0],
                    vec![sym("!="), vec![sym("and"), sym("wds"), 7], 0]
                ],
                vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 3]],
                    vec![sym("nb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 3]],
                    vec![sym("nc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wc")], 3]],
                    vec![sym("sh"), sym("i64"), vec![sym("sar"), sym("wsh"), 3]],
                    vec![sym("mn"), sym("i64"), vec![sym("sar"), sym("wlo"), 3]],
                    vec![sym("mx"), sym("i64"), vec![sym("sar"), sym("whi"), 3]],
                    vec![sym("disc"), sym("i64"), vec![sym("sar"), sym("wds"), 3]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), sym("n"), sym("nb")],
                        vec![sym("!="), sym("n"), sym("nc")],
                        vec![sym("<"), sym("sh"), 0],
                        vec![sym(">"), sym("sh"), 30],
                        vec![sym(">"), sym("mn"), sym("mx")],
                        vec![sym("<"), sym("disc"), -2147483648],
                        vec![sym(">"), sym("disc"), 2147483647]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("n"), 5]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("totb"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8]
                        ],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                        vec![
                            sym("ap"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], 11]]
                        ],
                        vec![
                            sym("bp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], 11]]
                        ],
                        vec![
                            sym("cp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("cv")], 11]]
                        ],
                        vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]]],
                        vec![sym("span"), sym("i64"), vec![sym("-"), sym("mx"), sym("mn")]],
                        vec![sym("bmask"), sym("i64"), vec![sym("-"), vec![sym("shl"), 1, sym("sh")], 1]],
                        vec![sym("alim"), sym("i64"), vec![sym("shl"), 1, vec![sym("-"), 31, sym("sh")]]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184]],
                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("n"), 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("p"), vec![sym("-"), sym("totb"), 8]]],
                            0,
                            0
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("n")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("cp"), sym("i"), 4, 0]]
                                ],
                                vec![
                                    sym("av"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("ap"), sym("i"), 4, 0]]
                                ],
                                vec![
                                    sym("bv"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("bp"), sym("i"), 4, 0]]
                                ],
                                vec![
                                    sym("in_r"),
                                    sym("i64"),
                                    vec![sym("select"), vec![sym("u<="), vec![sym("-"), sym("c"), sym("mn")], sym("span")], 1, 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("in_r"), 0],
                                    vec![sym("or"), vec![sym("u>="), sym("av"), sym("alim")], vec![sym("u>"), sym("bv"), sym("bmask")]]
                                ],
                                vec![sym("tailcall"), "rt_prim_oob_val"]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("pk"),
                                        sym("i64"),
                                        vec![sym("or"), vec![sym("shl"), sym("av"), sym("sh")], vec![sym("and"), sym("bv"), sym("bmask")]]
                                    ],
                                    vec![
                                        sym("outv"),
                                        sym("i64"),
                                        vec![sym("select"), vec![sym("!="), sym("in_r"), 0], sym("pk"), sym("disc")]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dp"),
                                    sym("i"),
                                    4,
                                    0,
                                    vec![sym("trunc"), sym("i32"), sym("outv")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ]
    ]], vec![
        sym("routine"),
        "rt_w1d_cdist_run",
        vec![
            vec![sym("kp"), sym("ptr")],
            vec![sym("sp"), sym("ptr")],
            vec![sym("hkp"), sym("ptr")],
            vec![sym("j_in"), sym("i64")],
            vec![sym("ctx"), sym("ptr")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("j"), sym("i64"), sym("j_in")],
                vec![sym("nk"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 0]],
                vec![sym("ns"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 8]],
                vec![sym("mask"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 16]],
                vec![sym("salt"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 24]],
                vec![sym("used"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 32]],
                vec![
                    sym("lim"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("mask"), 33554431],
                        vec![sym("+"), sym("mask"), 2],
                        vec![sym("+"), vec![sym("shr"), sym("mask"), 1], 1]
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("j"), sym("ns")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("r"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("u>="), sym("r"), sym("nk")], vec![sym("ret"), -1]],
                    vec![
                        sym("let"),
                        vec![vec![sym("k"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("kp"), sym("r"), 8, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("k"), 0],
                            vec![sym("store"), sym("i64"), sym("ctx"), 40, 1],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("x0"), sym("i64"), vec![sym("xor"), sym("k"), sym("salt")]],
                                    vec![
                                        sym("h"),
                                        sym("i64"),
                                        vec![sym("*"), vec![sym("xor"), sym("x0"), vec![sym("shr"), sym("x0"), 32]], -7046029254386353131]
                                    ],
                                    vec![sym("s"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("h"), 32], sym("mask")]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("=="), 0, 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("ek"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("hkp"), sym("s"), 8, 0]]],
                                        vec![sym("if"), vec![sym("=="), sym("ek"), sym("k")], vec![sym("break")]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("ek"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("storex"), sym("i64"), sym("hkp"), sym("s"), 8, 0, sym("k")],
                                                vec![sym("set!"), sym("used"), vec![sym("+"), sym("used"), 1]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">="), sym("used"), sym("lim")],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("store"), sym("i64"), sym("ctx"), 32, sym("used")],
                                                        vec![sym("ret"), vec![sym("+"), sym("j"), 1]]
                                                    ]
                                                ],
                                                vec![sym("break")]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("s"), vec![sym("and"), vec![sym("+"), sym("s"), 1], sym("mask")]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
            ],
            vec![sym("store"), sym("i64"), sym("ctx"), 32, sym("used")],
            vec![sym("ret"), sym("j")]
        ]
    ], vec![sym("routine"), "rt_b_i64_vec_count_distinct_sel", vec![vec![sym("keys"), sym("val")], vec![sym("sel"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("let"), vec![
        vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("keys")]],
        vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("sel")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wk"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wk")], -5], 248],
                136
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("wk")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], -5], 248],
                184
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("ws")]
    ], vec![
        sym("let"),
        vec![
            vec![sym("nk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wk")], 3]],
            vec![sym("ns"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 3]]
        ],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("ns"), 4]]]
        ],
        vec![sym("if"), vec![sym("=="), sym("ns"), 0], vec![sym("ret"), vec![sym("fix-word"), 0]]],
        vec![
            sym("let"),
            vec![
                vec![sym("cap"), sym("i64"), 1024],
                vec![sym("cmax"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("ns"), 262144], 1048576, 8192]]
            ],
            vec![
                sym("while"),
                vec![
                    sym("and"),
                    vec![sym("<"), sym("cap"), sym("cmax")],
                    vec![sym("<"), sym("cap"), vec![sym("+"), sym("ns"), sym("ns")]]
                ],
                vec![sym("set!"), sym("cap"), vec![sym("shl"), sym("cap"), 1]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("hk"),
                        sym("val"),
                        vec![
                            sym("call"),
                            "rt_b_i64_vec_make",
                            vec![sym("fix-word"), vec![sym("shl"), sym("cap"), 3]],
                            vec![sym("fix-word"), 0]
                        ]
                    ],
                    vec![sym("ctx_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                    vec![sym("salt"), sym("i64"), sym("ctx_i")],
                    vec![sym("used"), sym("i64"), 0],
                    vec![sym("j"), sym("i64"), 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 0, sym("nk")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 8, sym("ns")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 24, sym("salt")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 32, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 40, 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("ns")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("ctx_i")],
                        16,
                        vec![sym("-"), sym("cap"), 1]
                    ],
                    vec![
                        sym("set!"),
                        sym("j"),
                        vec![
                            sym("call"),
                            "rt_w1d_cdist_run",
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("keys")], 11]],
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("sel")], 11]],
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("hk")], 11]],
                            sym("j"),
                            vec![sym("i64->ptr"), sym("ctx_i")]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("j"), 0], vec![sym("tailcall"), "rt_prim_oob_val"]],
                    vec![
                        sym("set!"),
                        sym("used"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 32]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("<"), sym("j"), sym("ns")],
                            vec![sym("<"), sym("cap"), 33554432],
                            vec![sym(">="), vec![sym("shl"), sym("used"), 1], sym("cap")]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ncap"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("<"), sym("cap"), 16777216],
                                            vec![sym(">"), vec![sym("udiv"), vec![sym("*"), sym("used"), sym("ns")], sym("j")], sym("cap")]
                                        ],
                                        vec![sym("shl"), sym("cap"), 2],
                                        vec![sym("shl"), sym("cap"), 1]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("ncap"), 3]]]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("nmask"), sym("i64"), vec![sym("-"), sym("ncap"), 1]],
                                    vec![
                                        sym("nhk"),
                                        sym("val"),
                                        vec![
                                            sym("call"),
                                            "rt_b_i64_vec_make",
                                            vec![sym("fix-word"), vec![sym("shl"), sym("ncap"), 3]],
                                            vec![sym("fix-word"), 0]
                                        ]
                                    ],
                                    vec![
                                        sym("nhkp"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("nhk")], 11]]
                                    ],
                                    vec![
                                        sym("ohkp"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("hk")], 11]]
                                    ],
                                    vec![sym("p"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("p"), sym("cap")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("ek"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("ohkp"), sym("p"), 8, 0]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("ek"), 0],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("ex0"), sym("i64"), vec![sym("xor"), sym("ek"), sym("salt")]],
                                                    vec![
                                                        sym("eh"),
                                                        sym("i64"),
                                                        vec![sym("*"), vec![sym("xor"), sym("ex0"), vec![sym("shr"), sym("ex0"), 32]], -7046029254386353131]
                                                    ],
                                                    vec![sym("es"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("eh"), 32], sym("nmask")]]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("!="), vec![sym("loadx"), sym("i64"), sym("nhkp"), sym("es"), 8, 0], 0],
                                                    vec![sym("set!"), sym("es"), vec![sym("and"), vec![sym("+"), sym("es"), 1], sym("nmask")]]
                                                ],
                                                vec![sym("storex"), sym("i64"), sym("nhkp"), sym("es"), 8, 0, sym("ek")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]]
                                ],
                                vec![sym("set!"), sym("hk"), sym("nhk")],
                                vec![sym("set!"), sym("cap"), sym("ncap")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![
                            sym("shl"),
                            vec![sym("+"), sym("used"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 40]],
                            3
                        ]
                    ]
                ]
            ]
        ]
    ]]]]
}

/// Part 17 of Group D packed vector routines: `rt_w1d_hash_sum_run` .. `rt_b_i64_vec_hash_sum` (2 routines).
// local
fn xa_air_rt_w1d_pvec_p17() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w1d_hash_sum_run",
        vec![
            vec![sym("kp"), sym("ptr")],
            vec![sym("vp"), sym("ptr")],
            vec![sym("hkp"), sym("ptr")],
            vec![sym("hsp"), sym("ptr")],
            vec![sym("i_in"), sym("i64")],
            vec![sym("ctx"), sym("ptr")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("i"), sym("i64"), sym("i_in")],
                vec![sym("hi"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 0]],
                vec![sym("mask"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 8]],
                vec![sym("salt"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 16]],
                vec![sym("used"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 24]],
                vec![
                    sym("lim"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("mask"), 33554431],
                        vec![sym("+"), sym("mask"), 2],
                        vec![sym("+"), vec![sym("shr"), sym("mask"), 1], 1]
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("hi")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("k"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("kp"), sym("i"), 8, 0]],
                        vec![sym("xv"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("i"), 8, 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("k"), 0],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), sym("ctx"), 32], 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), sym("ctx"), 32, 1],
                                vec![sym("store"), sym("f64"), sym("ctx"), 40, sym("xv")]
                            ],
                            vec![
                                sym("store"),
                                sym("f64"),
                                sym("ctx"),
                                40,
                                vec![sym("fadd"), vec![sym("load"), sym("f64"), sym("ctx"), 40], sym("xv")]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("x0"), sym("i64"), vec![sym("xor"), sym("k"), sym("salt")]],
                                vec![
                                    sym("h"),
                                    sym("i64"),
                                    vec![sym("*"), vec![sym("xor"), sym("x0"), vec![sym("shr"), sym("x0"), 32]], -7046029254386353131]
                                ],
                                vec![sym("s"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("h"), 32], sym("mask")]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 0, 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("ek"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("hkp"), sym("s"), 8, 0]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("ek"), sym("k")],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("storex"),
                                                sym("f64"),
                                                sym("hsp"),
                                                sym("s"),
                                                8,
                                                0,
                                                vec![sym("fadd"), vec![sym("loadx"), sym("f64"), sym("hsp"), sym("s"), 8, 0], sym("xv")]
                                            ],
                                            vec![sym("break")]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("ek"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("storex"), sym("i64"), sym("hkp"), sym("s"), 8, 0, sym("k")],
                                            vec![sym("storex"), sym("f64"), sym("hsp"), sym("s"), 8, 0, sym("xv")],
                                            vec![sym("set!"), sym("used"), vec![sym("+"), sym("used"), 1]],
                                            vec![
                                                sym("if"),
                                                vec![sym(">="), sym("used"), sym("lim")],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), sym("ctx"), 24, sym("used")],
                                                    vec![sym("ret"), vec![sym("+"), sym("i"), 1]]
                                                ]
                                            ],
                                            vec![sym("break")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("s"), vec![sym("and"), vec![sym("+"), sym("s"), 1], sym("mask")]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("store"), sym("i64"), sym("ctx"), 24, sym("used")],
            vec![sym("ret"), sym("i")]
        ]
    ], vec![sym("routine"), "rt_b_i64_vec_hash_sum", vec![
        vec![sym("keys"), sym("val")],
        vec![sym("vals"), sym("val")],
        vec![sym("lo_v"), sym("val")],
        vec![sym("hi_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("let"), vec![
        vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("keys")]],
        vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("vals")]],
        vec![sym("wlo"), sym("i64"), vec![sym("val->i64"), sym("lo_v")]],
        vec![sym("whi"), sym("i64"), vec![sym("val->i64"), sym("hi_v")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wk"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wk")], -5], 248],
                136
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("wk")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], -5], 248],
                56
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wv")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wlo"), 7], 0],
            vec![sym("!="), vec![sym("and"), sym("whi"), 7], 0]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], vec![sym("let"), vec![
        vec![sym("nk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wk")], 3]],
        vec![sym("nv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], 3]],
        vec![sym("lo"), sym("i64"), vec![sym("sar"), sym("wlo"), 3]],
        vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("whi"), 3]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("<"), sym("lo"), 0],
            vec![sym("<"), sym("hi"), sym("lo")],
            vec![sym(">"), sym("hi"), sym("nk")],
            vec![sym(">"), sym("hi"), sym("nv")]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let"), vec![vec![sym("n"), sym("i64"), vec![sym("-"), sym("hi"), sym("lo")]]], vec![
        sym("if"),
        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("n"), 4]]]
    ], vec![sym("let"), vec![
        vec![sym("cap"), sym("i64"), 1024],
        vec![sym("cmax"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("n"), 262144], 524288, 8192]]
    ], vec![
        sym("while"),
        vec![sym("and"), vec![sym("<"), sym("cap"), sym("cmax")], vec![sym("<"), sym("cap"), sym("n")]],
        vec![sym("set!"), sym("cap"), vec![sym("shl"), sym("cap"), 1]]
    ], vec![sym("let*"), vec![
        vec![
            sym("hk"),
            sym("val"),
            vec![
                sym("call"),
                "rt_b_i64_vec_make",
                vec![sym("fix-word"), vec![sym("shl"), sym("cap"), 3]],
                vec![sym("fix-word"), 0]
            ]
        ],
        vec![sym("htot"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("cap"), 3]]],
        vec![sym("hsp0"), sym("i64"), vec![sym("call"), "rt_alloc", sym("htot")]]
    ], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), sym("hsp0")],
        0,
        vec![sym("or"), vec![sym("shl"), sym("htot"), 8], 56]
    ], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("hsp0")], 8, sym("cap")], vec![
        sym("let*"),
        vec![
            vec![sym("hs"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("hsp0"), 5]]],
            vec![sym("ctx_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
            vec![sym("salt"), sym("i64"), sym("ctx_i")],
            vec![sym("used"), sym("i64"), 0],
            vec![sym("i"), sym("i64"), sym("lo")]
        ],
        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 0, sym("hi")],
        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 16, sym("salt")],
        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 24, 0],
        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 32, 0],
        vec![sym("store"), sym("f64"), vec![sym("i64->ptr"), sym("ctx_i")], 40, vec![sym("bits->f64"), 0]],
        vec![
            sym("while"),
            vec![sym("<"), sym("i"), sym("hi")],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), sym("ctx_i")],
                8,
                vec![sym("-"), sym("cap"), 1]
            ],
            vec![
                sym("set!"),
                sym("i"),
                vec![
                    sym("call"),
                    "rt_w1d_hash_sum_run",
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("keys")], 11]],
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("vals")], 11]],
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("hk")], 11]],
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("hs")], 11]],
                    sym("i"),
                    vec![sym("i64->ptr"), sym("ctx_i")]
                ]
            ],
            vec![
                sym("set!"),
                sym("used"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 24]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("<"), sym("i"), sym("hi")],
                    vec![sym("<"), sym("cap"), 33554432],
                    vec![sym(">="), vec![sym("shl"), sym("used"), 1], sym("cap")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("ncap"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("<"), sym("cap"), 16777216],
                                    vec![
                                        sym(">"),
                                        vec![sym("udiv"), vec![sym("*"), sym("used"), sym("n")], vec![sym("-"), sym("i"), sym("lo")]],
                                        sym("cap")
                                    ]
                                ],
                                vec![sym("shl"), sym("cap"), 2],
                                vec![sym("shl"), sym("cap"), 1]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("ncap"), 3]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("nmask"), sym("i64"), vec![sym("-"), sym("ncap"), 1]],
                            vec![
                                sym("nhk"),
                                sym("val"),
                                vec![
                                    sym("call"),
                                    "rt_b_i64_vec_make",
                                    vec![sym("fix-word"), vec![sym("shl"), sym("ncap"), 3]],
                                    vec![sym("fix-word"), 0]
                                ]
                            ],
                            vec![sym("ntot"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("ncap"), 3]]],
                            vec![sym("np0"), sym("i64"), vec![sym("call"), "rt_alloc", sym("ntot")]]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("np0")],
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("ntot"), 8], 56]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("np0")], 8, sym("ncap")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("nhs"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("np0"), 5]]],
                                vec![
                                    sym("nhkp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("nhk")], 11]]
                                ],
                                vec![
                                    sym("nhsp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("nhs")], 11]]
                                ],
                                vec![
                                    sym("ohkp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("hk")], 11]]
                                ],
                                vec![
                                    sym("ohsp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("hs")], 11]]
                                ],
                                vec![sym("p"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("p"), sym("cap")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("ek"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("ohkp"), sym("p"), 8, 0]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("ek"), 0],
                                        vec![sym("let*"), vec![vec![sym("ev"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("ohsp"), sym("p"), 8, 0]], vec![sym("ex0"), sym("i64"), vec![sym("xor"), sym("ek"), sym("salt")]], vec![sym("eh"), sym("i64"), vec![sym("*"), vec![sym("xor"), sym("ex0"), vec![sym("shr"), sym("ex0"), 32]], -7046029254386353131]], vec![sym("es"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("eh"), 32], sym("nmask")]]], vec![sym("while"), vec![sym("!="), vec![sym("loadx"), sym("i64"), sym("nhkp"), sym("es"), 8, 0], 0], vec![sym("set!"), sym("es"), vec![sym("and"), vec![sym("+"), sym("es"), 1], sym("nmask")]]], vec![sym("storex"), sym("i64"), sym("nhkp"), sym("es"), 8, 0, sym("ek")], vec![sym("storex"), sym("f64"), sym("nhsp"), sym("es"), 8, 0, sym("ev")]]
                                    ]
                                ],
                                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]]
                            ],
                            vec![sym("set!"), sym("hk"), sym("nhk")],
                            vec![sym("set!"), sym("hs"), sym("nhs")],
                            vec![sym("set!"), sym("cap"), sym("ncap")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("hz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ctx_i")], 32]],
                vec![sym("total"), sym("i64"), vec![sym("+"), sym("used"), sym("hz")]],
                vec![sym("otot"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("total"), 3]]],
                vec![sym("okp0"), sym("i64"), vec![sym("call"), "rt_alloc", sym("otot")]]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), sym("okp0")],
                0,
                vec![sym("or"), vec![sym("shl"), sym("otot"), 8], 136]
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("okp0")], 8, sym("total")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ok"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("okp0"), 5]]],
                    vec![sym("osp0"), sym("i64"), vec![sym("call"), "rt_alloc", sym("otot")]]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("osp0")],
                    0,
                    vec![sym("or"), vec![sym("shl"), sym("otot"), 8], 56]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("osp0")], 8, sym("total")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("os"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("osp0"), 5]]],
                        vec![
                            sym("okp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("ok")], 11]]
                        ],
                        vec![
                            sym("osp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("os")], 11]]
                        ],
                        vec![
                            sym("fhkp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("hk")], 11]]
                        ],
                        vec![
                            sym("fhsp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("hs")], 11]]
                        ],
                        vec![sym("p"), sym("i64"), 0],
                        vec![sym("dst"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("hz"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("storex"), sym("i64"), sym("okp"), 0, 8, 0, 0],
                            vec![
                                sym("storex"),
                                sym("f64"),
                                sym("osp"),
                                0,
                                8,
                                0,
                                vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("ctx_i")], 40]
                            ],
                            vec![sym("set!"), sym("dst"), 1]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("p"), sym("cap")],
                        vec![
                            sym("let"),
                            vec![vec![sym("ek"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("fhkp"), sym("p"), 8, 0]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("ek"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("storex"), sym("i64"), sym("okp"), sym("dst"), 8, 0, sym("ek")],
                                    vec![
                                        sym("storex"),
                                        sym("f64"),
                                        sym("osp"),
                                        sym("dst"),
                                        8,
                                        0,
                                        vec![sym("loadx"), sym("f64"), sym("fhsp"), sym("p"), 8, 0]
                                    ],
                                    vec![sym("set!"), sym("dst"), vec![sym("+"), sym("dst"), 1]]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]]
                    ],
                    vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("ok"), sym("os")]]
                ]
            ]
        ]
    ]]]]]]]]
}

/// Pure-OSS SIMD batch runtime builtins: `i32-vec-simd-batch`, `i32-vec-cms3-add`, `i32-vec-cms3-sum` + `rt_simd_batch_hw`.
/// Named SIMD batch / CMS3 specs `(name params rets attrs src)` parsed on demand in lazy mode.
// local
fn xa_air_rt_w1d_simd_batch_specs() -> Val {
    vec![
        vec![
            "rt_simd_batch_hw",
            vec![
                vec![sym("o"), sym("i64")],
                vec![sym("a"), sym("i64")],
                vec![sym("b"), sym("i64")],
                vec![sym("c"), sym("i64")],
                vec![sym("d"), sym("i64")],
                vec![sym("e"), sym("i64")]
            ],
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
            "(routine \"rt_simd_batch_hw\"((o i64)(a i64)(b i64)(c i64)(d i64)(e i64))->(i64)(attrs noguard noinline x64-hw-leaf a64-media-hw)(ret 0))"
        ],
        vec![
            "rt_w1d_sb_pdate_ok",
            vec![vec![sym("p"), sym("i64")]],
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_sb_pdate_ok\"((p i64))->(i64)(attrs noguard)(let*((y i64(sar p 9))(m i64(and(sar p 5)15))(d i64(and p 31)))(if(or(u>(+ y 3199)203199)(u>(- m 1)11)(u>(- d 1)30))(ret 0))(if(<= d 28)(ret 1))(let((k i64 30))(if(== m 2)(let*((s i64(+ y 3200))(c i64(shr(*(shr s 2)83887)21)))(set! k(+ 28(if(and(==(and s 3)0)(or(!=(* c 100)s)(==(and c 3)0)))1 0))))(set! k(+ 30(and(+ m(shr m 3))1))))(ret(if(<= d k)1 0)))))"
        ],
        vec![
            "rt_w1d_sb_vec_sw",
            vec![
                vec![sym("o"), sym("i64")],
                vec![sym("dp"), sym("i64")],
                vec![sym("ap"), sym("i64")],
                vec![sym("bp"), sym("i64")],
                vec![sym("st"), sym("i64")],
                vec![sym("n"), sym("i64")]
            ],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_sb_vec_sw\"((o i64)(dp i64)(ap i64)(bp i64)(st i64)(n i64))->()(attrs noguard)(let((i i64 st))(while(< i n)(let((f i64(shl i 2))(va i64(sext i64(load i32(i64->ptr(+ ap(shl i 2)))0)))(r i64 0))(if(== o 0)(let*((n1 i64(+(shl(+ va 1888244)2)3))(c i64(shr(* n1 30103606)42))(n2 i64(or(- n1(* c 146097))3))(yc i64(shr(* n2 2939745)32))(n3 i64(+(*(shr(- n2(* yc 1461))2)2141)197913))(mm i64(shr n3 16))(d i64(+(shr(*(and n3 65535)31345)26)1))(j i64(shr(+ mm 3)4)))(set! r(or(shl(-(+(+(* c 100)yc)j)3200)9)(or(shl(- mm(* j 12))5)d))))(if(== o 1)(let*((y i64(sar va 9))(m i64(and(sar va 5)15))(d i64(and va 31))(j i64(if(<= m 2)1 0))(ym i64(+(- y j)3200))(q4 i64(shr ym 2))(c i64(shr(* q4 83887)21))(mp i64(+(- m 3)(* j 12))))(set! r(-(+(+(+(* ym 365)(+(- q4 c)(shr c 2)))(shr(*(+(* mp 153)2)13108)16))d)1888245)))(if(== o 2)(let((s i64(+ va(+(sext i64(load i32(i64->ptr(+ bp f))0))2147483648))))(set! r(if(> s 2147483647)2147483647 s)))(if(== o 3)(let((vb i64(sext i64(load i32(i64->ptr(+ bp f))0))))(set! r(if(< vb va)vb va)))(set! r(if(== o 4)(sar va 9)(if(== o 5)(and(sar va 5)15)(and va 31))))))))(store i32(i64->ptr(+ dp f))0(trunc i32 r))(set! i(+ i 1))))(ret)))"
        ],
        vec![
            "rt_w1d_i32_simd_batch",
            vec![
                vec![sym("ov"), sym("val")],
                vec![sym("dv"), sym("val")],
                vec![sym("av"), sym("val")],
                vec![sym("bv"), sym("val")],
                vec![sym("nv"), sym("val")],
                vec![sym("af"), sym("i64")]
            ],
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_i32_simd_batch\"((ov val)(dv val)(av val)(bv val)(nv val)(af i64))->(val)(attrs noguard)(let*((ow i64(val->i64 ov))(dw i64(val->i64 dv))(aw i64(val->i64 av))(bw i64(val->i64 bv))(cw i64(val->i64 nv))(sb i64(tc-load sandbox)))(if(or(!=(and ow 7)0)(!=(and cw 7)0))(tailcall \"rt_prim_oob_val\"))(if(or(!=(and dw 7)5)(!=(and(load i64(i64->ptr dw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" dw))(if(or(!=(and aw 7)5)(!=(and(load i64(i64->ptr aw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" aw))(if(or(!=(and bw 7)5)(!=(and(load i64(i64->ptr bw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" bw))(let*((op i64(sar ow 3))(n i64(sar cw 3))(dl i64(load i64(i64->ptr dw)3))(al i64(load i64(i64->ptr aw)3))(bl i64(load i64(i64->ptr bw)3)))(if(or(u> op 6)(u> n dl)(u> n al)(and(or(== op 2)(== op 3))(u> n bl)))(tailcall \"rt_prim_oob_val\"))(if(== n 0)(ret dv))(if(== sb 2)(call-void \"rt_w1d_sb_charge\"(+ 1(shr n 4))))(let((hm i64 0)(nv2 i64 0))(impl(wasm32(progn))(windows(progn))(aarch64(if(!=(and(call \"rt_w1f_media_hw_flags\")4)0)(progn(set! hm 1)(set! nv2(and n -4)))))(portable(let((fl i64(call \"rt_w1f_media_hw_flags\")))(if(!=(and fl 32)0)(progn(set! hm 3)(set! nv2(and n -16)))(if(!=(and fl 4)0)(progn(set! hm 2)(set! nv2(and n -8))))))))(if(or(== op 0)(== op 1))(let((j i64 nv2)(ap0 i64(+ aw 11)))(while(< j n)(let((v0 i64(sext i64(load i32(i64->ptr(+ ap0(shl j 2)))0))))(if(== op 0)(if(u>(+ v0 1887938)74217275)(tailcall \"rt_w1d_err_i32_rng_val\"))(if(==(call \"rt_w1d_sb_pdate_ok\" v0)0)(tailcall \"rt_w1d_err_i32_rng_val\"))))(set! j(+ j 1)))))(let*((out val(if(and(!= af 0)(!= sb 2)(==(call \"rt_w1d_vec_writable\"(- dw 5))1))dv(call \"rt_w1f_clone_i32v\" dv dl sb)))(dp i64(+(val->i64 out)11))(ap i64(+(val->i64 av)11))(bp i64(+(val->i64 bv)11))(dn i64 0))(if(and(!= hm 0)(> nv2 0))(let((hd i64(call \"rt_simd_batch_hw\"(or op(shl hm 8))dp ap bp nv2 0)))(if(< hd 0)(tailcall \"rt_w1d_err_i32_rng_val\"))(set! dn hd)))(if(< dn n)(call-void \"rt_w1d_sb_vec_sw\" op dp ap bp dn n))(ret out))))))"
        ],
        vec![
            "rt_b_i32_vec_simd_batch",
            vec![
                vec![sym("o"), sym("val")],
                vec![sym("d"), sym("val")],
                vec![sym("a"), sym("val")],
                vec![sym("b"), sym("val")],
                vec![sym("c"), sym("val")]
            ],
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_b_i32_vec_simd_batch\"((o val)(d val)(a val)(b val)(c val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_simd_batch\" o d a b c 0))"
        ],
        vec![
            "rt_fbip_i32_vec_simd_batch",
            vec![
                vec![sym("o"), sym("val")],
                vec![sym("d"), sym("val")],
                vec![sym("a"), sym("val")],
                vec![sym("b"), sym("val")],
                vec![sym("c"), sym("val")]
            ],
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_fbip_i32_vec_simd_batch\"((o val)(d val)(a val)(b val)(c val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_simd_batch\" o d a b c 1))"
        ],
        vec![
            "rt_w1d_sb_cms3_sw",
            vec![
                vec![sym("cp"), sym("i64")],
                vec![sym("kp"), sym("i64")],
                vec![sym("w"), sym("i64")],
                vec![sym("sd"), sym("i64")],
                vec![sym("wt"), sym("i64")],
                vec![sym("st"), sym("i64")],
                vec![sym("kn"), sym("i64")],
                vec![sym("ap"), sym("i64")]
            ],
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_sb_cms3_sw\"((cp i64)(kp i64)(w i64)(sd i64)(wt i64)(st i64)(kn i64)(ap i64))->(i64)(attrs noguard)(let((i i64 st)(ac i64 0)(m1 i64(+(shl 4283543511 32)3981806797))(m2 i64(+(shl 3301882366 32)444984403)))(while(< i kn)(let((h i64(xor(load i64(i64->ptr(+ kp(shl i 3)))0)sd)))(set! h(*(xor h(shr h 33))m1))(set! h(*(xor h(shr h 33))m2))(set! h(xor h(shr h 33)))(let((x i64(and h 4294967295))(s2 i64(or(shr h 32)1))(r i64 0)(bt i64 2147483647))(while(< r 3)(let*((a i64(and(*(xor x(shr x 16))2246822507)4294967295))(b i64(and(*(xor a(shr a 13))3266489909)4294967295))(ce ptr(i64->ptr(+ cp(shl(+(* r w)(shr(* w(xor b(shr b 16)))32))2))))(cu i64(sext i64(load i32 ce 0))))(if(!= ap 0)(let((nv i64(+ cu wt)))(store i32 ce 0(trunc i32(if(> nv 2147483647)2147483647 nv))))(if(< cu bt)(set! bt cu)))(set! x(and(+ x s2)4294967295))(set! r(+ r 1))))(if(== ap 0)(set! ac(+ ac(+ bt 2147483648))))))(set! i(+ i 1)))(ret ac)))"
        ],
        vec![
            "rt_w1d_i32_cms3_add",
            vec![
                vec![sym("cv"), sym("val")],
                vec![sym("kv"), sym("val")],
                vec![sym("wv"), sym("val")],
                vec![sym("sv"), sym("val")],
                vec![sym("tv"), sym("val")],
                vec![sym("md"), sym("i64")]
            ],
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_i32_cms3_add\"((cv val)(kv val)(wv val)(sv val)(tv val)(md i64))->(val)(attrs noguard)(let*((cw i64(val->i64 cv))(kw i64(val->i64 kv))(ww i64(val->i64 wv))(sw i64(val->i64 sv))(tw i64(val->i64 tv))(sb i64(tc-load sandbox)))(if(or(!=(and cw 7)5)(!=(and(load i64(i64->ptr cw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" cw))(if(or(!=(and kw 7)5)(!=(and(load i64(i64->ptr kw)-5)248)136))(tailcall \"rt_w1d_err_not_i64v_val\" kw))(if(or(!=(and ww 7)0)(!=(and sw 7)0)(!=(and tw 7)0))(tailcall \"rt_prim_oob_val\"))(let*((w i64(sar ww 3))(sd i64(sar sw 3))(wt i64(sar tw 3))(ap i64(if(< md 2)1 0))(cl i64(load i64(i64->ptr cw)3))(kn i64(load i64(i64->ptr kw)3)))(if(or(< w 1)(> w 1048576)(!= cl(* w 3))(and(!= ap 0)(u> wt 4294967295)))(tailcall \"rt_prim_oob_val\"))(if(or(== kn 0)(and(!= ap 0)(== wt 0)))(ret(if(!= ap 0)cv(fix-word 0))))(if(== sb 2)(call-void \"rt_w1d_sb_charge\"(+ 1(shr kn 3))))(let*((out val(if(or(== ap 0)(and(== md 1)(!= sb 2)(==(call \"rt_w1d_vec_writable\"(- cw 5))1)))cv(call \"rt_w1f_clone_i32v\" cv cl sb)))(cp i64(+(val->i64 out)11))(kp i64(+(val->i64 kv)11))(dn i64 0)(ac i64 0)(sp ptr(alloca 16)))(store i64 sp 0 sd)(store i64 sp 8 wt)(let((p4 i64(if(!= ap 0)(ptr->i64 sp)sd))(op i64(if(!= ap 0)7 8)))(impl(wasm32(progn))(windows(progn))(aarch64(if(and(!=(and(call \"rt_w1f_media_hw_flags\")4)0)(>= kn 4))(progn(set! dn(and kn -4))(set! ac(call \"rt_simd_batch_hw\"(or op 256)cp kp w dn p4)))))(portable(let((fl i64(call \"rt_w1f_media_hw_flags\")))(if(and(!=(and fl 4)0)(>= kn 8))(progn(set! dn(and kn -8))(set! ac(call \"rt_simd_batch_hw\"(or op(if(!=(and fl 64)0)1024 512))cp kp w dn p4))))))))(if(< dn kn)(set! ac(+ ac(call \"rt_w1d_sb_cms3_sw\" cp kp w sd wt dn kn ap))))(ret(if(!= ap 0)out(fix-word(shl ac 3))))))))"
        ],
        vec![
            "rt_b_i32_vec_cms3_add",
            vec![
                vec![sym("c"), sym("val")],
                vec![sym("k"), sym("val")],
                vec![sym("w"), sym("val")],
                vec![sym("s"), sym("val")],
                vec![true, sym("val")]
            ],
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_b_i32_vec_cms3_add\"((c val)(k val)(w val)(s val)(t val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_cms3_add\" c k w s t 0))"
        ],
        vec![
            "rt_fbip_i32_vec_cms3_add",
            vec![
                vec![sym("c"), sym("val")],
                vec![sym("k"), sym("val")],
                vec![sym("w"), sym("val")],
                vec![sym("s"), sym("val")],
                vec![true, sym("val")]
            ],
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_fbip_i32_vec_cms3_add\"((c val)(k val)(w val)(s val)(t val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_cms3_add\" c k w s t 1))"
        ],
        vec![
            "rt_b_i32_vec_cms3_sum",
            vec![
                vec![sym("c"), sym("val")],
                vec![sym("k"), sym("val")],
                vec![sym("w"), sym("val")],
                vec![sym("s"), sym("val")]
            ],
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_b_i32_vec_cms3_sum\"((c val)(k val)(w val)(s val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_cms3_add\" c k w s(fix-word 0)2))"
        ]
    ]
}

/// Eagerly parse all SIMD batch / CMS3 specs into AIR routine forms.
// local
fn xa_air_rt_w1d_simd_batch_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_w1d_simd_batch_loop(tail(xs), cons(head(xa_std_parse_lisp(nth(4, head(xs)))), acc))
    }
}

/// Wrap SIMD batch / CMS3 specs as lazy `'parse-one` routine shells preserving exact ABI headers.
// local
fn xa_air_rt_w1d_simd_batch_lazy_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let s = head(xs);
        xa_air_rt_w1d_simd_batch_lazy_loop(tail(xs), cons(
            vec![
                sym("routine"),
                nth(0, s),
                nth(1, s),
                sym("->"),
                nth(2, s),
                nth(3, s),
                vec![sym("xa-lazy-rt"), sym("parse-one"), nth(4, s)]
            ],
            acc
        ))
    }
}

/// Exact ABI header map `{tmpl-sym -> (params rets attrs)}` for packed typed vector lazy shells.
// local
fn xa_air_rt_w1d_pvec_hdr_map() -> Val {
    xa_air_rt_w1n_index_tmpls(
        vec![
            vec![
                sym("vecp"),
                vec![vec![sym("x"), sym("val")]],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ],
            vec![
                sym("len"),
                vec![vec![sym("v"), sym("val")]],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ],
            vec![sym("from-list"), vec![vec![sym("lst"), sym("val")]], vec![sym("val")], None],
            vec![sym("from-list-z"), vec![vec![sym("lst"), sym("val")]], vec![sym("val")], None],
            vec![
                sym("ref"),
                vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")]],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ],
            vec![
                sym("set-slow"),
                vec![sym("app-p3"), vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")]],
                vec![sym("val")],
                None
            ],
            vec![
                sym("set"),
                vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ],
            vec![
                sym("set-int"),
                vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ],
            vec![
                sym("fbip-slow"),
                vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], vec![sym("val_v"), sym("val")]],
                vec![sym("val")],
                None
            ],
            vec![
                sym("fbip"),
                vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ],
            vec![
                sym("fbip-int"),
                vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ],
            vec![
                sym("ew-lanes"),
                vec![
                    vec![sym("dp"), sym("i64")],
                    vec![sym("pa"), sym("i64")],
                    vec![sym("pb"), sym("i64")],
                    vec![sym("n"), sym("i64")],
                    vec![sym("res"), sym("val")]
                ],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ],
            vec![
                sym("add32-slow"),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                vec![sym("val")],
                None
            ],
            vec![
                sym("ew-fast-32"),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ],
            vec![
                sym("ew-fast-64"),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ],
            vec![
                sym("make32-slow"),
                vec![vec![sym("n"), sym("i64")], vec![sym("init"), sym("val")]],
                vec![sym("val")],
                None
            ],
            vec![sym("sum-sb"), vec![vec![sym("v"), sym("val")]], vec![sym("val")], None],
            vec![
                sym("vec-sum-fast"),
                vec![vec![sym("v"), sym("val")]],
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")]
            ]
        ],
        HashMap::new()
    )
}

/// Public indexed template map for lazy packed typed vector routine expansion (expected O(1) lookup).
pub fn xa_air_rt_w1d_pvec_tmpls() -> Val {
    xa_air_rt_w1n_index_tmpls(
        xa_append_fast(xa_air_rt_w1d_pvec_tmpls_a(), xa_air_rt_w1d_pvec_tmpls_b()),
        HashMap::new()
    )
}

/// Public helper expanding a single packed typed vector template item on demand (expected O(1) map lookup).
pub fn xa_air_rt_w1d_pvec_expand_one(it: Val, tmpls_m: Val) -> Val {
    if al_eq(nth(3, it), sym("->")) {
        it
    } else {
        let e = tmpls_m.get(nth(2, it));
        if e.is_none() {
            panic!("{}", "xa-air-rt-w1d-pvec-find: unknown template");
        }
        head(xa_air_rt_sub_rows(nth(2, e), nth(1, e), vec![cons(nth(1, it), tail(tail(tail(it))))], None))
    }
}

/// Raw list of Group D packed vector parts 01..17.
// local
fn xa_air_rt_w1d_pvec_parts() -> Val {
    vec![
        xa_air_rt_w1d_pvec_p01(),
        xa_air_rt_w1d_pvec_p02(),
        xa_air_rt_w1d_pvec_p03(),
        xa_air_rt_w1d_pvec_p04(),
        xa_air_rt_w1d_pvec_p05(),
        xa_air_rt_w1d_pvec_p06(),
        xa_air_rt_w1d_pvec_p07(),
        xa_air_rt_w1d_pvec_p08(),
        xa_air_rt_w1d_pvec_p09(),
        xa_air_rt_w1d_pvec_p10(),
        xa_air_rt_w1d_pvec_p11(),
        xa_air_rt_w1d_pvec_p12(),
        xa_air_rt_w1d_pvec_p13(),
        xa_air_rt_w1d_pvec_p14(),
        xa_air_rt_w1d_pvec_p15(),
        xa_air_rt_w1d_pvec_p16(),
        xa_air_rt_w1d_pvec_p17()
    ]
}

/// Returns Wave 1 Data packed typed vector routines (i64, f64, f32, i32, u8),
/// FBIP in-place mutators, and chunked arithmetic/reduction/dot/axpy kernels (eagerly expanded).
pub fn xa_air_rt_w1d_pvec_routines() -> Val {
    cons(
        xa_air_rt_w1d_find_byte_raw_routine(),
        xa_append_fast(
            xa_air_rt_w1d_pvec_expand(xa_air_rt_w1d_pvec_parts(), None, xa_append_fast(xa_air_rt_w1d_pvec_tmpls_a(), xa_air_rt_w1d_pvec_tmpls_b()), None),
            xa_air_rt_w1d_simd_batch_loop(xa_air_rt_w1d_simd_batch_specs(), None)
        )
    )
}

/// Lazy Wave 1 Data packed typed vector routines deferring template expansion and parse-lisp until reachable.
pub fn xa_air_rt_w1d_pvec_routines_lazy() -> Val {
    cons(
        xa_air_rt_w1d_find_byte_raw_routine(),
        xa_append_fast(
            xa_air_rt_w1n_lazy_tmpl_parts(
                xa_air_rt_w1d_pvec_parts(),
                None,
                sym("pvec"),
                xa_air_rt_w1d_pvec_hdr_map(),
                None
            ),
            xa_air_rt_w1d_simd_batch_lazy_loop(xa_air_rt_w1d_simd_batch_specs(), None)
        )
    )
}

