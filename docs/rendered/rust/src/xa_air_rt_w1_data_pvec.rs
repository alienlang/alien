// [Alien pure view (rust) | 22 fns, 0 structs | 0 effectful]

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

/// Part 1 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_b_i64_vecp` .. `rt_w1d_i64_vec_set_slow` (7 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_01() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_i64_vecp",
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
                            136
                        ],
                        vec![sym("true")],
                        vec![None]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i64_vec_len",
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
                    vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("vp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("vp"), 0], 248], 136],
                        vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("load"), sym("i64"), sym("vp"), 8], 3]]
                    ]
                ]
            ]
        ],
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
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 136]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![sym("storex"), sym("i64"), sym("pp"), sym("i"), 8, 16, sym("iv")],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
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
                                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]],
                                    vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 3]]
                                ],
                                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 136]],
                                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                                vec![
                                    sym("while"),
                                    vec![sym(">"), sym("k"), 0],
                                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("iv")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 8, sym("iv")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 16, sym("iv")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 24, sym("iv")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 32, sym("iv")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 40, sym("iv")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 48, sym("iv")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 56, sym("iv")],
                                    vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 64]],
                                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("and"), sym("n"), 7]],
                                vec![
                                    sym("while"),
                                    vec![sym(">"), sym("k"), 0],
                                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("iv")],
                                    vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 8]],
                                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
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
                        vec![sym(">"), sym("n"), 33554432],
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
                        vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 8]]],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                        vec![sym("c2"), sym("val"), sym("lst")],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 136]],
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
                                vec![sym("ev"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_i64", sym("el")]]
                            ],
                            vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 16, sym("ev")],
                            vec![sym("set!"), sym("c2"), sym("tl")],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i64_vec_ref",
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
                    vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ov"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("ov"), -5], 248], 136],
                        vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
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
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i64_vec_set_slow",
            vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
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
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 6], 1]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("ov"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]]
                    ],
                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("p")], vec![sym("i64->ptr"), sym("ov")], sym("totb")],
                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 16, sym("nv")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ]
    ]
}

/// Part 2 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_b_i64_vec_set` .. `rt_b_i64_vec_sum` (5 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_02() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_i64_vec_set",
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
                    vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                            136
                        ],
                        vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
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
                                vec![sym("<"), sym("i"), 0],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                            ],
                            vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]],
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
                                                    vec![sym("i64->ptr"), sym("cur")],
                                                    vec![sym("i64->ptr"), sym("ov")],
                                                    sym("totb")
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
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_fbip_i64_vec_set_slow",
            vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("nv"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_i64", sym("val_v")]]],
                vec![
                    sym("storex"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                    sym("i"),
                    8,
                    16,
                    sym("nv")
                ],
                vec![sym("ret"), sym("v")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_i64_vec_set",
            vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_b_i64_vec_set", sym("v"), sym("idx"), sym("val_v")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                            136
                        ],
                        vec![sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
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
                            vec![sym("tailcall"), "rt_b_i64_vec_set", sym("v"), sym("idx"), sym("val_v")]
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
                                    vec![sym("<"), sym("i"), 0],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                ],
                                vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]],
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
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i64_sum_lanes",
            vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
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
                                    vec![sym("sar"), vec![sym("load"), sym("i64"), sym("c"), 0], 32],
                                    vec![sym("sar"), vec![sym("load"), sym("i64"), sym("c"), 8], 32]
                                ],
                                vec![
                                    sym("+"),
                                    vec![sym("sar"), vec![sym("load"), sym("i64"), sym("c"), 16], 32],
                                    vec![sym("sar"), vec![sym("load"), sym("i64"), sym("c"), 24], 32]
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
                        vec![sym("+"), sym("sh"), vec![sym("sar"), vec![sym("load"), sym("i64"), sym("c"), 0], 32]]
                    ],
                    vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 8]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![sym("ret"), sym("sh"), sym("sl")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i64_vec_sum",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_i64v", sym("w")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ov"), sym("i64"), vec![sym("-"), sym("w"), 5]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 0], 248],
                            136
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_err_not_i64v", sym("w")],
                            vec![sym("ret"), vec![None]]
                        ]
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
                            sym("let-mv"),
                            vec![vec![sym("sh"), sym("i64")], vec![sym("sl"), sym("i64")]],
                            vec![
                                sym("call"),
                                "rt_w1d_i64_sum_lanes",
                                vec![sym("+"), vec![sym("val->i64"), sym("v")], 11],
                                sym("n")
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
            ]
        ]
    ]
}

/// Part 3 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_b_f64_vecp` .. `rt_w1d_fbip_f64_vec_set_slow` (7 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_03() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_f64_vecp",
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
                            56
                        ],
                        vec![sym("true")],
                        vec![None]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_len",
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
                    vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("vp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("vp"), 0], 248], 56],
                        vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("load"), sym("i64"), sym("vp"), 8], 3]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_from_list",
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
                        vec![sym(">"), sym("n"), 33554432],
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
                        vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 8]]],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                        vec![sym("c2"), sym("val"), sym("lst")],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]],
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
                                vec![sym("fv"), sym("f64"), vec![sym("call"), "rt_w1d_val_to_f64", sym("el")]]
                            ],
                            vec![sym("storex"), sym("f64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 16, sym("fv")],
                            vec![sym("set!"), sym("c2"), sym("tl")],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_ref",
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
                    vec![sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ov"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("ov"), -5], 248], 56],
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
                            vec![sym("tailcall"), "rt_f64_box", vec![sym("loadx"), sym("f64"), sym("ov"), sym("i"), 8, 11]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64_vec_set_slow",
            vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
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
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 6], 1]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("ov"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]]
                    ],
                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("p")], vec![sym("i64->ptr"), sym("ov")], sym("totb")],
                    vec![sym("storex"), sym("f64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 16, sym("fv")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        vec![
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
                                vec![sym("<"), sym("i"), 0],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                            ],
                            vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]],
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
                                                        vec![sym("i64->ptr"), sym("cur")],
                                                        vec![sym("i64->ptr"), sym("ov")],
                                                        sym("totb")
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
        ],
        vec![
            sym("routine"),
            "rt_w1d_fbip_f64_vec_set_slow",
            vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("fv"), sym("f64"), vec![sym("call"), "rt_w1d_val_to_f64", sym("val_v")]]],
                vec![
                    sym("storex"),
                    sym("f64"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                    sym("i"),
                    8,
                    16,
                    sym("fv")
                ],
                vec![sym("ret"), sym("v")]
            ]
        ]
    ]
}

/// Part 4 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_fbip_f64_vec_set`, verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_04() -> Val {
    vec![
        vec![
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
                                    vec![sym("<"), sym("i"), 0],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                ],
                                vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]],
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
        ]
    ]
}

/// Part 5 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_w1d_f64_sum_chunk`, verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_05() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_f64_sum_chunk",
            vec![
                vec![sym("v"), sym("val")],
                vec![sym("start"), sym("i64")],
                vec![sym("m"), sym("i64")],
                vec![sym("has_avx"), sym("i64")]
            ],
            sym("->"),
            vec![sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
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
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("has_avx"), 0], vec![sym("<"), sym("m"), 4]],
                            vec![sym("tailcall"), "rt_w1x_f64_sum_sse", sym("cur"), sym("m")]
                        ],
                        vec![sym("tailcall"), "rt_w1x_f64_sum_avx", sym("cur"), sym("m")]
                    ]
                ],
                vec![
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
                ],
                vec![
                    sym("portable"),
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
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("has_avx"), 0], vec![sym(">="), sym("m"), 4]],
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
                                    vec![sym("x01"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x10"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x11"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x20"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x21"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x30"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x31"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("lim8"), sym("i64"), vec![sym("and"), sym("m"), -8]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), sym("lim8")],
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
                                    vec![
                                        sym("set!"),
                                        sym("x10"),
                                        vec![sym("fadd"), sym("x10"), vec![sym("load"), sym("f64"), sym("cur"), 16]]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("x11"),
                                        vec![sym("fadd"), sym("x11"), vec![sym("load"), sym("f64"), sym("cur"), 24]]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("x20"),
                                        vec![sym("fadd"), sym("x20"), vec![sym("load"), sym("f64"), sym("cur"), 32]]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("x21"),
                                        vec![sym("fadd"), sym("x21"), vec![sym("load"), sym("f64"), sym("cur"), 40]]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("x30"),
                                        vec![sym("fadd"), sym("x30"), vec![sym("load"), sym("f64"), sym("cur"), 48]]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("x31"),
                                        vec![sym("fadd"), sym("x31"), vec![sym("load"), sym("f64"), sym("cur"), 56]]
                                    ],
                                    vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 64]],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                ],
                                vec![sym("set!"), sym("x00"), vec![sym("fadd"), sym("x00"), sym("x10")]],
                                vec![sym("set!"), sym("x01"), vec![sym("fadd"), sym("x01"), sym("x11")]],
                                vec![sym("set!"), sym("x20"), vec![sym("fadd"), sym("x20"), sym("x30")]],
                                vec![sym("set!"), sym("x21"), vec![sym("fadd"), sym("x21"), sym("x31")]],
                                vec![sym("set!"), sym("x00"), vec![sym("fadd"), sym("x00"), sym("x20")]],
                                vec![sym("set!"), sym("x01"), vec![sym("fadd"), sym("x01"), sym("x21")]],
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
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 6 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_w1d_f64_dot_chunk` .. `rt_b_f64_vec_sum` (2 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_06() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_f64_dot_chunk",
            vec![
                vec![sym("a"), sym("val")],
                vec![sym("b"), sym("val")],
                vec![sym("start"), sym("i64")],
                vec![sym("m"), sym("i64")],
                vec![sym("has_avx"), sym("i64")]
            ],
            sym("->"),
            vec![sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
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
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("has_avx"), 0], vec![sym("<"), sym("m"), 4]],
                            vec![sym("tailcall"), "rt_w1x_f64_dot_sse", sym("ca"), sym("cb"), sym("m")]
                        ],
                        vec![sym("tailcall"), "rt_w1x_f64_dot_avx", sym("ca"), sym("cb"), sym("m")]
                    ]
                ],
                vec![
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
                ],
                vec![
                    sym("portable"),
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
                            vec![sym("k"), sym("i64"), 0],
                            vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("has_avx"), 0], vec![sym(">="), sym("m"), 4]],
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
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("x00"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x01"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x10"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x11"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x20"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x21"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x30"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("x31"), sym("f64"), vec![sym("f"), 0.0]],
                                    vec![sym("lim8"), sym("i64"), vec![sym("and"), sym("m"), -8]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), sym("lim8")],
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
                                    vec![
                                        sym("set!"),
                                        sym("x10"),
                                        vec![
                                            sym("fadd"),
                                            sym("x10"),
                                            vec![
                                                sym("fmul"),
                                                vec![sym("load"), sym("f64"), sym("ca"), 16],
                                                vec![sym("load"), sym("f64"), sym("cb"), 16]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("x11"),
                                        vec![
                                            sym("fadd"),
                                            sym("x11"),
                                            vec![
                                                sym("fmul"),
                                                vec![sym("load"), sym("f64"), sym("ca"), 24],
                                                vec![sym("load"), sym("f64"), sym("cb"), 24]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("x20"),
                                        vec![
                                            sym("fadd"),
                                            sym("x20"),
                                            vec![
                                                sym("fmul"),
                                                vec![sym("load"), sym("f64"), sym("ca"), 32],
                                                vec![sym("load"), sym("f64"), sym("cb"), 32]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("x21"),
                                        vec![
                                            sym("fadd"),
                                            sym("x21"),
                                            vec![
                                                sym("fmul"),
                                                vec![sym("load"), sym("f64"), sym("ca"), 40],
                                                vec![sym("load"), sym("f64"), sym("cb"), 40]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("x30"),
                                        vec![
                                            sym("fadd"),
                                            sym("x30"),
                                            vec![
                                                sym("fmul"),
                                                vec![sym("load"), sym("f64"), sym("ca"), 48],
                                                vec![sym("load"), sym("f64"), sym("cb"), 48]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("x31"),
                                        vec![
                                            sym("fadd"),
                                            sym("x31"),
                                            vec![
                                                sym("fmul"),
                                                vec![sym("load"), sym("f64"), sym("ca"), 56],
                                                vec![sym("load"), sym("f64"), sym("cb"), 56]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 64]],
                                    vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 64]],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                ],
                                vec![sym("set!"), sym("x00"), vec![sym("fadd"), sym("x00"), sym("x10")]],
                                vec![sym("set!"), sym("x01"), vec![sym("fadd"), sym("x01"), sym("x11")]],
                                vec![sym("set!"), sym("x20"), vec![sym("fadd"), sym("x20"), sym("x30")]],
                                vec![sym("set!"), sym("x21"), vec![sym("fadd"), sym("x21"), sym("x31")]],
                                vec![sym("set!"), sym("x00"), vec![sym("fadd"), sym("x00"), sym("x20")]],
                                vec![sym("set!"), sym("x01"), vec![sym("fadd"), sym("x01"), sym("x21")]],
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
                            ]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_sum",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("w")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_err_not_f64v", sym("w")],
                            vec![sym("ret"), vec![None]]
                        ]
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
                                vec![sym(">="), sym("n"), 16384],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ch"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("n"), 2], -8]],
                                        vec![
                                            sym("c0"),
                                            sym("f64"),
                                            vec![sym("call"), "rt_w1d_f64_sum_chunk", sym("v"), 0, sym("ch"), sym("has_avx")]
                                        ],
                                        vec![
                                            sym("c1"),
                                            sym("f64"),
                                            vec![sym("call"), "rt_w1d_f64_sum_chunk", sym("v"), sym("ch"), sym("ch"), sym("has_avx")]
                                        ],
                                        vec![
                                            sym("c2"),
                                            sym("f64"),
                                            vec![
                                                sym("call"),
                                                "rt_w1d_f64_sum_chunk",
                                                sym("v"),
                                                vec![sym("*"), sym("ch"), 2],
                                                sym("ch"),
                                                sym("has_avx")
                                            ]
                                        ],
                                        vec![sym("s3"), sym("i64"), vec![sym("*"), sym("ch"), 3]],
                                        vec![
                                            sym("c3"),
                                            sym("f64"),
                                            vec![
                                                sym("call"),
                                                "rt_w1d_f64_sum_chunk",
                                                sym("v"),
                                                sym("s3"),
                                                vec![sym("-"), sym("n"), sym("s3")],
                                                sym("has_avx")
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
                                    vec![sym("call"), "rt_w1d_f64_sum_chunk", sym("v"), 0, sym("n"), sym("has_avx")]
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_f64_box", sym("acc")]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 7 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_w1d_f64_add_lanes` .. `rt_b_f64_vec_mul` (4 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_07() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_f64_add_lanes",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("pa"), sym("i64")],
                vec![sym("pb"), sym("i64")],
                vec![sym("n"), sym("i64")]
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
                        vec![sym("tailcall"), "rt_w1x_f64_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
                    ],
                    vec![sym("tailcall"), "rt_w1x_f64_add_avx", sym("dp"), sym("pa"), sym("pb"), sym("n")]
                ],
                vec![
                    sym("aarch64"),
                    vec![sym("tailcall"), "rt_w1x_f64_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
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
                                sym("f64"),
                                sym("d"),
                                0,
                                vec![
                                    sym("fadd"),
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
                                    sym("fadd"),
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
                                    sym("fadd"),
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
                                    sym("fadd"),
                                    vec![sym("load"), sym("f64"), sym("x"), 24],
                                    vec![sym("load"), sym("f64"), sym("y"), 24]
                                ]
                            ],
                            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 32]],
                            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 32]],
                            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 32]],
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
                                vec![
                                    sym("fadd"),
                                    vec![sym("load"), sym("f64"), sym("x"), 0],
                                    vec![sym("load"), sym("f64"), sym("y"), 0]
                                ]
                            ],
                            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 8]],
                            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 8]],
                            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 8]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_add",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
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
                            56
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wa")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                            56
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wb")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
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
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("na"), sym("nb")],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("na"), 1]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("na"), 8]]],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("na")],
                        vec![
                            sym("call-void"),
                            "rt_w1d_f64_add_lanes",
                            vec![sym("+"), sym("p"), 16],
                            vec![sym("+"), vec![sym("val->i64"), sym("a")], 11],
                            vec![sym("+"), vec![sym("val->i64"), sym("b")], 11],
                            sym("na")
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64_mul_lanes",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("pa"), sym("i64")],
                vec![sym("pb"), sym("i64")],
                vec![sym("n"), sym("i64")]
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
                        vec![sym("tailcall"), "rt_w1x_f64_mul_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
                    ],
                    vec![sym("tailcall"), "rt_w1x_f64_mul_avx", sym("dp"), sym("pa"), sym("pb"), sym("n")]
                ],
                vec![
                    sym("aarch64"),
                    vec![sym("tailcall"), "rt_w1x_f64_mul_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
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
                                sym("f64"),
                                sym("d"),
                                0,
                                vec![
                                    sym("fmul"),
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
                                    sym("fmul"),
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
                                    sym("fmul"),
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
                                    sym("fmul"),
                                    vec![sym("load"), sym("f64"), sym("x"), 24],
                                    vec![sym("load"), sym("f64"), sym("y"), 24]
                                ]
                            ],
                            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 32]],
                            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 32]],
                            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 32]],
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
                                vec![
                                    sym("fmul"),
                                    vec![sym("load"), sym("f64"), sym("x"), 0],
                                    vec![sym("load"), sym("f64"), sym("y"), 0]
                                ]
                            ],
                            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 8]],
                            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 8]],
                            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 8]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_mul",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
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
                            56
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wa")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                            56
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wb")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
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
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("na"), sym("nb")],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("na"), 1]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("na"), 8]]],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("na")],
                        vec![
                            sym("call-void"),
                            "rt_w1d_f64_mul_lanes",
                            vec![sym("+"), sym("p"), 16],
                            vec![sym("+"), vec![sym("val->i64"), sym("a")], 11],
                            vec![sym("+"), vec![sym("val->i64"), sym("b")], 11],
                            sym("na")
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 8 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_w1d_f64_scale_lanes` .. `rt_b_f64_vec_axpy` (5 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_08() -> Val {
    vec![
        vec![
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
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_scale",
            vec![vec![sym("v"), sym("val")], vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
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
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wv")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("sc"), sym("f64"), vec![sym("call"), "rt_w1d_scalar_f64", sym("s")]],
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
                        vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 8]]]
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
                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                        vec![
                            sym("call-void"),
                            "rt_w1d_f64_scale_lanes",
                            vec![sym("+"), sym("p"), 16],
                            vec![sym("+"), vec![sym("val->i64"), sym("v")], 11],
                            sym("n"),
                            sym("sc")
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_dot",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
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
                            56
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wa")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                            56
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wb")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("na"), sym("nb")],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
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
                            vec![sym(">="), sym("na"), 16384],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("ch"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("na"), 2], -8]],
                                    vec![
                                        sym("c0"),
                                        sym("f64"),
                                        vec![sym("call"), "rt_w1d_f64_dot_chunk", sym("a"), sym("b"), 0, sym("ch"), sym("has_avx")]
                                    ],
                                    vec![
                                        sym("c1"),
                                        sym("f64"),
                                        vec![sym("call"), "rt_w1d_f64_dot_chunk", sym("a"), sym("b"), sym("ch"), sym("ch"), sym("has_avx")]
                                    ],
                                    vec![
                                        sym("c2"),
                                        sym("f64"),
                                        vec![
                                            sym("call"),
                                            "rt_w1d_f64_dot_chunk",
                                            sym("a"),
                                            sym("b"),
                                            vec![sym("*"), sym("ch"), 2],
                                            sym("ch"),
                                            sym("has_avx")
                                        ]
                                    ],
                                    vec![sym("s3"), sym("i64"), vec![sym("*"), sym("ch"), 3]],
                                    vec![
                                        sym("c3"),
                                        sym("f64"),
                                        vec![
                                            sym("call"),
                                            "rt_w1d_f64_dot_chunk",
                                            sym("a"),
                                            sym("b"),
                                            sym("s3"),
                                            vec![sym("-"), sym("na"), sym("s3")],
                                            sym("has_avx")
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
                                vec![sym("call"), "rt_w1d_f64_dot_chunk", sym("a"), sym("b"), 0, sym("na"), sym("has_avx")]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_f64_box", sym("acc")]
                    ]
                ]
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
                        vec![sym(">"), sym("nf"), 0],
                        vec![
                            sym("tailcall"),
                            "rt_w1x_f64_axpy_avx",
                            sym("dp"),
                            sym("px"),
                            sym("py"),
                            sym("nf"),
                            sym("nu"),
                            sym("sc")
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1x_f64_axpy_sse", sym("dp"), sym("px"), sym("py"), sym("nu"), sym("sc")]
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
                            sym("sc")
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1x_f64_axpy_sse", sym("dp"), sym("px"), sym("py"), sym("nu"), sym("sc")]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                            vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("px")]],
                            vec![sym("y"), sym("ptr"), vec![sym("i64->ptr"), sym("py")]],
                            vec![sym("k"), sym("i64"), sym("nf")]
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
                        vec![sym("set!"), sym("k"), sym("nu")],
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
                        vec![sym("ret")]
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
            vec![
                sym("let*"),
                vec![
                    vec![sym("sc"), sym("f64"), vec![sym("call"), "rt_w1d_scalar_f64", sym("a")]],
                    vec![sym("wx"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![sym("wy"), sym("i64"), vec![sym("val->i64"), sym("y")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wx"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wx"), 5]], 0],
                                248
                            ],
                            56
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wx")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wy"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wy"), 5]], 0],
                                248
                            ],
                            56
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wy")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("nx"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wx"), 5]], 8]
                        ],
                        vec![
                            sym("ny"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wy"), 5]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("nx"), sym("ny")],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("nx"), 1]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("nx"), 8]]],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                            vec![
                                sym("has_avx"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("nx")],
                        vec![
                            sym("call-void"),
                            "rt_w1d_f64_axpy_lanes",
                            vec![sym("+"), sym("p"), 16],
                            vec![sym("+"), vec![sym("val->i64"), sym("x")], 11],
                            vec![sym("+"), vec![sym("val->i64"), sym("y")], 11],
                            vec![sym("if"), vec![sym("!="), sym("has_avx"), 0], vec![sym("shr"), sym("nx"), 2], 0],
                            vec![sym("if"), vec![sym("!="), sym("has_avx"), 0], vec![sym("and"), sym("nx"), 3], sym("nx")],
                            sym("sc")
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 9 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_fbip_f64_vec_axpy` .. `rt_b_f32_vec_from_list` (6 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_09() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_fbip_f64_vec_axpy",
            vec![vec![sym("a"), sym("val")], vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_b_f64_vec_axpy", sym("a"), sym("x"), sym("y")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sc"), sym("f64"), vec![sym("call"), "rt_w1d_scalar_f64", sym("a")]],
                    vec![sym("wx"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![sym("wy"), sym("i64"), vec![sym("val->i64"), sym("y")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wx"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wx"), 5]], 0],
                                248
                            ],
                            56
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wx")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wy"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wy"), 5]], 0],
                                248
                            ],
                            56
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f64v", sym("wy")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("call"), "rt_w1d_in_nursery", vec![sym("-"), sym("wy"), 5]], 0],
                    vec![sym("tailcall"), "rt_b_f64_vec_axpy", sym("a"), sym("x"), sym("y")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("nx"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("x")], 5]],
                                8
                            ]
                        ],
                        vec![
                            sym("ny"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("y")], 5]],
                                8
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("nx"), sym("ny")],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("nx"), 1]]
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
                            sym("call-void"),
                            "rt_w1d_f64_axpy_lanes",
                            vec![sym("+"), vec![sym("val->i64"), sym("y")], 11],
                            vec![sym("+"), vec![sym("val->i64"), sym("x")], 11],
                            vec![sym("+"), vec![sym("val->i64"), sym("y")], 11],
                            vec![sym("if"), vec![sym("!="), sym("has_avx"), 0], vec![sym("shr"), sym("nx"), 2], 0],
                            vec![sym("if"), vec![sym("!="), sym("has_avx"), 0], vec![sym("and"), sym("nx"), 3], sym("nx")],
                            sym("sc")
                        ],
                        vec![sym("ret"), sym("y")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vecp",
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
                            88
                        ],
                        vec![sym("true")],
                        vec![None]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vec_len",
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
                    vec![vec![sym("vp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("vp"), 0], 248], 88],
                        vec![sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("w")]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("load"), sym("i64"), sym("vp"), 8], 3]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f32_vec_make_slow",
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
                    vec![sym("fb"), sym("i32"), vec![sym("call"), "rt_w1d_val_to_f32_bits", sym("init")]],
                    vec![
                        sym("totb"),
                        sym("i64"),
                        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8]
                    ],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 88]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![sym("storex"), sym("i32"), sym("pp"), sym("i"), 4, 16, sym("fb")],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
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
                                    vec![sym("q"), sym("i64"), vec![sym("shr"), sym("n"), 3]]
                                ],
                                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 88]],
                                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                                vec![
                                    sym("while"),
                                    vec![sym(">"), sym("q"), 0],
                                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 8, sym("w64")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 16, sym("w64")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 24, sym("w64")],
                                    vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                                    vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                ],
                                vec![sym("set!"), sym("q"), vec![sym("and"), vec![sym("shr"), sym("n"), 1], 3]],
                                vec![
                                    sym("while"),
                                    vec![sym(">"), sym("q"), 0],
                                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                    vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 8]],
                                    vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("n"), 1], 0],
                                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("u32")]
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
                        vec![sym(">"), sym("n"), 134217724],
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
                        vec![
                            sym("totb"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 4]], 7], -8]
                        ],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                        vec![sym("c2"), sym("val"), sym("lst")],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 88]],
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
                                vec![sym("fb"), sym("i32"), vec![sym("call"), "rt_w1d_val_to_f32_bits", sym("el")]]
                            ],
                            vec![sym("storex"), sym("i32"), vec![sym("i64->ptr"), sym("p")], sym("i"), 4, 16, sym("fb")],
                            vec![sym("set!"), sym("c2"), sym("tl")],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ]
    ]
}

/// Part 10 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_b_f32_vec_ref` .. `rt_w1d_f32_sum4_lanes` (6 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_10() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_f32_vec_ref",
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
                    vec![sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ov"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("ov"), -5], 248], 88],
                        vec![sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("w")]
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
                            vec![
                                sym("tailcall"),
                                "rt_f64_box",
                                vec![sym("f32->f64"), vec![sym("loadx"), sym("f32"), sym("ov"), sym("i"), 4, 11]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f32_vec_set_slow",
            vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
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
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 6], 1]]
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
                        vec![sym("ov"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]]
                    ],
                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("p")], vec![sym("i64->ptr"), sym("ov")], sym("totb")],
                    vec![sym("storex"), sym("i32"), vec![sym("i64->ptr"), sym("p")], sym("i"), 4, 16, sym("fb")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vec_set",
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
                                vec![sym("<"), sym("i"), 0],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                            ],
                            vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]],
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
                                                    vec![sym("i64->ptr"), sym("cur")],
                                                    vec![sym("i64->ptr"), sym("ov")],
                                                    sym("totb")
                                                ],
                                                vec![sym("storex"), sym("i32"), vec![sym("i64->ptr"), sym("cur")], sym("i"), 4, 16, sym("fb")],
                                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_w1d_f32_vec_set_slow", sym("v"), sym("i"), sym("val_v")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_fbip_f32_vec_set_slow",
            vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("fb"), sym("i32"), vec![sym("call"), "rt_w1d_val_to_f32_bits", sym("val_v")]]],
                vec![
                    sym("storex"),
                    sym("i32"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                    sym("i"),
                    4,
                    16,
                    sym("fb")
                ],
                vec![sym("ret"), sym("v")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_f32_vec_set",
            vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_b_f32_vec_set", sym("v"), sym("idx"), sym("val_v")]
            ],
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
                            vec![sym("tailcall"), "rt_b_f32_vec_set", sym("v"), sym("idx"), sym("val_v")]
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
                                    vec![sym("<"), sym("i"), 0],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                ],
                                vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]],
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
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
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
        ]
    ]
}

/// Part 11 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_w1d_f32_dot4_lanes` .. `rt_w1d_f32_red_tiled` (2 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_11() -> Val {
    vec![
        vec![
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
        ],
        vec![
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
        ]
    ]
}

/// Part 12 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_w1d_f32_red_chunk`, verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_12() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_f32_red_chunk",
            vec![
                vec![sym("a"), sym("val")],
                vec![sym("b"), sym("val")],
                vec![sym("start"), sym("i64")],
                vec![sym("m"), sym("i64")],
                vec![sym("has_avx"), sym("i64")],
                vec![sym("dot"), sym("i64")]
            ],
            sym("->"),
            vec![sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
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
                ],
                vec![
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
                ],
                vec![
                    sym("portable"),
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
                    ]
                ]
            ]
        ]
    ]
}

/// Part 13 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_b_f32_vec_sum` .. `rt_b_f32_vec_scale` (5 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_13() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_f32_vec_sum",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f32v", sym("w")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_err_not_f32v", sym("w")],
                            vec![sym("ret"), vec![None]]
                        ]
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
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("pa"), sym("i64")],
                vec![sym("pb"), sym("i64")],
                vec![sym("n"), sym("i64")]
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
                        vec![sym("tailcall"), "rt_w1x_f32_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
                    ],
                    vec![sym("tailcall"), "rt_w1x_f32_add_avx", sym("dp"), sym("pa"), sym("pb"), sym("n")]
                ],
                vec![
                    sym("aarch64"),
                    vec![sym("tailcall"), "rt_w1x_f32_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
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
                                sym("f32"),
                                sym("d"),
                                0,
                                vec![
                                    sym("f32-add"),
                                    vec![sym("load"), sym("f32"), sym("x"), 0],
                                    vec![sym("load"), sym("f32"), sym("y"), 0]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("f32"),
                                sym("d"),
                                4,
                                vec![
                                    sym("f32-add"),
                                    vec![sym("load"), sym("f32"), sym("x"), 4],
                                    vec![sym("load"), sym("f32"), sym("y"), 4]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("f32"),
                                sym("d"),
                                8,
                                vec![
                                    sym("f32-add"),
                                    vec![sym("load"), sym("f32"), sym("x"), 8],
                                    vec![sym("load"), sym("f32"), sym("y"), 8]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("f32"),
                                sym("d"),
                                12,
                                vec![
                                    sym("f32-add"),
                                    vec![sym("load"), sym("f32"), sym("x"), 12],
                                    vec![sym("load"), sym("f32"), sym("y"), 12]
                                ]
                            ],
                            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 16]],
                            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 16]],
                            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 16]],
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
                                vec![
                                    sym("f32-add"),
                                    vec![sym("load"), sym("f32"), sym("x"), 0],
                                    vec![sym("load"), sym("f32"), sym("y"), 0]
                                ]
                            ],
                            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 4]],
                            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 4]],
                            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 4]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vec_add",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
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
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f32v", sym("wa")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f32v", sym("wb")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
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
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("na"), sym("nb")],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_f32add_len"], vec![sym("ret"), vec![None]]]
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
                                vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("*"), sym("na"), 4]], 7], -8]
                            ],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 88]],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("na")],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("na"), 0],
                            vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_f32_add_lanes",
                            vec![sym("+"), sym("p"), 16],
                            vec![sym("+"), vec![sym("val->i64"), sym("a")], 11],
                            vec![sym("+"), vec![sym("val->i64"), sym("b")], 11],
                            sym("na")
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f32_scale_lanes",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("pv"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("sc64"), sym("f64")]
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
                        vec![sym("tailcall"), "rt_w1x_f32_scale_sse", sym("dp"), sym("pv"), sym("n"), sym("sc64")]
                    ],
                    vec![sym("tailcall"), "rt_w1x_f32_scale_avx", sym("dp"), sym("pv"), sym("n"), sym("sc64")]
                ],
                vec![
                    sym("aarch64"),
                    vec![sym("tailcall"), "rt_w1x_f32_scale_sse", sym("dp"), sym("pv"), sym("n"), sym("sc64")]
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
                        vec![sym("ret")]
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
            vec![
                sym("let"),
                vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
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
                            88
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f32v", sym("wv")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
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
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                8
                            ]
                        ],
                        vec![
                            sym("totb"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 4]], 7], -8]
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
                            sym("call-void"),
                            "rt_w1d_f32_scale_lanes",
                            vec![sym("+"), sym("p"), 16],
                            vec![sym("+"), vec![sym("val->i64"), sym("v")], 11],
                            sym("n"),
                            vec![sym("f32->f64"), sym("sc")]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 14 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_b_f32_vec_dot` .. `rt_b_i32_vec_from_list` (6 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_14() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_f32_vec_dot",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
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
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f32v", sym("wa")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_f32v", sym("wb")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("na"), sym("nb")],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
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
        vec![
            sym("routine"),
            "rt_b_i32_vecp",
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
                            184
                        ],
                        vec![sym("true")],
                        vec![None]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i32_vec_len",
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
                    vec![vec![sym("vp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("vp"), 0], 248], 184],
                        vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("w")]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("load"), sym("i64"), sym("vp"), 8], 3]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i32_vec_make_slow",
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
                    vec![
                        sym("iv"),
                        sym("i32"),
                        vec![sym("trunc"), sym("i32"), vec![sym("call"), "rt_w1d_val_to_i32", sym("init")]]
                    ],
                    vec![
                        sym("totb"),
                        sym("i64"),
                        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 2]], 7], -8]
                    ],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![sym("storex"), sym("i32"), sym("pp"), sym("i"), 4, 16, sym("iv")],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ],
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
                                        vec![sym("q"), sym("i64"), vec![sym("shr"), sym("n"), 3]]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184]],
                                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                                    vec![
                                        sym("while"),
                                        vec![sym(">"), sym("q"), 0],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 8, sym("w64")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 16, sym("w64")],
                                        vec![sym("store"), sym("i64"), sym("dp"), 24, sym("w64")],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                                        vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                    ],
                                    vec![sym("set!"), sym("q"), vec![sym("and"), vec![sym("shr"), sym("n"), 1], 3]],
                                    vec![
                                        sym("while"),
                                        vec![sym(">"), sym("q"), 0],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 8]],
                                        vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("n"), 1], 0],
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("u32")]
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
                        vec![sym(">"), sym("n"), 134217724],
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
                        vec![
                            sym("totb"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 4]], 7], -8]
                        ],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                        vec![sym("c2"), sym("val"), sym("lst")],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184]],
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
                                vec![
                                    sym("iv"),
                                    sym("i32"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call"), "rt_w1d_val_to_i32", sym("el")]]
                                ]
                            ],
                            vec![sym("storex"), sym("i32"), vec![sym("i64->ptr"), sym("p")], sym("i"), 4, 16, sym("iv")],
                            vec![sym("set!"), sym("c2"), sym("tl")],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ]
    ]
}

/// Part 15 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_b_i32_vec_ref` .. `rt_fbip_i32_vec_set` (4 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_15() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_i32_vec_ref",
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
                    vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ov"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("ov"), -5], 248], 184],
                        vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("w")]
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
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i32_vec_set_slow",
            vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], vec![sym("iv"), sym("i32")]],
            sym("->"),
            vec![sym("val")],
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
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 6], 1]]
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
                        vec![sym("ov"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]]
                    ],
                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("p")], vec![sym("i64->ptr"), sym("ov")], sym("totb")],
                    vec![sym("storex"), sym("i32"), vec![sym("i64->ptr"), sym("p")], sym("i"), 4, 16, sym("iv")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i32_vec_set",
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
                                vec![sym("<"), sym("i"), 0],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                            ],
                            vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                            vec![
                                sym("let"),
                                vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("wv"), 7], 0],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("and"), sym("wv"), 7], 6],
                                        vec![sym("tailcall"), "rt_w1d_err_i32_rng_val"],
                                        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("iv"), sym("i64"), vec![sym("sar"), sym("wv"), 3]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<"), sym("iv"), -2147483648], vec![sym(">"), sym("iv"), 2147483647]],
                                        vec![sym("tailcall"), "rt_w1d_err_i32_rng_val"]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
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
                                                vec![sym("and"), vec![sym("u>="), sym("nxt"), sym("cur")], vec![sym("u<="), sym("nxt"), sym("lim")]],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("hp-set"), sym("nxt")],
                                                    vec![
                                                        sym("memcpy"),
                                                        vec![sym("i64->ptr"), sym("cur")],
                                                        vec![sym("i64->ptr"), sym("ov")],
                                                        sym("totb")
                                                    ],
                                                    vec![
                                                        sym("storex"),
                                                        sym("i32"),
                                                        vec![sym("i64->ptr"), sym("cur")],
                                                        sym("i"),
                                                        4,
                                                        16,
                                                        vec![sym("trunc"), sym("i32"), sym("iv")]
                                                    ],
                                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("tailcall"),
                                        "rt_w1d_i32_vec_set_slow",
                                        sym("v"),
                                        sym("i"),
                                        vec![sym("trunc"), sym("i32"), sym("iv")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_i32_vec_set",
            vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_b_i32_vec_set", sym("v"), sym("idx"), sym("val_v")]
            ],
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
                            vec![sym("tailcall"), "rt_b_i32_vec_set", sym("v"), sym("idx"), sym("val_v")]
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
                                    vec![sym("<"), sym("i"), 0],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                ],
                                vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("wv"), 7], 0],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("wv"), 7], 6],
                                            vec![sym("tailcall"), "rt_w1d_err_i32_rng_val"],
                                            vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("iv"), sym("i64"), vec![sym("sar"), sym("wv"), 3]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("<"), sym("iv"), -2147483648], vec![sym(">"), sym("iv"), 2147483647]],
                                            vec![sym("tailcall"), "rt_w1d_err_i32_rng_val"]
                                        ],
                                        vec![
                                            sym("storex"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("ov")],
                                            sym("i"),
                                            4,
                                            16,
                                            vec![sym("trunc"), sym("i32"), sym("iv")]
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
    ]
}

/// Part 16 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_w1d_i32_sum_lanes` .. `rt_b_i32_vec_add` (4 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_16() -> Val {
    vec![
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
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_i32v", sym("w")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_err_not_i32v", sym("w")],
                            vec![sym("ret"), vec![None]]
                        ]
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
                vec![sym("n"), sym("i64")]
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
                        vec![sym("tailcall"), "rt_w1x_i32_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
                    ],
                    vec![sym("tailcall"), "rt_w1x_i32_add_avx", sym("dp"), sym("pa"), sym("pb"), sym("n")]
                ],
                vec![
                    sym("aarch64"),
                    vec![sym("tailcall"), "rt_w1x_i32_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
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
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i32_vec_add",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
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
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_i32v", sym("wa")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_i32v", sym("wb")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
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
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("na"), sym("nb")],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_i32add_len"], vec![sym("ret"), vec![None]]]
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
                                vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("*"), sym("na"), 4]], 7], -8]
                            ],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                        ],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184]],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, sym("na")],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("na"), 0],
                            vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_i32_add_lanes",
                            vec![sym("+"), sym("p"), 16],
                            vec![sym("+"), vec![sym("val->i64"), sym("a")], 11],
                            vec![sym("+"), vec![sym("val->i64"), sym("b")], 11],
                            sym("na")
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 17 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_w1d_i32_dot_lanes` .. `rt_b_i32_vec_dot` (2 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_17() -> Val {
    vec![
        vec![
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
        ],
        vec![
            sym("routine"),
            "rt_b_i32_vec_dot",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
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
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_i32v", sym("wa")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_not_i32v", sym("wb")],
                        vec![sym("ret"), vec![None]]
                    ]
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
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("na"), sym("nb")],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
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
        ]
    ]
}

/// Part 18 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_b_u8_vecp` .. `rt_b_u8_vec_ref` (6 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_18() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_u8_vecp",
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
                            248
                        ],
                        vec![sym("true")],
                        vec![None]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_len",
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
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("vp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("vp"), 0], 248], 248],
                        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("load"), sym("i64"), sym("vp"), 8], 3]]
                    ]
                ]
            ]
        ],
        vec![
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
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0],
                        vec![sym("memset"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]], sym("bv"), sym("n")]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_make",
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
                                    vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                                    vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                                    vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("u<"), sym("nxt"), sym("cur")], vec![sym("u>"), sym("nxt"), sym("lim")]],
                                    vec![sym("tailcall"), "rt_w1d_u8_vec_make_slow", sym("n"), vec![sym("i64->val"), sym("wi")]]
                                ],
                                vec![sym("hp-set"), sym("nxt")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248]],
                                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("n"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("w64"), sym("i64"), vec![sym("*"), sym("bv"), 72340172838076673]],
                                                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]],
                                                    vec![sym("q"), sym("i64"), vec![sym("shr"), sym("n"), 5]]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym(">"), sym("q"), 0],
                                                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                                    vec![sym("store"), sym("i64"), sym("dp"), 8, sym("w64")],
                                                    vec![sym("store"), sym("i64"), sym("dp"), 16, sym("w64")],
                                                    vec![sym("store"), sym("i64"), sym("dp"), 24, sym("w64")],
                                                    vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                                                    vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                                ],
                                                vec![sym("set!"), sym("q"), vec![sym("and"), vec![sym("shr"), sym("n"), 3], 3]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym(">"), sym("q"), 0],
                                                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                                                    vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 8]],
                                                    vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("r"), sym("i64"), vec![sym("and"), sym("n"), 7]]],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym(">"), sym("r"), 0],
                                                        vec![sym("store"), sym("i8"), sym("dp"), 0, vec![sym("trunc"), sym("i8"), sym("bv")]],
                                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 1]],
                                                        vec![sym("set!"), sym("r"), vec![sym("-"), sym("r"), 1]]
                                                    ]
                                                ]
                                            ]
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
            "rt_b_u8_vec_from_list",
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
                        vec![sym(">"), sym("n"), 268435456],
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
                        vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 7], -8]],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                        vec![sym("c2"), sym("val"), sym("lst")],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248]],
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
                                vec![
                                    sym("bv"),
                                    sym("i8"),
                                    vec![sym("trunc"), sym("i8"), vec![sym("call"), "rt_w1d_val_to_u8", sym("el")]]
                                ]
                            ],
                            vec![sym("storex"), sym("i8"), vec![sym("i64->ptr"), sym("p")], sym("i"), 1, 16, sym("bv")],
                            vec![sym("set!"), sym("c2"), sym("tl")],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_ref",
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
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ov"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("ov"), -5], 248], 248],
                        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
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
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 19 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_w1d_u8_vec_set_slow` .. `rt_fbip_u8_vec_copy_str` (6 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_19() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_u8_vec_set_slow",
            vec![vec![sym("v"), sym("val")], vec![sym("i"), sym("i64")], vec![sym("bv"), sym("i8")]],
            sym("->"),
            vec![sym("val")],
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
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 6], 1]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 7], -8]],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("ov"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]]
                    ],
                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("p")], vec![sym("i64->ptr"), sym("ov")], sym("totb")],
                    vec![sym("storex"), sym("i8"), vec![sym("i64->ptr"), sym("p")], sym("i"), 1, 16, sym("bv")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_set",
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
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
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
                        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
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
                                vec![sym("<"), sym("i"), 0],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                            ],
                            vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                            vec![
                                sym("let"),
                                vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("wv"), 7], 0],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("and"), sym("wv"), 7], 6],
                                        vec![sym("tailcall"), "rt_w1d_err_u8_rng_val"],
                                        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("bv"), sym("i64"), vec![sym("sar"), sym("wv"), 3]]],
                                    vec![sym("if"), vec![sym("u>"), sym("bv"), 255], vec![sym("tailcall"), "rt_w1d_err_u8_rng_val"]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("n")], 7], -8]],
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
                                                        vec![sym("i64->ptr"), sym("cur")],
                                                        vec![sym("i64->ptr"), sym("ov")],
                                                        sym("totb")
                                                    ],
                                                    vec![
                                                        sym("storex"),
                                                        sym("i8"),
                                                        vec![sym("i64->ptr"), sym("cur")],
                                                        sym("i"),
                                                        1,
                                                        16,
                                                        vec![sym("trunc"), sym("i8"), sym("bv")]
                                                    ],
                                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("tailcall"),
                                        "rt_w1d_u8_vec_set_slow",
                                        sym("v"),
                                        sym("i"),
                                        vec![sym("trunc"), sym("i8"), sym("bv")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_set",
            vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_b_u8_vec_set", sym("v"), sym("idx"), sym("val_v")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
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
                        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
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
                            vec![sym("tailcall"), "rt_b_u8_vec_set", sym("v"), sym("idx"), sym("val_v")]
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
                                    vec![sym("<"), sym("i"), 0],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                                ],
                                vec![sym("if"), vec![sym("u>="), sym("i"), sym("n")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("wv"), 7], 0],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("wv"), 7], 6],
                                            vec![sym("tailcall"), "rt_w1d_err_u8_rng_val"],
                                            vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("bv"), sym("i64"), vec![sym("sar"), sym("wv"), 3]]],
                                        vec![sym("if"), vec![sym("u>"), sym("bv"), 255], vec![sym("tailcall"), "rt_w1d_err_u8_rng_val"]],
                                        vec![
                                            sym("storex"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), sym("ov")],
                                            sym("i"),
                                            1,
                                            16,
                                            vec![sym("trunc"), sym("i8"), sym("bv")]
                                        ],
                                        vec![sym("ret"), sym("v")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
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
            vec![
                sym("let*"),
                vec![
                    vec![sym("vw"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("obj"), sym("i64"), vec![sym("-"), sym("vw"), 5]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("vw"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("vw")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0], 248],
                        248
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("vw")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("s")], 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("off")], 7], 0],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("i"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off")], 3]],
                        vec![sym("len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]],
                        vec![
                            sym("n"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("s")]], 6]
                        ],
                        vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                        vec![sym("reuse"), sym("i64"), 0]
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
                    vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret"), sym("v")]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("affine"), 0], vec![sym("!="), sym("sb"), 2]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("nursery-start")]],
                                    vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("arena-base")]],
                                    vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("nursery-end")]]
                                ],
                                vec![
                                    sym("and"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                    vec![sym("=="), vec![sym("tc-load"), sym("arena-base")], 0],
                                    vec![sym("or"), vec![sym("=="), sym("sb"), 0], vec![sym("=="), sym("sb"), 3]],
                                    vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                                    vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                                ]
                            ],
                            vec![sym("set!"), sym("reuse"), 1]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("reuse"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("total"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("len"), 23], -8]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sb"), 2],
                                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("total"), 6]]]
                            ],
                            vec![sym("set!"), sym("obj"), vec![sym("call"), "rt_alloc", sym("total")]],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), sym("obj")],
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                sym("total")
                            ]
                        ]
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
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_copy_str",
            vec![vec![sym("v"), sym("val")], vec![sym("off"), sym("val")], vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_u8_copy_str", sym("v"), sym("off"), sym("s"), 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_copy_str",
            vec![vec![sym("v"), sym("val")], vec![sym("off"), sym("val")], vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_u8_copy_str", sym("v"), sym("off"), sym("s"), 1]
        ]
    ]
}

/// Part 20 of the Group D packed vector routine bundle assembled by xa-air-rt-w1d-pvec-routines:
/// `rt_w1d_u8_sum_lanes` .. `rt_w1d_u8_vec_find_full` (4 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_pvec_part_20() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_u8_sum_lanes",
            vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("c"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("nw"), sym("i64"), vec![sym("shr"), sym("n"), 3]],
                    vec![sym("tot"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("nw"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("blk"), sym("i64"), vec![sym("if"), vec![sym("u<"), sym("nw"), 128], sym("nw"), 128]],
                            vec![sym("ln"), sym("i64"), 0]
                        ],
                        vec![sym("set!"), sym("nw"), vec![sym("-"), sym("nw"), sym("blk")]],
                        vec![
                            sym("while"),
                            vec![sym(">"), sym("blk"), 0],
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
                                            vec![sym("and"), sym("w"), 71777214294589695],
                                            vec![sym("and"), vec![sym("shr"), sym("w"), 8], 71777214294589695]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 8]],
                            vec![sym("set!"), sym("blk"), vec![sym("-"), sym("blk"), 1]]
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
                vec![sym("ret"), sym("tot")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_sum",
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
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ov")], 8]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), vec![sym("shr"), sym("n"), 3], 1]]
                        ],
                        vec![
                            sym("ret"),
                            vec![
                                sym("fix-word"),
                                vec![
                                    sym("shl"),
                                    vec![
                                        sym("call"),
                                        "rt_w1d_u8_sum_lanes",
                                        vec![sym("+"), vec![sym("val->i64"), sym("v")], 11],
                                        sym("n")
                                    ],
                                    3
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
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
        ],
        vec![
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
        ]
    ]
}

/// Returns Wave 1 Data packed typed vector routines (i64, f64, f32, i32, u8),
/// FBIP in-place mutators, and chunked arithmetic/reduction/dot/axpy kernels.
pub fn xa_air_rt_w1d_pvec_routines() -> Val {
    cons(
        xa_air_rt_w1d_find_byte_raw_routine(),
        xa_air_rt_w1d_concat(
            vec![
                xa_air_rt_w1d_pvec_part_01(),
                xa_air_rt_w1d_pvec_part_02(),
                xa_air_rt_w1d_pvec_part_03(),
                xa_air_rt_w1d_pvec_part_04(),
                xa_air_rt_w1d_pvec_part_05(),
                xa_air_rt_w1d_pvec_part_06(),
                xa_air_rt_w1d_pvec_part_07(),
                xa_air_rt_w1d_pvec_part_08(),
                xa_air_rt_w1d_pvec_part_09(),
                xa_air_rt_w1d_pvec_part_10(),
                xa_air_rt_w1d_pvec_part_11(),
                xa_air_rt_w1d_pvec_part_12(),
                xa_air_rt_w1d_pvec_part_13(),
                xa_air_rt_w1d_pvec_part_14(),
                xa_air_rt_w1d_pvec_part_15(),
                xa_air_rt_w1d_pvec_part_16(),
                xa_air_rt_w1d_pvec_part_17(),
                xa_air_rt_w1d_pvec_part_18(),
                xa_air_rt_w1d_pvec_part_19(),
                xa_air_rt_w1d_pvec_part_20()
            ]
        )
    )
}

